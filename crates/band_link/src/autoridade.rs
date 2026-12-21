//! A autoridade na banda (ADR-0037, emenda 2; ADR-0038).
//!
//! A âncora (o host) guarda **quem pode o quê**: cada membro tem um conjunto de
//! [`Capacidades`]; a âncora tem todas e não perde nenhuma. Um líder que não é a âncora age
//! mandando um [`Comando`] selado com a chave do par; a âncora sabe de quem veio (pela chave) e
//! confere a tabela antes de executar.
//!
//! O núcleo **não nomeia cargos**: "líder de vocais" ou "vice-líder do grupo" (ADR-0038) são
//! decisões do app sobre quais capacidades conceder. Aqui há só o que o núcleo faz valer:
//! aprovar entrada, remover, conduzir a sessão e nomear (conceder, destituir, designar o
//! sucessor).
//!
//! As regras de delegação são **conservadoras** e valem até o dono decidir os pontos 6 a 8 da
//! ADR-0038: quem concede só concede o que tem; um nomeador não destitui nem remove outro
//! nomeador (só a âncora); qualquer um pode abdicar do que tem.

use std::fmt;

use crate::{
    codec::{Escritor, Leitor},
    erro::Erro,
    host::PedidoVisivel,
};

/// O primeiro byte de uma mensagem de controle. Não é o começo de um texto UTF-8 válido, então
/// não colide com o JSON da sessão (ADR-0035): quem recebe separa as duas só por ele.
pub const MAGIA_DO_CONTROLE: u8 = 0xB4;

/// O maior tamanho de uma cópia do estado. O estado de um grupo cheio (96 membros) cabe com folga.
pub const COPIA_MAX: usize = 16 * 1024;

/// O que um membro pode fazer, como um conjunto de bits.
#[derive(Clone, Copy, PartialEq, Eq, Default)]
pub struct Capacidades(u8);

impl Capacidades {
    pub const NENHUMA: Self = Self(0);
    /// Aprovar ou recusar pedidos de entrada (e vê-los).
    pub const APROVAR: Self = Self(1);
    /// Remover membros.
    pub const REMOVER: Self = Self(2);
    /// Conduzir a sessão (publicar a posição) quando a âncora o define condutor.
    pub const CONDUZIR: Self = Self(4);
    /// Conceder e destituir capacidades, definir o condutor e designar o sucessor.
    pub const NOMEAR: Self = Self(8);
    pub const TUDO: Self = Self(15);

    pub fn bits(self) -> u8 {
        self.0
    }

    /// Recusa bits que não existem: uma tabela com bit desconhecido não é aceita em silêncio.
    pub fn de_bits(bits: u8) -> Result<Self, Erro> {
        if bits & !Self::TUDO.0 != 0 {
            return Err(Erro::Protocolo("capacidade desconhecida"));
        }
        Ok(Self(bits))
    }

    pub fn contem(self, outra: Self) -> bool {
        self.0 & outra.0 == outra.0
    }

    pub fn uniao(self, outra: Self) -> Self {
        Self(self.0 | outra.0)
    }

    pub fn sem(self, outra: Self) -> Self {
        Self(self.0 & !outra.0)
    }

    pub fn vazia(self) -> bool {
        self.0 == 0
    }
}

impl fmt::Debug for Capacidades {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        write!(f, "Capacidades({:#06b})", self.0)
    }
}

/// O que um membro pede à âncora.
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum Comando {
    /// Os pedidos de entrada à espera.
    ListarPedidos,
    Aprovar {
        pedido: u64,
    },
    Recusar {
        pedido: u64,
    },
    Remover {
        membro: [u8; 32],
    },
    Conceder {
        membro: [u8; 32],
        capacidades: Capacidades,
    },
    Revogar {
        membro: [u8; 32],
        capacidades: Capacidades,
    },
    /// `None` devolve a condução à âncora.
    DefinirCondutor {
        membro: Option<[u8; 32]>,
    },
    /// `None` desfaz a designação.
    DesignarSucessor {
        membro: Option<[u8; 32]>,
    },
}

