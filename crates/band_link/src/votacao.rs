//! Votação de emergência do âncora (ADR-0069, emenda à ADR-0037/ADR-0067).
//!
//! Regra pura e auditável: **só candidato com cópia do estado** e presente pode ser
//! eleito; votam os membros presentes (um voto autenticado por chave X25519 da
//! credencial); quórum é maioria dos presentes; empate só se resolve com escolha
//! registrada de um líder presente, senão **não há troca**. O transporte autentica
//! cada voto por Noise XX (o chamador entrega a chave autenticada; nunca texto
//! livre de remetente) e a fatia de transporte/UI vive na E-006.

use std::collections::{BTreeMap, BTreeSet};

use crate::erro::Erro;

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
        })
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
}
