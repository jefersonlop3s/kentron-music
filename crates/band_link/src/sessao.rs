//! A sessão cifrada (ADR-0037, decisão 7; E-006 F5.12).
//!
//! Cada datagrama da sessão ao vivo vira: um **cabeçalho em claro, mas autenticado** (versão,
//! banda, época, remetente, execução e contador) e o texto cifrado com **XChaCha20-Poly1305** sob
//! a chave da época. O receptor descarta o que não decifra, a época que não é a sua e o que se
//! repete, com **janela por remetente e execução**.
//!
//! Isso fecha os dois defeitos medidos no E-006 F5.3: duas bandas na mesma rede não se misturam
//! (chaves diferentes) e um líder novo deixa de ser ignorado (o contador é **por remetente**, não
//! global).
//!
//! Limite conhecido: a janela anti-repetição vive na memória. Quem reabre o app esquece o que viu,
//! e um datagrama gravado de antes pode ser aceito **uma vez** de novo (o `seq` da aplicação, que o
//! seguidor já confere, é a segunda barreira).

use chacha20poly1305::{
    Key, XChaCha20Poly1305, XNonce,
    aead::{Aead, KeyInit, Payload},
};

use crate::{
    codec::aleatorio,
    erro::Erro,
    identidade::{Segredo, id_do_aparelho},
};

/// A versão do fio. Muda só com mudança de formato.
pub const VERSAO_DO_FIO: u8 = 1;
/// Bytes do cabeçalho: versão, banda, época, remetente, execução e contador.
pub const CABECALHO: usize = 1 + 16 + 4 + 8 + 8 + 8;
/// A etiqueta de autenticação do Poly1305.
pub const ETIQUETA: usize = 16;
/// Quantos contadores recentes a janela lembra, por remetente e execução.
pub const JANELA: u64 = 64;
/// Quantos pares (remetente, execução) o receptor lembra ao mesmo tempo.
pub const JANELAS_MAX: usize = 256;

#[derive(Debug, Clone, PartialEq, Eq)]
struct Cabecalho {
    banda: [u8; 16],
    epoca: u32,
    remetente: u64,
    execucao: u64,
    contador: u64,
}

impl Cabecalho {
    fn escrever(&self) -> [u8; CABECALHO] {
        let mut b = [0u8; CABECALHO];
        b[0] = VERSAO_DO_FIO;
        b[1..17].copy_from_slice(&self.banda);
        b[17..21].copy_from_slice(&self.epoca.to_be_bytes());
        b[21..29].copy_from_slice(&self.remetente.to_be_bytes());
        b[29..37].copy_from_slice(&self.execucao.to_be_bytes());
        b[37..45].copy_from_slice(&self.contador.to_be_bytes());
        b
    }

    fn ler(b: &[u8]) -> Result<Self, ErroDaSessao> {
        if b.len() < CABECALHO + ETIQUETA {
            return Err(ErroDaSessao::Curto);
        }
        if b[0] != VERSAO_DO_FIO {
            return Err(ErroDaSessao::Versao);
        }
        let u64_em = |de: usize| {
            let mut a = [0u8; 8];
            a.copy_from_slice(&b[de..de + 8]);
            u64::from_be_bytes(a)
        };
        let mut banda = [0u8; 16];
        banda.copy_from_slice(&b[1..17]);
        Ok(Self {
            banda,
            epoca: u32::from_be_bytes([b[17], b[18], b[19], b[20]]),
            remetente: u64_em(21),
            execucao: u64_em(29),
            contador: u64_em(37),
        })
    }

    /// 24 bytes únicos por (chave, remetente, execução, contador).
    fn nonce(&self) -> XNonce {
        let mut n = [0u8; 24];
        n[..8].copy_from_slice(&self.remetente.to_be_bytes());
        n[8..16].copy_from_slice(&self.execucao.to_be_bytes());
        n[16..].copy_from_slice(&self.contador.to_be_bytes());
        XNonce::from(n)
    }
}

/// Quem manda: um contador por execução, sempre crescente.
pub struct Cifra {
    banda: [u8; 16],
    epoca: u32,
    chave: Segredo,
    remetente: u64,
    execucao: u64,
    proximo: u64,
}

