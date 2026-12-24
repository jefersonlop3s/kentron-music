//! O host: o aparelho do líder, que cria a banda, gera o convite, aprova e remove
//! (ADR-0037, decisões 1, 3, 4, 5 e 6).
//!
//! O estado **durável** (chaves, membros e a chave de cada par) sai de [`Host::codificar`] para o cofre do
//! sistema. O estado **volátil** (convite ativo, handshakes em andamento, pedidos pendentes) nunca
//! é gravado: reabrir o app encerra o convite e os pedidos, e quem estava pedindo escaneia de novo.

use std::collections::{HashMap, VecDeque};
use std::sync::{
    Arc,
    atomic::{AtomicU32, Ordering},
};

use snow::{Builder, HandshakeState, TransportState};

use crate::{
    autoridade::{Capacidades, Comando, Controle, Negativa, Resposta, ler_opcional, opcional},
    banda::{
        Credencial, MEMBROS_MAX, Membro, NOME_DO_APARELHO_MAX, Papel, id_de_aparelho_repetido,
    },
    codec::{Escritor, Leitor, aleatorio, iguais, nome_gravado, nome_valido},
    convite::{Convite, NOME_DA_BANDA_MAX, Rota},
    erro::Erro,
    identidade::{ChaveDaBanda, ChaveDoAparelho, Segredo, id_do_aparelho, parametros, verificar},
    musico::Filiacao,
    protocolo::{Entrega, Intencao, MENSAGEM_MAX, RespostaDoHost, codigo4, prologo},
    sessao::{Aberto, Cifra, ErroDaSessao, Receptor, origem_do},
};

/// Validade do convite se o líder não escolher (P1): 10 minutos.
pub const VALIDADE_PADRAO: u64 = 600;
/// A maior validade que o líder pode escolher (P1): 24 horas.
pub const VALIDADE_MAXIMA: u64 = 86_400;
/// Pedidos pendentes (e handshakes de ingresso em curso) ao mesmo tempo.
pub const PENDENTES_MAX: usize = 16;
/// Quantos ingressos um convite aceita iniciar, no total.
pub const TENTATIVAS_MAX: u32 = 256;
/// Handshakes em curso ao mesmo tempo, de qualquer tipo.
pub const ANDAMENTO_MAX: usize = 32;
/// Quanto o músico tem para mandar a mensagem 3 depois de receber a 2.
pub const VALIDADE_DO_HANDSHAKE: u64 = 60;
/// Quanto um pedido pendente espera o líder decidir.
pub const VALIDADE_DO_PEDIDO: u64 = 600;
/// Quantas chaves efêmeras recentes o host lembra para recusar repetição da mensagem 1.
const EFEMERAS_LEMBRADAS: usize = 512;

/// A 2 tirou a época e a chave de grupo e passou a guardar a chave de cada par (emenda 1). A 3
/// guarda a geração da âncora, as capacidades, o condutor e o sucessor (emenda 2). A 4 (ADR-0069)
/// aceita **dois substitutos** com cópia do estado e controla a cópia de cada um.
const VERSAO_DO_ESTADO: u8 = 4;
const VERSAO_DO_ESTADO_ANTERIOR: u8 = 3;

/// Até dois substitutos guardam a cópia do estado (ADR-0067/ADR-0069).
pub const SUCESSORES_MAX: usize = 2;

struct ConviteAtivo {
    token: [u8; 16],
    expira_em: u64,
    aceitas: u32,
}

struct EmAndamento {
    estado: HandshakeState,
    intencao: Intencao,
    criado_em: u64,
}

struct Pendente {
    id: u64,
    nome: String,
    chave: [u8; 32],
    codigo: String,
    transporte: TransportState,
    criado_em: u64,
}

/// O que o líder vê de um pedido: o nome é livre (qualquer um com a foto do QR escolhe o que
/// digitar), então a tela manda **conferir o código no aparelho de quem pede**.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct PedidoVisivel {
    pub id: u64,
    pub nome: String,
    pub codigo: String,
    /// A chave estática do aparelho que pede (já autenticada pelo handshake): é com ela que o
    /// transporte liga o endereço de quem pediu ao membro que vai existir se o líder aprovar.
    pub chave: [u8; 32],
}

/// Um datagrama aberto, com o membro de quem veio (a chave pública dele, já conferida pela chave
/// do par: não é uma alegação).
#[derive(Debug)]
pub struct Recebido {
    pub membro: [u8; 32],
    pub aberto: Aberto,
}

/// O que a mensagem 3 produziu.
#[derive(Debug)]
pub enum Efeito {
    /// Um pedido novo para o líder aprovar ou recusar.
    Pedido(PedidoVisivel),
    /// Uma resposta pronta para devolver ao músico (renovação e saída não esperam o líder).
    Resposta(Vec<u8>),
}

pub struct Host {
    aparelho: ChaveDoAparelho,
    banda: ChaveDaBanda,
    banda_nome: String,
    membros: Vec<Membro>,
    versao: u32,
    /// A chave de sessão de **cada par** host–membro, pela chave pública do membro. Cada
    /// membro só tem a dele: ninguém consegue falar como outro (ADR-0037, emenda 1).
    chaves: HashMap<[u8; 32], Segredo>,
    /// Volátil: quem sela para cada membro e quem abre o que cada membro manda.
    emissores: HashMap<[u8; 32], Cifra>,
    receptores: HashMap<[u8; 32], Receptor>,
    convite: Option<ConviteAtivo>,
    andamento: HashMap<u64, EmAndamento>,
    pendentes: Vec<Pendente>,
    efemeras: VecDeque<[u8; 32]>,
    /// A geração da âncora (emenda 2). Compartilhada com as cifras: vai no cabeçalho de cada
    /// datagrama que sai.
    geracao: Arc<AtomicU32>,
    /// Volátil: esta âncora viu uma geração mais nova e foi substituída.
    rebaixado: bool,
    /// O que cada **músico** pode além de ouvir. A âncora tem tudo e não entra na tabela.
    capacidades: HashMap<[u8; 32], Capacidades>,
    /// Quem publica a posição da sessão (`None`: a própria âncora). Muda sem tocar nas chaves.
    condutor: Option<[u8; 32]>,
    /// O primeiro substituto que guarda a cópia do estado para assumir a âncora.
    sucessor: Option<[u8; 32]>,
    /// O segundo substituto (até dois, ADR-0067/ADR-0069) com a mesma cópia.
    suplente: Option<[u8; 32]>,
    /// Revisão volátil do estado que vai na cópia: sobe a cada mudança durável.
    revisao_copia: u64,
    /// Para cada substituto, a revisão da última cópia entregue a ele.
    copias_entregues: HashMap<[u8; 32], u64>,
}

/// O nome da banda no QR: o mesmo nome quando já passa na regra estrita; se é
/// legado (criado antes de N-9), tira os caracteres de formato e garante ao
/// menos um visível. O estado e a credencial seguem com o nome original.
fn nome_para_convite(nome: &str) -> String {
    if let Ok(limpo) = nome_valido(nome, NOME_DA_BANDA_MAX) {
        return limpo;
    }
    let limpo: String = nome
        .trim()
        .chars()
        .filter(|c| {
            !c.is_control()
                && !crate::codec::formato_recusado_publico(*c)
                && *c != '\u{2800}'
                && *c != '\u{3164}'
                && *c != '\u{115F}'
                && *c != '\u{1160}'
                && *c != '\u{FFA0}'
                && *c != '\u{17B4}'
                && *c != '\u{17B5}'
        })
        .collect();
    let limpo = limpo.trim();
    if limpo.is_empty() || limpo.len() > NOME_DA_BANDA_MAX {
        "Banda".to_owned()
    } else {
        nome_valido(limpo, NOME_DA_BANDA_MAX).unwrap_or_else(|_| "Banda".to_owned())
    }
}

impl Host {
    /// Cria a banda: chave da banda e o host como único membro (as chaves de sessão nascem na
    /// aprovação de cada membro).
    pub fn novo(banda_nome: &str, nome_do_aparelho: &str, agora: u64) -> Result<Self, Erro> {
        let banda_nome = nome_valido(banda_nome, NOME_DA_BANDA_MAX)?;
        let nome = nome_valido(nome_do_aparelho, NOME_DO_APARELHO_MAX)?;
        let aparelho = ChaveDoAparelho::gerar()?;
        let membros = vec![Membro {
            chave: *aparelho.publica(),
            nome,
            papel: Papel::Host,
            desde: agora,
        }];
        Ok(Self {
            aparelho,
            banda: ChaveDaBanda::gerar()?,
            banda_nome,
            membros,
            versao: 1,
            chaves: HashMap::new(),
            emissores: HashMap::new(),
            receptores: HashMap::new(),
            convite: None,
            andamento: HashMap::new(),
            pendentes: Vec::new(),
            efemeras: VecDeque::new(),
            geracao: Arc::new(AtomicU32::new(1)),
            rebaixado: false,
            capacidades: HashMap::new(),
            condutor: None,
            sucessor: None,
            suplente: None,
            revisao_copia: 0,
            copias_entregues: HashMap::new(),
        })
    }

    pub fn banda_id(&self) -> [u8; 16] {
        self.banda.id()
    }

    pub fn membros(&self) -> &[Membro] {
        &self.membros
    }

    /// A credencial atual, assinada agora.
    pub fn credencial(&self) -> Result<Credencial, Erro> {
        let mut c = Credencial {
            banda_id: self.banda.id(),
            banda_nome: self.banda_nome.clone(),
            banda_publica: self.banda.publica(),
            versao: self.versao,
            membros: self.membros.clone(),
            assinatura: [0; 64],
        };
        c.assinatura = self.banda.assinar(&c.corpo()?);
        Ok(c)
    }

