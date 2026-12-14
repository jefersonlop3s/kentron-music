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

use band_link::banda::Papel;
use band_link::convite::{Convite, Rota};
use band_link::host::{Efeito, Host, PedidoVisivel};
use band_link::identidade::{ChaveDoAparelho, id_do_aparelho};
use band_link::musico::{Filiacao, Musico, Resposta};
use band_link::sessao::{Cifra, Receptor};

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
        Ok(membros_vistos(trava(&self.inner)?.membros()))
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
        })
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
