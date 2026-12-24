//! A ponte do pareamento da banda (ADR-0037): o que o Dart enxerga do crate `band_link`.
//!
//! **Princípios da fronteira** (a auditoria da ponte confere cada um):
//!
//! - **O estado fica no Rust.** O host, o músico em entrada, a filiação, as cifras e os receptores
//!   são objetos **opacos**: o Dart guarda uma referência e chama métodos. Janela anti-repetição,
//!   contadores, chaves de par e handshakes em curso nunca atravessam a fronteira.
//! - **Segredo só sai por um método com nome de cofre** (`para_o_cofre`): é o que a camada de cima
//!   grava no Keychain/Keystore. Nada aqui escreve em disco, abre socket ou lê o relógio: o tempo
//!   entra como argumento (`agora`, segundos Unix) e os bytes entram e saem pelo chamador.
//! - **Nada aqui recebe caminho nem `id` de arquivo**, então não há contenção de diretório a
//!   conferir (categoria 3 da auditoria): os identificadores são chaves públicas e números do
//!   protocolo, em hexadecimal.
//! - **Erro é texto**, como no resto da ponte: o Dart descarta o que não entende (um datagrama
//!   ruim nunca derruba a sessão). Nenhuma função daqui entra em pânico por entrada do chamador.
//! - **Chamadas síncronas.** Cada operação custa microssegundos a ~0,3 ms (o handshake completo
//!   mediu ≈ 0,23 ms), e o transporte da sessão precisa selar e abrir na ordem em que os
//!   datagramas chegam; por isso os métodos são `sync`.
//!
//! O tempo é `i64` (segundos Unix) e os ids são texto hexadecimal porque o `u64` do Rust vira
//! `BigInt` no Dart, e um `BigInt` como chave de mapa é incômodo e propenso a erro.

use std::net::Ipv4Addr;
use std::sync::{Mutex, MutexGuard};

use band_link::autoridade::{
    Capacidades, Comando, Controle, Negativa, Resposta as RespostaDoComando,
};
use band_link::banda::Papel;
use band_link::convite::{Convite, Rota};
use band_link::host::{Efeito, Host, PedidoVisivel};
use band_link::identidade::{ChaveDoAparelho, id_do_aparelho};
use band_link::musico::{Filiacao, Musico, Resposta};
use band_link::sessao::{Cifra, Receptor};
use band_link::votacao::{
    Eleicao, ResultadoDaVotacao, SessaoDeVoto as SessaoDeVotoRust, VotoDeEmergencia,
};

// --------------------------------------------------------------------------- utilitários

fn hex(bytes: &[u8]) -> String {
    const DIGITOS: &[u8; 16] = b"0123456789abcdef";
    let mut saida = String::with_capacity(bytes.len() * 2);
    for b in bytes {
        saida.push(char::from(DIGITOS[usize::from(b >> 4)]));
        saida.push(char::from(DIGITOS[usize::from(b & 0x0f)]));
    }
    saida
}

fn de_hex<const N: usize>(texto: &str) -> Result<[u8; N], String> {
    let bytes = texto.as_bytes();
    if bytes.len() != N * 2 {
        return Err(format!(
            "identificador com {} dígitos; esperava {}",
            bytes.len(),
            N * 2
        ));
    }
    let digito = |c: u8| -> Result<u8, String> {
        match c {
            b'0'..=b'9' => Ok(c - b'0'),
            b'a'..=b'f' => Ok(c - b'a' + 10),
            b'A'..=b'F' => Ok(c - b'A' + 10),
            _ => Err("identificador com caractere que não é hexadecimal".to_string()),
        }
    };
    let mut saida = [0u8; N];
    for (i, par) in bytes.chunks_exact(2).enumerate() {
        saida[i] = (digito(par[0])? << 4) | digito(par[1])?;
    }
    Ok(saida)
}

fn segundos(agora: i64) -> Result<u64, String> {
    u64::try_from(agora).map_err(|_| "instante antes de 1970".to_string())
}

fn instante(segundos: u64) -> i64 {
    i64::try_from(segundos).unwrap_or(i64::MAX)
}

fn erro<E: std::fmt::Debug>(e: E) -> String {
    format!("{e:?}")
}

fn trava<T>(m: &Mutex<T>) -> Result<MutexGuard<'_, T>, String> {
    m.lock()
        .map_err(|_| "estado da banda indisponível".to_string())
}

// --------------------------------------------------------------------------- dados por valor

/// O convite recém-gerado: o texto vai para o QR.
///
/// O `Debug` **redige o texto**: o QR leva o token do convite, que é um portador (quem o tem,
/// enquanto vale, abre handshakes); um `{:?}` esquecido num log não pode vazá-lo.
#[derive(Clone)]
pub struct ConviteGerado {
    /// `kentron://banda/1/<base64url>` — o conteúdo do QR.
    pub texto: String,
    /// Segundos Unix em que o convite deixa de valer.
    pub expira_em: i64,
}

impl std::fmt::Debug for ConviteGerado {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        f.debug_struct("ConviteGerado")
            .field("texto", &"<redigido>")
            .field("expira_em", &self.expira_em)
            .finish()
    }
}

/// O que o músico vê no QR **antes** de pedir para entrar.
#[derive(Debug, Clone)]
pub struct ConviteLido {
    pub banda_nome: String,
    pub banda_id: String,
    pub host_publica: String,
    pub expira_em: i64,
    /// Endereço IPv4 do host (rota UDP do QR), se houver.
    pub ip: Option<String>,
    pub porta: Option<u16>,
}

#[derive(Debug, Clone)]
pub struct MembroVisto {
    /// A chave pública do aparelho, em hexadecimal (64 dígitos): o identificador do membro.
    pub chave: String,
    /// O id de 64 bits que o aparelho usa nos cabeçalhos da sessão (16 dígitos).
    pub id: String,
    pub nome: String,
    pub eh_host: bool,
    pub desde: i64,
    /// As capacidades que o host guarda para este membro (bits: 1 aprovar, 2 remover, 4 conduzir,
    /// 8 nomear). Só o `HostDaBanda` as conhece: na lista que o músico recebe vêm zeradas.
    pub capacidades: u8,
}

/// O pedido que o líder vê. O nome é livre: a tela manda **conferir o código** no aparelho de
/// quem pede.
#[derive(Debug, Clone)]
pub struct PedidoVisto {
    pub id: String,
    pub nome: String,
    pub codigo: String,
    /// A chave pública do aparelho que pede (já autenticada pelo handshake).
    pub chave: String,
}

impl From<PedidoVisivel> for PedidoVisto {
    fn from(p: PedidoVisivel) -> Self {
        Self {
            id: hex(&p.id.to_be_bytes()),
            nome: p.nome,
            codigo: p.codigo,
            chave: hex(&p.chave),
        }
    }
}

/// A resposta do host à mensagem 1: a conexão (que o músico repete na mensagem 3) e a mensagem 2.
#[derive(Debug, Clone)]
pub struct ConexaoAberta {
    pub conexao: String,
    pub mensagem2: Vec<u8>,
}

/// O que a mensagem 3 produziu no host: **um** dos dois campos vem preenchido. (Um enum com dados
/// pediria o pacote `freezed` no app; a ponte fica sem ele.)
#[derive(Debug, Clone)]
pub struct EfeitoDaMensagem3 {
    /// Um pedido novo, à espera do líder.
    pub pedido: Option<PedidoVisto>,
    /// Uma resposta pronta para o músico (renovação e saída não esperam o líder).
    pub resposta: Option<Vec<u8>>,
}

/// A mensagem 3 e o código de 4 dígitos que o líder vai ver.
#[derive(Debug, Clone)]
pub struct Mensagem3 {
    pub bytes: Vec<u8>,
    pub codigo: String,
}

/// Um datagrama da sessão que o host abriu: de que membro veio (já conferido pela chave do par,
/// não é uma alegação do cabeçalho).
#[derive(Debug, Clone)]
pub struct RecebidoDoMembro {
    pub membro: String,
    pub claro: Vec<u8>,
    pub contador: i64,
}

/// Um datagrama da sessão que o membro abriu (o remetente é sempre o host).
#[derive(Debug, Clone)]
pub struct AbertoDoHost {
    pub claro: Vec<u8>,
    pub contador: i64,
    /// A geração da âncora que selou (autenticada pelo cabeçalho): sobe quando um sucessor assume.
    pub geracao: i64,
}

/// Um datagrama já selado **para um membro**, que o transporte manda ao endereço dele.
#[derive(Debug, Clone)]
pub struct EnvioSelado {
    pub membro: String,
    pub datagrama: Vec<u8>,
}

/// A resposta de um comando de aprovar ou recusar que vai **a quem pediu a entrada**, pelo canal
/// do handshake que o servidor de pareamento mantém aberto com ele.
#[derive(Debug, Clone)]
pub struct AoPedinte {
    pub pedido: String,
    /// A chave do aparelho que pediu para entrar (a do handshake).
    pub pedinte: String,
    /// `true` se o comando aprovou; `false` se recusou.
    pub aprovado: bool,
    pub bytes: Vec<u8>,
}

/// O que a âncora fez com um datagrama de membro: o autor (conferido pela chave do par), o texto
/// da sessão (se não era controle), o que mandar a seguir e se o estado durável mudou.
#[derive(Debug, Clone)]
pub struct Recebimento {
    pub membro: String,
    pub contador: i64,
    /// A geração que o membro declarou no cabeçalho: **só dica** (ele a escreve); não rebaixa a
    /// âncora, que só obedece à prova assinada pela chave da banda.
    pub geracao_declarada: i64,
    /// O texto da sessão (JSON da ADR-0035) para o app; `None` se era um comando.
    pub sessao: Option<Vec<u8>>,
    /// Datagramas já selados: a resposta ao comando, ou a reemissão do condutor aos outros.
    pub envios: Vec<EnvioSelado>,
    pub ao_pedinte: Option<AoPedinte>,
    /// O comando mudou o estado durável: grave `para_o_cofre`.
    pub estado_mudou: bool,
}

/// A cópia do estado da âncora que o sucessor guarda. **Segredo** (chave de cada par, a do
/// aparelho da âncora e a semente da banda): opaca, e só sai por [`CopiaDaAncora::para_o_cofre`].
#[flutter_rust_bridge::frb(opaque)]
pub struct CopiaDaAncora {
    bytes: Vec<u8>,
}

impl CopiaDaAncora {
    #[flutter_rust_bridge::frb(sync)]
    pub fn do_cofre(bytes: Vec<u8>) -> Result<CopiaDaAncora, String> {
        if bytes.is_empty() || bytes.len() > band_link::autoridade::COPIA_MAX {
            return Err("a cópia do estado tem tamanho inválido".into());
        }
        Ok(Self { bytes })
    }

    /// **Segredo em claro** para o cofre do sistema.
    #[flutter_rust_bridge::frb(sync)]
    pub fn para_o_cofre(&self) -> Vec<u8> {
        self.bytes.clone()
    }
}