pub(crate) fn opcional(e: &mut Escritor, v: &Option<[u8; 32]>) {
    match v {
        None => {
            e.u8(0);
        }
        Some(k) => {
            e.u8(1).fixo(k);
        }
    }
}

pub(crate) fn ler_opcional(l: &mut Leitor<'_>) -> Result<Option<[u8; 32]>, Erro> {
    match l.u8()? {
        0 => Ok(None),
        1 => Ok(Some(l.fixo::<32>()?)),
        _ => Err(Erro::Protocolo("campo opcional malformado")),
    }
}

impl Comando {
    pub fn codificar(&self) -> Vec<u8> {
        let mut e = Escritor::novo();
        match self {
            Comando::ListarPedidos => {
                e.u8(1);
            }
            Comando::Aprovar { pedido } => {
                e.u8(2).u64(*pedido);
            }
            Comando::Recusar { pedido } => {
                e.u8(3).u64(*pedido);
            }
            Comando::Remover { membro } => {
                e.u8(4).fixo(membro);
            }
            Comando::Conceder {
                membro,
                capacidades,
            } => {
                e.u8(5).fixo(membro).u8(capacidades.bits());
            }
            Comando::Revogar {
                membro,
                capacidades,
            } => {
                e.u8(6).fixo(membro).u8(capacidades.bits());
            }
            Comando::DefinirCondutor { membro } => {
                e.u8(7);
                opcional(&mut e, membro);
            }
            Comando::DesignarSucessor { membro } => {
                e.u8(8);
                opcional(&mut e, membro);
            }
        }
        e.fim()
    }

    /// Estrito: tipo desconhecido, campo cortado, bit de capacidade que não existe e bytes
    /// sobrando são recusados.
    pub fn decodificar(bytes: &[u8]) -> Result<Self, Erro> {
        let mut l = Leitor::novo(bytes);
        let c = match l.u8()? {
            1 => Comando::ListarPedidos,
            2 => Comando::Aprovar { pedido: l.u64()? },
            3 => Comando::Recusar { pedido: l.u64()? },
            4 => Comando::Remover {
                membro: l.fixo::<32>()?,
            },
            5 => Comando::Conceder {
                membro: l.fixo::<32>()?,
                capacidades: Capacidades::de_bits(l.u8()?)?,
            },
            6 => Comando::Revogar {
                membro: l.fixo::<32>()?,
                capacidades: Capacidades::de_bits(l.u8()?)?,
            },
            7 => Comando::DefinirCondutor {
                membro: ler_opcional(&mut l)?,
            },
            8 => Comando::DesignarSucessor {
                membro: ler_opcional(&mut l)?,
            },
            _ => return Err(Erro::Protocolo("comando desconhecido")),
        };
        l.fim()?;
        Ok(c)
    }
}

/// Por que a âncora não executou um comando (sem detalhe que ajude a sondar a banda).
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Negativa {
    /// Quem pediu não tem a capacidade, ou não está acima de quem sofre o comando.
    SemPermissao = 1,
    /// O pedido, o membro ou o alvo não existe.
    Inexistente = 2,
    /// O comando não faz sentido agora (limite, escolha inválida).
    Invalido = 3,
    /// Esta âncora foi substituída.
    Superado = 4,
}

impl Negativa {
    pub fn de_erro(e: &Erro) -> Self {
        match e {
            Erro::SemPermissao(_) => Negativa::SemPermissao,
            Erro::PedidoInexistente | Erro::NaoEMembro => Negativa::Inexistente,
            Erro::Superado => Negativa::Superado,
            _ => Negativa::Invalido,
        }
    }

    fn de_byte(b: u8) -> Result<Self, Erro> {
        match b {
            1 => Ok(Negativa::SemPermissao),
            2 => Ok(Negativa::Inexistente),
            3 => Ok(Negativa::Invalido),
            4 => Ok(Negativa::Superado),
            _ => Err(Erro::Protocolo("negativa desconhecida")),
        }
    }
}

