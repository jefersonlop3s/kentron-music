//! As mensagens que viajam **dentro** do Noise (ADR-0037, decisão 4 e refinamentos do S8).
//!
//! - Mensagem 1 do handshake (músico → host): a *intenção* (entrar, renovar ou sair). O token e o
//!   nome do aparelho vão aqui, cifrados, nunca em claro.
//! - Depois do handshake, no modo de transporte do Noise (host → músico): a *resposta*.

use crate::{
    codec::{Escritor, Leitor, nome_valido},
    erro::Erro,
    identidade::Segredo,
};

/// Amarra o handshake à banda e à versão: um handshake de outra banda não conclui.
pub(crate) fn prologo(banda_id: &[u8; 16]) -> Vec<u8> {
    let mut p = b"kentron-band/1".to_vec();
    p.extend_from_slice(banda_id);
    p
}

/// O maior payload que o handshake carrega (token, nome e folga).
pub(crate) const MENSAGEM_MAX: usize = 512;

/// O tamanho **fixo** do payload da mensagem 1 (A-6 da auditoria): ingresso, renovação e saída
/// ocupam o mesmo número de bytes no fio, então quem só observa a rede não distingue as três
/// (nem sabe o tamanho do nome). O maior ingresso tem 1 + 16 + 2 + 32 = 51 bytes.
pub(crate) const INTENCAO_FIXA: usize = 64;

/// Código de confirmação de 4 dígitos, derivado do hash do handshake: igual nos dois lados.
pub(crate) fn codigo4(hash: &[u8]) -> String {
    let n = u32::from_be_bytes([hash[0], hash[1], hash[2], hash[3]]) % 10_000;
    format!("{n:04}")
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub(crate) enum Intencao {
    /// Entrar na banda: precisa do token do convite e vira um pedido para o líder.
    Ingresso { token: [u8; 16], nome: String },
    /// Já é membro e quer a chave e a lista atuais (depois de uma remoção, por exemplo).
    Renovacao,
    /// Já é membro e está saindo.
    Saida,
}

impl Intencao {
    pub(crate) fn codificar(&self) -> Result<Vec<u8>, Erro> {
        let mut e = Escritor::novo();
        match self {
            Intencao::Ingresso { token, nome } => {
                e.u8(1).fixo(token);
                e.texto(nome)?;
            }
            Intencao::Renovacao => {
                e.u8(2);
            }
            Intencao::Saida => {
                e.u8(3);
            }
        }
        Ok(e.fim())
    }

    /// A intenção como vai na mensagem 1: [`INTENCAO_FIXA`] bytes, o resto preenchido com zeros.
    pub(crate) fn codificar_fixo(&self) -> Result<Vec<u8>, Erro> {
        let mut bytes = self.codificar()?;
        if bytes.len() > INTENCAO_FIXA {
            return Err(Erro::Protocolo("intenção maior que o tamanho fixo"));
        }
        bytes.resize(INTENCAO_FIXA, 0);
        Ok(bytes)
    }

    /// Lê a intenção da mensagem 1: tem de ter exatamente [`INTENCAO_FIXA`] bytes, com o
    /// preenchimento zerado.
    pub(crate) fn decodificar_fixo(bytes: &[u8]) -> Result<Self, Erro> {
        if bytes.len() != INTENCAO_FIXA {
            return Err(Erro::Protocolo("a intenção não tem o tamanho fixo"));
        }
        let mut l = Leitor::novo(bytes);
        let i = Self::ler(&mut l)?;
        l.resto_e_zero()?;
        Ok(i)
    }

    /// A forma sem preenchimento (só os testes a usam; o fio é sempre a fixa).
    #[cfg(test)]
    pub(crate) fn decodificar(bytes: &[u8]) -> Result<Self, Erro> {
        let mut l = Leitor::novo(bytes);
        let i = Self::ler(&mut l)?;
        l.fim()?;
        Ok(i)
    }

    fn ler(l: &mut Leitor<'_>) -> Result<Self, Erro> {
        let i = match l.u8()? {
            1 => {
                let token = l.fixo::<16>()?;
                let nome = nome_valido(&l.texto()?, crate::banda::NOME_DO_APARELHO_MAX)?;
                Intencao::Ingresso { token, nome }
            }
            2 => Intencao::Renovacao,
            3 => Intencao::Saida,
            _ => return Err(Erro::Protocolo("intenção desconhecida")),
        };
        Ok(i)
    }
}

/// O que o host entrega a quem entrou ou renovou. O `Debug` não mostra a chave de sessão.
#[derive(Debug)]
pub(crate) struct Entrega {
    /// A chave de sessão **deste par** (host–membro).
    pub(crate) chave: Segredo,
    /// A credencial já codificada e assinada.
    pub(crate) credencial: Vec<u8>,
    /// A geração da âncora que entregou (ADR-0037, emenda 2): quem entra já nasce sabendo a atual.
    pub(crate) geracao: u32,
}

#[derive(Debug)]
pub(crate) enum RespostaDoHost {
    Aprovado(Entrega),
    Recusado,
    Renovado(Entrega),
    NaoMembro,
    Saiu,
}

impl RespostaDoHost {
    pub(crate) fn codificar(&self) -> Result<Vec<u8>, Erro> {
        let mut e = Escritor::novo();
        let entrega = |e: &mut Escritor, x: &Entrega| -> Result<(), Erro> {
            e.fixo(x.chave.expor()).u32(x.geracao);
            e.bytes(&x.credencial)?;
            Ok(())
        };
        match self {
            RespostaDoHost::Aprovado(x) => {
                e.u8(1);
                entrega(&mut e, x)?;
            }
            RespostaDoHost::Recusado => {
                e.u8(2);
            }
            RespostaDoHost::Renovado(x) => {
                e.u8(3);
                entrega(&mut e, x)?;
            }
            RespostaDoHost::NaoMembro => {
                e.u8(4);
            }
            RespostaDoHost::Saiu => {
                e.u8(5);
            }
        }
        Ok(e.fim())
    }

    pub(crate) fn decodificar(bytes: &[u8]) -> Result<Self, Erro> {
        let mut l = Leitor::novo(bytes);
        let entrega = |l: &mut Leitor<'_>| -> Result<Entrega, Erro> {
            Ok(Entrega {
                chave: Segredo::novo(l.fixo::<32>()?),
                geracao: l.u32()?,
                credencial: l.bytes()?.to_vec(),
            })
        };
        let r = match l.u8()? {
            1 => RespostaDoHost::Aprovado(entrega(&mut l)?),
            2 => RespostaDoHost::Recusado,
            3 => RespostaDoHost::Renovado(entrega(&mut l)?),
            4 => RespostaDoHost::NaoMembro,
            5 => RespostaDoHost::Saiu,
            _ => return Err(Erro::Protocolo("resposta desconhecida")),
        };
        l.fim()?;
        Ok(r)
    }
}

