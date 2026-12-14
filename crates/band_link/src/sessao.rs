//! A sessão cifrada, **uma chave por par** host–membro (ADR-0037, decisão 7 e emenda 1;
//! E-006 F5.12).
//!
//! Cada datagrama da sessão ao vivo vira: um **cabeçalho em claro, mas autenticado** (versão,
//! banda, remetente, execução e contador) e o texto cifrado com **XChaCha20-Poly1305** sob a
//! chave **do par** que conversa. O host tem uma chave por membro; o membro tem só a dele. Por
//! isso um membro **não consegue falar como outro** (nem como o líder): quem não tem a chave do
//! par não produz um datagrama que o par aceite. O receptor descarta o que não decifra, o remetente
//! que não é o esperado e o que se repete, com **janela por execução**.
//!
//! Isso fecha os defeitos medidos no E-006 F5.3 — duas bandas na mesma rede não se misturam (chaves
//! e `band_id` diferentes) e a sessão de uma execução não ignora a de outra (o contador é por
//! execução) — e o achado A-1 da auditoria (o remetente deixa de ser uma alegação).
//!
//! Limite conhecido: a janela anti-repetição vive na memória. Quem reabre o app esquece o que viu,
//! e um datagrama gravado de antes pode ser aceito **uma vez** de novo (o `seq` da aplicação, que o
//! seguidor já confere, é a segunda barreira).

use chacha20poly1305::{
    Key, XChaCha20Poly1305, XNonce,
    aead::{Aead, KeyInit, Payload},
};

use std::sync::{
    Arc,
    atomic::{AtomicU32, Ordering},
};

use crate::{
    codec::aleatorio,
    erro::Erro,
    identidade::{Segredo, id_do_aparelho},
};

/// A versão do fio. Muda só com mudança de formato (a 2 tirou a época e passou a chave por par; a 3
/// pôs a **geração** da âncora no cabeçalho, ADR-0037 emenda 2).
pub const VERSAO_DO_FIO: u8 = 3;
/// Bytes do cabeçalho: versão, banda, remetente, execução, contador e geração.
pub const CABECALHO: usize = 1 + 16 + 8 + 8 + 8 + 4;
/// A etiqueta de autenticação do Poly1305.
pub const ETIQUETA: usize = 16;
/// Quantos contadores recentes a janela lembra, por execução.
pub const JANELA: u64 = 64;
/// Quantas execuções o receptor lembra ao mesmo tempo.
pub const JANELAS_MAX: usize = 256;

#[derive(Debug, Clone, PartialEq, Eq)]
struct Cabecalho {
    banda: [u8; 16],
    remetente: u64,
    execucao: u64,
    contador: u64,
    /// A geração da âncora que quem manda conhece (sobe a cada tomada, emenda 2).
    geracao: u32,
}

impl Cabecalho {
    fn escrever(&self) -> [u8; CABECALHO] {
        let mut b = [0u8; CABECALHO];
        b[0] = VERSAO_DO_FIO;
        b[1..17].copy_from_slice(&self.banda);
        b[17..25].copy_from_slice(&self.remetente.to_be_bytes());
        b[25..33].copy_from_slice(&self.execucao.to_be_bytes());
        b[33..41].copy_from_slice(&self.contador.to_be_bytes());
        b[41..45].copy_from_slice(&self.geracao.to_be_bytes());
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
            remetente: u64_em(17),
            execucao: u64_em(25),
            contador: u64_em(33),
            geracao: u32::from_be_bytes([b[41], b[42], b[43], b[44]]),
        })
    }

    /// 24 bytes únicos por (chave do par, remetente, execução, contador). Os dois lados do par
    /// usam a mesma chave, mas têm remetentes diferentes, então nunca repetem um nonce.
    fn nonce(&self) -> XNonce {
        let mut n = [0u8; 24];
        n[..8].copy_from_slice(&self.remetente.to_be_bytes());
        n[8..16].copy_from_slice(&self.execucao.to_be_bytes());
        n[16..].copy_from_slice(&self.contador.to_be_bytes());
        XNonce::from(n)
    }
}