/// A resposta da âncora a um [`Comando`], selada para quem pediu.
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum Resposta {
    Feito,
    Negado(Negativa),
    Pedidos(Vec<PedidoVisivel>),
}

impl Resposta {
    fn escrever(&self, e: &mut Escritor) -> Result<(), Erro> {
        match self {
            Resposta::Feito => {
                e.u8(1);
            }
            Resposta::Negado(n) => {
                e.u8(2).u8(*n as u8);
            }
            Resposta::Pedidos(p) => {
                let n = u8::try_from(p.len()).map_err(|_| Erro::Limite("pedidos demais"))?;
                e.u8(3).u8(n);
                for x in p {
                    e.u64(x.id).fixo(&x.chave);
                    e.texto(&x.nome)?;
                    e.texto(&x.codigo)?;
                }
            }
        }
        Ok(())
    }

    fn ler(l: &mut Leitor<'_>) -> Result<Self, Erro> {
        Ok(match l.u8()? {
            1 => Resposta::Feito,
            2 => Resposta::Negado(Negativa::de_byte(l.u8()?)?),
            3 => {
                let n = usize::from(l.u8()?);
                let mut v = Vec::with_capacity(n);
                for _ in 0..n {
                    v.push(PedidoVisivel {
                        id: l.u64()?,
                        chave: l.fixo::<32>()?,
                        nome: l.texto()?,
                        codigo: l.texto()?,
                    });
                }
                Resposta::Pedidos(v)
            }
            _ => return Err(Erro::Protocolo("resposta desconhecida")),
        })
    }
}

/// Uma mensagem de controle: o que viaja **dentro** do datagrama selado, ao lado do JSON da sessão.
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum Controle {
    /// De um membro para a âncora.
    Comando(Comando),
    /// Da âncora para o sucessor designado: o estado inteiro, **segredo** (tem a chave de cada
    /// par, a chave do aparelho do host e a semente da banda).
    Copia(Vec<u8>),
    /// Da âncora para quem mandou o comando.
    Resposta(Resposta),
    /// Da âncora para cada músico: quem conduz a sessão agora (`None`: a própria âncora). Chega
    /// ao condutor novo (que passa a publicar) e ao antigo (que para), sem mexer em chave nenhuma.
    Condutor(Option<[u8; 32]>),
}

impl Controle {
    pub fn codificar(&self) -> Result<Vec<u8>, Erro> {
        let mut e = Escritor::novo();
        e.u8(MAGIA_DO_CONTROLE);
        match self {
            Controle::Comando(c) => {
                e.u8(1).bytes(&c.codificar())?;
            }
            Controle::Copia(b) => {
                if b.len() > COPIA_MAX {
                    return Err(Erro::Limite("a cópia do estado passou do teto"));
                }
                e.u8(2).bytes(b)?;
            }
            Controle::Resposta(r) => {
                e.u8(3);
                r.escrever(&mut e)?;
            }
            Controle::Condutor(c) => {
                e.u8(4);
                opcional(&mut e, c);
            }
        }
        Ok(e.fim())
    }

    /// `Ok(None)`: **não** é controle (é o JSON da sessão, que o app trata). `Err`: começa como
    /// controle e está malformado, e então o datagrama inteiro é descartado.
    pub fn ler(claro: &[u8]) -> Result<Option<Self>, Erro> {
        if claro.first() != Some(&MAGIA_DO_CONTROLE) {
            return Ok(None);
        }
        let mut l = Leitor::novo(&claro[1..]);
        let c = match l.u8()? {
            1 => Controle::Comando(Comando::decodificar(l.bytes()?)?),
            2 => {
                let b = l.bytes()?;
                if b.len() > COPIA_MAX {
                    return Err(Erro::Limite("a cópia do estado passou do teto"));
                }
                Controle::Copia(b.to_vec())
            }
            3 => Controle::Resposta(Resposta::ler(&mut l)?),
            4 => Controle::Condutor(ler_opcional(&mut l)?),
            _ => return Err(Erro::Protocolo("controle desconhecido")),
        };
        l.fim()?;
        Ok(Some(c))
    }
}