    /// Sela um datagrama **para um membro**, com a chave do par dele (o host é o líder da sessão
    /// no alpha, P3; a sessão é uma estrela em unicast). Quem não é membro não recebe nada.
    pub fn selar_para(&mut self, membro: &[u8; 32], claro: &[u8]) -> Result<Vec<u8>, Erro> {
        self.vivo()?;
        let chave = self.chaves.get(membro).ok_or(Erro::NaoEMembro)?;
        if !self.emissores.contains_key(membro) {
            let cifra = Cifra::nova(self.banda.id(), chave, self.aparelho.publica())?
                .com_geracao(self.geracao.clone());
            self.emissores.insert(*membro, cifra);
        }
        self.emissores
            .get_mut(membro)
            .ok_or(Erro::NaoEMembro)?
            .selar(claro)
    }

    /// Abre um datagrama que chegou de um membro. O cabeçalho diz de quem é; o host procura o
    /// membro **na lista atual** e decifra com a chave **do par dele**. Quem saiu, foi removido ou
    /// nunca entrou dá [`ErroDaSessao::Desconhecido`]; quem finge ser outro não decifra.
    pub fn abrir(&mut self, datagrama: &[u8]) -> Result<Recebido, ErroDaSessao> {
        if self.rebaixado {
            return Err(ErroDaSessao::Superado);
        }
        let (banda, remetente) = origem_do(datagrama)?;
        if banda != self.banda.id() {
            return Err(ErroDaSessao::OutraBanda);
        }
        let membro = self
            .membros
            .iter()
            .find(|m| m.papel == Papel::Musico && id_do_aparelho(&m.chave) == remetente)
            .map(|m| m.chave)
            .ok_or(ErroDaSessao::Desconhecido)?;
        let chave = self.chaves.get(&membro).ok_or(ErroDaSessao::Desconhecido)?;
        let receptor = self
            .receptores
            .entry(membro)
            .or_insert_with(|| Receptor::novo(banda, chave, &membro));
        // A geração do cabeçalho é a que QUEM MANDA declara: serve de dica ao transporte
        // (`aberto.geracao`), mas **não** rebaixa a âncora, senão qualquer membro a derrubaria com um
        // número inventado. O rebaixamento exige a prova assinada pela chave da banda
        // ([`Host::observar_geracao`]).
        let aberto = receptor.abrir(datagrama)?;
        Ok(Recebido { membro, aberto })
    }

    /// Gera o convite. **Só um ativo por banda:** gerar outro invalida o anterior. Os pedidos que
    /// já passaram da mensagem 3 continuam à espera do líder; quem ainda não terminou o handshake
    /// perde o convite.
    pub fn convidar(
        &mut self,
        agora: u64,
        validade: u64,
        rotas: Vec<Rota>,
    ) -> Result<Convite, Erro> {
        self.vivo()?;
        if validade == 0 || validade > VALIDADE_MAXIMA {
            return Err(Erro::ConviteInvalido("validade fora de 1 s a 24 h"));
        }
        let token = aleatorio::<16>()?;
        let expira_em = agora.saturating_add(validade);
        self.convite = Some(ConviteAtivo {
            token,
            expira_em,
            aceitas: 0,
        });
        self.andamento
            .retain(|_, a| !matches!(a.intencao, Intencao::Ingresso { .. }));
        let convite = Convite {
            banda_id: self.banda.id(),
            // Banda criada antes da regra de formato pode ter Cf no nome
            // (`nome_gravado` a aceita): o convite leva a forma limpa, que o
            // músico novo aceita; ao entrar, a credencial traz o nome gravado.
            banda_nome: nome_para_convite(&self.banda_nome),
            host_publica: *self.aparelho.publica(),
            token,
            expira_em,
            rotas,
        };
        convite.para_texto()?; // valida rotas e nome antes de entregar
        Ok(convite)
    }

    /// Encerra o convite antes do prazo. Handshakes de ingresso em curso caem; pedidos já
    /// pendentes seguem à espera do líder.
    pub fn encerrar_convite(&mut self) {
        self.convite = None;
        self.andamento
            .retain(|_, a| !matches!(a.intencao, Intencao::Ingresso { .. }));
    }

    pub fn convite_ativo(&self, agora: u64) -> bool {
        self.convite.as_ref().is_some_and(|c| agora <= c.expira_em)
    }

    fn limpar(&mut self, agora: u64) {
        self.andamento
            .retain(|_, a| agora <= a.criado_em.saturating_add(VALIDADE_DO_HANDSHAKE));
        self.pendentes
            .retain(|p| agora <= p.criado_em.saturating_add(VALIDADE_DO_PEDIDO));
    }

    /// Recebe a mensagem 1 do handshake. Devolve o identificador da conexão e a mensagem 2.
    ///
    /// Nada fica guardado se qualquer conferência falhar: convite inexistente, vencido ou de
    /// outro token, nome inválido, chave efêmera repetida, limite de pedidos ou de tentativas.
    pub fn receber_mensagem1(&mut self, msg1: &[u8], agora: u64) -> Result<(u64, Vec<u8>), Erro> {
        self.vivo()?;
        self.limpar(agora);
        if msg1.len() < 32 || msg1.len() > MENSAGEM_MAX {
            return Err(Erro::Protocolo("mensagem 1 com tamanho impossível"));
        }
        if self.andamento.len() >= ANDAMENTO_MAX {
            return Err(Erro::Limite("handshakes em curso demais"));
        }
        let mut efemera = [0u8; 32];
        efemera.copy_from_slice(&msg1[..32]);
        if self.efemeras.contains(&efemera) {
            return Err(Erro::Protocolo("chave efêmera repetida"));
        }

        let prologo = prologo(&self.banda.id());
        let mut estado = Builder::new(parametros())
            .prologue(&prologo)
            .and_then(|b| b.local_private_key(self.aparelho.privada()))
            .and_then(Builder::build_responder)
            .map_err(|_| Erro::Handshake)?;
        let mut lido = vec![0u8; MENSAGEM_MAX];
        let n = estado
            .read_message(msg1, &mut lido)
            .map_err(|_| Erro::Handshake)?;
        let intencao = Intencao::decodificar_fixo(&lido[..n])?;

        if let Intencao::Ingresso { token, .. } = &intencao {
            let convite = self.convite.as_ref().ok_or(Erro::ConviteEncerrado)?;
            if agora > convite.expira_em {
                return Err(Erro::ConviteVencido);
            }
            if !iguais(token, &convite.token) {
                return Err(Erro::TokenInvalido);
            }
            if convite.aceitas >= TENTATIVAS_MAX {
                return Err(Erro::Limite("tentativas do convite esgotadas"));
            }
            let em_curso = self
                .andamento
                .values()
                .filter(|a| matches!(a.intencao, Intencao::Ingresso { .. }))
                .count();
            if em_curso + self.pendentes.len() >= PENDENTES_MAX {
                return Err(Erro::Limite("pedidos pendentes demais"));
            }
        }

        let mut msg2 = vec![0u8; MENSAGEM_MAX];
        let n2 = estado
            .write_message(&[], &mut msg2)
            .map_err(|_| Erro::Handshake)?;
        msg2.truncate(n2);

        if matches!(intencao, Intencao::Ingresso { .. })
            && let Some(c) = self.convite.as_mut()
        {
            c.aceitas += 1;
        }
        if self.efemeras.len() >= EFEMERAS_LEMBRADAS {
            self.efemeras.pop_front();
        }
        self.efemeras.push_back(efemera);
        let conexao = loop {
            let id = u64::from_be_bytes(aleatorio::<8>()?);
            if !self.andamento.contains_key(&id) {
                break id;
            }
        };
        self.andamento.insert(
            conexao,
            EmAndamento {
                estado,
                intencao,
                criado_em: agora,
            },
        );
        Ok((conexao, msg2))
    }

    /// Recebe a mensagem 3. Só **aqui** o host conhece a chave do músico; é aqui que o pedido
    /// nasce (refinamento do S8: antes da mensagem 3 o líder não vê nada).
    pub fn receber_mensagem3(
        &mut self,
        conexao: u64,
        msg3: &[u8],
        agora: u64,
    ) -> Result<Efeito, Erro> {
        self.vivo()?;
        self.limpar(agora);
        // A conexão é consumida mesmo se a mensagem 3 for ruim: não há segunda tentativa.
        let mut andamento = self
            .andamento
            .remove(&conexao)
            .ok_or(Erro::Protocolo("conexão desconhecida ou vencida"))?;
        let mut lido = vec![0u8; MENSAGEM_MAX];
        andamento
            .estado
            .read_message(msg3, &mut lido)
            .map_err(|_| Erro::Handshake)?;
        if !andamento.estado.is_handshake_finished() {
            return Err(Erro::Handshake);
        }
        let chave: [u8; 32] = andamento
            .estado
            .get_remote_static()
            .and_then(|k| k.try_into().ok())
            .ok_or(Erro::Handshake)?;
        let codigo = codigo4(andamento.estado.get_handshake_hash());
        let mut transporte = andamento
            .estado
            .into_transport_mode()
            .map_err(|_| Erro::Handshake)?;

        match andamento.intencao {
            Intencao::Ingresso { nome, .. } => {
                let id = loop {
                    let id = u64::from_be_bytes(aleatorio::<8>()?);
                    if self.pendentes.iter().all(|p| p.id != id) {
                        break id;
                    }
                };
                let visivel = PedidoVisivel {
                    id,
                    nome: nome.clone(),
                    codigo: codigo.clone(),
                    chave,
                };
                self.pendentes.push(Pendente {
                    id,
                    nome,
                    chave,
                    codigo,
                    transporte,
                    criado_em: agora,
                });
                Ok(Efeito::Pedido(visivel))
            }
            Intencao::Renovacao => {
                let resposta = if self.eh_musico(&chave) {
                    // Cada renovação **troca** a chave do par (emenda 2): o sucessor guarda uma
                    // cópia com as chaves de agora, e a renovação é o que as faz envelhecer.
                    let nova = Segredo::aleatorio()?;
                    self.aplicar_chaves(vec![(chave, nova)]);
                    RespostaDoHost::Renovado(self.entrega(&chave)?)
                } else {
                    RespostaDoHost::NaoMembro
                };
                Ok(Efeito::Resposta(selar(&mut transporte, &resposta)?))
            }
            Intencao::Saida => {
                let resposta = if self.membros.iter().any(|m| m.chave == chave) {
                    self.remover(&chave)?;
                    RespostaDoHost::Saiu
                } else {
                    RespostaDoHost::NaoMembro
                };
                Ok(Efeito::Resposta(selar(&mut transporte, &resposta)?))
            }
        }
    }

