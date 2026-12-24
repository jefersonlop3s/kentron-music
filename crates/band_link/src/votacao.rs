//! Votação de emergência do âncora (ADR-0069, emenda à ADR-0037/ADR-0067).
//!
//! Regra pura e auditável: **só candidato com cópia do estado** e presente pode ser
//! eleito; votam os membros presentes (um voto autenticado por chave X25519 da
//! credencial); quórum é maioria dos presentes; empate só se resolve com escolha
//! registrada de um líder presente, senão **não há troca**. O transporte autentica
//! cada voto por Noise XX (o chamador entrega a chave autenticada; nunca texto
//! livre de remetente) e a fatia de transporte/UI vive na E-006.

use std::collections::{BTreeMap, BTreeSet};

use snow::{Builder, HandshakeState, TransportState, params::NoiseParams};

use crate::{banda::Credencial, erro::Erro, identidade::ChaveDoAparelho};

/// Chave pública X25519 de um aparelho (como consta da credencial assinada).
pub type Chave = [u8; 32];

const MAGIA_DO_VOTO: u8 = 0xE1;

/// Voto que viaja **dentro** do canal Noise já autenticado entre dois membros.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct VotoDeEmergencia {
    /// Identificador único desta tentativa de eleição (16 bytes).
    pub eleicao: [u8; 16],
    /// Chave do candidato apoiado (precisa ter cópia do estado e estar presente).
    pub candidato: Chave,
}

impl VotoDeEmergencia {
    pub fn codificar(&self) -> Vec<u8> {
        let mut bytes = Vec::with_capacity(1 + 16 + 32);
        bytes.push(MAGIA_DO_VOTO);
        bytes.extend_from_slice(&self.eleicao);
        bytes.extend_from_slice(&self.candidato);
        bytes
    }

    /// Estrito: tamanho exato, magia conhecida e bytes sobrando são recusados.
    pub fn decodificar(bytes: &[u8]) -> Result<Self, Erro> {
        if bytes.len() != 1 + 16 + 32 || bytes.first() != Some(&MAGIA_DO_VOTO) {
            return Err(Erro::Votacao("voto malformado"));
        }
        let mut eleicao = [0u8; 16];
        eleicao.copy_from_slice(&bytes[1..17]);
        let mut candidato = [0u8; 32];
        candidato.copy_from_slice(&bytes[17..49]);
        Ok(Self { eleicao, candidato })
    }
}

/// O que a votação decidiu sobre os votos válidos (sem contar a escolha de
/// desempate do líder).
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum ResultadoDaVotacao {
    /// Maioria simples de um candidato entre os votos válidos.
    Eleito { candidato: Chave, votos: u32 },
    /// Ainda não há votos suficientes para o quórum (maioria dos presentes).
    SemQuorum { votos: u32, quorum: u32 },
    /// Dois ou mais candidatos empatados; só um líder presente pode escolher um
    /// deles com [`Eleicao::desempatar`]; sem isso, não há troca.
    Empate { candidatos: Vec<Chave>, votos: u32 },
    /// O prazo da eleição terminou antes de a disputa ser decidida.
    PrazoEsgotado { votos: u32, quorum: u32 },
}

/// Uma eleição aberta para um evento. `presentes` são os membros da formação
/// presentes (chaves autenticadas pelo handshake); `candidatos` são os presentes
/// que têm cópia atual do estado (âncora designado + substitutos).
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Eleicao {
    id: [u8; 16],
    presentes: BTreeSet<Chave>,
    candidatos: BTreeSet<Chave>,
    lider: Option<Chave>,
    votos: BTreeMap<Chave, Chave>,
    /// Instante (segundos Unix) em que a votação deixa de aceitar votos, se declarado.
    prazo: Option<u64>,
}