#[cfg(test)]
mod testes {
    use super::*;

    const A: [u8; 32] = [1; 32];

    fn todos() -> Vec<Comando> {
        vec![
            Comando::ListarPedidos,
            Comando::Aprovar { pedido: 7 },
            Comando::Recusar { pedido: u64::MAX },
            Comando::Remover { membro: A },
            Comando::Conceder {
                membro: A,
                capacidades: Capacidades::APROVAR.uniao(Capacidades::CONDUZIR),
            },
            Comando::Revogar {
                membro: A,
                capacidades: Capacidades::TUDO,
            },
            Comando::DefinirCondutor { membro: None },
            Comando::DefinirCondutor { membro: Some(A) },
            Comando::DesignarSucessor { membro: None },
            Comando::DesignarSucessor { membro: Some(A) },
        ]
    }

    #[test]
    fn os_bits_das_capacidades() {
        let c = Capacidades::APROVAR.uniao(Capacidades::NOMEAR);
        assert!(c.contem(Capacidades::APROVAR) && c.contem(Capacidades::NOMEAR));
        assert!(!c.contem(Capacidades::REMOVER));
        assert!(c.contem(Capacidades::NENHUMA));
        assert_eq!(c.sem(Capacidades::APROVAR), Capacidades::NOMEAR);
        assert!(Capacidades::NENHUMA.vazia() && !c.vazia());
        assert!(Capacidades::TUDO.contem(c));
        // bit que não existe não é aceito em silêncio
        assert!(Capacidades::de_bits(16).is_err());
        assert!(Capacidades::de_bits(0b1111_0000).is_err());
        assert_eq!(Capacidades::de_bits(15).unwrap(), Capacidades::TUDO);
    }

    #[test]
    fn todo_comando_vai_e_volta() {
        for c in todos() {
            assert_eq!(Comando::decodificar(&c.codificar()).unwrap(), c, "{c:?}");
        }
    }

    #[test]
    fn comando_malformado_e_recusado() {
        for c in todos() {
            let b = c.codificar();
            // cortado em qualquer ponto
            for n in 0..b.len() {
                assert!(
                    Comando::decodificar(&b[..n]).is_err(),
                    "{c:?} cortado em {n}"
                );
            }
            // bytes sobrando
            let mut mais = b.clone();
            mais.push(0);
            assert!(Comando::decodificar(&mais).is_err(), "{c:?} com sobra");
        }
        assert!(Comando::decodificar(&[0]).is_err());
        assert!(Comando::decodificar(&[9]).is_err());
        // capacidade com bit que não existe
        let mut b = Comando::Conceder {
            membro: A,
            capacidades: Capacidades::APROVAR,
        }
        .codificar();
        *b.last_mut().unwrap() = 0b1_0000;
        assert!(Comando::decodificar(&b).is_err());
        // opcional com marcador que não é 0 nem 1
        let mut o = Comando::DefinirCondutor { membro: None }.codificar();
        o[1] = 2;
        assert!(Comando::decodificar(&o).is_err());
    }