impl Cifra {
    /// `remetente_publica` é a chave pública deste aparelho; o id do remetente deriva dela.
    pub fn nova(
        banda: [u8; 16],
        epoca: u32,
        chave: &Segredo,
        remetente_publica: &[u8; 32],
    ) -> Result<Self, Erro> {
        Ok(Self {
            banda,
            epoca,
            chave: chave.clone(),
            remetente: id_do_aparelho(remetente_publica),
            execucao: u64::from_be_bytes(aleatorio::<8>()?),
            proximo: 1,
        })
    }

    #[cfg(test)]
    pub(crate) fn com_execucao(mut self, execucao: u64) -> Self {
        self.execucao = execucao;
        self
    }

    /// Sela um datagrama: cabeçalho ‖ cifrado ‖ etiqueta. O contador anda a cada chamada.
    pub fn selar(&mut self, claro: &[u8]) -> Result<Vec<u8>, Erro> {
        let contador = self.proximo;
        self.proximo = contador
            .checked_add(1)
            .ok_or(Erro::Limite("contador da sessão esgotado"))?;
        let cabecalho = Cabecalho {
            banda: self.banda,
            epoca: self.epoca,
            remetente: self.remetente,
            execucao: self.execucao,
            contador,
        };
        let cab = cabecalho.escrever();
        let cifrado = XChaCha20Poly1305::new(&Key::from(*self.chave.expor()))
            .encrypt(
                &cabecalho.nonce(),
                Payload {
                    msg: claro,
                    aad: &cab,
                },
            )
            .map_err(|_| Erro::Handshake)?;
        let mut saida = Vec::with_capacity(CABECALHO + cifrado.len());
        saida.extend_from_slice(&cab);
        saida.extend_from_slice(&cifrado);
        Ok(saida)
    }
}

/// Por que um datagrama foi descartado.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum ErroDaSessao {
    /// Menor que um cabeçalho com etiqueta.
    Curto,
    /// Versão do fio que este aparelho não fala.
    Versao,
    /// De outra banda: nem tenta decifrar.
    OutraBanda,
    /// De uma época mais nova que a deste aparelho: a chave nova ainda não chegou (renovar).
    EpocaNova { recebida: u32 },
    /// De uma época já encerrada.
    EpocaAntiga { recebida: u32 },
    /// Não decifra: outra chave, cabeçalho ou texto adulterado.
    NaoDecifra,
    /// Já visto (ou velho demais para a janela).
    Repetido,
}

/// Um datagrama aberto.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Aberto {
    pub remetente: u64,
    pub execucao: u64,
    pub contador: u64,
    pub claro: Vec<u8>,
}

#[derive(Debug, Clone, Copy, Default)]
struct Janela {
    maior: u64,
    /// Bit `i` = o contador `maior - i` já foi visto.
    mapa: u64,
}

impl Janela {
    /// Aceita (e registra) o contador, ou diz que se repete.
    fn aceitar(&mut self, contador: u64) -> bool {
        if contador == 0 {
            return false; // o contador começa em 1
        }
        if contador > self.maior {
            let salto = contador - self.maior;
            self.mapa = if salto >= JANELA {
                0
            } else {
                self.mapa << salto
            };
            self.mapa |= 1;
            self.maior = contador;
            return true;
        }
        let atraso = self.maior - contador;
        if atraso >= JANELA {
            return false;
        }
        let bit = 1u64 << atraso;
        if self.mapa & bit != 0 {
            return false;
        }
        self.mapa |= bit;
        true
    }
}

/// Quem recebe: confere época e banda, decifra e só então olha a janela.
pub struct Receptor {
    banda: [u8; 16],
    epoca: u32,
    chave: Segredo,
    /// (remetente, execução) → janela; o mais recente fica no fim.
    janelas: Vec<((u64, u64), Janela)>,
}

impl Receptor {
    pub fn novo(banda: [u8; 16], epoca: u32, chave: &Segredo) -> Self {
        Self {
            banda,
            epoca,
            chave: chave.clone(),
            janelas: Vec::new(),
        }
    }