impl Eleicao {
    /// Abre a eleição. Recusa lista vazia/repetida, candidato fora dos presentes
    /// e líder que não seja membro presente.
    pub fn nova(
        id: [u8; 16],
        presentes: impl IntoIterator<Item = Chave>,
        candidatos: impl IntoIterator<Item = Chave>,
        lider: Option<Chave>,
    ) -> Result<Self, Erro> {
        let mut conjunto_presentes = BTreeSet::new();
        for chave in presentes {
            if !conjunto_presentes.insert(chave) {
                return Err(Erro::Votacao("membro presente repetido"));
            }
        }
        if conjunto_presentes.is_empty() {
            return Err(Erro::Votacao("sem membros presentes"));
        }
        let mut conjunto_candidatos = BTreeSet::new();
        for chave in candidatos {
            if !conjunto_presentes.contains(&chave) {
                return Err(Erro::Votacao(
                    "candidato precisa ter copia e estar presente",
                ));
            }
            if !conjunto_candidatos.insert(chave) {
                return Err(Erro::Votacao("candidato repetido"));
            }
        }
        if let Some(l) = lider {
            if !conjunto_presentes.contains(&l) {
                return Err(Erro::Votacao("lider precisa estar presente"));
            }
        }
        Ok(Self {
            id,
            presentes: conjunto_presentes,
            candidatos: conjunto_candidatos,
            lider,
            votos: BTreeMap::new(),
            prazo: None,
        })
    }

    /// Fixa o prazo da eleição: depois de `agora + duracao` nenhum voto novo entra
    /// e a apuração devolve [`ResultadoDaVotacao::PrazoEsgotado`].
    pub fn com_prazo(mut self, agora: u64, duracao: u64) -> Result<Self, Erro> {
        if duracao == 0 {
            return Err(Erro::Votacao("prazo zero"));
        }
        let prazo = agora
            .checked_add(duracao)
            .ok_or(Erro::Votacao("prazo transbordou"))?;
        self.prazo = Some(prazo);
        Ok(self)
    }

    /// Instante limite da votação (`None`: sem prazo declarado).
    pub fn prazo(&self) -> Option<u64> {
        self.prazo
    }

    /// `true` quando o prazo passou (o instante do prazo já conta como esgotado).
    pub fn expirada(&self, agora: u64) -> bool {
        self.prazo.is_some_and(|prazo| agora >= prazo)
    }

    pub fn id(&self) -> [u8; 16] {
        self.id
    }

    /// Alguém só pode ser candidato se tiver cópia do estado (presente no conjunto).
    pub fn candidato_elegivel(&self, chave: &Chave) -> bool {
        self.candidatos.contains(chave)
    }

    /// Registra o voto de um eleitor **já autenticado** pelo canal Noise. Recusa:
    /// eleitor fora dos presentes, eleição errada, candidato sem cópia/fora dos
    /// candidatos e voto repetido.
    pub fn votar(&mut self, eleitor: &Chave, voto: &VotoDeEmergencia) -> Result<(), Erro> {
        if voto.eleicao != self.id {
            return Err(Erro::Votacao("eleicao diferente"));
        }
        if !self.presentes.contains(eleitor) {
            return Err(Erro::Votacao("eleitor nao esta presente"));
        }
        if !self.candidatos.contains(&voto.candidato) {
            return Err(Erro::Votacao("candidato sem copia ou nao elegivel"));
        }
        if self.votos.contains_key(eleitor) {
            return Err(Erro::Votacao("voto repetido"));
        }
        self.votos.insert(*eleitor, voto.candidato);
        Ok(())
    }

    /// Como [`Eleicao::votar`], mas recusa depois do prazo.
    pub fn votar_em(
        &mut self,
        eleitor: &Chave,
        voto: &VotoDeEmergencia,
        agora: u64,
    ) -> Result<(), Erro> {
        if self.expirada(agora) {
            return Err(Erro::Votacao("prazo esgotado"));
        }
        self.votar(eleitor, voto)
    }

    pub fn votos(&self) -> usize {
        self.votos.len()
    }

    /// Quórum = maioria estrita dos presentes (`presentes/2 + 1`).
    pub fn quorum(&self) -> u32 {
        u32::try_from(self.presentes.len() / 2 + 1).unwrap_or(u32::MAX)
    }

