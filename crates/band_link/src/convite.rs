//! O convite: o que vai no QR (ADR-0037, decisão 3).
//!
//! Um por banda, temporário, **sem segredo de acesso**: a foto do QR só dá direito a *pedir*
//! entrada (quem decide é o líder). Leva a versão, o `band_id`, o nome da banda, a chave pública
//! do host (o músico autentica o host por ela), um token aleatório de 128 bits, a validade e
//! dicas de rota.
//!
//! Forma no QR: `kentron://banda/1/<base64url sem preenchimento>`.

use base64::{Engine, engine::general_purpose::URL_SAFE_NO_PAD};

use crate::{
    codec::{Escritor, Leitor, nome_valido},
    erro::Erro,
};

/// O prefixo do texto do QR (a versão do formato vai junto).
pub const PREFIXO: &str = "kentron://banda/1/";
/// Tamanho máximo do nome da banda, em bytes.
pub const NOME_DA_BANDA_MAX: usize = 48;
/// Quantas dicas de rota cabem no QR.
pub const ROTAS_MAX: usize = 4;
/// O maior texto de QR que aceitamos ler (um QR de dados maiores já é suspeito).
const TEXTO_MAX: usize = 512;

/// Uma dica de como alcançar o host. Não é segredo e não é garantia: o host pode ter mudado
/// de endereço, e a descoberta na rede cobre isso.
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum Rota {
    /// Endereço IPv4 e porta UDP do host.
    Udp { ip: [u8; 4], porta: u16 },
    /// UUID do serviço Bluetooth que o host anuncia enquanto o convite está ativo.
    Ble { servico: [u8; 16] },
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Convite {
    pub banda_id: [u8; 16],
    pub banda_nome: String,
    /// A chave estática X25519 do host.
    pub host_publica: [u8; 32],
    pub token: [u8; 16],
    /// Segundos Unix; vale até este instante, inclusive.
    pub expira_em: u64,
    pub rotas: Vec<Rota>,
}

impl Convite {
    pub fn vencido(&self, agora: u64) -> bool {
        agora > self.expira_em
    }

    /// O texto que vira QR.
    pub fn para_texto(&self) -> Result<String, Erro> {
        let mut e = Escritor::novo();
        e.fixo(&self.banda_id).texto(&self.banda_nome)?;
        e.fixo(&self.host_publica)
            .fixo(&self.token)
            .u64(self.expira_em);
        if self.rotas.len() > ROTAS_MAX {
            return Err(Erro::ConviteInvalido("rotas demais"));
        }
        e.u8(self.rotas.len() as u8);
        for rota in &self.rotas {
            match rota {
                Rota::Udp { ip, porta } => {
                    e.u8(1).fixo(ip).u16(*porta);
                }
                Rota::Ble { servico } => {
                    e.u8(2).fixo(servico);
                }
            }
        }
        Ok(format!("{PREFIXO}{}", URL_SAFE_NO_PAD.encode(e.fim())))
    }

    /// Lê o texto de um QR. Estrito: versão, tamanhos, nome, rotas e bytes sobrando são conferidos.
    pub fn de_texto(texto: &str) -> Result<Self, Erro> {
        if texto.len() > TEXTO_MAX {
            return Err(Erro::ConviteInvalido("texto grande demais"));
        }
        let corpo = texto
            .strip_prefix(PREFIXO)
            .ok_or(Erro::ConviteInvalido("não é um convite desta versão"))?;
        let bytes = URL_SAFE_NO_PAD
            .decode(corpo)
            .map_err(|_| Erro::ConviteInvalido("base64 inválido"))?;
        let mut l = Leitor::novo(&bytes);
        let lido = (|| -> Result<Self, Erro> {
            let banda_id = l.fixo::<16>()?;
            let banda_nome = nome_valido(&l.texto()?, NOME_DA_BANDA_MAX)?;
            let host_publica = l.fixo::<32>()?;
            let token = l.fixo::<16>()?;
            let expira_em = l.u64()?;
            let n = usize::from(l.u8()?);
            if n > ROTAS_MAX {
                return Err(Erro::ConviteInvalido("rotas demais"));
            }
            let mut rotas = Vec::with_capacity(n);
            for _ in 0..n {
                rotas.push(match l.u8()? {
                    1 => Rota::Udp {
                        ip: l.fixo::<4>()?,
                        porta: l.u16()?,
                    },
                    2 => Rota::Ble {
                        servico: l.fixo::<16>()?,
                    },
                    _ => return Err(Erro::ConviteInvalido("rota desconhecida")),
                });
            }
            l.fim()?;
            Ok(Self {
                banda_id,
                banda_nome,
                host_publica,
                token,
                expira_em,
                rotas,
            })
        })();
        lido.map_err(|e| match e {
            Erro::NomeInvalido => Erro::ConviteInvalido("nome da banda inválido"),
            Erro::Protocolo(_) => Erro::ConviteInvalido("convite cortado ou com sobra"),
            outro => outro,
        })
    }
}

#[cfg(test)]
mod testes {
    use super::*;

    fn exemplo() -> Convite {
        Convite {
            banda_id: [7; 16],
            banda_nome: "Banda do Zé".into(),
            host_publica: [9; 32],
            token: [3; 16],
            expira_em: 1_000,
            rotas: vec![
                Rota::Udp {
                    ip: [192, 168, 6, 130],
                    porta: 40_500,
                },
                Rota::Ble { servico: [5; 16] },
            ],
        }
    }

    #[test]
    fn ida_e_volta_e_tamanho_do_qr() {
        let c = exemplo();
        let texto = c.para_texto().unwrap();
        assert!(texto.starts_with(PREFIXO));
        assert_eq!(Convite::de_texto(&texto).unwrap(), c);
        // cabe folgado num QR de versão baixa
        assert!(texto.len() < 200, "texto de {} caracteres", texto.len());
    }

    #[test]
    fn validade_inclui_o_instante_final() {
        let c = exemplo();
        assert!(!c.vencido(999));
        assert!(!c.vencido(1_000));
        assert!(c.vencido(1_001));
    }

    #[test]
    fn convite_malformado_e_recusado() {
        let bom = exemplo().para_texto().unwrap();
        // versão ou prefixo errado
        assert!(Convite::de_texto(&bom.replace("/1/", "/2/")).is_err());
        assert!(Convite::de_texto("https://exemplo.com/x").is_err());
        assert!(Convite::de_texto("").is_err());
        // base64 inválido, cortado, com bytes sobrando
        assert!(Convite::de_texto(&format!("{PREFIXO}***")).is_err());
        assert!(Convite::de_texto(&bom[..bom.len() - 8]).is_err());
        let mut com_sobra = URL_SAFE_NO_PAD.decode(&bom[PREFIXO.len()..]).unwrap();
        com_sobra.push(0);
        let com_sobra = format!("{PREFIXO}{}", URL_SAFE_NO_PAD.encode(&com_sobra));
        assert!(Convite::de_texto(&com_sobra).is_err());
        // texto grande demais
        assert!(Convite::de_texto(&format!("{PREFIXO}{}", "A".repeat(600))).is_err());
    }

    #[test]
    fn nome_e_rotas_sao_validados_na_leitura_e_na_escrita() {
        let mut c = exemplo();
        c.banda_nome = "x".repeat(NOME_DA_BANDA_MAX + 1);
        // o nome longo demais só é pego na leitura (quem escreve é o host, que valida antes)
        assert!(Convite::de_texto(&c.para_texto().unwrap()).is_err());
        let mut c = exemplo();
        c.rotas = vec![Rota::Ble { servico: [1; 16] }; ROTAS_MAX + 1];
        assert!(c.para_texto().is_err());
    }

    #[test]
    fn o_qr_com_nome_de_banda_disfarcado_e_recusado() {
        // O QR pode ser de qualquer um: o nome que o músico vê antes de entrar não pode inverter a
        // ordem do texto nem esconder caracteres.
        for nome in ["Louvor\u{202E}", "\u{2066}Louvor", "Lou\u{200B}vor"] {
            let mut c = exemplo();
            c.banda_nome = nome.into();
            assert!(
                Convite::de_texto(&c.para_texto().unwrap()).is_err(),
                "{nome:?} passou pelo QR"
            );
        }
    }
}