    pub fn epoca(&self) -> u32 {
        self.epoca
    }

    pub fn abrir(&mut self, datagrama: &[u8]) -> Result<Aberto, ErroDaSessao> {
        let cabecalho = Cabecalho::ler(datagrama)?;
        if cabecalho.banda != self.banda {
            return Err(ErroDaSessao::OutraBanda);
        }
        if cabecalho.epoca > self.epoca {
            return Err(ErroDaSessao::EpocaNova {
                recebida: cabecalho.epoca,
            });
        }
        if cabecalho.epoca < self.epoca {
            return Err(ErroDaSessao::EpocaAntiga {
                recebida: cabecalho.epoca,
            });
        }
        let claro = XChaCha20Poly1305::new(&Key::from(*self.chave.expor()))
            .decrypt(
                &cabecalho.nonce(),
                Payload {
                    msg: &datagrama[CABECALHO..],
                    aad: &datagrama[..CABECALHO],
                },
            )
            .map_err(|_| ErroDaSessao::NaoDecifra)?;
        // Só aqui a janela é tocada: quem não tem a chave não consegue envenená-la.
        let par = (cabecalho.remetente, cabecalho.execucao);
        let ix = match self.janelas.iter().position(|(p, _)| *p == par) {
            Some(i) => i,
            None => {
                if self.janelas.len() >= JANELAS_MAX {
                    self.janelas.remove(0);
                }
                self.janelas.push((par, Janela::default()));
                self.janelas.len() - 1
            }
        };
        if !self.janelas[ix].1.aceitar(cabecalho.contador) {
            return Err(ErroDaSessao::Repetido);
        }
        let usada = self.janelas.remove(ix);
        self.janelas.push(usada);
        Ok(Aberto {
            remetente: cabecalho.remetente,
            execucao: cabecalho.execucao,
            contador: cabecalho.contador,
            claro,
        })
    }
}

#[cfg(test)]
mod testes {
    use super::*;

    fn par(banda: u8, epoca: u32, chave: u8, pub_remetente: u8) -> (Cifra, Receptor) {
        let k = Segredo::novo([chave; 32]);
        (
            Cifra::nova([banda; 16], epoca, &k, &[pub_remetente; 32]).unwrap(),
            Receptor::novo([banda; 16], epoca, &k),
        )
    }

    #[test]
    fn selar_e_abrir() {
        let (mut c, mut r) = par(1, 1, 7, 9);
        let claro = br#"{"t":"pos","musica":"m1","indice":4}"#;
        let dg = c.selar(claro).unwrap();
        assert_eq!(dg.len(), CABECALHO + claro.len() + ETIQUETA);
        let aberto = r.abrir(&dg).unwrap();
        assert_eq!(aberto.claro, claro);
        assert_eq!(aberto.contador, 1);
        assert_eq!(aberto.remetente, id_do_aparelho(&[9; 32]));
        assert_eq!(r.abrir(&c.selar(b"dois").unwrap()).unwrap().contador, 2);
    }

    #[test]
    fn o_texto_nao_aparece_no_fio() {
        let (mut c, _) = par(1, 1, 7, 9);
        let claro = b"musica-secreta-do-ensaio";
        let dg = c.selar(claro).unwrap();
        assert!(!dg.windows(claro.len()).any(|w| w == claro));
    }

    #[test]
    fn repeticao_e_descartada_mesmo_fora_de_ordem() {
        let (mut c, mut r) = par(1, 1, 7, 9);
        let dgs: Vec<_> = (0..5).map(|i| c.selar(&[i]).unwrap()).collect();
        assert!(r.abrir(&dgs[0]).is_ok());
        assert_eq!(r.abrir(&dgs[0]), Err(ErroDaSessao::Repetido));
        // chega fora de ordem: 3 antes de 1 e 2
        assert!(r.abrir(&dgs[3]).is_ok());
        assert!(r.abrir(&dgs[1]).is_ok());
        assert!(r.abrir(&dgs[2]).is_ok());
        assert_eq!(r.abrir(&dgs[3]), Err(ErroDaSessao::Repetido));
        assert_eq!(r.abrir(&dgs[1]), Err(ErroDaSessao::Repetido));
        assert!(r.abrir(&dgs[4]).is_ok());
    }