    /// Desiste de um handshake **antes da mensagem 3**: a conexão que o levava caiu, venceu o prazo
    /// ou foi derrubada, e ninguém mais vai terminá-lo. Sem isso o lugar na tabela de handshakes em
    /// curso só voltaria sozinho, em [`VALIDADE_DO_HANDSHAKE`]: quem abre conexões e as larga encheria
    /// a tabela ([`ANDAMENTO_MAX`]) e deixaria a banda sem entrar nem renovar. Devolve `true` se o
    /// handshake existia; um já concluído (ou que nunca houve) não é tocado.
    ///
    /// Não devolve a tentativa do convite: quem começou gastou uma das [`TENTATIVAS_MAX`].
    pub fn abandonar(&mut self, conexao: u64) -> bool {
        self.andamento.remove(&conexao).is_some()
    }

    /// Os pedidos à espera do líder, do mais antigo ao mais novo.
    pub fn pedidos(&mut self, agora: u64) -> Vec<PedidoVisivel> {
        self.limpar(agora);
        self.pendentes
            .iter()
            .map(|p| PedidoVisivel {
                id: p.id,
                nome: p.nome.clone(),
                codigo: p.codigo.clone(),
                chave: p.chave,
            })
            .collect()
    }

    /// Aprova: o músico entra na lista (permanente), a lista sobe de versão e a resposta, com a
    /// credencial e a chave de sessão, sai cifrada pelo canal do handshake.
    pub fn aprovar(&mut self, pedido: u64, agora: u64) -> Result<Vec<u8>, Erro> {
        self.vivo()?;
        self.limpar(agora);
        let ix = self
            .pendentes
            .iter()
            .position(|p| p.id == pedido)
            .ok_or(Erro::PedidoInexistente)?;
        let chave = self.pendentes[ix].chave;
        match self.membros.iter().position(|m| m.chave == chave) {
            Some(i) if self.membros[i].papel == Papel::Host => {
                return Err(Erro::Protocolo("o host não pede entrada na própria banda"));
            }
            Some(_) => {}
            None if self.membros.len() >= MEMBROS_MAX => {
                return Err(Erro::Limite("a banda está cheia"));
            }
            None if id_de_aparelho_repetido(&self.membros, &chave) => {
                return Err(Erro::Protocolo("id de aparelho repetido"));
            }
            None => {}
        }
        // Tudo o que pode falhar vem antes de qualquer mudança.
        let versao = self
            .versao
            .checked_add(1)
            .ok_or(Erro::Limite("versão da lista esgotada"))?;
        let chave_do_par = Segredo::aleatorio()?;
        let mut p = self.pendentes.remove(ix);
        match self.membros.iter_mut().find(|m| m.chave == chave) {
            Some(m) => m.nome = p.nome.clone(), // o mesmo aparelho voltou: só atualiza o nome
            None => self.membros.push(Membro {
                chave,
                nome: p.nome.clone(),
                papel: Papel::Musico,
                desde: agora,
            }),
        }
        self.versao = versao;
        // Chave **nova** a cada aprovação: o mesmo aparelho que volta depois de sair não reaproveita
        // a chave velha, e o que a velha abria deixa de abrir.
        self.chaves.insert(chave, chave_do_par);
        self.emissores.remove(&chave);
        self.receptores.remove(&chave);
        self.marcar_copia_velha();
        let resposta = RespostaDoHost::Aprovado(self.entrega(&chave)?);
        selar(&mut p.transporte, &resposta)
    }

    /// Recusa: **nada é gravado**; o músico recebe a recusa e o pedido some.
    pub fn recusar(&mut self, pedido: u64, agora: u64) -> Result<Vec<u8>, Erro> {
        self.vivo()?;
        self.limpar(agora);
        let ix = self
            .pendentes
            .iter()
            .position(|p| p.id == pedido)
            .ok_or(Erro::PedidoInexistente)?;
        let mut p = self.pendentes.remove(ix);
        selar(&mut p.transporte, &RespostaDoHost::Recusado)
    }

    /// Remove um membro: **apaga a chave do par dele**. O host deixa de selar para ele e de aceitar o
    /// que ele manda; o que ele guarda só abria o tráfego dele mesmo, e os demais membros não
    /// precisam trocar nada (a chave de cada um é só dele).
    pub fn remover(&mut self, chave: &[u8; 32]) -> Result<(), Erro> {
        self.vivo()?;
        let ix = self
            .membros
            .iter()
            .position(|m| &m.chave == chave)
            .ok_or(Erro::NaoEMembro)?;
        if self.membros[ix].papel == Papel::Host {
            return Err(Erro::HostNaoSai);
        }
        // Tudo o que pode falhar vem antes de qualquer mudança.
        let versao = self
            .versao
            .checked_add(1)
            .ok_or(Erro::Limite("versão da lista esgotada"))?;
        // Quem guardava a cópia do estado tinha **todas** as chaves: se sai o sucessor, giram as
        // dos demais.
        let novas = if self.eh_sucessor(chave) {
            self.novas_chaves(Some(chave))?
        } else {
            Vec::new()
        };
        self.membros.remove(ix);
        self.pendentes.retain(|p| &p.chave != chave);
        self.chaves.remove(chave);
        self.emissores.remove(chave);
        self.receptores.remove(chave);
        self.versao = versao;
        self.capacidades.remove(chave);
        if self.condutor == Some(*chave) {
            self.condutor = None;
        }
        if self.sucessor == Some(*chave) {
            self.sucessor = None;
        }
        if self.suplente == Some(*chave) {
            self.suplente = None;
        }
        self.copias_entregues.remove(chave);
        self.aplicar_chaves(novas);
        self.marcar_copia_velha();
        Ok(())
    }

    fn entrega(&self, membro: &[u8; 32]) -> Result<Entrega, Erro> {
        Ok(Entrega {
            chave: self.chaves.get(membro).ok_or(Erro::NaoEMembro)?.clone(),
            credencial: self.credencial()?.codificar()?,
            geracao: self.geracao(),
        })
    }

    /// Para o cofre do sistema: chaves, membros e a chave de cada par. O volátil não entra.
    pub fn codificar(&self) -> Result<Vec<u8>, Erro> {
        let mut e = Escritor::novo();
        e.u8(VERSAO_DO_ESTADO);
        e.bytes(&self.aparelho.codificar())?;
        e.fixo(self.banda.semente().expor());
        e.texto(&self.banda_nome)?;
        e.u32(self.versao);
        e.u32(self.geracao());
        let n = u8::try_from(self.membros.len()).map_err(|_| Erro::Limite("membros demais"))?;
        e.u8(n);
        for m in &self.membros {
            e.fixo(&m.chave).u64(m.desde);
            e.u8(match m.papel {
                Papel::Host => 1,
                Papel::Musico => 2,
            });
            e.texto(&m.nome)?;
            if m.papel == Papel::Musico {
                let chave = self.chaves.get(&m.chave).ok_or(Erro::NaoEMembro)?;
                e.fixo(chave.expor());
                e.u8(self.capacidades_de(&m.chave).bits());
            }
        }
        opcional(&mut e, &self.condutor);
        opcional(&mut e, &self.sucessor);
        opcional(&mut e, &self.suplente);
        Ok(e.fim())
    }

