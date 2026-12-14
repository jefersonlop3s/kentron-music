//! O host: o aparelho do líder, que cria a banda, gera o convite, aprova e remove
//! (ADR-0037, decisões 1, 3, 4, 5 e 6).
//!
//! O estado **durável** (chaves, membros e a chave de cada par) sai de [`Host::codificar`] para o cofre do
//! sistema. O estado **volátil** (convite ativo, handshakes em andamento, pedidos pendentes) nunca
//! é gravado: reabrir o app encerra o convite e os pedidos, e quem estava pedindo escaneia de novo.

use std::collections::{HashMap, VecDeque};

use snow::{Builder, HandshakeState, TransportState};

use crate::{
    banda::{Credencial, MEMBROS_MAX, Membro, NOME_DO_APARELHO_MAX, Papel},
    codec::{Escritor, Leitor, aleatorio, iguais, nome_valido},
    convite::{Convite, NOME_DA_BANDA_MAX, Rota},
    erro::Erro,
    identidade::{ChaveDaBanda, ChaveDoAparelho, Segredo, id_do_aparelho, parametros},
    protocolo::{Entrega, Intencao, MENSAGEM_MAX, RespostaDoHost, codigo4, prologo},
    sessao::{Aberto, Cifra, ErroDaSessao, Receptor, origem_do},
};

/// Validade do convite se o líder não escolher (P1): 10 minutos.
pub const VALIDADE_PADRAO: u64 = 600;
/// A maior validade que o líder pode escolher (P1): 24 horas.
pub const VALIDADE_MAXIMA: u64 = 86_400;
/// Pedidos pendentes (e handshakes de ingresso em curso) ao mesmo tempo.
pub const PENDENTES_MAX: usize = 8;
/// Quantos ingressos um convite aceita iniciar, no total.
pub const TENTATIVAS_MAX: u32 = 64;
/// Handshakes em curso ao mesmo tempo, de qualquer tipo.
pub const ANDAMENTO_MAX: usize = 16;
/// Quanto o músico tem para mandar a mensagem 3 depois de receber a 2.
pub const VALIDADE_DO_HANDSHAKE: u64 = 60;
/// Quanto um pedido pendente espera o líder decidir.
pub const VALIDADE_DO_PEDIDO: u64 = 600;
/// Quantas chaves efêmeras recentes o host lembra para recusar repetição da mensagem 1.
const EFEMERAS_LEMBRADAS: usize = 512;

/// A 2 tirou a época e a chave de grupo e passou a guardar a chave de cada par (emenda 1).
const VERSAO_DO_ESTADO: u8 = 2;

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
        let chave = self.chaves.get(membro).ok_or(Erro::NaoEMembro)?;
        if !self.emissores.contains_key(membro) {
            let cifra = Cifra::nova(self.banda.id(), chave, self.aparelho.publica())?;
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
            banda_nome: self.banda_nome.clone(),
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
        let intencao = Intencao::decodificar(&lido[..n])?;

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
                let resposta = if self.membros.iter().any(|m| m.chave == chave) {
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
        let resposta = RespostaDoHost::Aprovado(self.entrega(&chave)?);
        selar(&mut p.transporte, &resposta)
    }

    /// Recusa: **nada é gravado**; o músico recebe a recusa e o pedido some.
    pub fn recusar(&mut self, pedido: u64, agora: u64) -> Result<Vec<u8>, Erro> {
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
        self.membros.remove(ix);
        self.pendentes.retain(|p| &p.chave != chave);
        self.chaves.remove(chave);
        self.emissores.remove(chave);
        self.receptores.remove(chave);
        self.versao = versao;
        Ok(())
    }

    fn entrega(&self, membro: &[u8; 32]) -> Result<Entrega, Erro> {
        Ok(Entrega {
            chave: self.chaves.get(membro).ok_or(Erro::NaoEMembro)?.clone(),
            credencial: self.credencial()?.codificar()?,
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
            }
        }
        Ok(e.fim())
    }

    pub fn decodificar(bytes: &[u8]) -> Result<Self, Erro> {
        let ruim = |_| Erro::EstadoInvalido("estado do host cortado");
        let mut l = Leitor::novo(bytes);
        if l.u8().map_err(ruim)? != VERSAO_DO_ESTADO {
            return Err(Erro::EstadoInvalido("versão do estado do host"));
        }
        let aparelho = ChaveDoAparelho::decodificar(l.bytes().map_err(ruim)?)?;
        let banda = ChaveDaBanda::da_semente(Segredo::novo(l.fixo::<32>().map_err(ruim)?));
        let banda_nome = nome_valido(&l.texto().map_err(ruim)?, NOME_DA_BANDA_MAX)
            .map_err(|_| Erro::EstadoInvalido("nome da banda"))?;
        let versao = l.u32().map_err(ruim)?;
        let n = usize::from(l.u8().map_err(ruim)?);
        if n == 0 || n > MEMBROS_MAX {
            return Err(Erro::EstadoInvalido("quantidade de membros"));
        }
        let mut membros = Vec::with_capacity(n);
        let mut chaves = HashMap::new();
        for _ in 0..n {
            let chave = l.fixo::<32>().map_err(ruim)?;
            let desde = l.u64().map_err(ruim)?;
            let papel = match l.u8().map_err(ruim)? {
                1 => Papel::Host,
                2 => Papel::Musico,
                _ => return Err(Erro::EstadoInvalido("papel")),
            };
            let nome = nome_valido(&l.texto().map_err(ruim)?, NOME_DO_APARELHO_MAX)
                .map_err(|_| Erro::EstadoInvalido("nome de membro"))?;
            if papel == Papel::Musico {
                chaves.insert(chave, Segredo::novo(l.fixo::<32>().map_err(ruim)?));
            }
            membros.push(Membro {
                chave,
                nome,
                papel,
                desde,
            });
        }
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