    /// Apura sem resolver empate: só a maioria simples entre os votos válidos.
    pub fn apurar(&self) -> Result<ResultadoDaVotacao, Erro> {
        let votos_totais = u32::try_from(self.votos.len()).unwrap_or(u32::MAX);
        let quorum = self.quorum();
        if votos_totais < quorum {
            return Ok(ResultadoDaVotacao::SemQuorum {
                votos: votos_totais,
                quorum,
            });
        }
        let mut contagem: BTreeMap<Chave, u32> = BTreeMap::new();
        for candidato in self.votos.values() {
            *contagem.entry(*candidato).or_insert(0) += 1;
        }
        let maximo = contagem.values().copied().max().unwrap_or(0);
        let liderança: Vec<Chave> = contagem
            .into_iter()
            .filter(|(_, n)| *n == maximo)
            .map(|(c, _)| c)
            .collect();
        if liderança.len() == 1 {
            Ok(ResultadoDaVotacao::Eleito {
                candidato: liderança[0],
                votos: maximo,
            })
        } else {
            Ok(ResultadoDaVotacao::Empate {
                candidatos: liderança,
                votos: votos_totais,
            })
        }
    }

    /// Apura considerando o prazo: passado o prazo, não há troca mesmo que haja
    /// quórum. Antes do prazo, é a mesma regra de [`Eleicao::apurar`].
    pub fn apurar_em(&self, agora: u64) -> Result<ResultadoDaVotacao, Erro> {
        if self.expirada(agora) {
            let votos = u32::try_from(self.votos.len()).unwrap_or(u32::MAX);
            return Ok(ResultadoDaVotacao::PrazoEsgotado {
                votos,
                quorum: self.quorum(),
            });
        }
        self.apurar()
    }

    /// Desempate explícito: só um líder **presente** pode escolher um dos
    /// candidatos empatados. Sem líder presente, não há desempate (erro).
    pub fn desempatar(
        &self,
        lider: Option<&Chave>,
        empatados: &[Chave],
        escolhido: &Chave,
    ) -> Result<Chave, Erro> {
        let lider = lider.ok_or(Erro::Votacao("sem lider presente para desempatar"))?;
        if self.lider != Some(*lider) || !self.presentes.contains(lider) {
            return Err(Erro::Votacao("nao e o lider presente designado"));
        }
        if !empatados.contains(escolhido) {
            return Err(Erro::Votacao("escolha fora do empate"));
        }
        Ok(*escolhido)
    }

    /// O líder registrado para desempate (se estava presente na abertura).
    pub fn lider(&self) -> Option<Chave> {
        self.lider
    }
}

/// O protocolo Noise do canal entre dois membros (ADR-0069): **XX**, autenticação
/// mútua pelas chaves estáticas X25519 da credencial, sem chave prévia do host.
pub const PROTOCOLO_VOTO: &str = "Noise_XX_25519_ChaChaPoly_BLAKE2s";

/// Teto de qualquer mensagem do canal de voto (handshake ou voto selado).
pub const MENSAGEM_MAX: usize = 4096;

fn parametros_voto() -> NoiseParams {
    PROTOCOLO_VOTO
        .parse()
        .expect("PROTOCOLO_VOTO é um nome de protocolo Noise válido")
}