    pub fn decodificar(bytes: &[u8]) -> Result<Self, Erro> {
        let ruim = |_| Erro::EstadoInvalido("estado do host cortado");
        let mut l = Leitor::novo(bytes);
        let versao_do_estado = l.u8().map_err(ruim)?;
        if versao_do_estado != VERSAO_DO_ESTADO && versao_do_estado != VERSAO_DO_ESTADO_ANTERIOR {
            return Err(Erro::EstadoInvalido("versão do estado do host"));
        }
        let aparelho = ChaveDoAparelho::decodificar(l.bytes().map_err(ruim)?)?;
        let banda = ChaveDaBanda::da_semente(Segredo::novo(l.fixo::<32>().map_err(ruim)?));
        let banda_nome = nome_gravado(&l.texto().map_err(ruim)?, NOME_DA_BANDA_MAX)
            .map_err(|_| Erro::EstadoInvalido("nome da banda"))?;
        let versao = l.u32().map_err(ruim)?;
        let geracao = l.u32().map_err(ruim)?;
        if geracao == 0 {
            return Err(Erro::EstadoInvalido("geração zero"));
        }
        let n = usize::from(l.u8().map_err(ruim)?);
        if n == 0 || n > MEMBROS_MAX {
            return Err(Erro::EstadoInvalido("quantidade de membros"));
        }
        let mut membros = Vec::with_capacity(n);
        let mut chaves = HashMap::new();
        let mut capacidades = HashMap::new();
        for _ in 0..n {
            let chave = l.fixo::<32>().map_err(ruim)?;
            let desde = l.u64().map_err(ruim)?;
            let papel = match l.u8().map_err(ruim)? {
                1 => Papel::Host,
                2 => Papel::Musico,
                _ => return Err(Erro::EstadoInvalido("papel")),
            };
            let nome = nome_gravado(&l.texto().map_err(ruim)?, NOME_DO_APARELHO_MAX)
                .map_err(|_| Erro::EstadoInvalido("nome de membro"))?;
            if papel == Papel::Musico {
                chaves.insert(chave, Segredo::novo(l.fixo::<32>().map_err(ruim)?));
                let c = Capacidades::de_bits(l.u8().map_err(ruim)?)
                    .map_err(|_| Erro::EstadoInvalido("capacidades"))?;
                if !c.vazia() {
                    capacidades.insert(chave, c);
                }
            }
            membros.push(Membro {
                chave,
                nome,
                papel,
                desde,
            });
        }
        let condutor = ler_opcional(&mut l).map_err(ruim)?;
        let sucessor = ler_opcional(&mut l).map_err(ruim)?;
        let suplente = if versao_do_estado == VERSAO_DO_ESTADO {
            ler_opcional(&mut l).map_err(ruim)?
        } else {
            None
        };
        l.fim().map_err(ruim)?;
        let host_ok = membros
            .iter()
            .filter(|m| m.papel == Papel::Host && &m.chave == aparelho.publica())
            .count()
            == 1
            && membros.iter().filter(|m| m.papel == Papel::Host).count() == 1;
        if !host_ok {
            return Err(Erro::EstadoInvalido(
                "o host não bate com a chave do aparelho",
            ));
        }
        let musico = |k: &[u8; 32]| {
            membros
                .iter()
                .any(|m| m.papel == Papel::Musico && &m.chave == k)
        };
        if let Some(c) = condutor
            && (!musico(&c)
                || !capacidades
                    .get(&c)
                    .is_some_and(|x: &Capacidades| x.contem(Capacidades::CONDUZIR)))
        {
            return Err(Erro::EstadoInvalido("o condutor não pode conduzir"));
        }
        let mut sucessores_vistos = std::collections::HashSet::new();
        for substituto in [sucessor, suplente].into_iter().flatten() {
            if !musico(&substituto) {
                return Err(Erro::EstadoInvalido("o sucessor não é músico da lista"));
            }
            if !sucessores_vistos.insert(substituto) {
                return Err(Erro::EstadoInvalido("sucessor repetido"));
            }
        }
        Ok(Self {
            aparelho,
            banda,
            banda_nome,
            membros,
            versao,
            chaves,
            emissores: HashMap::new(),
            receptores: HashMap::new(),
            convite: None,
            andamento: HashMap::new(),
            pendentes: Vec::new(),
            efemeras: VecDeque::new(),
            geracao: Arc::new(AtomicU32::new(geracao)),
            rebaixado: false,
            capacidades,
            condutor,
            sucessor,
            suplente,
            // O que o cofre guardou pode estar atrás da cópia que os substitutos têm: manda de novo.
            revisao_copia: 1,
            copias_entregues: HashMap::new(),
        })
    }

    #[cfg(test)]
    pub(crate) fn chave_do_aparelho(&self) -> ChaveDoAparelho {
        self.aparelho.clone()
    }

    /// O identificador de 64 bits do host nos cabeçalhos da sessão.
    pub fn id(&self) -> u64 {
        id_do_aparelho(self.aparelho.publica())
    }
}

/// Um datagrama selado para um membro, pronto para o transporte levar.
#[derive(Debug)]
pub struct Selado {
    pub membro: [u8; 32],
    pub datagrama: Vec<u8>,
}

/// O que a âncora fez com um comando.
#[derive(Debug)]
pub struct Executado {
    /// O que a âncora devolve a quem mandou o comando (o transporte sela com `selar_para`).
    pub resposta: Resposta,
    /// Se o comando decidiu um pedido de entrada (aprovar ou recusar), a resposta que vai **a quem
    /// pediu**, pelo canal do handshake que a âncora mantém aberto com ele.
    pub ao_pedinte: Option<Vec<u8>>,
}

impl Executado {
    /// Um comando recusado: a resposta diz só a categoria, sem detalhe que ajude a sondar.
    pub fn negado(e: &Erro) -> Self {
        Self {
            resposta: Resposta::Negado(Negativa::de_erro(e)),
            ao_pedinte: None,
        }
    }

    fn feito() -> Self {
        Self {
            resposta: Resposta::Feito,
            ao_pedinte: None,
        }
    }
}

/// O que a banda assina para provar uma geração: separado por domínio de qualquer outra assinatura
/// (credencial), com o id da banda e a geração.
fn mensagem_da_geracao(banda: &[u8; 16], geracao: u32) -> Vec<u8> {
    let mut e = Escritor::novo();
    e.fixo(b"kentron-band/geracao/1").fixo(banda).u32(geracao);
    e.fim()
}

/// A âncora, a autoridade, o condutor e o sucessor (ADR-0037, emenda 2).
impl Host {
    /// A geração da âncora: sobe a cada tomada pelo sucessor.
    pub fn geracao(&self) -> u32 {
        self.geracao.load(Ordering::Acquire)
    }

    /// Esta âncora viu uma geração mais nova e **não opera mais** (tudo recusa com `Superado`).
    pub fn rebaixado(&self) -> bool {
        self.rebaixado
    }

    /// A prova de que esta âncora está na geração atual: `[geração u32][assinatura da banda, 64]`.
    /// Só quem tem a chave da banda (a âncora e o sucessor) a faz; nenhum membro a forja. A âncora
    /// nova a entrega à antiga (o transporte, fatia D) para que ela pare.
    pub fn prova_de_geracao(&self) -> Vec<u8> {
        let geracao = self.geracao();
        let assinatura = self
            .banda
            .assinar(&mensagem_da_geracao(&self.banda.id(), geracao));
        let mut e = Escritor::novo();
        e.u32(geracao).fixo(&assinatura);
        e.fim()
    }

    /// O transporte entrega aqui a prova de uma geração que ouviu de outro lugar. Se a assinatura
    /// da banda confere e a geração é maior que a minha, fui substituída e **não opero mais**.
    /// Prova malformada, de outra banda, de membro (sem a chave da banda) ou de geração que não
    /// supera a minha não muda nada.
    pub fn observar_geracao(&mut self, prova: &[u8]) -> Result<(), Erro> {
        let mut l = Leitor::novo(prova);
        let vista = l.u32()?;
        let assinatura = l.fixo::<64>()?;
        l.fim()?;
        let mensagem = mensagem_da_geracao(&self.banda.id(), vista);
        if !verificar(&self.banda.publica(), &mensagem, &assinatura) {
            return Err(Erro::Sucessao("a prova de geração não confere"));
        }
        if vista > self.geracao() {
            self.rebaixado = true;
        }
        Ok(())
    }

    fn vivo(&self) -> Result<(), Erro> {
        if self.rebaixado {
            Err(Erro::Superado)
        } else {
            Ok(())
        }
    }

    fn eh_host(&self, chave: &[u8; 32]) -> bool {
        chave == self.aparelho.publica()
    }

    fn eh_musico(&self, chave: &[u8; 32]) -> bool {
        self.membros
            .iter()
            .any(|m| m.papel == Papel::Musico && &m.chave == chave)
    }

    /// O que o membro pode: a âncora tem tudo e não perde nada; músico, o que a tabela diz;
    /// quem não é membro, nada.
    pub fn capacidades_de(&self, membro: &[u8; 32]) -> Capacidades {
        if self.eh_host(membro) {
            Capacidades::TUDO
        } else if self.eh_musico(membro) {
            self.capacidades
                .get(membro)
                .copied()
                .unwrap_or(Capacidades::NENHUMA)
        } else {
            Capacidades::NENHUMA
        }
    }

    /// Quem conduz a sessão agora: `None` é a própria âncora.
    pub fn condutor(&self) -> Option<[u8; 32]> {
        self.condutor
    }

    pub fn sucessor(&self) -> Option<[u8; 32]> {
        self.sucessor
    }

    /// Os substitutos designados (até dois, ADR-0069) que guardam cópia para assumir.
    pub fn sucessores(&self) -> Vec<[u8; 32]> {
        [self.sucessor, self.suplente]
            .into_iter()
            .flatten()
            .collect()
    }

    /// `true` se `chave` é um dos substitutos designados.
    pub fn eh_sucessor(&self, chave: &[u8; 32]) -> bool {
        self.sucessor == Some(*chave) || self.suplente == Some(*chave)
    }

    /// Há substituto cuja cópia ficou para trás do estado: mande outra
    /// ([`Host::copia_para_sucessor_para`]).
    pub fn precisa_de_copia(&self) -> bool {
        self.sucessores()
            .into_iter()
            .any(|chave| self.precisa_de_copia_para(&chave))
    }

    /// A cópia de um substituto específico está atrasada (ou nunca foi entregue).
    pub fn precisa_de_copia_para(&self, chave: &[u8; 32]) -> bool {
        self.eh_sucessor(chave) && self.copias_entregues.get(chave) != Some(&self.revisao_copia)
    }