/// Banda e remetente do datagrama, sem decifrar nada: o host precisa saber **de quem** é para
/// achar a chave do par. Nada aqui é confiável até o `Receptor::abrir` decifrar.
pub(crate) fn origem_do(datagrama: &[u8]) -> Result<([u8; 16], u64), ErroDaSessao> {
    let c = Cabecalho::ler(datagrama)?;
    Ok((c.banda, c.remetente))
}

/// Quem manda: um contador por execução, sempre crescente.
pub struct Cifra {
    banda: [u8; 16],
    chave: Segredo,
    remetente: u64,
    execucao: u64,
    proximo: u64,
    /// A geração que vai no cabeçalho. É compartilhada: o músico a divide com o receptor, e o que
    /// o receptor aprende (uma âncora nova) passa a ir nos datagramas seguintes.
    geracao: Arc<AtomicU32>,
}

impl Cifra {
    /// `chave` é a do par; `remetente_publica` é a chave pública deste aparelho, de onde deriva o
    /// id do remetente.
    pub fn nova(
        banda: [u8; 16],
        chave: &Segredo,
        remetente_publica: &[u8; 32],
    ) -> Result<Self, Erro> {
        Ok(Self {
            banda,
            chave: chave.clone(),
            remetente: id_do_aparelho(remetente_publica),
            execucao: u64::from_be_bytes(aleatorio::<8>()?),
            proximo: 1,
            geracao: Arc::new(AtomicU32::new(1)),
        })
    }

    /// Passa a usar `geracao` (compartilhada) no cabeçalho de cada datagrama.
    pub fn com_geracao(mut self, geracao: Arc<AtomicU32>) -> Self {
        self.geracao = geracao;
        self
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
            remetente: self.remetente,
            execucao: self.execucao,
            contador,
            geracao: self.geracao.load(Ordering::Acquire),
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
    /// O cabeçalho diz que veio de quem não é o par deste receptor: nem tenta decifrar.
    RemetenteInesperado,
    /// O host não tem membro com esse remetente (nunca teve, saiu ou foi removido).
    Desconhecido,
    /// Não decifra: outra chave, cabeçalho ou texto adulterado.
    NaoDecifra,
    /// Já visto (ou velho demais para a janela).
    Repetido,
    /// Veio de uma âncora de geração **mais velha** que a que este aparelho já viu: a âncora foi
    /// substituída e esta ainda fala (emenda 2).
    GeracaoAntiga,
    /// Esta âncora foi substituída por uma geração mais nova e não opera mais (emenda 2).
    Superado,
}

/// Um datagrama aberto.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Aberto {
    pub remetente: u64,
    pub execucao: u64,
    pub contador: u64,
    /// A geração da âncora que o remetente conhecia (autenticada pelo cabeçalho).
    pub geracao: u32,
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

/// Quem recebe, de **um** par: confere banda e remetente, decifra e só então olha a janela.
pub struct Receptor {
    banda: [u8; 16],
    chave: Segredo,
    /// O único remetente que este receptor aceita (o outro lado do par).
    esperado: u64,
    /// execução → janela; a mais recente fica no fim.
    janelas: Vec<(u64, Janela)>,
    /// Do lado do músico: a maior geração já vista, compartilhada com a cifra. Sem ela (o host)
    /// o receptor não confere geração: a que um membro declara no cabeçalho é só dica para o
    /// transporte (a âncora só se rebaixa diante de uma prova assinada pela banda).
    geracao: Option<Arc<AtomicU32>>,
}

impl Receptor {
    /// `chave` é a do par; `esperado_publica` é a chave pública do outro lado do par.
    pub fn novo(banda: [u8; 16], chave: &Segredo, esperado_publica: &[u8; 32]) -> Self {
        Self {
            banda,
            chave: chave.clone(),
            esperado: id_do_aparelho(esperado_publica),
            janelas: Vec::new(),
            geracao: None,
        }
    }

    /// Faz o receptor recusar o que vier de uma âncora de geração **menor** que a já vista e
    /// anotar (em `geracao`) a maior que ouvir.
    pub fn com_geracao(mut self, geracao: Arc<AtomicU32>) -> Self {
        self.geracao = Some(geracao);
        self
    }