#[cfg(test)]
mod testes {
    use super::*;

    #[test]
    fn a_intencao_da_mensagem_1_tem_tamanho_fixo_e_preenchimento_zerado() {
        let todas = [
            Intencao::Ingresso {
                token: [7; 16],
                nome: "x".repeat(crate::banda::NOME_DO_APARELHO_MAX),
            },
            Intencao::Ingresso {
                token: [7; 16],
                nome: "a".into(),
            },
            Intencao::Renovacao,
            Intencao::Saida,
        ];
        for i in &todas {
            let fixo = i.codificar_fixo().unwrap();
            assert_eq!(fixo.len(), INTENCAO_FIXA);
            assert_eq!(&Intencao::decodificar_fixo(&fixo).unwrap(), i);
        }
        let mut sujo = Intencao::Renovacao.codificar_fixo().unwrap();
        sujo[INTENCAO_FIXA - 1] = 1;
        assert!(
            Intencao::decodificar_fixo(&sujo).is_err(),
            "preenchimento sujo"
        );
        let curto = Intencao::Renovacao.codificar().unwrap();
        assert!(
            Intencao::decodificar_fixo(&curto).is_err(),
            "sem o preenchimento"
        );
        let mut longo = Intencao::Renovacao.codificar_fixo().unwrap();
        longo.push(0);
        assert!(
            Intencao::decodificar_fixo(&longo).is_err(),
            "maior que o fixo"
        );
        assert!(Intencao::decodificar_fixo(&[]).is_err());
    }

    #[test]
    fn intencoes_ida_e_volta_e_malformadas() {
        for i in [
            Intencao::Ingresso {
                token: [4; 16],
                nome: "Violão do João".into(),
            },
            Intencao::Renovacao,
            Intencao::Saida,
        ] {
            assert_eq!(Intencao::decodificar(&i.codificar().unwrap()).unwrap(), i);
        }
        assert!(Intencao::decodificar(&[]).is_err());
        assert!(Intencao::decodificar(&[9]).is_err());
        assert!(Intencao::decodificar(&[2, 0]).is_err(), "sobra");
        // nome com caractere de controle ou vazio
        let ruim = Intencao::Ingresso {
            token: [0; 16],
            nome: "a\u{7}b".into(),
        };
        assert!(Intencao::decodificar(&ruim.codificar().unwrap()).is_err());
        let vazio = Intencao::Ingresso {
            token: [0; 16],
            nome: "  ".into(),
        };
        assert!(Intencao::decodificar(&vazio.codificar().unwrap()).is_err());
    }

    #[test]
    fn o_pedido_de_entrada_com_nome_disfarcado_e_recusado_pelo_host() {
        // O nome do pedido vem de um aparelho que ninguém conferiu: a leitura é estrita.
        for nome in ["Jo\u{202E}ao", "\u{2067}Ana", "Zé\u{200B}"] {
            let i = Intencao::Ingresso {
                token: [0; 16],
                nome: nome.into(),
            };
            assert!(
                Intencao::decodificar_fixo(&i.codificar_fixo().unwrap()).is_err(),
                "{nome:?} passou pelo host"
            );
        }
        let junta = Intencao::Ingresso {
            token: [0; 16],
            nome: "👨\u{200D}🎤".into(),
        };
        assert!(Intencao::decodificar_fixo(&junta.codificar_fixo().unwrap()).is_ok());
    }

    #[test]
    fn respostas_ida_e_volta() {
        let entrega = || Entrega {
            chave: Segredo::novo([6; 32]),
            credencial: vec![1, 2, 3],
            geracao: 4,
        };
        for r in [
            RespostaDoHost::Aprovado(entrega()),
            RespostaDoHost::Recusado,
            RespostaDoHost::Renovado(entrega()),
            RespostaDoHost::NaoMembro,
            RespostaDoHost::Saiu,
        ] {
            let bytes = r.codificar().unwrap();
            let volta = RespostaDoHost::decodificar(&bytes).unwrap();
            assert_eq!(volta.codificar().unwrap(), bytes);
        }
        assert!(RespostaDoHost::decodificar(&[]).is_err());
        assert!(RespostaDoHost::decodificar(&[1, 0, 0]).is_err());
        assert!(RespostaDoHost::decodificar(&[0]).is_err());
    }

    #[test]
    fn codigo_de_4_digitos() {
        assert_eq!(codigo4(&[0, 0, 0, 7, 9, 9]), "0007");
        assert_eq!(codigo4(&[0xFF; 32]).len(), 4);
    }
}