    /// Marca o estado como mudado para as cópias dos substitutos.
    fn marcar_copia_velha(&mut self) {
        self.revisao_copia = self.revisao_copia.wrapping_add(1).max(1);
    }

    fn exige(&self, de: &[u8; 32], cap: Capacidades, o_que: &'static str) -> Result<(), Erro> {
        if self.capacidades_de(de).contem(cap) {
            Ok(())
        } else {
            Err(Erro::SemPermissao(o_que))
        }
    }

    /// `de` pode agir sobre `alvo`: a âncora, sobre qualquer um; os demais, só sobre quem tem
    /// **estritamente menos** capacidades que eles (dois líderes iguais não mexem um no outro).
    fn acima_de(&self, de: &[u8; 32], alvo: &[u8; 32]) -> bool {
        if self.eh_host(de) {
            return true;
        }
        let (a, b) = (self.capacidades_de(de), self.capacidades_de(alvo));
        a.contem(b) && a != b
    }

    fn alvo_musico(&self, alvo: &[u8; 32]) -> Result<(), Erro> {
        if self.eh_host(alvo) {
            Err(Erro::SemPermissao("a âncora tem tudo e não se altera"))
        } else if self.eh_musico(alvo) {
            Ok(())
        } else {
            Err(Erro::NaoEMembro)
        }
    }

    fn definir_capacidades(&mut self, membro: &[u8; 32], novas: Capacidades) {
        if novas.vazia() {
            self.capacidades.remove(membro);
        } else {
            self.capacidades.insert(*membro, novas);
        }
        self.marcar_copia_velha();
    }

    /// Executa o comando de um membro **depois de conferir a tabela**. `de` é a chave do membro
    /// tal como `Recebido::membro` a entrega (já provada pela chave do par); a própria âncora
    /// age passando a chave do aparelho dela.
    pub fn executar(
        &mut self,
        de: &[u8; 32],
        comando: Comando,
        agora: u64,
    ) -> Result<Executado, Erro> {
        self.vivo()?;
        if !self.eh_host(de) && !self.eh_musico(de) {
            return Err(Erro::NaoEMembro);
        }
        match comando {
            Comando::ListarPedidos => {
                self.exige(de, Capacidades::APROVAR, "ver pedidos exige aprovar")?;
                Ok(Executado {
                    resposta: Resposta::Pedidos(self.pedidos(agora)),
                    ao_pedinte: None,
                })
            }
            Comando::Aprovar { pedido } => {
                self.exige(de, Capacidades::APROVAR, "aprovar exige aprovar")?;
                let ao_pedinte = self.aprovar(pedido, agora)?;
                Ok(Executado {
                    resposta: Resposta::Feito,
                    ao_pedinte: Some(ao_pedinte),
                })
            }
            Comando::Recusar { pedido } => {
                self.exige(de, Capacidades::APROVAR, "recusar exige aprovar")?;
                let ao_pedinte = self.recusar(pedido, agora)?;
                Ok(Executado {
                    resposta: Resposta::Feito,
                    ao_pedinte: Some(ao_pedinte),
                })
            }
            Comando::Remover { membro } => {
                self.exige(de, Capacidades::REMOVER, "remover exige remover")?;
                if self.eh_host(&membro) {
                    return Err(Erro::HostNaoSai);
                }
                self.alvo_musico(&membro)?;
                if !self.acima_de(de, &membro) {
                    return Err(Erro::SemPermissao(
                        "só se remove quem tem menos capacidades",
                    ));
                }
                if self.eh_sucessor(&membro) {
                    self.exige(de, Capacidades::NOMEAR, "remover o sucessor exige nomear")?;
                }
                self.remover(&membro)?;
                Ok(Executado::feito())
            }
            Comando::Conceder {
                membro,
                capacidades,
            } => {
                self.exige(de, Capacidades::NOMEAR, "conceder exige nomear")?;
                self.alvo_musico(&membro)?;
                if !self.capacidades_de(de).contem(capacidades) {
                    return Err(Erro::SemPermissao("não se concede o que não se tem"));
                }
                if !self.acima_de(de, &membro) {
                    return Err(Erro::SemPermissao(
                        "só se concede a quem tem menos capacidades",
                    ));
                }
                let novas = self.capacidades_de(&membro).uniao(capacidades);
                self.definir_capacidades(&membro, novas);
                Ok(Executado::feito())
            }
            Comando::Revogar {
                membro,
                capacidades,
            } => {
                self.alvo_musico(&membro)?;
                // Abdicar do que se tem não pede permissão; tirar de outro pede.
                if &membro != de {
                    self.exige(de, Capacidades::NOMEAR, "revogar exige nomear")?;
                    if !self.acima_de(de, &membro) {
                        return Err(Erro::SemPermissao(
                            "só se revoga de quem tem menos capacidades",
                        ));
                    }
                }
                let novas = self.capacidades_de(&membro).sem(capacidades);
                self.definir_capacidades(&membro, novas);
                if !novas.contem(Capacidades::CONDUZIR) && self.condutor == Some(membro) {
                    self.condutor = None;
                }
                Ok(Executado::feito())
            }
            Comando::DefinirCondutor { membro } => {
                // Quem nomeia define; o condutor atual também pode passar a batuta.
                if !self.capacidades_de(de).contem(Capacidades::NOMEAR)
                    && self.condutor != Some(*de)
                {
                    return Err(Erro::SemPermissao(
                        "definir o condutor exige nomear (ou ser o condutor)",
                    ));
                }
                self.definir_condutor(membro)?;
                Ok(Executado::feito())
            }
            Comando::DesignarSucessor { membro } => {
                self.exige(de, Capacidades::NOMEAR, "designar o sucessor exige nomear")?;
                self.designar_sucessor(membro)?;
                Ok(Executado::feito())
            }
        }
    }

    /// Como [`Host::executar`], mas um erro vira a resposta `Negado` para quem pediu.
    pub fn tratar(&mut self, de: &[u8; 32], comando: Comando, agora: u64) -> Executado {
        self.executar(de, comando, agora)
            .unwrap_or_else(|e| Executado::negado(&e))
    }

    /// Passa a condução da sessão para o membro (que precisa ter a capacidade de conduzir) ou,
    /// com `None`, de volta para a própria âncora. As chaves não mudam: só quem pode publicar.
    pub fn definir_condutor(&mut self, membro: Option<[u8; 32]>) -> Result<(), Erro> {
        self.vivo()?;
        if let Some(m) = membro {
            if !self.eh_musico(&m) {
                return Err(Erro::NaoEMembro);
            }
            if !self.capacidades_de(&m).contem(Capacidades::CONDUZIR) {
                return Err(Erro::SemPermissao(
                    "quem conduz precisa da capacidade de conduzir",
                ));
            }
        }
        self.condutor = membro;
        self.marcar_copia_velha();
        Ok(())
    }

    /// O condutor sumiu (o transporte viu o silêncio dele): a condução passa ao **próximo membro
    /// com a capacidade de conduzir** que não esteja entre os `ausentes`, na ordem da lista, ou
    /// volta à própria âncora se não houver nenhum. Só vale se o condutor atual é um membro **e**
    /// está entre os `ausentes`: o transporte, que vê o silêncio, não decide quem ficou. As chaves
    /// não mudam. Devolve o condutor novo (`None`: a âncora).
    pub fn falhar_condutor(&mut self, ausentes: &[[u8; 32]]) -> Result<Option<[u8; 32]>, Erro> {
        self.vivo()?;
        let Some(atual) = self.condutor else {
            return Err(Erro::Condutor("a âncora é quem conduz"));
        };
        if !ausentes.contains(&atual) {
            return Err(Erro::Condutor("o condutor não está ausente"));
        }
        let proximo = self
            .membros
            .iter()
            .filter(|m| m.papel == Papel::Musico && !ausentes.contains(&m.chave))
            .map(|m| m.chave)
            .find(|c| self.capacidades_de(c).contem(Capacidades::CONDUZIR));
        self.condutor = proximo;
        self.marcar_copia_velha();
        Ok(proximo)
    }

    /// Avisa **cada músico** de quem conduz agora: um datagrama de controle por membro, selado
    /// com a chave do par dele. O transporte o manda depois de trocar o condutor.
    pub fn avisar_condutor(&mut self) -> Result<Vec<Selado>, Erro> {
        self.vivo()?;
        let aviso = Controle::Condutor(self.condutor).codificar()?;
        self.difundir(&aviso, None)
    }

    /// Designa (ou, com `None`, desfaz) o sucessor: o membro que guarda a cópia do estado para
    /// assumir a âncora. **Trocar ou desfazer gira as chaves de todos os pares**: quem deixa de
    /// ser o sucessor ficou com uma cópia que abre todo o tráfego.
    pub fn designar_sucessor(&mut self, membro: Option<[u8; 32]>) -> Result<(), Erro> {
        let lista: Vec<[u8; 32]> = membro.into_iter().collect();
        self.definir_sucessores(&lista)
    }

    /// Designa até dois substitutos (`SUCESSORES_MAX`) que guardam cópia do estado
    /// (ADR-0069). Trocar a lista com substitutos já designados gira as chaves de
    /// todos os pares, como no caso de um só.
    pub fn designar_sucessores(&mut self, membros: &[[u8; 32]]) -> Result<(), Erro> {
        self.definir_sucessores(membros)
    }