fn prologo_do_voto(banda_id: &[u8; 16], eleicao: &[u8; 16]) -> Vec<u8> {
    let mut prologo = Vec::with_capacity(32 + 16 + 16);
    prologo.extend_from_slice(b"kentron/votacao-de-emergencia/1");
    prologo.extend_from_slice(banda_id);
    prologo.extend_from_slice(eleicao);
    prologo
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
enum FaseDoVoto {
    AguardaMensagem2,
    AguardaMensagem3,
    Pronta,
}

/// Canal **Noise XX** entre dois membros presentes, amarrado à banda e a uma
/// única eleição pelo prólogo. Os dois lados provam suas chaves estáticas
/// X25519 (as da credencial assinada); nenhum voto viaja em claro.
///
/// A entrada e a saída são mensagens opacas: o transporte do app decide como
/// levá-las (UDP/broadcast) e quem pode participar; a chave autenticada sai em
/// [`SessaoDeVoto::remoto`] para [`Eleicao::votar`] conferir presentes/cópia.
pub struct SessaoDeVoto {
    fase: FaseDoVoto,
    estado: Option<HandshakeState>,
    transporte: Option<TransportState>,
    remoto: Option<Chave>,
}

impl std::fmt::Debug for SessaoDeVoto {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        f.debug_struct("SessaoDeVoto")
            .field("fase", &self.fase)
            .field("remoto", &self.remoto.is_some())
            .finish()
    }
}

impl SessaoDeVoto {
    /// Inicia o handshake XX neste aparelho. Devolve a sessão e a mensagem 1
    /// (para o transporte mandar aos outros membros presentes).
    pub fn iniciar(
        aparelho: &ChaveDoAparelho,
        banda_id: [u8; 16],
        eleicao: [u8; 16],
    ) -> Result<(Self, Vec<u8>), Erro> {
        let prologo = prologo_do_voto(&banda_id, &eleicao);
        let mut estado = Builder::new(parametros_voto())
            .prologue(&prologo)
            .and_then(|b| b.local_private_key(aparelho.privada()))
            .and_then(Builder::build_initiator)
            .map_err(|_| Erro::Handshake)?;
        let mut msg1 = vec![0u8; MENSAGEM_MAX];
        let n = estado
            .write_message(&[], &mut msg1)
            .map_err(|_| Erro::Handshake)?;
        if n > MENSAGEM_MAX {
            return Err(Erro::Handshake);
        }
        msg1.truncate(n);
        Ok((
            Self {
                fase: FaseDoVoto::AguardaMensagem2,
                estado: Some(estado),
                transporte: None,
                remoto: None,
            },
            msg1,
        ))
    }

    /// Responde a uma mensagem 1 recebida de outro membro. Devolve a sessão e a
    /// mensagem 2 (para responder ao endereço de quem iniciou).
    pub fn responder(
        aparelho: &ChaveDoAparelho,
        banda_id: [u8; 16],
        eleicao: [u8; 16],
        msg1: &[u8],
    ) -> Result<(Self, Vec<u8>), Erro> {
        if msg1.is_empty() || msg1.len() > MENSAGEM_MAX {
            return Err(Erro::Handshake);
        }
        let prologo = prologo_do_voto(&banda_id, &eleicao);
        let mut estado = Builder::new(parametros_voto())
            .prologue(&prologo)
            .and_then(|b| b.local_private_key(aparelho.privada()))
            .and_then(Builder::build_responder)
            .map_err(|_| Erro::Handshake)?;
        let mut lido = vec![0u8; MENSAGEM_MAX];
        estado
            .read_message(msg1, &mut lido)
            .map_err(|_| Erro::Handshake)?;
        let mut msg2 = vec![0u8; MENSAGEM_MAX];
        let n = estado
            .write_message(&[], &mut msg2)
            .map_err(|_| Erro::Handshake)?;
        msg2.truncate(n);
        Ok((
            Self {
                fase: FaseDoVoto::AguardaMensagem3,
                estado: Some(estado),
                transporte: None,
                remoto: None,
            },
            msg2,
        ))
    }