    pub fn abrir(&mut self, datagrama: &[u8]) -> Result<Aberto, ErroDaSessao> {
        let cabecalho = Cabecalho::ler(datagrama)?;
        if cabecalho.banda != self.banda {
            return Err(ErroDaSessao::OutraBanda);
        }
        if cabecalho.remetente != self.esperado {
            return Err(ErroDaSessao::RemetenteInesperado);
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
        // A geração só vale depois de decifrar (o cabeçalho é autenticado, mas só aqui sabemos que
        // quem mandou tem a chave do par): uma âncora velha que ainda fala é descartada.
        if let Some(vista) = &self.geracao
            && cabecalho.geracao < vista.load(Ordering::Acquire)
        {
            return Err(ErroDaSessao::GeracaoAntiga);
        }
        // Só aqui a janela é tocada: quem não tem a chave não consegue envenená-la.
        let ix = match self
            .janelas
            .iter()
            .position(|(e, _)| *e == cabecalho.execucao)
        {
            Some(i) => i,
            None => {
                if self.janelas.len() >= JANELAS_MAX {
                    self.janelas.remove(0);
                }
                self.janelas.push((cabecalho.execucao, Janela::default()));
                self.janelas.len() - 1
            }
        };
        if !self.janelas[ix].1.aceitar(cabecalho.contador) {
            return Err(ErroDaSessao::Repetido);
        }
        let usada = self.janelas.remove(ix);
        self.janelas.push(usada);
        if let Some(vista) = &self.geracao {
            vista.fetch_max(cabecalho.geracao, Ordering::AcqRel);
        }
        Ok(Aberto {
            remetente: cabecalho.remetente,
            execucao: cabecalho.execucao,
            contador: cabecalho.contador,
            geracao: cabecalho.geracao,
            claro,
        })
    }
}

#[cfg(test)]
mod testes {
    use super::*;

    const LIDER: [u8; 32] = [9; 32];
    const MEMBRO: [u8; 32] = [10; 32];

    /// Um par: quem manda é o líder; quem recebe espera o líder.
    fn par(banda: u8, chave: u8) -> (Cifra, Receptor) {
        let k = Segredo::novo([chave; 32]);
        (
            Cifra::nova([banda; 16], &k, &LIDER).unwrap(),
            Receptor::novo([banda; 16], &k, &LIDER),
        )
    }

    #[test]
    fn selar_e_abrir() {
        let (mut c, mut r) = par(1, 7);
        let claro = br#"{"t":"pos","musica":"m1","indice":4}"#;
        let dg = c.selar(claro).unwrap();
        assert_eq!(dg.len(), CABECALHO + claro.len() + ETIQUETA);
        let aberto = r.abrir(&dg).unwrap();
        assert_eq!(aberto.claro, claro);
        assert_eq!(aberto.contador, 1);
        assert_eq!(aberto.remetente, id_do_aparelho(&LIDER));
        assert_eq!(r.abrir(&c.selar(b"dois").unwrap()).unwrap().contador, 2);
    }

    #[test]
    fn o_texto_nao_aparece_no_fio() {
        let (mut c, _) = par(1, 7);
        let claro = b"musica-secreta-do-ensaio";
        let dg = c.selar(claro).unwrap();
        assert!(!dg.windows(claro.len()).any(|w| w == claro));
    }

    #[test]
    fn repeticao_e_descartada_mesmo_fora_de_ordem() {
        let (mut c, mut r) = par(1, 7);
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
        let (mut c, mut r) = par(1, 7);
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
        let (mut c1, _) = par(1, 7);
        let (_, mut r2) = par(2, 7);
        // mesma chave por azar, bandas diferentes: o `band_id` já separa
        assert_eq!(
            r2.abrir(&c1.selar(b"x").unwrap()),
            Err(ErroDaSessao::OutraBanda)
        );
        // mesma banda, chave diferente: não decifra
        let (mut c3, _) = par(1, 7);
        let (_, mut r4) = par(1, 8);
        assert_eq!(
            r4.abrir(&c3.selar(b"x").unwrap()),
            Err(ErroDaSessao::NaoDecifra)
        );
    }