    fn definir_sucessores(&mut self, membros: &[[u8; 32]]) -> Result<(), Erro> {
        self.vivo()?;
        if membros.len() > SUCESSORES_MAX {
            return Err(Erro::Sucessao("no máximo dois substitutos"));
        }
        let mut vistos = std::collections::HashSet::new();
        for m in membros {
            if !vistos.insert(*m) {
                return Err(Erro::Sucessao("substituto repetido"));
            }
            if self.eh_host(m) {
                return Err(Erro::Sucessao("a âncora não é o próprio sucessor"));
            }
            if !self.eh_musico(m) {
                return Err(Erro::Sucessao("o sucessor precisa ser membro da banda"));
            }
        }
        let atual = self.sucessores();
        if atual.as_slice() == membros {
            return Ok(());
        }
        // Tudo o que pode falhar vem antes de qualquer mudança.
        let novas = if !atual.is_empty() {
            self.novas_chaves(None)?
        } else {
            Vec::new()
        };
        self.sucessor = membros.first().copied();
        self.suplente = membros.get(1).copied();
        self.copias_entregues.clear();
        self.aplicar_chaves(novas);
        self.marcar_copia_velha();
        Ok(())
    }

    fn novas_chaves(&self, excluindo: Option<&[u8; 32]>) -> Result<Vec<([u8; 32], Segredo)>, Erro> {
        let mut v = Vec::new();
        for m in self
            .membros
            .iter()
            .filter(|m| m.papel == Papel::Musico && Some(&m.chave) != excluindo)
        {
            v.push((m.chave, Segredo::aleatorio()?));
        }
        Ok(v)
    }

    fn aplicar_chaves(&mut self, novas: Vec<([u8; 32], Segredo)>) {
        for (membro, chave) in novas {
            self.chaves.insert(membro, chave);
            self.emissores.remove(&membro);
            self.receptores.remove(&membro);
        }
        self.marcar_copia_velha();
    }

    /// Troca a chave de **todos** os pares. O que a chave velha abria deixa de abrir; cada
    /// membro busca a nova renovando (pelo canal do handshake, que só ele abre).
    pub fn girar_chaves(&mut self) -> Result<(), Erro> {
        self.vivo()?;
        let novas = self.novas_chaves(None)?;
        self.aplicar_chaves(novas);
        Ok(())
    }

    /// Troca a chave do par de **um** membro.
    pub fn girar_chave(&mut self, membro: &[u8; 32]) -> Result<(), Erro> {
        self.vivo()?;
        self.alvo_musico(membro)?;
        let nova = Segredo::aleatorio()?;
        self.aplicar_chaves(vec![(*membro, nova)]);
        Ok(())
    }

    fn difundir(&mut self, claro: &[u8], exceto: Option<&[u8; 32]>) -> Result<Vec<Selado>, Erro> {
        let alvos: Vec<[u8; 32]> = self
            .membros
            .iter()
            .filter(|m| m.papel == Papel::Musico && Some(&m.chave) != exceto)
            .map(|m| m.chave)
            .collect();
        let mut saida = Vec::with_capacity(alvos.len());
        for membro in alvos {
            let datagrama = self.selar_para(&membro, claro)?;
            saida.push(Selado { membro, datagrama });
        }
        Ok(saida)
    }

    /// A própria âncora publica (é a condutora): um datagrama selado para cada músico. Com outro
    /// membro conduzindo, a âncora **não** publica.
    pub fn publicar(&mut self, claro: &[u8]) -> Result<Vec<Selado>, Erro> {
        self.vivo()?;
        if self.condutor.is_some() {
            return Err(Erro::SemPermissao("o condutor é outro membro"));
        }
        self.difundir(claro, None)
    }

    /// O condutor publicou: a âncora refaz o selo para cada um dos **outros** músicos, cada um
    /// com a chave do próprio par. Quem não é o condutor não publica.
    pub fn reemitir(&mut self, de: &[u8; 32], claro: &[u8]) -> Result<Vec<Selado>, Erro> {
        self.vivo()?;
        if self.condutor != Some(*de) {
            return Err(Erro::SemPermissao("só o condutor publica"));
        }
        self.difundir(claro, Some(de))
    }

    /// A cópia do estado para o sucessor, selada com a chave do par dele. **É segredo**: tem a
    /// chave de cada par, a do aparelho da âncora e a semente da banda. Maior que um datagrama
    /// UDP: o transporte a leva por um canal com ordem (TCP).
    pub fn copia_para_sucessor(&mut self) -> Result<Vec<u8>, Erro> {
        let sucessor = self
            .sucessor
            .ok_or(Erro::Sucessao("não há sucessor designado"))?;
        self.copia_para_sucessor_para(&sucessor)
    }

    /// A cópia para um dos substitutos designados (até dois), selada com a chave
    /// do par dele. Marca a revisão entregue **àquele** substituto.
    pub fn copia_para_sucessor_para(&mut self, chave: &[u8; 32]) -> Result<Vec<u8>, Erro> {
        self.vivo()?;
        if !self.eh_sucessor(chave) {
            return Err(Erro::Sucessao("este aparelho não é substituto designado"));
        }
        let controle = Controle::Copia(self.codificar()?).codificar()?;
        let selado = self.selar_para(chave, &controle)?;
        self.copias_entregues.insert(*chave, self.revisao_copia);
        Ok(selado)
    }

    /// Tira o membro da lista e apaga tudo dele (sem mexer na versão nem nas chaves dos outros).
    fn expulsar(&mut self, chave: &[u8; 32]) {
        if self.eh_host(chave) {
            return;
        }
        self.membros.retain(|m| &m.chave != chave);
        self.pendentes.retain(|p| &p.chave != chave);
        self.chaves.remove(chave);
        self.emissores.remove(chave);
        self.receptores.remove(chave);
        self.capacidades.remove(chave);
        if self.condutor == Some(*chave) {
            self.condutor = None;
        }
        if self.sucessor == Some(*chave) {
            self.sucessor = None;
        }
        if self.suplente == Some(*chave) {
            self.suplente = None;
        }
        self.copias_entregues.remove(chave);
    }

    /// O sucessor assume a âncora a partir da cópia. A banda é a mesma (mesmo `band_id`, mesmas
    /// chaves de par, mesmo aparelho-âncora na lista): para os membros só muda a **geração**,
    /// que sobe. Confere que a cópia é desta banda, que **este** aparelho é o sucessor dela e
    /// que não é mais velha que a geração que ele já viu; se a credencial que ele tem é mais
    /// nova que a cópia, quem saiu da lista **não volta**.
    ///
    /// O lugar do sucessor na lista passa a ser o da âncora (com o nome dele) e a antiga âncora
    /// não tem mais lugar: se voltar, os membros a recusam (geração menor); ao receber a prova de
    /// geração da âncora nova ([`Host::observar_geracao`]) ela para, e entra de novo por QR.
    pub fn assumir(
        copia: &[u8],
        aparelho: &ChaveDoAparelho,
        filiacao: &Filiacao,
    ) -> Result<Self, Erro> {
        let mut h = Self::decodificar(copia)
            .map_err(|_| Erro::Sucessao("a cópia não é um estado válido"))?;
        if h.banda.id() != filiacao.banda_id() || h.aparelho.publica() != filiacao.host_publica() {
            return Err(Erro::Sucessao(
                "a cópia é de outra banda ou de outra âncora",
            ));
        }
        if !h.eh_sucessor(aparelho.publica()) {
            return Err(Erro::Sucessao(
                "este aparelho não é o sucessor designado na cópia",
            ));
        }
        let vista = filiacao.geracao();
        if h.geracao() < vista {
            return Err(Erro::Sucessao(
                "a cópia é de uma geração anterior à que já vimos",
            ));
        }
        let credencial = filiacao.credencial();
        if credencial.versao > h.versao {
            let ausentes: Vec<[u8; 32]> = h
                .membros
                .iter()
                .filter(|m| m.papel == Papel::Musico && credencial.membro(&m.chave).is_none())
                .map(|m| m.chave)
                .collect();
            for chave in ausentes {
                h.expulsar(&chave);
            }
            h.versao = credencial.versao;
        }
        let nome = h
            .membros
            .iter()
            .find(|m| m.papel == Papel::Musico && &m.chave == aparelho.publica())
            .map(|m| m.nome.clone())
            .ok_or(Erro::Sucessao("este aparelho não está na lista da cópia"))?;
        h.expulsar(aparelho.publica());
        if let Some(m) = h.membros.iter_mut().find(|m| m.papel == Papel::Host) {
            m.nome = nome;
        }
        // `expulsar` já tirou a designação (o substituto era quem assumiu): a nova âncora
        // designa os próximos, sem deixar o outro substituto com cópia válida para assumir.
        h.sucessor = None;
        h.suplente = None;
        h.copias_entregues.clear();
        h.versao = h
            .versao
            .checked_add(1)
            .ok_or(Erro::Limite("versão da lista esgotada"))?;
        let nova = h
            .geracao()
            .max(vista)
            .checked_add(1)
            .ok_or(Erro::Limite("geração esgotada"))?;
        h.geracao.store(nova, Ordering::Release);
        h.rebaixado = false;
        h.revisao_copia = 0;
        Ok(h)
    }

    /// O sucessor confere a cópia que recebeu **antes de guardá-la** (é o mesmo exame do
    /// [`Host::assumir`], sem assumir).
    pub fn conferir_copia(
        copia: &[u8],
        aparelho: &ChaveDoAparelho,
        filiacao: &Filiacao,
    ) -> Result<(), Erro> {
        Self::assumir(copia, aparelho, filiacao).map(|_| ())
    }
}