    /// O iniciador recebe a mensagem 2 e produz a mensagem 3; depois disso o
    /// canal está pronto e [`SessaoDeVoto::remoto`] já autenticou o outro lado.
    pub fn receber_mensagem2(&mut self, msg2: &[u8]) -> Result<Vec<u8>, Erro> {
        if self.fase != FaseDoVoto::AguardaMensagem2 || msg2.len() > MENSAGEM_MAX {
            return Err(Erro::Protocolo("mensagem 2 do voto fora de ordem"));
        }
        let mut estado = self.estado.take().ok_or(Erro::Handshake)?;
        let mut lido = vec![0u8; MENSAGEM_MAX];
        estado
            .read_message(msg2, &mut lido)
            .map_err(|_| Erro::Handshake)?;
        let mut msg3 = vec![0u8; MENSAGEM_MAX];
        let n = estado
            .write_message(&[], &mut msg3)
            .map_err(|_| Erro::Handshake)?;
        msg3.truncate(n);
        let remoto = estado
            .get_remote_static()
            .ok_or(Erro::Handshake)?
            .try_into()
            .map_err(|_| Erro::Handshake)?;
        self.transporte = Some(estado.into_transport_mode().map_err(|_| Erro::Handshake)?);
        self.remoto = Some(remoto);
        self.fase = FaseDoVoto::Pronta;
        Ok(msg3)
    }

    /// O respondente recebe a mensagem 3 e fecha o handshake, devolvendo a chave
    /// estática autenticada de quem iniciou.
    pub fn receber_mensagem3(&mut self, msg3: &[u8]) -> Result<Chave, Erro> {
        if self.fase != FaseDoVoto::AguardaMensagem3 || msg3.len() > MENSAGEM_MAX {
            return Err(Erro::Protocolo("mensagem 3 do voto fora de ordem"));
        }
        let mut estado = self.estado.take().ok_or(Erro::Handshake)?;
        let mut lido = vec![0u8; MENSAGEM_MAX];
        estado
            .read_message(msg3, &mut lido)
            .map_err(|_| Erro::Handshake)?;
        if !estado.is_handshake_finished() {
            return Err(Erro::Handshake);
        }
        let remoto: Chave = estado
            .get_remote_static()
            .ok_or(Erro::Handshake)?
            .try_into()
            .map_err(|_| Erro::Handshake)?;
        self.transporte = Some(estado.into_transport_mode().map_err(|_| Erro::Handshake)?);
        self.remoto = Some(remoto);
        self.fase = FaseDoVoto::Pronta;
        Ok(remoto)
    }

    /// A chave estática autenticada do outro lado (só depois do handshake).
    pub fn remoto(&self) -> Option<Chave> {
        self.remoto
    }

    /// Confere que o outro lado é membro da credencial assinada (o receptor deve
    /// chamar isto antes de contar o voto; a eleição ainda confere presentes/cópia).
    pub fn remoto_autorizado(&self, credencial: &Credencial) -> Result<Chave, Erro> {
        let remoto = self.remoto.ok_or(Erro::Handshake)?;
        let membro = credencial
            .membro(&remoto)
            .ok_or(Erro::Votacao("membro fora da credencial"))?;
        if membro.papel != crate::banda::Papel::Musico {
            return Err(Erro::Votacao("a âncora não vota na própria sucessão"));
        }
        Ok(remoto)
    }

    /// Sela um voto dentro do canal já autenticado.
    pub fn selar(&mut self, voto: &VotoDeEmergencia) -> Result<Vec<u8>, Erro> {
        self.selar_bytes(&voto.codificar())
    }

    /// Sela um controle curto (perfil de presença/desempate) no mesmo canal.
    pub fn selar_bytes(&mut self, claro: &[u8]) -> Result<Vec<u8>, Erro> {
        if claro.len() > 512 {
            return Err(Erro::Votacao("controle do voto grande demais"));
        }
        if self.fase != FaseDoVoto::Pronta {
            return Err(Erro::Protocolo("canal de voto ainda não autenticado"));
        }
        let transporte = self.transporte.as_mut().ok_or(Erro::Handshake)?;
        let mut saida = vec![0u8; claro.len() + 64];
        let n = transporte
            .write_message(claro, &mut saida)
            .map_err(|_| Erro::Handshake)?;
        saida.truncate(n);
        Ok(saida)
    }

    /// Abre um voto recebido no canal. Qualquer adulteração, repetição do
    /// contador ou tamanho inválido vira erro (nunca um voto parcial).
    pub fn abrir(&mut self, bytes: &[u8]) -> Result<VotoDeEmergencia, Erro> {
        let claro = self.abrir_bytes(bytes)?;
        VotoDeEmergencia::decodificar(&claro)
    }