    #[test]
    fn a_execucao_nova_do_mesmo_remetente_continua_sendo_ouvida() {
        // O defeito do E-006 F5.3 (b): com um contador global, quem reabria o app começava em 1 e
        // o seguidor, que já tinha visto números maiores, o ignorava. O contador é por execução.
        let (mut antigo, mut r) = par(1, 7);
        for _ in 0..200 {
            r.abrir(&antigo.selar(b"x").unwrap()).unwrap();
        }
        let (c, _) = par(1, 7);
        let mut reaberto = c.com_execucao(u64::MAX);
        assert_eq!(
            r.abrir(&reaberto.selar(b"voltei").unwrap())
                .unwrap()
                .contador,
            1
        );
    }

    #[test]
    fn cada_byte_virado_e_descartado_pelo_motivo_certo() {
        let (mut c, mut r) = par(1, 7);
        let dg = c.selar(b"posicao").unwrap();
        for i in 0..dg.len() {
            let mut ruim = dg.clone();
            ruim[i] ^= 1;
            let esperado = match i {
                0 => ErroDaSessao::Versao,
                1..=16 => ErroDaSessao::OutraBanda,
                17..=24 => ErroDaSessao::RemetenteInesperado,
                _ => ErroDaSessao::NaoDecifra, // execução, contador, texto e etiqueta
            };
            assert_eq!(r.abrir(&ruim), Err(esperado), "byte {i}");
        }
        // cortado, vazio, só cabeçalho
        assert_eq!(r.abrir(&dg[..dg.len() - 1]), Err(ErroDaSessao::NaoDecifra));
        assert_eq!(r.abrir(&[]), Err(ErroDaSessao::Curto));
        assert_eq!(r.abrir(&dg[..CABECALHO]), Err(ErroDaSessao::Curto));
        // e o datagrama bom ainda abre: nada acima envenenou a janela
        assert!(r.abrir(&dg).is_ok());
    }

    #[test]
    fn um_membro_nao_fala_como_o_lider_nem_como_outro_membro() {
        // A-1 da auditoria, corrigido pela emenda 1: cada par tem a sua chave. O membro A tem a
        // chave do par dele e nenhuma outra, então o que ele sela com o remetente do líder (ou do
        // membro B) não abre no receptor de quem ele quer enganar.
        let banda = [1u8; 16];
        let (k_a, k_b) = (Segredo::novo([0xA; 32]), Segredo::novo([0xB; 32]));
        let b_publica = [0x0B; 32];
        // B espera o líder e usa a chave do par B–líder
        let mut b_ouve_o_lider = Receptor::novo(banda, &k_b, &LIDER);
        // o líder espera B (e A) cada um com a chave do respectivo par
        let mut lider_ouve_b = Receptor::novo(banda, &k_b, &b_publica);

        // A sela, com a chave do par dele, fingindo ser o líder: B não decifra
        let mut a_finge_lider = Cifra::nova(banda, &k_a, &LIDER).unwrap();
        assert_eq!(
            b_ouve_o_lider.abrir(&a_finge_lider.selar(b"vai para a pagina 9").unwrap()),
            Err(ErroDaSessao::NaoDecifra)
        );
        // A sela fingindo ser B, e manda ao líder: não decifra com a chave do par B
        let mut a_finge_b = Cifra::nova(banda, &k_a, &b_publica).unwrap();
        assert_eq!(
            lider_ouve_b.abrir(&a_finge_b.selar(b"ack de B").unwrap()),
            Err(ErroDaSessao::NaoDecifra)
        );
        // e A sendo A, com a chave dele, é o que o par A aceita
        let mut a_ouve_o_lider = Receptor::novo(banda, &k_a, &LIDER);
        let mut lider_para_a = Cifra::nova(banda, &k_a, &LIDER).unwrap();
        assert!(
            a_ouve_o_lider
                .abrir(&lider_para_a.selar(b"para A").unwrap())
                .is_ok()
        );
        // o mesmo datagrama do líder para A não abre no receptor de B (chave de outro par)
        assert_eq!(
            b_ouve_o_lider.abrir(&lider_para_a.selar(b"para A").unwrap()),
            Err(ErroDaSessao::NaoDecifra)
        );
    }