fn selar(t: &mut TransportState, resposta: &RespostaDoHost) -> Result<Vec<u8>, Erro> {
    let claro = resposta.codificar()?;
    let mut saida = vec![0u8; claro.len() + 64];
    let n = t
        .write_message(&claro, &mut saida)
        .map_err(|_| Erro::Handshake)?;
    saida.truncate(n);
    Ok(saida)
}

#[cfg(test)]
mod testes {
    use super::*;

    const T0: u64 = 1_000;
    const A: [u8; 32] = [7; 32];
    const B: [u8; 32] = [8; 32];

    /// Um host com os músicos A e B já na lista, cada um com a chave do próprio par.
    fn com_dois_musicos() -> Host {
        let mut host = Host::novo("Banda", "iPhone", T0).unwrap();
        for (chave, nome) in [(A, "Baixo"), (B, "Teclado")] {
            host.membros.push(Membro {
                chave,
                nome: nome.into(),
                papel: Papel::Musico,
                desde: T0,
            });
            host.chaves.insert(chave, Segredo::aleatorio().unwrap());
        }
        host
    }

    /// O que o músico `quem` (com a chave do par `k`) faria: selar fingindo ser `remetente`.
    fn selar_como(host: &Host, k: &Segredo, remetente: &[u8; 32], claro: &[u8]) -> Vec<u8> {
        Cifra::nova(host.banda.id(), k, remetente)
            .unwrap()
            .selar(claro)
            .unwrap()
    }

    #[test]
    fn o_host_novo_recusa_nome_que_disfarca() {
        for nome in ["Louvor\u{202E}", "Lou\u{200B}vor", "\u{2066}Louvor"] {
            assert!(Host::novo(nome, "iPhone", T0).is_err(), "banda {nome:?}");
            assert!(Host::novo("Banda", nome, T0).is_err(), "aparelho {nome:?}");
        }
        assert!(Host::novo("Louvor 🎸", "iPhone do Zé", T0).is_ok());
    }

    #[test]
    fn o_estado_gravado_antes_da_regra_de_formato_continua_abrindo() {
        // O cofre de um aparelho pode ter uma banda criada com um nome que hoje não passaria: ela
        // abre (a regra nova vale para o que se digita), mas o controle segue recusado.
        let mut host = com_dois_musicos();
        host.banda_nome = "Louvor\u{200B}".into();
        host.membros[1].nome = "Jo\u{202E}ao".into();
        let lido = Host::decodificar(&host.codificar().unwrap()).unwrap();
        assert_eq!(lido.banda_nome, "Louvor\u{200B}");
        assert_eq!(lido.membros[1].nome, "Jo\u{202E}ao");

        let mut com_controle = com_dois_musicos();
        com_controle.banda_nome = "Lou\u{7}vor".into();
        assert!(Host::decodificar(&com_controle.codificar().unwrap()).is_err());
    }

    #[test]
    fn convite_de_banda_com_nome_legado_leva_nome_limpo_e_volta_a_entrar() {
        // N-15: banda gravada antes da regra com Cf no nome continua abrindo
        // do cofre e agora gera QR que um músico novo lê; o QR leva o nome
        // sem os caracteres de formato e o estado preserva o nome original.
        let mut host = com_dois_musicos();
        host.banda_nome = "Louvor\u{200B} 🎸".into();
        let convite = host.convidar(T0, 600, Vec::new()).expect("convite");
        assert_eq!(convite.banda_nome, "Louvor 🎸");
        let texto = convite.para_texto().expect("texto");
        let lido = Convite::de_texto(&texto).expect("músico novo lê o QR");
        assert_eq!(lido.banda_nome, "Louvor 🎸", "sem o Cf invisível");
        assert_eq!(host.banda_nome, "Louvor\u{200B} 🎸", "estado intacto");
        // Um nome legado só de invisíveis no QR cai no rótulo seguro.
        host.banda_nome = "\u{200B}".into();
        let convite = host.convidar(T0, 600, Vec::new()).expect("convite");
        assert_eq!(convite.banda_nome, "Banda");
    }

    #[test]
    fn remover_apaga_de_fato_a_chave_do_par() {
        let mut host = com_dois_musicos();
        let k_a = host.chaves[&A].clone();
        // antes: o host sela para A e abre o que A manda
        assert!(host.selar_para(&A, b"x").is_ok());
        assert_eq!(
            host.abrir(&selar_como(&host, &k_a, &A, b"ack"))
                .unwrap()
                .membro,
            A
        );

        host.remover(&A).unwrap();
        assert!(
            !host.chaves.contains_key(&A),
            "a chave do par continua guardada"
        );
        assert!(!host.emissores.contains_key(&A));
        assert!(!host.receptores.contains_key(&A));
        // depois: o host não sela mais para A e não aceita mais o que A manda, mesmo com a chave
        assert_eq!(host.selar_para(&A, b"x").err(), Some(Erro::NaoEMembro));
        assert_eq!(
            host.abrir(&selar_como(&host, &k_a, &A, b"ack")).err(),
            Some(ErroDaSessao::Desconhecido)
        );
    }

    #[test]
    fn remover_um_nao_mexe_na_chave_dos_outros() {
        let mut host = com_dois_musicos();
        let k_b = host.chaves[&B].clone();
        let dg = host.selar_para(&B, b"antes").unwrap();
        host.remover(&A).unwrap();
        // B continua com a mesma chave: o que ele tinha abre, e o que ele manda é aceito
        assert_eq!(host.chaves[&B].expor(), k_b.expor());
        let mut b_ouve = Receptor::novo(host.banda.id(), &k_b, host.aparelho.publica());
        assert!(b_ouve.abrir(&dg).is_ok());
        assert!(
            b_ouve
                .abrir(&host.selar_para(&B, b"depois").unwrap())
                .is_ok()
        );
        assert_eq!(
            host.abrir(&selar_como(&host, &k_b, &B, b"ack"))
                .unwrap()
                .membro,
            B
        );
    }

    #[test]
    fn um_membro_nao_se_passa_por_outro_diante_do_host() {
        // A-1 da auditoria, fechado pela emenda 1: A tem a chave do par dele e finge ser B. O
        // host procura B na lista e decifra com a chave do par B: não abre.
        let mut host = com_dois_musicos();
        let k_a = host.chaves[&A].clone();
        assert_eq!(
            host.abrir(&selar_como(&host, &k_a, &B, b"ack de B")).err(),
            Some(ErroDaSessao::NaoDecifra)
        );
        // finge ser o host (reflexão): o host não é um membro, então não há chave para tentar
        let host_publica = *host.aparelho.publica();
        assert_eq!(
            host.abrir(&selar_como(&host, &k_a, &host_publica, b"eco"))
                .err(),
            Some(ErroDaSessao::Desconhecido)
        );
        // sendo A de verdade, abre
        assert_eq!(
            host.abrir(&selar_como(&host, &k_a, &A, b"ack"))
                .unwrap()
                .membro,
            A
        );
    }

    #[test]
    fn o_host_nao_abre_o_que_e_de_outra_banda_nem_lixo() {
        let mut host = com_dois_musicos();
        let k_a = host.chaves[&A].clone();
        let mut outra = Cifra::nova([0xEE; 16], &k_a, &A).unwrap();
        assert_eq!(
            host.abrir(&outra.selar(b"x").unwrap()).err(),
            Some(ErroDaSessao::OutraBanda)
        );
        assert_eq!(host.abrir(&[1, 2, 3]).err(), Some(ErroDaSessao::Curto));
        // o mesmo datagrama aberto duas vezes: a janela do par recusa a segunda
        let dg = selar_como(&host, &k_a, &A, b"ack");
        assert!(host.abrir(&dg).is_ok());
        assert_eq!(host.abrir(&dg).err(), Some(ErroDaSessao::Repetido));
    }

    #[test]
    fn selar_para_quem_nao_e_membro_e_recusado() {
        let mut host = com_dois_musicos();
        assert_eq!(
            host.selar_para(&[9; 32], b"x").err(),
            Some(Erro::NaoEMembro)
        );
        let propria = *host.aparelho.publica();
        assert_eq!(
            host.selar_para(&propria, b"x").err(),
            Some(Erro::NaoEMembro)
        );
    }

    #[test]
    fn contador_esgotado_recusa_sem_mudar_nada() {
        // remover: a versão no teto não pode embrulhar para 0 nem deixar o membro sem a chave
        let mut host = com_dois_musicos();
        host.versao = u32::MAX;
        assert!(matches!(host.remover(&A), Err(Erro::Limite(_))));
        assert_eq!(host.membros.len(), 3, "o membro continua na lista");
        assert!(host.chaves.contains_key(&A), "e continua com a chave");
        assert_eq!(host.versao, u32::MAX);

        // aprovar: a versão no teto recusa e o pedido continua à espera
        let mut host = com_dois_musicos();
        let mut p = crate::musico::Musico::iniciar(
            &host.convidar(T0, 60, vec![]).unwrap(),
            &crate::identidade::ChaveDoAparelho::gerar().unwrap(),
            "Novo",
            T0,
        )
        .unwrap();
        let (cx, msg2) = host.receber_mensagem1(&p.1, T0).unwrap();
        let (msg3, _) = p.0.receber_mensagem2(&msg2).unwrap();
        let Efeito::Pedido(pedido) = host.receber_mensagem3(cx, &msg3, T0).unwrap() else {
            panic!()
        };
        host.versao = u32::MAX;
        assert!(matches!(host.aprovar(pedido.id, T0), Err(Erro::Limite(_))));
        assert_eq!(host.membros.len(), 3);
        assert_eq!(host.chaves.len(), 2, "nenhuma chave nova foi guardada");
        assert_eq!(host.pedidos(T0).len(), 1);
    }