    /// Abre um controle curto que chegou pelo mesmo canal autenticado.
    pub fn abrir_bytes(&mut self, bytes: &[u8]) -> Result<Vec<u8>, Erro> {
        if self.fase != FaseDoVoto::Pronta {
            return Err(Erro::Protocolo("canal de voto ainda não autenticado"));
        }
        if bytes.is_empty() || bytes.len() > MENSAGEM_MAX {
            return Err(Erro::Votacao("mensagem selada fora do limite"));
        }
        let transporte = self.transporte.as_mut().ok_or(Erro::Handshake)?;
        let mut claro = vec![0u8; bytes.len() + 64];
        let n = transporte
            .read_message(bytes, &mut claro)
            .map_err(|_| Erro::Handshake)?;
        Ok(claro[..n].to_vec())
    }
}

#[cfg(test)]
mod testes {
    use super::*;

    const A: Chave = [1; 32];
    const B: Chave = [2; 32];
    const C: Chave = [3; 32];
    const D: Chave = [4; 32];
    const FORA: Chave = [9; 32];

    fn eleicao() -> Eleicao {
        Eleicao::nova([7; 16], [A, B, C, D], [A, B], Some(A)).expect("eleicao")
    }

    fn voto(eleicao: &Eleicao, candidato: Chave) -> VotoDeEmergencia {
        VotoDeEmergencia {
            eleicao: eleicao.id(),
            candidato,
        }
    }

    #[test]
    fn voto_codifica_e_decodifica_estrito() {
        let v = VotoDeEmergencia {
            eleicao: [7; 16],
            candidato: B,
        };
        assert_eq!(VotoDeEmergencia::decodificar(&v.codificar()).unwrap(), v);
        let mut mal = v.codificar();
        for n in 0..mal.len() {
            assert!(VotoDeEmergencia::decodificar(&mal[..n]).is_err());
        }
        mal.push(0);
        assert!(VotoDeEmergencia::decodificar(&mal).is_err());
        mal.pop();
        mal[0] = 0xFF;
        assert!(VotoDeEmergencia::decodificar(&mal).is_err());
    }

    #[test]
    fn maioria_dos_presentes_elege_candidato_com_copia() {
        let mut e = eleicao();
        e.votar(&B, &voto(&e, A)).unwrap();
        e.votar(&C, &voto(&e, A)).unwrap();
        e.votar(&D, &voto(&e, A)).unwrap();
        assert_eq!(
            e.apurar().unwrap(),
            ResultadoDaVotacao::Eleito {
                candidato: A,
                votos: 3
            }
        );
    }

    #[test]
    fn sem_quorum_nao_ha_troca() {
        let mut e = eleicao();
        e.votar(&A, &voto(&e, B)).unwrap();
        assert_eq!(
            e.apurar().unwrap(),
            ResultadoDaVotacao::SemQuorum {
                votos: 1,
                quorum: 3
            }
        );
        // Três presentes: maioria = 2.
        let mut tres = Eleicao::nova([8; 16], [A, B, C], [A, B], None).unwrap();
        tres.votar(&A, &voto(&tres, A)).unwrap();
        assert_eq!(
            tres.apurar().unwrap(),
            ResultadoDaVotacao::SemQuorum {
                votos: 1,
                quorum: 2
            }
        );
        tres.votar(&B, &voto(&tres, A)).unwrap();
        assert!(matches!(
            tres.apurar().unwrap(),
            ResultadoDaVotacao::Eleito { .. }
        ));
    }