    #[test]
    fn o_receptor_so_aceita_o_remetente_do_par() {
        // Mesmo com a chave certa, um datagrama com outro remetente é descartado antes de decifrar
        // (o host ouve cada membro com um receptor próprio, que espera só aquele membro).
        let k = Segredo::novo([7; 32]);
        let mut r = Receptor::novo([1; 16], &k, &LIDER);
        let mut outro = Cifra::nova([1; 16], &k, &MEMBRO).unwrap();
        assert_eq!(
            r.abrir(&outro.selar(b"x").unwrap()),
            Err(ErroDaSessao::RemetenteInesperado)
        );
        let mut certo = Cifra::nova([1; 16], &k, &LIDER).unwrap();
        assert!(r.abrir(&certo.selar(b"x").unwrap()).is_ok());
    }

    #[test]
    fn a_memoria_de_janelas_tem_teto() {
        let (c, mut r) = par(1, 7);
        let _ = c;
        let k = Segredo::novo([7; 32]);
        for i in 0..(JANELAS_MAX as u64 + 50) {
            let mut c = Cifra::nova([1; 16], &k, &LIDER).unwrap().com_execucao(i);
            r.abrir(&c.selar(b"x").unwrap()).unwrap();
        }
        assert_eq!(r.janelas.len(), JANELAS_MAX);
    }

    #[test]
    fn o_receptor_com_geracao_recusa_a_mais_velha_e_aprende_a_mais_nova() {
        let k = Segredo::novo([7; 32]);
        let vista = Arc::new(AtomicU32::new(1));
        let mut r = Receptor::novo([1; 16], &k, &LIDER).com_geracao(vista.clone());
        let ancora = |g: u32| {
            Cifra::nova([1; 16], &k, &LIDER)
                .unwrap()
                .com_geracao(Arc::new(AtomicU32::new(g)))
        };
        let (mut g2, mut g3, mut g4) = (ancora(2), ancora(3), ancora(4));

        assert_eq!(r.abrir(&g3.selar(b"a").unwrap()).unwrap().geracao, 3);
        assert_eq!(vista.load(Ordering::Acquire), 3, "aprendeu a geração");
        // uma âncora de geração mais velha, mesmo autêntica, é descartada e não ensina nada
        assert_eq!(
            r.abrir(&g2.selar(b"b").unwrap()),
            Err(ErroDaSessao::GeracaoAntiga)
        );
        assert_eq!(vista.load(Ordering::Acquire), 3);
        // a mesma geração segue sendo ouvida; a mais nova sobe a marca
        assert!(r.abrir(&g3.selar(b"c").unwrap()).is_ok());
        assert_eq!(r.abrir(&g4.selar(b"d").unwrap()).unwrap().geracao, 4);
        assert_eq!(vista.load(Ordering::Acquire), 4);
        assert_eq!(
            r.abrir(&g3.selar(b"e").unwrap()),
            Err(ErroDaSessao::GeracaoAntiga)
        );
    }

    #[test]
    fn a_geracao_forjada_nao_ensina_nada_ao_receptor() {
        let k = Segredo::novo([7; 32]);
        let vista = Arc::new(AtomicU32::new(1));
        let mut r = Receptor::novo([1; 16], &k, &LIDER).com_geracao(vista.clone());
        let mut c = Cifra::nova([1; 16], &k, &LIDER)
            .unwrap()
            .com_geracao(Arc::new(AtomicU32::new(2)));
        let dg = c.selar(b"x").unwrap();
        // alguém sem a chave sobe a geração no cabeçalho (bytes 41..45): a etiqueta não confere
        let mut forjado = dg.clone();
        forjado[41..45].copy_from_slice(&u32::MAX.to_be_bytes());
        assert_eq!(r.abrir(&forjado), Err(ErroDaSessao::NaoDecifra));
        assert_eq!(vista.load(Ordering::Acquire), 1);
        // um datagrama de quem tem a chave de outro par também não conta
        let outro = Segredo::novo([8; 32]);
        let mut e = Cifra::nova([1; 16], &outro, &LIDER)
            .unwrap()
            .com_geracao(Arc::new(AtomicU32::new(9)));
        assert_eq!(
            r.abrir(&e.selar(b"x").unwrap()),
            Err(ErroDaSessao::NaoDecifra)
        );
        assert_eq!(vista.load(Ordering::Acquire), 1);
        // e o datagrama verdadeiro ainda abre: nada acima envenenou a janela
        assert!(r.abrir(&dg).is_ok());
    }