    #[test]
    fn contador_velho_demais_para_a_janela_e_descartado() {
        let (mut c, mut r) = par(1, 1, 7, 9);
        let primeiro = c.selar(b"a").unwrap();
        for _ in 0..JANELA + 1 {
            let dg = c.selar(b"x").unwrap();
            r.abrir(&dg).unwrap();
        }
        // o contador 1 nunca foi aberto, mas já saiu da janela
        assert_eq!(r.abrir(&primeiro), Err(ErroDaSessao::Repetido));
    }

    #[test]
    fn outra_banda_nao_se_mistura() {
        let (mut c1, _) = par(1, 1, 7, 9);
        let (_, mut r2) = par(2, 1, 7, 9);
        // mesma chave por azar, bandas diferentes: o `band_id` já separa
        assert_eq!(
            r2.abrir(&c1.selar(b"x").unwrap()),
            Err(ErroDaSessao::OutraBanda)
        );
        // mesma banda, chave diferente: não decifra
        let (mut c3, _) = par(1, 1, 7, 9);
        let (_, mut r4) = par(1, 1, 8, 9);
        assert_eq!(
            r4.abrir(&c3.selar(b"x").unwrap()),
            Err(ErroDaSessao::NaoDecifra)
        );
    }

    #[test]
    fn lider_novo_nao_e_ignorado() {
        // O defeito do E-006 F5.3 (b): com um contador global, o líder novo começava em 1 e o
        // seguidor, que já tinha visto números maiores, o ignorava.
        let k = Segredo::novo([7; 32]);
        let mut r = Receptor::novo([1; 16], 1, &k);
        let mut antigo = Cifra::nova([1; 16], 1, &k, &[9; 32]).unwrap();
        for _ in 0..200 {
            r.abrir(&antigo.selar(b"x").unwrap()).unwrap();
        }
        let mut novo = Cifra::nova([1; 16], 1, &k, &[10; 32]).unwrap();
        assert_eq!(
            r.abrir(&novo.selar(b"novo lider").unwrap())
                .unwrap()
                .contador,
            1
        );
        // e o mesmo aparelho que reabriu o app (outra execução) também volta a ser ouvido
        let mut reaberto = Cifra::nova([1; 16], 1, &k, &[9; 32])
            .unwrap()
            .com_execucao(u64::MAX);
        assert_eq!(
            r.abrir(&reaberto.selar(b"voltei").unwrap())
                .unwrap()
                .contador,
            1
        );
    }

    #[test]
    fn epoca_nova_antiga_e_adulteracao() {
        let (mut c, mut r) = par(1, 2, 7, 9);
        let dg = c.selar(b"posicao").unwrap();
        // época do cabeçalho adulterada: antes de decifrar já se vê que não é a nossa
        let mut nova = dg.clone();
        nova[20] = 3;
        assert_eq!(r.abrir(&nova), Err(ErroDaSessao::EpocaNova { recebida: 3 }));
        let mut antiga = dg.clone();
        antiga[20] = 1;
        assert_eq!(
            r.abrir(&antiga),
            Err(ErroDaSessao::EpocaAntiga { recebida: 1 })
        );
        // qualquer byte virado no cabeçalho (fora época e banda) ou no texto não decifra
        for i in (21..dg.len()).chain([0]) {
            let mut ruim = dg.clone();
            ruim[i] ^= 1;
            let e = r.abrir(&ruim).unwrap_err();
            assert!(
                matches!(e, ErroDaSessao::NaoDecifra | ErroDaSessao::Versao),
                "byte {i}: {e:?}"
            );
        }
        // cortado, vazio, só cabeçalho
        assert_eq!(r.abrir(&dg[..dg.len() - 1]), Err(ErroDaSessao::NaoDecifra));
        assert_eq!(r.abrir(&[]), Err(ErroDaSessao::Curto));
        assert_eq!(r.abrir(&dg[..CABECALHO]), Err(ErroDaSessao::Curto));
        // e o datagrama bom ainda abre: nada acima envenenou a janela
        assert!(r.abrir(&dg).is_ok());
    }