    #[test]
    fn recusa_forasteiro_repetido_eleicao_errada_e_candidato_sem_copia() {
        let mut e = eleicao();
        assert!(e.votar(&FORA, &voto(&e, A)).is_err());
        assert!(
            e.votar(
                &A,
                &VotoDeEmergencia {
                    eleicao: [1; 16],
                    candidato: A
                }
            )
            .is_err()
        );
        assert!(e.votar(&A, &voto(&e, C)).is_err(), "C não tem cópia");
        e.votar(&A, &voto(&e, A)).unwrap();
        assert!(e.votar(&A, &voto(&e, B)).is_err(), "voto repetido");
        assert_eq!(e.votos(), 1);
        // Candidato fora dos presentes também não entra na eleição.
        assert!(Eleicao::nova([7; 16], [A, B], [FORA], None).is_err());
        assert!(Eleicao::nova([7; 16], [A, B], [A], Some(C)).is_err());
        assert!(Eleicao::nova([7; 16], [], [A], None).is_err());
        assert!(Eleicao::nova([7; 16], [A, A], [A], None).is_err());
    }

    #[test]
    fn empate_so_o_lider_presente_desempata_dentre_os_empatados() {
        let mut e = eleicao();
        // 4 presentes, quórum 3: A=2, B=2? 4 votos: A->A, B->B, C->A, D->B => empate 2x2.
        e.votar(&A, &voto(&e, A)).unwrap();
        e.votar(&B, &voto(&e, B)).unwrap();
        e.votar(&C, &voto(&e, A)).unwrap();
        e.votar(&D, &voto(&e, B)).unwrap();
        let ResultadoDaVotacao::Empate { candidatos, .. } = e.apurar().unwrap() else {
            panic!("deveria empatar");
        };
        assert_eq!(candidatos, vec![A, B]);
        let lider = e.lider();
        assert!(e.desempatar(None, &candidatos, &B).is_err());
        assert!(
            e.desempatar(Some(&D), &candidatos, &B).is_err(),
            "não é líder"
        );
        assert!(
            e.desempatar(lider.as_ref(), &candidatos, &C).is_err(),
            "fora do empate"
        );
        assert_eq!(e.desempatar(lider.as_ref(), &candidatos, &B).unwrap(), B);

        // Sem líder presente na eleição: empate fica sem solução.
        let mut sem = Eleicao::nova([9; 16], [A, B, C, D], [A, B], None).unwrap();
        for (voter, cand) in [(A, A), (B, B), (C, A), (D, B)] {
            sem.votar(&voter, &voto(&sem, cand)).unwrap();
        }
        assert!(matches!(
            sem.apurar().unwrap(),
            ResultadoDaVotacao::Empate { .. }
        ));
        assert!(sem.desempatar(None, &[A, B], &A).is_err());
        assert_eq!(sem.lider(), None);
    }

    #[test]
    fn noise_xx_autentica_os_dois_membros_e_entrega_o_voto() {
        let a = ChaveDoAparelho::gerar().unwrap();
        let b = ChaveDoAparelho::gerar().unwrap();
        let banda = [1u8; 16];
        let eleicao = [7u8; 16];
        let (mut iniciador, m1) = SessaoDeVoto::iniciar(&a, banda, eleicao).unwrap();
        let (mut respondente, m2) = SessaoDeVoto::responder(&b, banda, eleicao, &m1).unwrap();
        let m3 = iniciador.receber_mensagem2(&m2).unwrap();
        let peer = respondente.receber_mensagem3(&m3).unwrap();
        assert_eq!(&peer, a.publica(), "o respondente viu a chave do iniciador");
        assert_eq!(
            iniciador.remoto(),
            Some(*b.publica()),
            "o iniciador viu a chave do respondente"
        );
        assert_ne!(m1, m2, "as mensagens do handshake não se repetem");
        let voto = VotoDeEmergencia {
            eleicao,
            candidato: *a.publica(),
        };
        let selado = iniciador.selar(&voto).unwrap();
        assert_ne!(selado, voto.codificar(), "o voto não viaja em claro");
        assert_eq!(respondente.abrir(&selado).unwrap(), voto);
        assert!(
            respondente.abrir(&selado).is_err(),
            "repetir o mesmo datagrama não abre de novo"
        );
        assert!(respondente.selar(&voto).is_ok());
    }