    #[test]
    fn sem_geracao_o_receptor_aceita_qualquer_uma_e_a_cifra_usa_a_compartilhada() {
        let k = Segredo::novo([7; 32]);
        // o lado do host não confere geração (a do cabeçalho de um membro é só dica)
        let mut r = Receptor::novo([1; 16], &k, &LIDER);
        for g in [1, 5, 2] {
            let mut c = Cifra::nova([1; 16], &k, &LIDER)
                .unwrap()
                .com_geracao(Arc::new(AtomicU32::new(g)));
            assert_eq!(r.abrir(&c.selar(b"x").unwrap()).unwrap().geracao, g);
        }
        // a geração é compartilhada: o que o receptor do músico ouve vai no que a cifra manda
        let vista = Arc::new(AtomicU32::new(1));
        let mut do_membro = Cifra::nova([1; 16], &k, &MEMBRO)
            .unwrap()
            .com_geracao(vista.clone());
        let mut ouve = Receptor::novo([1; 16], &k, &LIDER).com_geracao(vista.clone());
        let mut confere = Receptor::novo([1; 16], &k, &MEMBRO);
        assert_eq!(
            confere
                .abrir(&do_membro.selar(b"a").unwrap())
                .unwrap()
                .geracao,
            1
        );
        let mut nova = Cifra::nova([1; 16], &k, &LIDER)
            .unwrap()
            .com_geracao(Arc::new(AtomicU32::new(5)));
        ouve.abrir(&nova.selar(b"b").unwrap()).unwrap();
        assert_eq!(
            confere
                .abrir(&do_membro.selar(b"c").unwrap())
                .unwrap()
                .geracao,
            5
        );
    }

    #[test]
    fn origem_sem_decifrar() {
        let (mut c, _) = par(3, 7);
        let dg = c.selar(b"x").unwrap();
        assert_eq!(origem_do(&dg), Ok(([3; 16], id_do_aparelho(&LIDER))));
        assert_eq!(origem_do(&dg[..10]), Err(ErroDaSessao::Curto));
        let mut v = dg.clone();
        v[0] = 1; // a versão 1 (com época) não é mais falada
        assert_eq!(origem_do(&v), Err(ErroDaSessao::Versao));
    }

    /// A resposta conhecida do fio: chave, banda, remetente, execução e contador fixos dão sempre
    /// os mesmos bytes. Se um `cargo update` mudar o fio em silêncio, este teste reprova. Os bytes
    /// esperados foram conferidos contra uma implementação independente (HChaCha20 e
    /// ChaCha20-Poly1305 em Python), não contra esta. Fio 3 (emenda 2): a geração (`00000001`)
    /// vai depois do contador, dentro dos dados autenticados.
    #[test]
    fn resposta_conhecida_do_fio() {
        let chave = Segredo::novo(core::array::from_fn(|i| i as u8));
        let mut c = Cifra::nova([0xB0; 16], &chave, &[0x11; 32])
            .unwrap()
            .com_execucao(0x0102_0304_0506_0708);
        c.proximo = 0x2A;
        c.remetente = 0xA1A2_A3A4_A5A6_A7A8;
        let dg = c.selar(b"kentron").unwrap();
        let hex: String = dg.iter().map(|b| format!("{b:02x}")).collect();
        assert_eq!(hex, RESPOSTA_CONHECIDA, "o fio mudou");
    }

    const RESPOSTA_CONHECIDA: &str = "03b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0a1a2a3a4a5a6a7a80102030405060708000000000000002a00000001e6b165a55272c97f78db808be582ec5dcc8d55e1d29524";
}