/// Os comandos que um membro manda à âncora (espelho de `band_link::autoridade::Comando`).
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum TipoDeComando {
    ListarPedidos,
    Aprovar,
    Recusar,
    Remover,
    Conceder,
    Revogar,
    DefinirCondutor,
    DesignarSucessor,
}

/// Monta o comando como bytes de controle, para o músico **selar** com a `CifraDaSessao`. Cada
/// tipo exige os seus argumentos (`pedido` para aprovar e recusar; `membro` para remover, conceder
/// e revogar; `capacidades` para conceder e revogar); definir o condutor e designar o sucessor
/// aceitam `membro` vazio (voltar à âncora, desfazer a designação).
#[flutter_rust_bridge::frb(sync)]
pub fn montar_comando(
    tipo: TipoDeComando,
    pedido: Option<String>,
    membro: Option<String>,
    capacidades: Option<u8>,
) -> Result<Vec<u8>, String> {
    let pedido = || -> Result<u64, String> {
        let p = pedido.as_deref().ok_or("falta o pedido")?;
        Ok(u64::from_be_bytes(de_hex::<8>(p)?))
    };
    let alvo =
        || -> Result<[u8; 32], String> { de_hex::<32>(membro.as_deref().ok_or("falta o membro")?) };
    let opcional =
        || -> Result<Option<[u8; 32]>, String> { membro.as_deref().map(de_hex::<32>).transpose() };
    let caps = || -> Result<Capacidades, String> {
        Capacidades::de_bits(capacidades.ok_or("faltam as capacidades")?).map_err(erro)
    };
    let comando = match tipo {
        TipoDeComando::ListarPedidos => Comando::ListarPedidos,
        TipoDeComando::Aprovar => Comando::Aprovar { pedido: pedido()? },
        TipoDeComando::Recusar => Comando::Recusar { pedido: pedido()? },
        TipoDeComando::Remover => Comando::Remover { membro: alvo()? },
        TipoDeComando::Conceder => Comando::Conceder {
            membro: alvo()?,
            capacidades: caps()?,
        },
        TipoDeComando::Revogar => Comando::Revogar {
            membro: alvo()?,
            capacidades: caps()?,
        },
        TipoDeComando::DefinirCondutor => Comando::DefinirCondutor {
            membro: opcional()?,
        },
        TipoDeComando::DesignarSucessor => Comando::DesignarSucessor {
            membro: opcional()?,
        },
    };
    Controle::Comando(comando).codificar().map_err(erro)
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum TipoDeControle {
    /// Não é controle: é o texto da sessão (JSON da ADR-0035).
    Sessao,
    /// A resposta da âncora a um comando.
    Resposta,
    /// A cópia do estado (só chega por TCP; sai por `ReceptorDaSessao::abrir_copia`).
    Copia,
    /// Quem conduz a sessão agora.
    Condutor,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum ResultadoDoComando {
    Feito,
    Negado,
    Pedidos,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum MotivoDaNegativa {
    SemPermissao,
    Inexistente,
    Invalido,
    Superado,
}

#[derive(Debug, Clone)]
pub struct RespostaLida {
    pub resultado: ResultadoDoComando,
    pub motivo: Option<MotivoDaNegativa>,
    pub pedidos: Vec<PedidoVisto>,
}

/// O que um datagrama aberto pelo membro é: texto da sessão ou uma mensagem de controle da âncora.
#[derive(Debug, Clone)]
pub struct ControleLido {
    pub tipo: TipoDeControle,
    /// Para `Sessao`: o texto, inteiro.
    pub sessao: Option<Vec<u8>>,
    pub resposta: Option<RespostaLida>,
    /// Para `Condutor`: a chave do membro que conduz (`None`: a própria âncora).
    pub condutor: Option<String>,
}

/// Lê o que o `ReceptorDaSessao` abriu. Um controle malformado vira erro (o datagrama inteiro é
/// descartado); a cópia **não** sai daqui: o tipo é `Copia` e os bytes ficam no Rust.
#[flutter_rust_bridge::frb(sync)]
pub fn ler_controle(claro: Vec<u8>) -> Result<ControleLido, String> {
    let vazio = ControleLido {
        tipo: TipoDeControle::Sessao,
        sessao: None,
        resposta: None,
        condutor: None,
    };
    Ok(match Controle::ler(&claro).map_err(erro)? {
        None => ControleLido {
            sessao: Some(claro),
            ..vazio
        },
        Some(Controle::Resposta(r)) => {
            let (resultado, motivo, pedidos) = match r {
                RespostaDoComando::Feito => (ResultadoDoComando::Feito, None, Vec::new()),
                RespostaDoComando::Negado(n) => (
                    ResultadoDoComando::Negado,
                    Some(match n {
                        Negativa::SemPermissao => MotivoDaNegativa::SemPermissao,
                        Negativa::Inexistente => MotivoDaNegativa::Inexistente,
                        Negativa::Invalido => MotivoDaNegativa::Invalido,
                        Negativa::Superado => MotivoDaNegativa::Superado,
                    }),
                    Vec::new(),
                ),
                RespostaDoComando::Pedidos(p) => (
                    ResultadoDoComando::Pedidos,
                    None,
                    p.into_iter().map(PedidoVisto::from).collect(),
                ),
            };
            ControleLido {
                tipo: TipoDeControle::Resposta,
                resposta: Some(RespostaLida {
                    resultado,
                    motivo,
                    pedidos,
                }),
                ..vazio
            }
        }
        Some(Controle::Copia(_)) => ControleLido {
            tipo: TipoDeControle::Copia,
            ..vazio
        },
        Some(Controle::Condutor(c)) => ControleLido {
            tipo: TipoDeControle::Condutor,
            condutor: c.map(|k| hex(&k)),
            ..vazio
        },
        Some(Controle::Comando(_)) => {
            return Err("um comando não vem da âncora".into());
        }
    })
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum TipoDeResposta {
    /// O líder aprovou: a filiação é permanente a partir daqui.
    Aprovado,
    Recusado,
    /// A chave e a lista atuais.
    Renovado,
    /// O host não reconhece este aparelho: apague a filiação.
    NaoMembro,
    /// O host registrou a saída: apague a filiação.
    Saiu,
}

fn membros_vistos(membros: &[band_link::banda::Membro]) -> Vec<MembroVisto> {
    membros
        .iter()
        .map(|m| MembroVisto {
            chave: hex(&m.chave),
            id: hex(&id_do_aparelho(&m.chave).to_be_bytes()),
            nome: m.nome.clone(),
            eh_host: m.papel == Papel::Host,
            desde: instante(m.desde),
            capacidades: 0,
        })
        .collect()
}

/// Lê o texto do QR sem pedir nada: o músico mostra o nome da banda e escolhe entrar.
#[flutter_rust_bridge::frb(sync)]
pub fn ler_convite(texto: String) -> Result<ConviteLido, String> {
    let convite = Convite::de_texto(&texto).map_err(erro)?;
    let udp = convite.rotas.iter().find_map(|r| match r {
        Rota::Udp { ip, porta } => Some((Ipv4Addr::from(*ip).to_string(), *porta)),
        Rota::Ble { .. } => None,
    });
    Ok(ConviteLido {
        banda_nome: convite.banda_nome,
        banda_id: hex(&convite.banda_id),
        host_publica: hex(&convite.host_publica),
        expira_em: instante(convite.expira_em),
        ip: udp.as_ref().map(|(ip, _)| ip.clone()),
        porta: udp.map(|(_, porta)| porta),
    })
}

// --------------------------------------------------------------------------- o aparelho

/// A identidade deste aparelho (a chave estática do Noise). **Secreta**: só sai por
/// [`AparelhoDaBanda::para_o_cofre`].
#[flutter_rust_bridge::frb(opaque)]
pub struct AparelhoDaBanda {
    inner: ChaveDoAparelho,
}

impl AparelhoDaBanda {
    #[flutter_rust_bridge::frb(sync)]
    pub fn gerar() -> Result<AparelhoDaBanda, String> {
        Ok(Self {
            inner: ChaveDoAparelho::gerar().map_err(erro)?,
        })
    }

    /// Reconstrói a identidade a partir do que o cofre do sistema guardou.
    #[flutter_rust_bridge::frb(sync)]
    pub fn do_cofre(bytes: Vec<u8>) -> Result<AparelhoDaBanda, String> {
        Ok(Self {
            inner: ChaveDoAparelho::decodificar(&bytes).map_err(erro)?,
        })
    }

    /// **Segredo em claro** para o cofre do sistema (Keychain/Keystore). Nunca para log, preferência
    /// ou arquivo comum.
    #[flutter_rust_bridge::frb(sync)]
    pub fn para_o_cofre(&self) -> Vec<u8> {
        self.inner.codificar()
    }

    /// A chave pública, em hexadecimal.
    #[flutter_rust_bridge::frb(sync)]
    pub fn publica(&self) -> String {
        hex(self.inner.publica())
    }

    /// O id de 64 bits do aparelho nos cabeçalhos da sessão, em hexadecimal.
    #[flutter_rust_bridge::frb(sync)]
    pub fn id(&self) -> String {
        hex(&self.inner.id().to_be_bytes())
    }
}

// --------------------------------------------------------------------------- o host

/// A banda no aparelho do líder. O estado **durável** sai por [`HostDaBanda::para_o_cofre`] (que
/// carrega a chave da banda, a identidade e a chave de cada par: **segredo**); o volátil (convite,
/// handshakes e pedidos em curso, cifras e janelas) nunca é gravado.
#[flutter_rust_bridge::frb(opaque)]
pub struct HostDaBanda {
    inner: Mutex<Host>,
}

impl HostDaBanda {
    /// Cria a banda: o aparelho vira host e único membro.
    #[flutter_rust_bridge::frb(sync)]
    pub fn criar(
        banda_nome: String,
        nome_do_aparelho: String,
        agora: i64,
    ) -> Result<HostDaBanda, String> {
        let host = Host::novo(&banda_nome, &nome_do_aparelho, segundos(agora)?).map_err(erro)?;
        Ok(Self {
            inner: Mutex::new(host),
        })
    }

    #[flutter_rust_bridge::frb(sync)]
    pub fn do_cofre(bytes: Vec<u8>) -> Result<HostDaBanda, String> {
        let host = Host::decodificar(&bytes).map_err(erro)?;
        Ok(Self {
            inner: Mutex::new(host),
        })
    }

    /// **Segredo em claro** para o cofre do sistema. Chame depois de aprovar, remover ou sair.
    #[flutter_rust_bridge::frb(sync)]
    pub fn para_o_cofre(&self) -> Result<Vec<u8>, String> {
        trava(&self.inner)?.codificar().map_err(erro)
    }

    #[flutter_rust_bridge::frb(sync)]
    pub fn banda_id(&self) -> Result<String, String> {
        Ok(hex(&trava(&self.inner)?.banda_id()))
    }

    /// O id deste aparelho (o host) nos cabeçalhos da sessão, em hexadecimal.
    #[flutter_rust_bridge::frb(sync)]
    pub fn id(&self) -> Result<String, String> {
        Ok(hex(&trava(&self.inner)?.id().to_be_bytes()))
    }

    #[flutter_rust_bridge::frb(sync)]
    pub fn membros(&self) -> Result<Vec<MembroVisto>, String> {
        let host = trava(&self.inner)?;
        let mut vistos = membros_vistos(host.membros());
        for (visto, membro) in vistos.iter_mut().zip(host.membros()) {
            visto.capacidades = if membro.papel == Papel::Host {
                Capacidades::TUDO.bits()
            } else {
                host.capacidades_de(&membro.chave).bits()
            };
        }
        Ok(vistos)
    }

    /// Gera o convite (só um ativo por banda: gerar outro invalida o anterior). `ip` e `porta` são
    /// a rota que vai no QR (TCP no pareamento e UDP na sessão, o mesmo número de porta); sem eles o QR
    /// não diz onde o host está e o músico não consegue entrar pela rede (o Bluetooth virá depois).
    #[flutter_rust_bridge::frb(sync)]
    pub fn convidar(
        &self,
        agora: i64,
        validade_em_segundos: i64,
        ip: Option<String>,
        porta: Option<u16>,
    ) -> Result<ConviteGerado, String> {
        let validade = segundos(validade_em_segundos)?;
        let mut rotas = Vec::new();
        match (ip, porta) {
            (Some(ip), Some(porta)) => {
                let ip: Ipv4Addr = ip
                    .parse()
                    .map_err(|_| "endereço IPv4 inválido".to_string())?;
                rotas.push(Rota::Udp {
                    ip: ip.octets(),
                    porta,
                });
            }
            (None, None) => {}
            _ => return Err("a rota UDP precisa de endereço e porta".to_string()),
        }
        let convite = trava(&self.inner)?
            .convidar(segundos(agora)?, validade, rotas)
            .map_err(erro)?;
        Ok(ConviteGerado {
            texto: convite.para_texto().map_err(erro)?,
            expira_em: instante(convite.expira_em),
        })
    }

    #[flutter_rust_bridge::frb(sync)]
    pub fn encerrar_convite(&self) -> Result<(), String> {
        trava(&self.inner)?.encerrar_convite();
        Ok(())
    }

    #[flutter_rust_bridge::frb(sync)]
    pub fn convite_ativo(&self, agora: i64) -> Result<bool, String> {
        Ok(trava(&self.inner)?.convite_ativo(segundos(agora)?))
    }

    /// A mensagem 1 do handshake. Devolve a conexão e a mensagem 2.
    #[flutter_rust_bridge::frb(sync)]
    pub fn receber_mensagem1(
        &self,
        mensagem1: Vec<u8>,
        agora: i64,
    ) -> Result<ConexaoAberta, String> {
        let (conexao, mensagem2) = trava(&self.inner)?
            .receber_mensagem1(&mensagem1, segundos(agora)?)
            .map_err(erro)?;
        Ok(ConexaoAberta {
            conexao: hex(&conexao.to_be_bytes()),
            mensagem2,
        })
    }

    /// A mensagem 3. Só aqui o pedido nasce para o líder.
    #[flutter_rust_bridge::frb(sync)]
    pub fn receber_mensagem3(
        &self,
        conexao: String,
        mensagem3: Vec<u8>,
        agora: i64,
    ) -> Result<EfeitoDaMensagem3, String> {
        let conexao = u64::from_be_bytes(de_hex::<8>(&conexao)?);
        let efeito = trava(&self.inner)?
            .receber_mensagem3(conexao, &mensagem3, segundos(agora)?)
            .map_err(erro)?;
        Ok(match efeito {
            Efeito::Pedido(p) => EfeitoDaMensagem3 {
                pedido: Some(p.into()),
                resposta: None,
            },
            Efeito::Resposta(bytes) => EfeitoDaMensagem3 {
                pedido: None,
                resposta: Some(bytes),
            },
        })
    }

    /// Desiste de um handshake que a conexão não vai terminar (caiu, venceu o prazo): devolve o
    /// lugar na tabela de handshakes em curso. `true` se ele existia.
    #[flutter_rust_bridge::frb(sync)]
    pub fn abandonar_conexao(&self, conexao: String) -> Result<bool, String> {
        let conexao = u64::from_be_bytes(de_hex::<8>(&conexao)?);
        Ok(trava(&self.inner)?.abandonar(conexao))
    }

    /// Os pedidos à espera do líder, do mais antigo ao mais novo.
    #[flutter_rust_bridge::frb(sync)]
    pub fn pedidos(&self, agora: i64) -> Result<Vec<PedidoVisto>, String> {
        Ok(trava(&self.inner)?
            .pedidos(segundos(agora)?)
            .into_iter()
            .map(PedidoVisto::from)
            .collect())
    }

    /// Aprova o pedido e devolve a resposta (já cifrada pelo canal do handshake) para o músico.
    /// O estado durável mudou: grave `para_o_cofre`.
    #[flutter_rust_bridge::frb(sync)]
    pub fn aprovar(&self, pedido: String, agora: i64) -> Result<Vec<u8>, String> {
        let pedido = u64::from_be_bytes(de_hex::<8>(&pedido)?);
        trava(&self.inner)?
            .aprovar(pedido, segundos(agora)?)
            .map_err(erro)
    }

    /// Recusa o pedido: nada é gravado; a resposta vai ao músico.
    #[flutter_rust_bridge::frb(sync)]
    pub fn recusar(&self, pedido: String, agora: i64) -> Result<Vec<u8>, String> {
        let pedido = u64::from_be_bytes(de_hex::<8>(&pedido)?);
        trava(&self.inner)?
            .recusar(pedido, segundos(agora)?)
            .map_err(erro)
    }

    /// Remove o membro: apaga a chave do par dele. O estado durável mudou: grave `para_o_cofre`.
    #[flutter_rust_bridge::frb(sync)]
    pub fn remover(&self, membro: String) -> Result<(), String> {
        trava(&self.inner)?
            .remover(&de_hex::<32>(&membro)?)
            .map_err(erro)
    }

    /// Sela um datagrama **para um membro**, com a chave do par dele. Quem não é membro não
    /// recebe nada: o erro é `NaoEMembro`.
    #[flutter_rust_bridge::frb(sync)]
    pub fn selar_para(&self, membro: String, claro: Vec<u8>) -> Result<Vec<u8>, String> {
        trava(&self.inner)?
            .selar_para(&de_hex::<32>(&membro)?, &claro)
            .map_err(erro)
    }

    /// Abre um datagrama que chegou de um membro. Descarta (com erro) o de quem não é membro, o de
    /// outra banda, o repetido e o que não decifra com a chave do par do remetente declarado.
    #[flutter_rust_bridge::frb(sync)]
    pub fn abrir(&self, datagrama: Vec<u8>) -> Result<RecebidoDoMembro, String> {
        let r = trava(&self.inner)?.abrir(&datagrama).map_err(erro)?;
        Ok(RecebidoDoMembro {
            membro: hex(&r.membro),
            claro: r.aberto.claro,
            contador: i64::try_from(r.aberto.contador).unwrap_or(i64::MAX),
        })
    }

    /// Abre um datagrama de membro e **interpreta**: texto da sessão (e, se quem mandou é o
    /// condutor, a reemissão selada aos outros), ou um comando (executado com a autoridade do
    /// autor, que vem da chave do par; a resposta já vai selada de volta). Um controle que só a
    /// âncora manda, vindo de um membro, é descartado com erro. O que o membro declara no
    /// cabeçalho (a geração) é só dica: **não** rebaixa a âncora.
    #[flutter_rust_bridge::frb(sync)]
    pub fn receber(&self, datagrama: Vec<u8>, agora: i64) -> Result<Recebimento, String> {
        let mut host = trava(&self.inner)?;
        let r = host.abrir(&datagrama).map_err(erro)?;
        let membro = r.membro;
        let mut saida = Recebimento {
            membro: hex(&membro),
            contador: i64::try_from(r.aberto.contador).unwrap_or(i64::MAX),
            geracao_declarada: i64::from(r.aberto.geracao),
            sessao: None,
            envios: Vec::new(),
            ao_pedinte: None,
            estado_mudou: false,
        };
        match Controle::ler(&r.aberto.claro).map_err(erro)? {
            // A batida (claro vazio) só prova que o membro está vivo: nem vai ao app nem é reemitida.
            None if r.aberto.claro.is_empty() => {}
            None => {
                if host.condutor() == Some(membro) {
                    let selados = host.reemitir(&membro, &r.aberto.claro).map_err(erro)?;
                    saida.envios = selados.into_iter().map(envio).collect();
                }
                saida.sessao = Some(r.aberto.claro);
            }
            Some(Controle::Comando(comando)) => {
                let agora = segundos(agora)?;
                let (pedido, aprovado) = match &comando {
                    Comando::Aprovar { pedido } => (Some(*pedido), true),
                    Comando::Recusar { pedido } => (Some(*pedido), false),
                    _ => (None, false),
                };
                // quem pediu, antes de o comando decidir o pedido (depois ele some da lista)
                let pedinte = pedido.and_then(|p| {
                    host.pedidos(agora)
                        .into_iter()
                        .find(|v| v.id == p)
                        .map(|v| v.chave)
                });
                let feito = host.tratar(&membro, comando, agora);
                saida.estado_mudou = feito.resposta == RespostaDoComando::Feito;
                saida.ao_pedinte = match (feito.ao_pedinte, pedido, pedinte) {
                    (Some(bytes), Some(p), Some(chave)) => Some(AoPedinte {
                        pedido: hex(&p.to_be_bytes()),
                        pedinte: hex(&chave),
                        aprovado,
                        bytes,
                    }),
                    _ => None,
                };
                let resposta = Controle::Resposta(feito.resposta)
                    .codificar()
                    .map_err(erro)?;
                let datagrama = host.selar_para(&membro, &resposta).map_err(erro)?;
                saida.envios = vec![EnvioSelado {
                    membro: hex(&membro),
                    datagrama,
                }];
            }
            Some(_) => return Err("controle que só a âncora manda".into()),
        }
        Ok(saida)
    }

    /// A âncora dá `capacidades` (bits: 1 aprovar, 2 remover, 4 conduzir, 8 nomear) a um músico.
    /// Grave `para_o_cofre`.
    #[flutter_rust_bridge::frb(sync)]
    pub fn conceder(&self, membro: String, capacidades: u8, agora: i64) -> Result<(), String> {
        self.agir_como_ancora(
            Comando::Conceder {
                membro: de_hex::<32>(&membro)?,
                capacidades: Capacidades::de_bits(capacidades).map_err(erro)?,
            },
            agora,
        )
    }

    /// A âncora tira `capacidades` de um músico. Grave `para_o_cofre`.
    #[flutter_rust_bridge::frb(sync)]
    pub fn revogar(&self, membro: String, capacidades: u8, agora: i64) -> Result<(), String> {
        self.agir_como_ancora(
            Comando::Revogar {
                membro: de_hex::<32>(&membro)?,
                capacidades: Capacidades::de_bits(capacidades).map_err(erro)?,
            },
            agora,
        )
    }

    fn agir_como_ancora(&self, comando: Comando, agora: i64) -> Result<(), String> {
        let mut host = trava(&self.inner)?;
        let ancora = host
            .membros()
            .iter()
            .find(|m| m.papel == Papel::Host)
            .map(|m| m.chave)
            .ok_or("a banda não tem âncora")?;
        let feito = host
            .executar(&ancora, comando, segundos(agora)?)
            .map_err(erro)?;
        match feito.resposta {
            RespostaDoComando::Feito => Ok(()),
            _ => Err("a âncora recusou o comando".into()),
        }
    }

    /// A própria âncora conduz: um datagrama selado para cada músico. Com outro membro
    /// conduzindo, a âncora **não** publica (erro).
    #[flutter_rust_bridge::frb(sync)]
    pub fn publicar(&self, claro: Vec<u8>) -> Result<Vec<EnvioSelado>, String> {
        let selados = trava(&self.inner)?.publicar(&claro).map_err(erro)?;
        Ok(selados.into_iter().map(envio).collect())
    }

    /// Quem conduz a sessão (a chave do membro) ou `None` se é a própria âncora.
    #[flutter_rust_bridge::frb(sync)]
    pub fn condutor(&self) -> Result<Option<String>, String> {
        Ok(trava(&self.inner)?.condutor().map(|k| hex(&k)))
    }

    /// Passa a condução a um membro que pode conduzir, ou (`None`) de volta à âncora. Não troca
    /// chave. Grave `para_o_cofre` e mande `avisar_condutor`.
    #[flutter_rust_bridge::frb(sync)]
    pub fn definir_condutor(&self, membro: Option<String>) -> Result<(), String> {
        let membro = membro.as_deref().map(de_hex::<32>).transpose()?;
        trava(&self.inner)?.definir_condutor(membro).map_err(erro)
    }

    /// O condutor sumiu: a condução passa ao próximo membro que pode conduzir e não está entre
    /// os `ausentes` (ou volta à âncora). Só vale se o condutor atual está entre os ausentes.
    /// Devolve o condutor novo; depois, `avisar_condutor`.
    #[flutter_rust_bridge::frb(sync)]
    pub fn falhar_condutor(&self, ausentes: Vec<String>) -> Result<Option<String>, String> {
        let ausentes = ausentes
            .iter()
            .map(|a| de_hex::<32>(a))
            .collect::<Result<Vec<_>, _>>()?;
        let novo = trava(&self.inner)?
            .falhar_condutor(&ausentes)
            .map_err(erro)?;
        Ok(novo.map(|k| hex(&k)))
    }

    /// O aviso "o condutor mudou", um datagrama selado para cada músico.
    #[flutter_rust_bridge::frb(sync)]
    pub fn avisar_condutor(&self) -> Result<Vec<EnvioSelado>, String> {
        let selados = trava(&self.inner)?.avisar_condutor().map_err(erro)?;
        Ok(selados.into_iter().map(envio).collect())
    }

    /// O aviso do condutor para **um** membro (quem acabou de aparecer num endereço novo, ou voltou
    /// a falar depois de um silêncio, fica sabendo de quem conduz sem esperar o próximo aviso).
    #[flutter_rust_bridge::frb(sync)]
    pub fn avisar_condutor_a(&self, membro: String) -> Result<Vec<u8>, String> {
        let mut host = trava(&self.inner)?;
        let aviso = Controle::Condutor(host.condutor())
            .codificar()
            .map_err(erro)?;
        host.selar_para(&de_hex::<32>(&membro)?, &aviso)
            .map_err(erro)
    }

    #[flutter_rust_bridge::frb(sync)]
    pub fn sucessor(&self) -> Result<Option<String>, String> {
        Ok(trava(&self.inner)?.sucessor().map(|k| hex(&k)))
    }

    /// Os substitutos designados (até dois, ADR-0069), em hexadecimal.
    #[flutter_rust_bridge::frb(sync)]
    pub fn sucessores(&self) -> Result<Vec<String>, String> {
        Ok(trava(&self.inner)?
            .sucessores()
            .into_iter()
            .map(|k| hex(&k))
            .collect())
    }

    /// Designa até dois substitutos que guardam cópia do estado (ADR-0069).
    #[flutter_rust_bridge::frb(sync)]
    pub fn designar_sucessores(&self, membros: Vec<String>) -> Result<(), String> {
        let chaves = membros
            .iter()
            .map(|m| de_hex::<32>(m))
            .collect::<Result<Vec<_>, _>>()?;
        trava(&self.inner)?
            .designar_sucessores(&chaves)
            .map_err(erro)
    }

    /// Designa (ou, com `None`, desfaz) o sucessor. Trocar ou desfazer **gira as chaves de todos
    /// os pares**. Grave `para_o_cofre`.
    #[flutter_rust_bridge::frb(sync)]
    pub fn designar_sucessor(&self, membro: Option<String>) -> Result<(), String> {
        let membro = membro.as_deref().map(de_hex::<32>).transpose()?;
        trava(&self.inner)?.designar_sucessor(membro).map_err(erro)
    }

    /// Troca a chave de **todos** os pares (cada membro busca a nova renovando). Use ao reabrir o
    /// estado do cofre: a janela anti-repetição é volátil e some com o app (A-4 da auditoria).
    #[flutter_rust_bridge::frb(sync)]
    pub fn girar_chaves(&self) -> Result<(), String> {
        trava(&self.inner)?.girar_chaves().map_err(erro)
    }

    /// O estado mudou desde a última cópia que o sucessor recebeu.
    #[flutter_rust_bridge::frb(sync)]
    pub fn precisa_de_copia(&self) -> Result<bool, String> {
        Ok(trava(&self.inner)?.precisa_de_copia())
    }

    /// O sucessor **pede** a cópia (um datagrama selado com a chave do par dele, mandado por TCP,
    /// com o primeiro byte `1` para forçar): a âncora confere que quem pediu é o sucessor designado
    /// e devolve a cópia selada para ele **se o estado mudou desde a última** (ou se ele forçou);
    /// em dia, devolve `None`. Quem não é o sucessor recebe erro e nada mais.
    #[flutter_rust_bridge::frb(sync)]
    pub fn copia_para(&self, pedido: Vec<u8>) -> Result<Option<Vec<u8>>, String> {
        let mut host = trava(&self.inner)?;
        let r = host.abrir(&pedido).map_err(erro)?;
        if !host.eh_sucessor(&r.membro) {
            return Err("só os substitutos designados pedem a cópia".into());
        }
        let forcar = r.aberto.claro.first() == Some(&1);
        if !forcar && !host.precisa_de_copia_para(&r.membro) {
            return Ok(None);
        }
        host.copia_para_sucessor_para(&r.membro)
            .map(Some)
            .map_err(erro)
    }

    #[flutter_rust_bridge::frb(sync)]
    pub fn geracao(&self) -> Result<i64, String> {
        Ok(i64::from(trava(&self.inner)?.geracao()))
    }

    /// Esta âncora foi substituída e não opera mais.
    #[flutter_rust_bridge::frb(sync)]
    pub fn rebaixado(&self) -> Result<bool, String> {
        Ok(trava(&self.inner)?.rebaixado())
    }

    /// A prova de que esta âncora está na geração atual (assinada pela chave da banda): a âncora
    /// nova a entrega à antiga, que então para.
    #[flutter_rust_bridge::frb(sync)]
    pub fn prova_de_geracao(&self) -> Result<Vec<u8>, String> {
        Ok(trava(&self.inner)?.prova_de_geracao())
    }

    /// Entrega a prova de uma geração ouvida: se a assinatura da banda confere e a geração supera
    /// a desta âncora, ela se rebaixa. Prova que não confere é erro e não muda nada.
    #[flutter_rust_bridge::frb(sync)]
    pub fn observar_geracao(&self, prova: Vec<u8>) -> Result<(), String> {
        trava(&self.inner)?.observar_geracao(&prova).map_err(erro)
    }

    /// O sucessor assume: a mesma banda, as mesmas chaves de par, a geração acima. Quem era a
    /// âncora antiga entra de novo por QR. Grave `para_o_cofre` e apague a cópia.
    #[flutter_rust_bridge::frb(sync)]
    pub fn assumir(
        copia: &CopiaDaAncora,
        aparelho: &AparelhoDaBanda,
        filiacao: &FiliacaoDaBanda,
    ) -> Result<HostDaBanda, String> {
        let host = Host::assumir(&copia.bytes, &aparelho.inner, &filiacao.inner).map_err(erro)?;
        Ok(Self {
            inner: Mutex::new(host),
        })
    }
}

// --------------------------------------------------------------------------- votação de emergência

/// O resultado da apuração de uma [`EleicaoDaBanda`], achatado para a ponte
/// (um `enum` com dados pediria `freezed`; ver o princípio da fronteira).
#[derive(Debug, Clone)]
pub struct ResultadoDaVotacaoVisto {
    /// Hex da chave eleita, quando houve maioria e quórum.
    pub eleito: Option<String>,
    /// Hex dos candidatos empatados (vazio quando não houve empate).
    pub empatados: Vec<String>,
    pub votos: u32,
    pub quorum: u32,
    /// `true`: o prazo terminou; não há troca.
    pub prazo_esgotado: bool,
}

/// Eleição de emergência do âncora (ADR-0069): presentes, candidatos com cópia,
/// líder presente, prazo e votos já autenticados pelo canal Noise XX.
#[flutter_rust_bridge::frb(opaque)]
pub struct EleicaoDaBanda {
    inner: Mutex<Eleicao>,
}

impl EleicaoDaBanda {
    /// Abre a eleição. `id` tem 32 hex (16 bytes); as listas são chaves públicas
    /// (64 hex); `lider` é `None` ou a chave de um membro presente; `prazo_segundos`
    /// precisa ser positivo.
    #[flutter_rust_bridge::frb(sync)]
    pub fn nova(
        id: String,
        presentes: Vec<String>,
        candidatos: Vec<String>,
        lider: Option<String>,
        agora: i64,
        prazo_segundos: i64,
    ) -> Result<EleicaoDaBanda, String> {
        let id = de_hex::<16>(&id)?;
        let presentes = presentes
            .iter()
            .map(|k| de_hex::<32>(k))
            .collect::<Result<Vec<_>, _>>()?;
        let candidatos = candidatos
            .iter()
            .map(|k| de_hex::<32>(k))
            .collect::<Result<Vec<_>, _>>()?;
        let lider = lider.as_deref().map(de_hex::<32>).transpose()?;
        let agora = segundos(agora)?;
        let prazo = u64::try_from(prazo_segundos).map_err(|_| "prazo inválido")?;
        let eleicao = Eleicao::nova(id, presentes, candidatos, lider)
            .and_then(|e| e.com_prazo(agora, prazo))
            .map_err(erro)?;
        Ok(Self {
            inner: Mutex::new(eleicao),
        })
    }

    /// O eleitor só pode votar se estava entre os presentes e o voto chegar por
    /// um canal autenticado (o chamador passa a chave que o Noise XX provou).
    #[flutter_rust_bridge::frb(sync)]
    pub fn votar(&self, eleitor: String, voto: Vec<u8>, agora: i64) -> Result<(), String> {
        let eleitor = de_hex::<32>(&eleitor)?;
        let voto = VotoDeEmergencia::decodificar(&voto).map_err(erro)?;
        let agora = segundos(agora)?;
        trava(&self.inner)?
            .votar_em(&eleitor, &voto, agora)
            .map_err(erro)
    }

    #[flutter_rust_bridge::frb(sync)]
    pub fn candidato_elegivel(&self, chave: String) -> Result<bool, String> {
        let chave = de_hex::<32>(&chave)?;
        Ok(trava(&self.inner)?.candidato_elegivel(&chave))
    }

    #[flutter_rust_bridge::frb(sync)]
    pub fn votos(&self) -> Result<u32, String> {
        u32::try_from(trava(&self.inner)?.votos()).map_err(|_| "votos demais".into())
    }

    #[flutter_rust_bridge::frb(sync)]
    pub fn quorum(&self) -> Result<u32, String> {
        Ok(trava(&self.inner)?.quorum())
    }

    #[flutter_rust_bridge::frb(sync)]
    pub fn expirada(&self, agora: i64) -> Result<bool, String> {
        Ok(trava(&self.inner)?.expirada(segundos(agora)?))
    }

    /// Apura sem alterar o placar. O prazo é considerado: passado ele, o
    /// resultado é `prazo_esgotado` mesmo com maioria.
    #[flutter_rust_bridge::frb(sync)]
    pub fn apurar(&self, agora: i64) -> Result<ResultadoDaVotacaoVisto, String> {
        let resultado = trava(&self.inner)?
            .apurar_em(segundos(agora)?)
            .map_err(erro)?;
        let quorum = trava(&self.inner)?.quorum();
        let visto = match resultado {
            ResultadoDaVotacao::Eleito { candidato, votos } => ResultadoDaVotacaoVisto {
                eleito: Some(hex(&candidato)),
                empatados: Vec::new(),
                votos,
                quorum,
                prazo_esgotado: false,
            },
            ResultadoDaVotacao::SemQuorum { votos, quorum } => ResultadoDaVotacaoVisto {
                eleito: None,
                empatados: Vec::new(),
                votos,
                quorum,
                prazo_esgotado: false,
            },
            ResultadoDaVotacao::Empate { candidatos, votos } => ResultadoDaVotacaoVisto {
                eleito: None,
                empatados: candidatos.iter().map(|c| hex(c)).collect(),
                votos,
                quorum,
                prazo_esgotado: false,
            },
            ResultadoDaVotacao::PrazoEsgotado { votos, quorum } => ResultadoDaVotacaoVisto {
                eleito: None,
                empatados: Vec::new(),
                votos,
                quorum,
                prazo_esgotado: true,
            },
        };
        Ok(visto)
    }

    /// Desempate explícito do líder presente; devolve a chave escolhida em hex.
    #[flutter_rust_bridge::frb(sync)]
    pub fn desempatar(
        &self,
        lider: Option<String>,
        empatados: Vec<String>,
        escolhido: String,
    ) -> Result<String, String> {
        let lider = lider.as_deref().map(de_hex::<32>).transpose()?;
        let empatados = empatados
            .iter()
            .map(|k| de_hex::<32>(k))
            .collect::<Result<Vec<_>, _>>()?;
        let escolhido = de_hex::<32>(&escolhido)?;
        let escolhido = trava(&self.inner)?
            .desempatar(lider.as_ref(), &empatados, &escolhido)
            .map_err(erro)?;
        Ok(hex(&escolhido))
    }
}

/// O voto aberto pelo canal: a chave autenticada de quem votou e o voto
/// decodificado (bytes estritos para entregar a [`EleicaoDaBanda::votar`]).
#[derive(Debug, Clone)]
pub struct VotoRecebido {
    pub eleitor: String,
    pub voto: Vec<u8>,
}

/// A sessão Noise XX entre dois membros (ADR-0069). Os bytes das mensagens vão
/// pelo transporte do app; a chave estática nunca sai desta fronteira.
#[flutter_rust_bridge::frb(opaque)]
pub struct SessaoDeVoto {
    inner: Mutex<EstadoDaSessaoDeVoto>,
}

struct EstadoDaSessaoDeVoto {
    sessao: SessaoDeVotoRust,
    pendente: Vec<u8>,
}

impl SessaoDeVoto {
    /// Inicia o handshake XX neste aparelho. A primeira mensagem sai em
    /// [`SessaoDeVoto::mensagem`] e vai aos outros membros presentes.
    #[flutter_rust_bridge::frb(sync)]
    pub fn iniciar(
        aparelho: &AparelhoDaBanda,
        banda_id: String,
        eleicao: String,
    ) -> Result<SessaoDeVoto, String> {
        let banda = de_hex::<16>(&banda_id)?;
        let id = de_hex::<16>(&eleicao)?;
        let (sessao, msg1) = SessaoDeVotoRust::iniciar(&aparelho.inner, banda, id).map_err(erro)?;
        Ok(Self {
            inner: Mutex::new(EstadoDaSessaoDeVoto {
                sessao,
                pendente: msg1,
            }),
        })
    }

    /// Responde a uma mensagem 1 recebida. A mensagem 2 sai em
    /// [`SessaoDeVoto::mensagem`].
    #[flutter_rust_bridge::frb(sync)]
    pub fn responder(
        aparelho: &AparelhoDaBanda,
        banda_id: String,
        eleicao: String,
        msg1: Vec<u8>,
    ) -> Result<SessaoDeVoto, String> {
        let banda = de_hex::<16>(&banda_id)?;
        let id = de_hex::<16>(&eleicao)?;
        let (sessao, msg2) =
            SessaoDeVotoRust::responder(&aparelho.inner, banda, id, &msg1).map_err(erro)?;
        Ok(Self {
            inner: Mutex::new(EstadoDaSessaoDeVoto {
                sessao,
                pendente: msg2,
            }),
        })
    }

    /// A última mensagem do handshake pronta para enviar (msg1 no início, msg2
    /// no respondente e msg3 depois de [`SessaoDeVoto::receber_mensagem2`]).
    #[flutter_rust_bridge::frb(sync)]
    pub fn mensagem(&self) -> Result<Vec<u8>, String> {
        Ok(trava(&self.inner)?.pendente.clone())
    }

    /// O iniciador recebe a mensagem 2; devolve a mensagem 3 (também guardada em
    /// [`SessaoDeVoto::mensagem`]).
    #[flutter_rust_bridge::frb(sync)]
    pub fn receber_mensagem2(&self, msg2: Vec<u8>) -> Result<Vec<u8>, String> {
        let mut estado = trava(&self.inner)?;
        let msg3 = estado.sessao.receber_mensagem2(&msg2).map_err(erro)?;
        estado.pendente = msg3.clone();
        Ok(msg3)
    }

    /// O respondente recebe a mensagem 3; devolve a chave autenticada de quem
    /// iniciou (hex).
    #[flutter_rust_bridge::frb(sync)]
    pub fn receber_mensagem3(&self, msg3: Vec<u8>) -> Result<String, String> {
        let mut estado = trava(&self.inner)?;
        let remoto = estado.sessao.receber_mensagem3(&msg3).map_err(erro)?;
        Ok(hex(&remoto))
    }

    /// A chave autenticada do outro lado, se o handshake terminou.
    #[flutter_rust_bridge::frb(sync)]
    pub fn remoto(&self) -> Result<Option<String>, String> {
        Ok(trava(&self.inner)?.sessao.remoto().map(|k| hex(&k)))
    }

    /// Sela um voto para o candidato (chaves hex) dentro do canal autenticado.
    #[flutter_rust_bridge::frb(sync)]
    pub fn selar_voto(&self, eleicao: String, candidato: String) -> Result<Vec<u8>, String> {
        let eleicao = de_hex::<16>(&eleicao)?;
        let candidato = de_hex::<32>(&candidato)?;
        let voto = VotoDeEmergencia { eleicao, candidato };
        trava(&self.inner)?.sessao.selar(&voto).map_err(erro)
    }

    /// Sela um controle curto (perfil de presença, desempate) no canal.
    #[flutter_rust_bridge::frb(sync)]
    pub fn selar_controle(&self, claro: Vec<u8>) -> Result<Vec<u8>, String> {
        trava(&self.inner)?.sessao.selar_bytes(&claro).map_err(erro)
    }

    /// Abre um controle curto recebido no canal autenticado.
    #[flutter_rust_bridge::frb(sync)]
    pub fn abrir_controle(&self, bytes: Vec<u8>) -> Result<Vec<u8>, String> {
        trava(&self.inner)?.sessao.abrir_bytes(&bytes).map_err(erro)
    }

    /// Abre um voto recebido: o remetente é a chave autenticada pelo handshake,
    /// nunca um nome ou bytes declarados no datagrama.
    #[flutter_rust_bridge::frb(sync)]
    pub fn abrir_voto(&self, bytes: Vec<u8>) -> Result<VotoRecebido, String> {
        let mut estado = trava(&self.inner)?;
        let voto = estado.sessao.abrir(&bytes).map_err(erro)?;
        let eleitor = estado
            .sessao
            .remoto()
            .ok_or("canal de voto sem chave autenticada")?;
        Ok(VotoRecebido {
            eleitor: hex(&eleitor),
            voto: voto.codificar(),
        })
    }
}

fn envio(s: band_link::host::Selado) -> EnvioSelado {
    EnvioSelado {
        membro: hex(&s.membro),
        datagrama: s.datagrama,
    }
}

// --------------------------------------------------------------------------- o músico

/// O músico entre o QR e a resposta do líder. Um objeto por tentativa: depois da resposta ele não
/// serve mais (a filiação, se houver, sai por [`MusicoEmEntrada::filiacao`]).
#[flutter_rust_bridge::frb(opaque)]
pub struct MusicoEmEntrada {
    inner: Mutex<Musico>,
    mensagem1: Vec<u8>,
    filiacao: Mutex<Option<Filiacao>>,
}

impl MusicoEmEntrada {
    fn novo(par: Result<(Musico, Vec<u8>), band_link::Erro>) -> Result<MusicoEmEntrada, String> {
        let (musico, mensagem1) = par.map_err(erro)?;
        Ok(Self {
            inner: Mutex::new(musico),
            mensagem1,
            filiacao: Mutex::new(None),
        })
    }

    /// Entra numa banda a partir do texto do QR.
    #[flutter_rust_bridge::frb(sync)]
    pub fn iniciar(
        convite: String,
        aparelho: &AparelhoDaBanda,
        nome: String,
        agora: i64,
    ) -> Result<MusicoEmEntrada, String> {
        let convite = Convite::de_texto(&convite).map_err(erro)?;
        Self::novo(Musico::iniciar(
            &convite,
            &aparelho.inner,
            &nome,
            segundos(agora)?,
        ))
    }

    /// Pede ao host a chave e a lista atuais (quem já é membro, sem QR).
    #[flutter_rust_bridge::frb(sync)]
    pub fn renovar(
        filiacao: &FiliacaoDaBanda,
        aparelho: &AparelhoDaBanda,
    ) -> Result<MusicoEmEntrada, String> {
        Self::novo(Musico::renovar(&filiacao.inner, &aparelho.inner))
    }

    /// Avisa o host que está saindo. Quem chama apaga a filiação **de qualquer jeito**.
    #[flutter_rust_bridge::frb(sync)]
    pub fn sair(
        filiacao: &FiliacaoDaBanda,
        aparelho: &AparelhoDaBanda,
    ) -> Result<MusicoEmEntrada, String> {
        Self::novo(Musico::sair(&filiacao.inner, &aparelho.inner))
    }

    /// A mensagem 1, para mandar ao host.
    #[flutter_rust_bridge::frb(sync)]
    pub fn mensagem1(&self) -> Vec<u8> {
        self.mensagem1.clone()
    }

    /// Lê a mensagem 2; devolve a mensagem 3 e o código de 4 dígitos que o líder vai ver.
    #[flutter_rust_bridge::frb(sync)]
    pub fn receber_mensagem2(&self, mensagem2: Vec<u8>) -> Result<Mensagem3, String> {
        let (bytes, codigo) = trava(&self.inner)?
            .receber_mensagem2(&mensagem2)
            .map_err(erro)?;
        Ok(Mensagem3 { bytes, codigo })
    }

    /// Lê a resposta do host. Se foi aprovado ou renovado, a filiação fica disponível em
    /// [`MusicoEmEntrada::filiacao`].
    #[flutter_rust_bridge::frb(sync)]
    pub fn receber_resposta(&self, bytes: Vec<u8>) -> Result<TipoDeResposta, String> {
        let resposta = trava(&self.inner)?.receber_resposta(&bytes).map_err(erro)?;
        Ok(match resposta {
            Resposta::Aprovado(f) => {
                *trava(&self.filiacao)? = Some(f);
                TipoDeResposta::Aprovado
            }
            Resposta::Renovado(f) => {
                *trava(&self.filiacao)? = Some(f);
                TipoDeResposta::Renovado
            }
            Resposta::Recusado => TipoDeResposta::Recusado,
            Resposta::NaoMembro => TipoDeResposta::NaoMembro,
            Resposta::Saiu => TipoDeResposta::Saiu,
        })
    }

    /// A filiação que a resposta trouxe (`None` se não trouxe nenhuma).
    #[flutter_rust_bridge::frb(sync)]
    pub fn filiacao(&self) -> Result<Option<FiliacaoDaBanda>, String> {
        Ok(trava(&self.filiacao)?
            .clone()
            .map(|inner| FiliacaoDaBanda { inner }))
    }
}

// --------------------------------------------------------------------------- a filiação

/// Quem o músico é na banda: a credencial assinada e a chave de sessão **do par** dele. Permanente
/// até sair ou ser removido. **Segredo**: só sai por [`FiliacaoDaBanda::para_o_cofre`].
#[flutter_rust_bridge::frb(opaque)]
pub struct FiliacaoDaBanda {
    inner: Filiacao,
}

impl FiliacaoDaBanda {
    /// Reabre a filiação do cofre; o crate **reconfere** assinatura, banda e host.
    #[flutter_rust_bridge::frb(sync)]
    pub fn do_cofre(bytes: Vec<u8>) -> Result<FiliacaoDaBanda, String> {
        Ok(Self {
            inner: Filiacao::decodificar(&bytes).map_err(erro)?,
        })
    }

    /// **Segredo em claro** para o cofre do sistema.
    #[flutter_rust_bridge::frb(sync)]
    pub fn para_o_cofre(&self) -> Result<Vec<u8>, String> {
        self.inner.codificar().map_err(erro)
    }

    #[flutter_rust_bridge::frb(sync)]
    pub fn banda_nome(&self) -> String {
        self.inner.banda_nome().to_string()
    }

    #[flutter_rust_bridge::frb(sync)]
    pub fn banda_id(&self) -> String {
        hex(&self.inner.banda_id())
    }

    /// A chave pública do host, em hexadecimal.
    #[flutter_rust_bridge::frb(sync)]
    pub fn host_publica(&self) -> String {
        hex(self.inner.host_publica())
    }

    /// O id do host nos cabeçalhos da sessão, em hexadecimal.
    #[flutter_rust_bridge::frb(sync)]
    pub fn host_id(&self) -> String {
        hex(&id_do_aparelho(self.inner.host_publica()).to_be_bytes())
    }

    #[flutter_rust_bridge::frb(sync)]
    pub fn membros(&self) -> Vec<MembroVisto> {
        membros_vistos(&self.inner.credencial().membros)
    }

    /// A maior geração da âncora que este aparelho já viu.
    #[flutter_rust_bridge::frb(sync)]
    pub fn geracao(&self) -> i64 {
        i64::from(self.inner.geracao())
    }

    /// Quem sela o que este aparelho manda ao host (os ACKs). Só serve ao aparelho que está na
    /// lista como músico.
    #[flutter_rust_bridge::frb(sync)]
    pub fn cifra(&self, aparelho: &AparelhoDaBanda) -> Result<CifraDaSessao, String> {
        Ok(CifraDaSessao {
            inner: Mutex::new(self.inner.cifra(&aparelho.inner).map_err(erro)?),
        })
    }

    /// Quem abre o que o host manda a este aparelho: só aceita o host como remetente.
    #[flutter_rust_bridge::frb(sync)]
    pub fn receptor(&self) -> ReceptorDaSessao {
        ReceptorDaSessao {
            inner: Mutex::new(self.inner.receptor()),
        }
    }
}

// --------------------------------------------------------------------------- a sessão (membro)

/// Sela o que o membro manda ao host. Um por execução do app (o contador recomeça do 1 e o id da
/// execução é aleatório).
#[flutter_rust_bridge::frb(opaque)]
pub struct CifraDaSessao {
    inner: Mutex<Cifra>,
}

impl CifraDaSessao {
    #[flutter_rust_bridge::frb(sync)]
    pub fn selar(&self, claro: Vec<u8>) -> Result<Vec<u8>, String> {
        trava(&self.inner)?.selar(&claro).map_err(erro)
    }
}

/// Abre o que o host manda ao membro; descarta o repetido, o de outra banda e o que não decifra.
#[flutter_rust_bridge::frb(opaque)]
pub struct ReceptorDaSessao {
    inner: Mutex<Receptor>,
}

impl ReceptorDaSessao {
    #[flutter_rust_bridge::frb(sync)]
    pub fn abrir(&self, datagrama: Vec<u8>) -> Result<AbertoDoHost, String> {
        let a = trava(&self.inner)?.abrir(&datagrama).map_err(erro)?;
        Ok(AbertoDoHost {
            claro: a.claro,
            contador: i64::try_from(a.contador).unwrap_or(i64::MAX),
            geracao: i64::from(a.geracao),
        })
    }

    /// Abre o datagrama que traz a **cópia do estado** (vem por TCP, é maior que um datagrama UDP)
    /// e a entrega como objeto opaco. Só aceita o host como remetente e só uma cópia: texto da
    /// sessão ou outro controle é erro.
    #[flutter_rust_bridge::frb(sync)]
    pub fn abrir_copia(&self, datagrama: Vec<u8>) -> Result<CopiaDaAncora, String> {
        let a = trava(&self.inner)?.abrir(&datagrama).map_err(erro)?;
        match Controle::ler(&a.claro).map_err(erro)? {
            Some(Controle::Copia(bytes)) => Ok(CopiaDaAncora { bytes }),
            _ => Err("o datagrama não traz a cópia do estado".into()),
        }
    }
}

#[cfg(test)]
mod testes {
    use super::*;

    const AGORA: i64 = 1_000;

    #[test]
    fn hex_ida_e_volta_e_recusa_o_que_nao_e_hex() {
        let bytes = [0x00, 0x0f, 0xa5, 0xff];
        assert_eq!(hex(&bytes), "000fa5ff");
        assert_eq!(de_hex::<4>("000FA5ff"), Ok(bytes));
        assert!(de_hex::<4>("000fa5f").is_err(), "tamanho errado");
        assert!(de_hex::<4>("000fa5fg").is_err(), "dígito que não é hex");
        assert!(de_hex::<4>("000fa5ff00").is_err(), "sobra");
        // um caractere multibyte não derruba o decodificador
        assert!(de_hex::<2>("é1é1").is_err());
    }

    #[test]
    fn o_debug_do_convite_nao_mostra_o_token() {
        let host = HostDaBanda::criar("B".into(), "H".into(), AGORA).unwrap();
        let convite = host.convidar(AGORA, 600, None, None).unwrap();
        let corpo = convite.texto.rsplit('/').next().unwrap().to_string();
        assert!(corpo.len() > 20, "o corpo do QR é o que não pode vazar");
        let visto = format!("{convite:?}");
        assert!(!visto.contains(&corpo), "o QR inteiro vazou no Debug");
        assert!(
            !visto.contains("kentron://"),
            "o prefixo do QR vazou no Debug"
        );
        assert!(visto.contains("<redigido>"));
    }

    #[test]
    fn abandonar_um_handshake_devolve_o_lugar_pela_ponte() {
        let host =
            HostDaBanda::criar("Banda do Zé".into(), "iPhone do líder".into(), AGORA).unwrap();
        let convite = host.convidar(AGORA, 600, None, None).unwrap();
        let aparelho = AparelhoDaBanda::gerar().unwrap();
        let musico =
            MusicoEmEntrada::iniciar(convite.texto, &aparelho, "Baixo".into(), AGORA).unwrap();
        let conexao = host.receber_mensagem1(musico.mensagem1(), AGORA).unwrap();
        assert!(host.abandonar_conexao(conexao.conexao.clone()).unwrap());
        assert!(
            !host.abandonar_conexao(conexao.conexao).unwrap(),
            "já foi devolvido"
        );
        assert!(
            host.abandonar_conexao("zz".into()).is_err(),
            "id mal formado"
        );
    }

    #[test]
    fn instante_negativo_e_recusado() {
        assert!(segundos(-1).is_err());
        assert_eq!(segundos(0), Ok(0));
    }

    /// A ponte de ponta a ponta, só por bytes e texto, do jeito que o Dart a chama: pareia, aprova,
    /// fala nos dois sentidos, reabre do cofre, remove.
    #[test]
    fn parear_falar_reabrir_e_remover_pela_ponte() {
        let host =
            HostDaBanda::criar("Banda do Zé".into(), "iPhone do líder".into(), AGORA).unwrap();
        let convite = host
            .convidar(AGORA, 600, Some("192.168.0.10".into()), Some(40486))
            .unwrap();
        assert!(convite.texto.starts_with("kentron://banda/1/"));
        let lido = ler_convite(convite.texto.clone()).unwrap();
        assert_eq!(lido.banda_nome, "Banda do Zé");
        assert_eq!(lido.ip.as_deref(), Some("192.168.0.10"));
        assert_eq!(lido.porta, Some(40486));
        assert_eq!(lido.banda_id, host.banda_id().unwrap());

        let aparelho = AparelhoDaBanda::gerar().unwrap();
        let musico =
            MusicoEmEntrada::iniciar(convite.texto, &aparelho, "Baixo".into(), AGORA).unwrap();
        let conexao = host.receber_mensagem1(musico.mensagem1(), AGORA).unwrap();
        let m3 = musico.receber_mensagem2(conexao.mensagem2).unwrap();
        let efeito = host
            .receber_mensagem3(conexao.conexao, m3.bytes, AGORA)
            .unwrap();
        assert!(efeito.resposta.is_none(), "entrar não responde na hora");
        let pedido = efeito.pedido.expect("a entrada devia virar pedido");

        assert_eq!(
            pedido.codigo, m3.codigo,
            "os dois aparelhos mostram o mesmo código"
        );
        assert_eq!(
            pedido.chave,
            aparelho.publica(),
            "o pedido é do aparelho que pediu"
        );
        assert_eq!(host.pedidos(AGORA).unwrap().len(), 1);

        let resposta = host.aprovar(pedido.id, AGORA + 5).unwrap();
        assert_eq!(
            musico.receber_resposta(resposta).unwrap(),
            TipoDeResposta::Aprovado
        );
        let filiacao = musico
            .filiacao()
            .unwrap()
            .expect("aprovado traz a filiação");
        assert_eq!(filiacao.banda_nome(), "Banda do Zé");
        assert_eq!(filiacao.membros().len(), 2);
        assert_eq!(host.membros().unwrap().len(), 2);

        // a sessão anda nos dois sentidos, cada lado com a chave do par
        let receptor = filiacao.receptor();
        let dg = host
            .selar_para(aparelho.publica(), b"posicao 4".to_vec())
            .unwrap();
        assert_eq!(receptor.abrir(dg).unwrap().claro, b"posicao 4");
        let cifra = filiacao.cifra(&aparelho).unwrap();
        let recebido = host.abrir(cifra.selar(b"ack 4".to_vec()).unwrap()).unwrap();
        assert_eq!(recebido.claro, b"ack 4");
        assert_eq!(recebido.membro, aparelho.publica());

        // o cofre: tudo reabre e a sessão segue
        let host = HostDaBanda::do_cofre(host.para_o_cofre().unwrap()).unwrap();
        let filiacao = FiliacaoDaBanda::do_cofre(filiacao.para_o_cofre().unwrap()).unwrap();
        let aparelho = AparelhoDaBanda::do_cofre(aparelho.para_o_cofre()).unwrap();
        let dg = host
            .selar_para(aparelho.publica(), b"voltei".to_vec())
            .unwrap();
        assert_eq!(filiacao.receptor().abrir(dg).unwrap().claro, b"voltei");

        // remover apaga a chave do par: o host não sela mais nem abre o que o removido manda
        host.remover(aparelho.publica()).unwrap();
        assert!(host.selar_para(aparelho.publica(), b"x".to_vec()).is_err());
        let velho = filiacao
            .cifra(&aparelho)
            .unwrap()
            .selar(b"sou eu".to_vec())
            .unwrap();
        assert!(host.abrir(velho).is_err());
    }

    /// Um músico aprovado: o aparelho e a filiação, e a cifra que sela o que ele manda à âncora.
    struct Pareado {
        aparelho: AparelhoDaBanda,
        filiacao: FiliacaoDaBanda,
        cifra: CifraDaSessao,
    }

    impl Pareado {
        fn chave(&self) -> String {
            self.aparelho.publica()
        }

        /// Sela um comando e o entrega à âncora, como o transporte faria.
        fn manda(
            &self,
            host: &HostDaBanda,
            comando: Vec<u8>,
            agora: i64,
        ) -> Result<Recebimento, String> {
            host.receber(self.cifra.selar(comando)?, agora)
        }

        /// Abre o que a âncora mandou a este músico.
        fn abre(&self, envios: &[EnvioSelado]) -> Vec<ControleLido> {
            envios
                .iter()
                .filter(|e| e.membro == self.chave())
                .map(|e| {
                    let aberto = self.filiacao.receptor().abrir(e.datagrama.clone()).unwrap();
                    ler_controle(aberto.claro).unwrap()
                })
                .collect()
        }
    }

    /// Pareia um músico pelo convite e aprova pela própria âncora (o líder).
    fn parear(host: &HostDaBanda, nome: &str, agora: i64) -> Pareado {
        let convite = host.convidar(agora, 600, None, None).unwrap();
        let aparelho = AparelhoDaBanda::gerar().unwrap();
        let musico =
            MusicoEmEntrada::iniciar(convite.texto, &aparelho, nome.into(), agora).unwrap();
        let conexao = host.receber_mensagem1(musico.mensagem1(), agora).unwrap();
        let m3 = musico.receber_mensagem2(conexao.mensagem2).unwrap();
        let efeito = host
            .receber_mensagem3(conexao.conexao, m3.bytes, agora)
            .unwrap();
        let pedido = efeito.pedido.expect("entrar vira pedido");
        let resposta = host.aprovar(pedido.id, agora + 1).unwrap();
        assert_eq!(
            musico.receber_resposta(resposta).unwrap(),
            TipoDeResposta::Aprovado
        );
        let filiacao = musico.filiacao().unwrap().expect("filiação");
        let cifra = filiacao.cifra(&aparelho).unwrap();
        Pareado {
            aparelho,
            filiacao,
            cifra,
        }
    }

    fn banda_de(nomes: &[&str]) -> (HostDaBanda, Vec<Pareado>) {
        let host = HostDaBanda::criar("Banda".into(), "iPhone".into(), AGORA).unwrap();
        let ps = nomes.iter().map(|n| parear(&host, n, AGORA)).collect();
        (host, ps)
    }

    fn comando(tipo: TipoDeComando, membro: Option<&str>, caps: Option<u8>) -> Vec<u8> {
        montar_comando(tipo, None, membro.map(String::from), caps).unwrap()
    }

    #[test]
    fn o_comando_de_quem_nao_pode_volta_negado_e_o_de_quem_pode_e_executado() {
        let (host, ps) = banda_de(&["Líder", "Baixo"]);
        let (lider, baixo) = (&ps[0], &ps[1]);

        // sem a capacidade, o comando é negado e nada muda
        let r = baixo
            .manda(
                &host,
                comando(TipoDeComando::Remover, Some(&lider.chave()), None),
                AGORA,
            )
            .unwrap();
        assert_eq!(r.membro, baixo.chave());
        assert!(!r.estado_mudou);
        let lido = baixo.abre(&r.envios);
        assert_eq!(lido.len(), 1, "a resposta volta só a quem pediu");
        let resposta = lido[0].resposta.as_ref().unwrap();
        assert_eq!(resposta.resultado, ResultadoDoComando::Negado);
        assert_eq!(resposta.motivo, Some(MotivoDaNegativa::SemPermissao));
        assert_eq!(host.membros().unwrap().len(), 3);

        // a âncora dá a capacidade; agora o líder remove o Baixo
        host.conceder(lider.chave(), 2, AGORA).unwrap();
        let r = lider
            .manda(
                &host,
                comando(TipoDeComando::Remover, Some(&baixo.chave()), None),
                AGORA,
            )
            .unwrap();
        assert!(r.estado_mudou, "remover muda o estado durável");
        assert_eq!(
            lider.abre(&r.envios)[0]
                .resposta
                .as_ref()
                .unwrap()
                .resultado,
            ResultadoDoComando::Feito
        );
        assert_eq!(host.membros().unwrap().len(), 2);
        // o removido não fala mais
        assert!(
            baixo
                .manda(
                    &host,
                    comando(TipoDeComando::ListarPedidos, None, None),
                    AGORA
                )
                .is_err()
        );
    }

    #[test]
    fn aprovar_por_comando_entrega_a_resposta_a_quem_pediu_a_entrada() {
        let (host, ps) = banda_de(&["Líder"]);
        host.conceder(ps[0].chave(), 1, AGORA).unwrap();

        // um segundo aparelho pede para entrar e o líder o aprova pelo comando
        let convite = host.convidar(AGORA, 600, None, None).unwrap();
        let aparelho = AparelhoDaBanda::gerar().unwrap();
        let musico =
            MusicoEmEntrada::iniciar(convite.texto, &aparelho, "Teclado".into(), AGORA).unwrap();
        let conexao = host.receber_mensagem1(musico.mensagem1(), AGORA).unwrap();
        let m3 = musico.receber_mensagem2(conexao.mensagem2).unwrap();
        host.receber_mensagem3(conexao.conexao, m3.bytes, AGORA)
            .unwrap();

        let listar = ps[0]
            .manda(
                &host,
                comando(TipoDeComando::ListarPedidos, None, None),
                AGORA,
            )
            .unwrap();
        let lido = ps[0].abre(&listar.envios);
        let pedidos = &lido[0].resposta.as_ref().unwrap().pedidos;
        assert_eq!(pedidos.len(), 1);
        assert_eq!(
            pedidos[0].codigo, m3.codigo,
            "o líder confere o código do aparelho"
        );

        let aprovar = montar_comando(
            TipoDeComando::Aprovar,
            Some(pedidos[0].id.clone()),
            None,
            None,
        )
        .unwrap();
        let r = ps[0].manda(&host, aprovar, AGORA + 2).unwrap();
        assert!(r.estado_mudou);
        let ao_pedinte = r
            .ao_pedinte
            .expect("a resposta do handshake vai a quem pediu");
        assert_eq!(ao_pedinte.pedido, pedidos[0].id);
        assert!(ao_pedinte.aprovado);
        assert_eq!(ao_pedinte.pedinte, aparelho.publica());
        assert_eq!(
            musico.receber_resposta(ao_pedinte.bytes).unwrap(),
            TipoDeResposta::Aprovado
        );
    }

    #[test]
    fn o_condutor_publica_a_ancora_reemite_o_failover_passa_a_batuta_e_o_aviso_chega() {
        let (host, ps) = banda_de(&["Baixo", "Teclado", "Violão"]);
        host.conceder(ps[0].chave(), 4, AGORA).unwrap();
        host.conceder(ps[1].chave(), 4, AGORA).unwrap();
        host.definir_condutor(Some(ps[0].chave())).unwrap();
        assert_eq!(host.condutor().unwrap(), Some(ps[0].chave()));
        assert!(
            host.publicar(b"x".to_vec()).is_err(),
            "a âncora não publica com outro conduzindo"
        );

        // o condutor manda: a âncora entrega ao app e reemite aos outros dois, não a ele
        let r = ps[0]
            .manda(&host, br#"{"t":"pos","i":3}"#.to_vec(), AGORA)
            .unwrap();
        assert_eq!(r.sessao.as_deref(), Some(&br#"{"t":"pos","i":3}"#[..]));
        assert_eq!(r.envios.len(), 2);
        assert!(r.envios.iter().all(|e| e.membro != ps[0].chave()));
        let lido = ps[1].abre(&r.envios);
        assert_eq!(lido[0].tipo, TipoDeControle::Sessao);
        assert_eq!(
            lido[0].sessao.as_deref(),
            Some(&br#"{"t":"pos","i":3}"#[..])
        );

        // quem não conduz fala, mas não é reemitido
        let r = ps[2]
            .manda(&host, br#"{"t":"ack"}"#.to_vec(), AGORA)
            .unwrap();
        assert!(r.sessao.is_some() && r.envios.is_empty());

        // o condutor some: vai ao Teclado; o aviso chega a todos
        assert_eq!(
            host.falhar_condutor(vec![ps[0].chave()]).unwrap(),
            Some(ps[1].chave())
        );
        let avisos = host.avisar_condutor().unwrap();
        assert_eq!(avisos.len(), 3);
        for p in &ps {
            let lido = p.abre(&avisos);
            assert_eq!(lido[0].tipo, TipoDeControle::Condutor);
            assert_eq!(lido[0].condutor, Some(ps[1].chave()));
        }
        // ninguém mais abre o que não era para si
        assert!(
            host.falhar_condutor(vec![ps[2].chave()]).is_err(),
            "o Teclado conduz e não está ausente"
        );
        // com o Teclado e o Baixo ausentes e o Violão sem poder conduzir, volta à âncora
        assert_eq!(
            host.falhar_condutor(vec![ps[0].chave(), ps[1].chave()])
                .unwrap(),
            None
        );
        assert!(host.publicar(b"{}".to_vec()).is_ok());
    }

    #[test]
    fn a_batida_do_condutor_prova_vida_sem_ir_ao_app_nem_aos_outros() {
        let (host, ps) = banda_de(&["Baixo", "Teclado"]);
        host.conceder(ps[0].chave(), 4, AGORA).unwrap();
        host.definir_condutor(Some(ps[0].chave())).unwrap();
        let r = ps[0].manda(&host, Vec::new(), AGORA).unwrap();
        assert_eq!(
            r.membro,
            ps[0].chave(),
            "a batida é autenticada: o autor vem da chave"
        );
        assert!(r.sessao.is_none() && r.envios.is_empty() && !r.estado_mudou);
        // o aviso dirigido chega só a quem foi chamado
        let aviso = host.avisar_condutor_a(ps[1].chave()).unwrap();
        let aberto = ps[1].filiacao.receptor().abrir(aviso.clone()).unwrap();
        let lido = ler_controle(aberto.claro).unwrap();
        assert_eq!(lido.tipo, TipoDeControle::Condutor);
        assert_eq!(lido.condutor, Some(ps[0].chave()));
        assert!(ps[0].filiacao.receptor().abrir(aviso).is_err());
        assert!(host.avisar_condutor_a("00".repeat(32)).is_err());
    }

    #[test]
    fn um_membro_nao_manda_controle_que_so_a_ancora_manda() {
        let (host, ps) = banda_de(&["Baixo"]);
        let falso = Controle::Condutor(Some(de_hex::<32>(&ps[0].chave()).unwrap()))
            .codificar()
            .unwrap();
        assert!(ps[0].manda(&host, falso, AGORA).is_err());
        let copia = Controle::Copia(vec![1, 2, 3]).codificar().unwrap();
        assert!(ps[0].manda(&host, copia, AGORA).is_err());
        let resposta = Controle::Resposta(RespostaDoComando::Feito)
            .codificar()
            .unwrap();
        assert!(ps[0].manda(&host, resposta, AGORA).is_err());
    }

    #[test]
    fn o_sucessor_pede_a_copia_assume_e_a_ancora_antiga_para_pela_prova() {
        let (host, ps) = banda_de(&["Baixo", "Teclado"]);
        let (sucessor, outro) = (&ps[0], &ps[1]);
        assert_eq!(host.sucessor().unwrap(), None);
        host.designar_sucessor(Some(sucessor.chave())).unwrap();
        assert_eq!(host.sucessor().unwrap(), Some(sucessor.chave()));
        assert!(host.precisa_de_copia().unwrap());

        // só o sucessor designado recebe a cópia
        let pedido_alheio = outro.cifra.selar(vec![1]).unwrap();
        assert!(host.copia_para(pedido_alheio).is_err());
        // o sucessor pede (um datagrama selado com a chave do par dele) e abre a cópia
        let pedido = sucessor.cifra.selar(vec![0]).unwrap();
        let selada = host.copia_para(pedido).unwrap().expect("o estado mudou");
        let copia = sucessor
            .filiacao
            .receptor()
            .abrir_copia(selada)
            .expect("o sucessor abre a cópia");
        assert!(!copia.para_o_cofre().is_empty());
        // em dia, a âncora não manda de novo; forçando, manda
        assert!(!host.precisa_de_copia().unwrap());
        let em_dia = sucessor.cifra.selar(vec![0]).unwrap();
        assert!(host.copia_para(em_dia).unwrap().is_none());
        let forcado = sucessor.cifra.selar(vec![1]).unwrap();
        assert!(host.copia_para(forcado).unwrap().is_some());
        let nova = HostDaBanda::assumir(&copia, &sucessor.aparelho, &sucessor.filiacao).unwrap();
        assert_eq!(nova.geracao().unwrap(), host.geracao().unwrap() + 1);
        assert_eq!(nova.banda_id().unwrap(), host.banda_id().unwrap());
        // a âncora antiga só para diante da prova assinada pela banda
        assert!(!host.rebaixado().unwrap());
        assert!(
            host.observar_geracao(vec![0; 68]).is_err(),
            "prova falsa não rebaixa"
        );
        assert!(!host.rebaixado().unwrap());
        host.observar_geracao(nova.prova_de_geracao().unwrap())
            .unwrap();
        assert!(host.rebaixado().unwrap());
        assert!(host.publicar(b"{}".to_vec()).is_err());
    }

    #[test]
    fn ler_controle_separa_sessao_resposta_copia_e_recusa_o_malformado() {
        let sessao = ler_controle(br#"{"t":"ola","v":1}"#.to_vec()).unwrap();
        assert_eq!(sessao.tipo, TipoDeControle::Sessao);
        assert_eq!(sessao.sessao.as_deref(), Some(&br#"{"t":"ola","v":1}"#[..]));
        let copia = Controle::Copia(vec![9; 40]).codificar().unwrap();
        let lido = ler_controle(copia).unwrap();
        assert_eq!(lido.tipo, TipoDeControle::Copia);
        assert!(
            lido.sessao.is_none(),
            "os bytes da cópia não atravessam a fronteira aqui"
        );
        let condutor = Controle::Condutor(None).codificar().unwrap();
        assert_eq!(ler_controle(condutor).unwrap().condutor, None);
        // um comando não vem da âncora; um controle cortado é descartado
        let cmd = comando(TipoDeComando::ListarPedidos, None, None);
        assert!(ler_controle(cmd.clone()).is_err());
        assert!(ler_controle(cmd[..cmd.len() - 1].to_vec()).is_err());
        assert!(ler_controle(vec![0xB4, 9, 9]).is_err());
    }

    #[test]
    fn montar_comando_exige_os_argumentos_de_cada_tipo() {
        let k = "ab".repeat(32);
        assert!(montar_comando(TipoDeComando::Aprovar, None, None, None).is_err());
        assert!(montar_comando(TipoDeComando::Aprovar, Some("zz".into()), None, None).is_err());
        assert!(montar_comando(TipoDeComando::Remover, None, None, None).is_err());
        assert!(montar_comando(TipoDeComando::Conceder, None, Some(k.clone()), None).is_err());
        assert!(montar_comando(TipoDeComando::Conceder, None, Some(k.clone()), Some(99)).is_err());
        assert!(montar_comando(TipoDeComando::Conceder, None, Some(k.clone()), Some(4)).is_ok());
        // com `membro` vazio, o condutor volta à âncora e a designação se desfaz
        assert!(montar_comando(TipoDeComando::DefinirCondutor, None, None, None).is_ok());
        assert!(montar_comando(TipoDeComando::DesignarSucessor, None, None, None).is_ok());
        assert!(
            montar_comando(
                TipoDeComando::DefinirCondutor,
                None,
                Some("xx".into()),
                None
            )
            .is_err()
        );
    }

    #[test]
    fn entradas_ruins_viram_erro_e_nunca_panico() {
        let host = HostDaBanda::criar("Banda".into(), "iPhone".into(), AGORA).unwrap();
        assert!(
            host.aprovar("zz".into(), AGORA).is_err(),
            "id que não é hex"
        );
        assert!(
            host.aprovar("0000000000000000".into(), AGORA).is_err(),
            "pedido que não existe"
        );
        assert!(host.remover("00".repeat(32)).is_err(), "quem não é membro");
        assert!(
            host.convidar(AGORA, 0, None, None).is_err(),
            "validade zero"
        );
        assert!(
            host.convidar(AGORA, 600, Some("não é ip".into()), Some(1))
                .is_err()
        );
        assert!(
            host.convidar(AGORA, 600, Some("10.0.0.1".into()), None)
                .is_err(),
            "rota pela metade"
        );
        assert!(
            host.convidar(-5, 600, None, None).is_err(),
            "instante negativo"
        );
        assert!(
            host.receber_mensagem1(vec![1, 2, 3], AGORA).is_err(),
            "sem convite ativo"
        );
        assert!(host.abrir(vec![]).is_err());
        assert!(host.abrir(vec![0xff; 200]).is_err());
        assert!(HostDaBanda::do_cofre(vec![1, 2, 3]).is_err());
        assert!(FiliacaoDaBanda::do_cofre(vec![]).is_err());
        assert!(AparelhoDaBanda::do_cofre(vec![0; 3]).is_err());
        assert!(ler_convite("https://exemplo.com".into()).is_err());
        assert!(ler_convite(String::new()).is_err());
    }
}