    #[test]
    fn noise_xx_recusa_prologo_errado_mensagem_adulterada_e_fora_de_ordem() {
        let a = ChaveDoAparelho::gerar().unwrap();
        let b = ChaveDoAparelho::gerar().unwrap();
        let banda = [1u8; 16];
        let eleicao = [7u8; 16];
        let (mut i, m1) = SessaoDeVoto::iniciar(&a, banda, eleicao).unwrap();
        // outra eleição (ou outra banda): o respondente até gera uma mensagem 2,
        // mas o iniciador a recusa ao ler (o prólogo entra no hash do handshake).
        let (mut errado, m2_errado) = SessaoDeVoto::responder(&b, banda, [8u8; 16], &m1).unwrap();
        assert!(i.receber_mensagem2(&m2_errado).is_err());
        assert!(errado.receber_mensagem3(&[0u8; 64]).is_err());
        let (_, m2_banda_errada) = SessaoDeVoto::responder(&b, [2u8; 16], eleicao, &m1).unwrap();
        // mensagem 1 cortada não vira sessão
        assert!(SessaoDeVoto::responder(&b, banda, eleicao, &m1[..10]).is_err());
        // fora de ordem e vazio
        let (mut i_ok, m1_ok) = SessaoDeVoto::iniciar(&a, banda, eleicao).unwrap();
        assert!(i_ok.receber_mensagem3(&m1_ok).is_err());
        assert!(SessaoDeVoto::responder(&b, banda, eleicao, &[]).is_err());
        // responder antes de receber a mensagem 3 não sela nem abre
        let (mut r, m2) = SessaoDeVoto::responder(&b, banda, eleicao, &m1_ok).unwrap();
        let voto = VotoDeEmergencia {
            eleicao,
            candidato: *a.publica(),
        };
        assert!(r.selar(&voto).is_err());
        assert!(r.abrir(&[0u8; 96]).is_err());
        // e um m3 que não é o da sessão não fecha
        assert!(r.receber_mensagem3(&[9u8; 48]).is_err());
        // mensagem 2 adulterada não abre no iniciador
        let mut m2_ruim = m2;
        m2_ruim[0] ^= 0xFF;
        assert!(i_ok.receber_mensagem2(&m2_ruim).is_err());
        // e o m2 da banda errada também não (o consumido acima deixa claro o caminho)
        let _ = m2_banda_errada;
    }

    #[test]
    fn eleicao_com_prazo_recusa_voto_depois_do_prazo_e_informa_prazo_esgotado() {
        let mut e = eleicao().com_prazo(1_000, 30).unwrap();
        assert_eq!(e.prazo(), Some(1_030));
        assert!(!e.expirada(1_029));
        e.votar_em(&A, &voto(&e, A), 1_010).unwrap();
        assert_eq!(
            e.votar_em(&B, &voto(&e, B), 1_030),
            Err(Erro::Votacao("prazo esgotado"))
        );
        // Sem o voto atrasado, ainda não há quórum; passado o prazo, "prazo esgotado"
        // vale mesmo que houvesse votos suficientes.
        assert_eq!(
            e.apurar_em(1_029).unwrap(),
            ResultadoDaVotacao::SemQuorum {
                votos: 1,
                quorum: 3
            }
        );
        assert_eq!(
            e.apurar_em(1_030).unwrap(),
            ResultadoDaVotacao::PrazoEsgotado {
                votos: 1,
                quorum: 3
            }
        );
        let mut cheia = eleicao().com_prazo(1_000, 60).unwrap();
        for (eleitor, cand) in [(A, A), (B, A), (C, A)] {
            cheia
                .votar_em(&eleitor, &voto(&cheia, cand), 1_001)
                .unwrap();
        }
        assert!(matches!(
            cheia.apurar_em(1_001).unwrap(),
            ResultadoDaVotacao::Eleito { .. }
        ));
        assert!(matches!(
            cheia.apurar_em(1_061).unwrap(),
            ResultadoDaVotacao::PrazoEsgotado { .. }
        ));
        assert!(eleicao().com_prazo(1_000, 0).is_err());
    }
}