    #[test]
    fn removido_nao_decifra_a_epoca_nova() {
        // O removido guarda só a chave da época 1. Mesmo forçando o receptor dele a aceitar a
        // época 2, o texto não decifra: a chave nova nunca foi dele.
        let (k1, k2) = (Segredo::novo([1; 32]), Segredo::novo([2; 32]));
        let mut lider = Cifra::nova([1; 16], 2, &k2, &[9; 32]).unwrap();
        let dg = lider.selar(b"depois da remocao").unwrap();
        let mut removido = Receptor::novo([1; 16], 1, &k1);
        assert_eq!(
            removido.abrir(&dg),
            Err(ErroDaSessao::EpocaNova { recebida: 2 })
        );
        let mut forcado = Receptor::novo([1; 16], 2, &k1);
        assert_eq!(forcado.abrir(&dg), Err(ErroDaSessao::NaoDecifra));
        // e quem tem a chave nova abre
        assert!(Receptor::novo([1; 16], 2, &k2).abrir(&dg).is_ok());
    }

    #[test]
    fn a_memoria_de_janelas_tem_teto() {
        let k = Segredo::novo([7; 32]);
        let mut r = Receptor::novo([1; 16], 1, &k);
        for i in 0..(JANELAS_MAX as u64 + 50) {
            let mut c = Cifra::nova([1; 16], 1, &k, &[9; 32])
                .unwrap()
                .com_execucao(i);
            r.abrir(&c.selar(b"x").unwrap()).unwrap();
        }
        assert_eq!(r.janelas.len(), JANELAS_MAX);
    }

    /// A resposta conhecida do fio: chave, banda, época, remetente, execução e contador fixos dão
    /// sempre os mesmos bytes. Se um `cargo update` mudar o fio em silêncio, este teste reprova.
    /// Os bytes esperados foram conferidos contra uma implementação independente (HChaCha20 e
    /// ChaCha20-Poly1305 em Python), não contra esta.
    #[test]
    fn limite_conhecido_o_remetente_e_uma_alegacao_dentro_da_banda() {
        // Toda a banda compartilha a chave da época, então o AEAD prova "veio de alguém da
        // banda", não "veio deste membro": um membro aprovado, com a chave na mão, escreve o
        // cabeçalho com o remetente que quiser (inclusive o do líder). Está registrado na
        // auditoria (A-1) e na ADR-0037; este teste existe para que o limite seja executável e
        // para que a correção (chave por par) o faça falhar de propósito.
        let k = Segredo::novo([5; 32]);
        let lider = [0x11u8; 32];
        let mut rec = Receptor::novo([1; 16], 1, &k);
        let mut verdadeiro = Cifra::nova([1; 16], 1, &k, &lider).unwrap();
        let mut forjado = Cifra::nova([1; 16], 1, &k, &lider).unwrap(); // o músico se passa pelo líder
        let a = rec.abrir(&verdadeiro.selar(b"do lider").unwrap()).unwrap();
        let b = rec.abrir(&forjado.selar(b"forjado").unwrap()).unwrap();
        assert_eq!(a.remetente, b.remetente, "o receptor não distingue os dois");
    }

    #[test]
    fn resposta_conhecida_do_fio() {
        let chave = Segredo::novo(core::array::from_fn(|i| i as u8));
        let mut c = Cifra::nova([0xB0; 16], 7, &chave, &[0x11; 32])
            .unwrap()
            .com_execucao(0x0102_0304_0506_0708);
        c.proximo = 0x2A;
        c.remetente = 0xA1A2_A3A4_A5A6_A7A8;
        let dg = c.selar(b"kentron").unwrap();
        let hex: String = dg.iter().map(|b| format!("{b:02x}")).collect();
        assert_eq!(hex, RESPOSTA_CONHECIDA, "o fio mudou");
    }

    const RESPOSTA_CONHECIDA: &str = "01b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b000000007a1a2a3a4a5a6a7a80102030405060708000000000000002ae6b165a55272c916c854527499d979b462b8271767e8ad";
}