    #[test]
    fn o_estado_reaberto_guarda_as_chaves_e_nao_tem_convite_nem_pedidos() {
        let mut host = com_dois_musicos();
        host.remover(&A).unwrap(); // o que o cofre guarda não é o estado de fábrica
        host.convidar(T0, 60, vec![]).unwrap();
        assert!(host.convite_ativo(T0));
        let mut reaberto = Host::decodificar(&host.codificar().unwrap()).unwrap();
        assert!(!reaberto.convite_ativo(T0), "o convite é volátil");
        assert_eq!(reaberto.membros, host.membros);
        assert_eq!(reaberto.versao, host.versao);
        assert_eq!(reaberto.chaves.len(), 1);
        assert_eq!(reaberto.chaves[&B].expor(), host.chaves[&B].expor());
        // e o host reaberto ainda conversa com o membro que ficou
        let k_b = host.chaves[&B].clone();
        let mut b_ouve = Receptor::novo(host.banda.id(), &k_b, host.aparelho.publica());
        assert!(
            b_ouve
                .abrir(&reaberto.selar_para(&B, b"voltei").unwrap())
                .is_ok()
        );
        assert_eq!(
            reaberto
                .abrir(&selar_como(&host, &k_b, &B, b"ack"))
                .unwrap()
                .membro,
            B
        );
    }

    /// O estado de `com_dois_musicos` com as chaves dos pares conhecidas, para fabricar estados
    /// inválidos sem depender da posição de cada campo.
    fn estado_fabricado() -> (Host, Vec<u8>) {
        let mut host = com_dois_musicos();
        host.chaves.insert(A, Segredo::novo([0x5A; 32]));
        host.chaves.insert(B, Segredo::novo([0x5B; 32]));
        let bytes = host.codificar().unwrap();
        (host, bytes)
    }

    fn posicao(bytes: &[u8], agulha: &[u8]) -> usize {
        bytes
            .windows(agulha.len())
            .position(|w| w == agulha)
            .expect("o trecho tem de estar no estado")
    }

    #[test]
    fn o_estado_com_capacidade_que_nao_existe_e_recusado() {
        let (_, mut bytes) = estado_fabricado();
        // o byte logo depois da chave do par de A são as capacidades dele
        let i = posicao(&bytes, &[0x5A; 32]) + 32;
        assert_eq!(bytes[i], 0);
        assert!(Host::decodificar(&bytes).is_ok());
        for ruim in [16u8, 0x80, 0xFF] {
            bytes[i] = ruim;
            assert!(Host::decodificar(&bytes).is_err(), "bits {ruim:#x}");
        }
        bytes[i] = Capacidades::TUDO.bits();
        let h = Host::decodificar(&bytes).unwrap();
        assert_eq!(h.capacidades_de(&A), Capacidades::TUDO);
        assert_eq!(h.capacidades_de(&B), Capacidades::NENHUMA);
    }

    #[test]
    fn condutor_e_sucessor_invalidos_no_estado_sao_recusados() {
        let (host, bytes) = estado_fabricado();
        assert_eq!(
            &bytes[bytes.len() - 3..],
            &[0, 0, 0],
            "sem condutor, sem sucessor e sem suplente"
        );
        let corpo = bytes[..bytes.len() - 3].to_vec();
        let com = |corpo: &[u8],
                   condutor: Option<[u8; 32]>,
                   sucessor: Option<[u8; 32]>,
                   suplente: Option<[u8; 32]>| {
            let mut v = corpo.to_vec();
            for o in [condutor, sucessor, suplente] {
                match o {
                    None => v.push(0),
                    Some(k) => {
                        v.push(1);
                        v.extend_from_slice(&k);
                    }
                }
            }
            v
        };
        let ancora = *host.aparelho.publica();

        // sanidade do instrumento: um sucessor que é músico da lista passa
        let h = Host::decodificar(&com(&corpo, None, Some(A), None)).unwrap();
        assert_eq!(h.sucessor(), Some(A));
        // sucessor: a âncora, ou alguém que não é da lista
        assert!(Host::decodificar(&com(&corpo, None, Some(ancora), None)).is_err());
        assert!(Host::decodificar(&com(&corpo, None, Some([9; 32]), None)).is_err());
        // suplente: dois substitutos válidos passam; repetido ou estranho não
        let h = Host::decodificar(&com(&corpo, None, Some(A), Some(B))).unwrap();
        assert_eq!(h.sucessores(), vec![A, B]);
        assert!(Host::decodificar(&com(&corpo, None, Some(A), Some(A))).is_err());
        assert!(Host::decodificar(&com(&corpo, None, Some(A), Some(ancora))).is_err());
        assert!(Host::decodificar(&com(&corpo, None, Some(A), Some([9; 32]))).is_err());
        // condutor sem a capacidade de conduzir, a âncora ou um desconhecido
        assert!(Host::decodificar(&com(&corpo, Some(A), None, None)).is_err());
        assert!(Host::decodificar(&com(&corpo, Some(ancora), None, None)).is_err());
        assert!(Host::decodificar(&com(&corpo, Some([9; 32]), None, None)).is_err());
        // com a capacidade, o condutor passa
        let mut com_capacidade = corpo.clone();
        let i = posicao(&com_capacidade, &[0x5A; 32]) + 32;
        com_capacidade[i] = Capacidades::CONDUZIR.bits();
        let h = Host::decodificar(&com(&com_capacidade, Some(A), None, None)).unwrap();
        assert_eq!(h.condutor(), Some(A));
        // marcador de opcional que não é 0 nem 1
        let mut m = corpo.clone();
        m.extend_from_slice(&[2, 0, 0]);
        assert!(Host::decodificar(&m).is_err());
    }

    #[test]
    fn a_geracao_do_estado_vai_e_volta_e_zero_e_recusado() {
        let (host, bytes) = estado_fabricado();
        // versão do estado (1) + aparelho (2 + n) + semente (32) + nome (2 + 5) + versão da lista (4)
        let i = 1 + 2 + host.aparelho.codificar().len() + 32 + 2 + "Banda".len() + 4;
        assert_eq!(
            &bytes[i..i + 4],
            &1u32.to_be_bytes(),
            "a geração 1 está onde se espera"
        );
        let mut sete = bytes.clone();
        sete[i..i + 4].copy_from_slice(&7u32.to_be_bytes());
        assert_eq!(Host::decodificar(&sete).unwrap().geracao(), 7);
        let mut zero = bytes.clone();
        zero[i..i + 4].copy_from_slice(&0u32.to_be_bytes());
        assert!(Host::decodificar(&zero).is_err());
    }

    #[test]
    fn estado_de_96_membros_cabe_na_copia_e_na_credencial() {
        let mut host = Host::novo("Coral", "Regente", T0).unwrap();
        for n in 1..MEMBROS_MAX as u8 {
            let chave = [n; 32];
            host.membros.push(Membro {
                chave,
                nome: "x".repeat(NOME_DO_APARELHO_MAX),
                papel: Papel::Musico,
                desde: T0,
            });
            host.chaves.insert(chave, Segredo::aleatorio().unwrap());
        }
        assert_eq!(host.membros.len(), MEMBROS_MAX);
        let t0 = std::time::Instant::now();
        let bytes = host.codificar().unwrap();
        let tempo_estado = t0.elapsed();
        let t1 = std::time::Instant::now();
        let lido = Host::decodificar(&bytes).unwrap();
        let tempo_leitura = t1.elapsed();
        println!(
            "estado de {MEMBROS_MAX} membros: {} bytes; codificar {:?}, ler {:?}",
            bytes.len(),
            tempo_estado,
            tempo_leitura
        );
        assert!(
            bytes.len() <= crate::autoridade::COPIA_MAX,
            "estado de {MEMBROS_MAX} membros: {} bytes (cópia máxima {})",
            bytes.len(),
            crate::autoridade::COPIA_MAX
        );
        let t2 = std::time::Instant::now();
        let cred = host.credencial().unwrap().codificar().unwrap();
        let tempo_cred = t2.elapsed();
        let t3 = std::time::Instant::now();
        let _ = Credencial::decodificar(&cred).unwrap();
        let tempo_verifica = t3.elapsed();
        println!(
            "credencial de {MEMBROS_MAX} membros: {} bytes; assinar {:?}, ler+verificar {:?}",
            cred.len(),
            tempo_cred,
            tempo_verifica
        );
        assert!(
            cred.len() <= 16 * 1024,
            "credencial de {MEMBROS_MAX} membros: {} bytes",
            cred.len()
        );
        assert_eq!(lido.membros.len(), MEMBROS_MAX);
        assert_eq!(lido.banda_id(), host.banda_id());
    }

    #[test]
    fn o_estado_do_host_com_host_trocado_ou_sem_chave_e_recusado() {
        let host = com_dois_musicos();
        let mut bytes = host.codificar().unwrap();
        // a chave pública do aparelho (logo após a versão, o tamanho e a privada) deixa de bater
        // com a do membro host
        let pos = 1 + 2 + 1 + 32 + 5;
        bytes[pos] ^= 1;
        assert!(Host::decodificar(&bytes).is_err());
        // estado cortado no meio das chaves dos pares
        let inteiro = host.codificar().unwrap();
        assert!(Host::decodificar(&inteiro[..inteiro.len() - 5]).is_err());
        // membro sem chave guardada não se codifica
        let mut sem = com_dois_musicos();
        sem.chaves.remove(&B);
        assert!(sem.codificar().is_err());
    }
}