    #[test]
    fn o_controle_vai_e_volta_e_o_json_da_sessao_nao_e_controle() {
        for c in todos() {
            let k = Controle::Comando(c);
            let b = k.codificar().unwrap();
            assert_eq!(b[0], MAGIA_DO_CONTROLE);
            assert_eq!(Controle::ler(&b).unwrap(), Some(k));
        }
        let copia = Controle::Copia(vec![5; 300]);
        assert_eq!(
            Controle::ler(&copia.codificar().unwrap()).unwrap(),
            Some(copia)
        );
        for condutor in [None, Some(A)] {
            let aviso = Controle::Condutor(condutor);
            assert_eq!(
                Controle::ler(&aviso.codificar().unwrap()).unwrap(),
                Some(aviso)
            );
        }
        // o texto da sessão (JSON) e o vazio não são controle: voltam ao app
        assert_eq!(Controle::ler(br#"{"t":"ola","v":1}"#).unwrap(), None);
        assert_eq!(Controle::ler(&[]).unwrap(), None);
        // a magia não pode ser o começo de um texto válido
        assert!(std::str::from_utf8(&[MAGIA_DO_CONTROLE]).is_err());
    }

    #[test]
    fn as_respostas_vao_e_voltam() {
        let pedido = |id: u64, nome: &str| PedidoVisivel {
            id,
            nome: nome.into(),
            codigo: "0042".into(),
            chave: [id as u8; 32],
        };
        for r in [
            Resposta::Feito,
            Resposta::Negado(Negativa::SemPermissao),
            Resposta::Negado(Negativa::Inexistente),
            Resposta::Negado(Negativa::Invalido),
            Resposta::Negado(Negativa::Superado),
            Resposta::Pedidos(vec![]),
            Resposta::Pedidos(vec![pedido(1, "Baixo"), pedido(2, "Violão do João")]),
        ] {
            let k = Controle::Resposta(r);
            assert_eq!(Controle::ler(&k.codificar().unwrap()).unwrap(), Some(k));
        }
        // negativa que não existe, lista cortada ou com sobra
        assert!(Controle::ler(&[MAGIA_DO_CONTROLE, 3, 2, 9]).is_err());
        assert!(Controle::ler(&[MAGIA_DO_CONTROLE, 3, 2, 0]).is_err());
        assert!(Controle::ler(&[MAGIA_DO_CONTROLE, 3, 3, 1]).is_err());
        let b = Controle::Resposta(Resposta::Pedidos(vec![pedido(1, "Baixo")]))
            .codificar()
            .unwrap();
        for n in 1..b.len() {
            assert!(Controle::ler(&b[..n]).is_err(), "cortado em {n}");
        }
        // o mapa de erro → negativa não vaza detalhe e cobre os casos de permissão
        assert_eq!(
            Negativa::de_erro(&Erro::SemPermissao("x")),
            Negativa::SemPermissao
        );
        assert_eq!(
            Negativa::de_erro(&Erro::PedidoInexistente),
            Negativa::Inexistente
        );
        assert_eq!(Negativa::de_erro(&Erro::Superado), Negativa::Superado);
        assert_eq!(Negativa::de_erro(&Erro::Entropia), Negativa::Invalido);
    }

    #[test]
    fn controle_malformado_e_recusado() {
        let b = Controle::Comando(Comando::ListarPedidos)
            .codificar()
            .unwrap();
        for n in 1..b.len() {
            assert!(Controle::ler(&b[..n]).is_err(), "cortado em {n}");
        }
        let mut mais = b.clone();
        mais.push(0);
        assert!(Controle::ler(&mais).is_err());
        assert!(Controle::ler(&[MAGIA_DO_CONTROLE]).is_err());
        assert!(Controle::ler(&[MAGIA_DO_CONTROLE, 9, 0, 0]).is_err());
        // o aviso do condutor cortado, com sobra ou com marcador de opcional inválido
        let aviso = Controle::Condutor(Some(A)).codificar().unwrap();
        for n in 1..aviso.len() {
            assert!(Controle::ler(&aviso[..n]).is_err(), "aviso cortado em {n}");
        }
        let mut sobra = aviso.clone();
        sobra.push(0);
        assert!(Controle::ler(&sobra).is_err());
        assert!(Controle::ler(&[MAGIA_DO_CONTROLE, 4, 2]).is_err());
        // cópia acima do teto
        assert!(Controle::Copia(vec![0; COPIA_MAX + 1]).codificar().is_err());
        let mut grande = vec![MAGIA_DO_CONTROLE, 2];
        grande.extend_from_slice(&((COPIA_MAX + 1) as u16).to_be_bytes());
        grande.extend(vec![0; COPIA_MAX + 1]);
        assert!(Controle::ler(&grande).is_err());
    }
}
