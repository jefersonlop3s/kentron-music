//! Codificação binária mínima e **canônica**: a mesma estrutura dá sempre os mesmos bytes
//! (a assinatura da lista de membros depende disso). Inteiros em big-endian; bytes e textos
//! com prefixo de tamanho de 2 bytes.

use crate::erro::Erro;

#[derive(Default)]
pub(crate) struct Escritor(Vec<u8>);

impl Escritor {
    pub(crate) fn novo() -> Self {
        Self(Vec::new())
    }

    pub(crate) fn u8(&mut self, v: u8) -> &mut Self {
        self.0.push(v);
        self
    }

    pub(crate) fn u16(&mut self, v: u16) -> &mut Self {
        self.0.extend_from_slice(&v.to_be_bytes());
        self
    }

    pub(crate) fn u32(&mut self, v: u32) -> &mut Self {
        self.0.extend_from_slice(&v.to_be_bytes());
        self
    }

    pub(crate) fn u64(&mut self, v: u64) -> &mut Self {
        self.0.extend_from_slice(&v.to_be_bytes());
        self
    }

    /// Bytes de tamanho fixo e conhecido de quem lê (sem prefixo).
    pub(crate) fn fixo(&mut self, v: &[u8]) -> &mut Self {
        self.0.extend_from_slice(v);
        self
    }

    /// Bytes com prefixo de tamanho. Mais de 65535 bytes é erro de quem chama.
    pub(crate) fn bytes(&mut self, v: &[u8]) -> Result<&mut Self, Erro> {
        let n = u16::try_from(v.len()).map_err(|_| Erro::Protocolo("campo grande demais"))?;
        self.u16(n);
        self.0.extend_from_slice(v);
        Ok(self)
    }

    pub(crate) fn texto(&mut self, v: &str) -> Result<&mut Self, Erro> {
        self.bytes(v.as_bytes())
    }

    pub(crate) fn fim(self) -> Vec<u8> {
        self.0
    }
}

pub(crate) struct Leitor<'a> {
    dados: &'a [u8],
    pos: usize,
}

impl<'a> Leitor<'a> {
    pub(crate) fn novo(dados: &'a [u8]) -> Self {
        Self { dados, pos: 0 }
    }

    fn pegar(&mut self, n: usize) -> Result<&'a [u8], Erro> {
        let fim = self
            .pos
            .checked_add(n)
            .filter(|&f| f <= self.dados.len())
            .ok_or(Erro::Protocolo("mensagem cortada"))?;
        let fatia = &self.dados[self.pos..fim];
        self.pos = fim;
        Ok(fatia)
    }

    pub(crate) fn u8(&mut self) -> Result<u8, Erro> {
        Ok(self.pegar(1)?[0])
    }

    pub(crate) fn u16(&mut self) -> Result<u16, Erro> {
        let b = self.pegar(2)?;
        Ok(u16::from_be_bytes([b[0], b[1]]))
    }

    pub(crate) fn u32(&mut self) -> Result<u32, Erro> {
        let b = self.pegar(4)?;
        Ok(u32::from_be_bytes([b[0], b[1], b[2], b[3]]))
    }

    pub(crate) fn u64(&mut self) -> Result<u64, Erro> {
        let b = self.pegar(8)?;
        let mut a = [0u8; 8];
        a.copy_from_slice(b);
        Ok(u64::from_be_bytes(a))
    }

    pub(crate) fn fixo<const N: usize>(&mut self) -> Result<[u8; N], Erro> {
        let mut a = [0u8; N];
        a.copy_from_slice(self.pegar(N)?);
        Ok(a)
    }

    pub(crate) fn bytes(&mut self) -> Result<&'a [u8], Erro> {
        let n = usize::from(self.u16()?);
        self.pegar(n)
    }

    /// Texto UTF-8 com prefixo de tamanho. A validação de conteúdo é de quem chama.
    pub(crate) fn texto(&mut self) -> Result<String, Erro> {
        String::from_utf8(self.bytes()?.to_vec()).map_err(|_| Erro::Protocolo("texto não é UTF-8"))
    }

    /// Exige que o que sobrou seja só preenchimento de zeros (mensagens de tamanho fixo).
    pub(crate) fn resto_e_zero(&self) -> Result<(), Erro> {
        if self.dados[self.pos..].iter().all(|&b| b == 0) {
            Ok(())
        } else {
            Err(Erro::Protocolo("preenchimento com bytes que não são zero"))
        }
    }

    /// Exige que tudo tenha sido lido: sobra é mensagem adulterada ou de outra versão.
    pub(crate) fn fim(&self) -> Result<(), Erro> {
        if self.pos == self.dados.len() {
            Ok(())
        } else {
            Err(Erro::Protocolo("bytes sobrando"))
        }
    }
}

/// Compara em tempo constante (o token não vaza por tempo de resposta).
pub(crate) fn iguais(a: &[u8], b: &[u8]) -> bool {
    use subtle::ConstantTimeEq;
    // O tamanho não é segredo (o token tem sempre 16 bytes); o conteúdo é comparado sem desvio.
    a.len() == b.len() && bool::from(a.ct_eq(b))
}

/// Entropia do sistema; falhou, estoura.
pub(crate) fn aleatorio<const N: usize>() -> Result<[u8; N], Erro> {
    let mut a = [0u8; N];
    getrandom::fill(&mut a).map_err(|_| Erro::Entropia)?;
    Ok(a)
}

/// Os pontos de código de **formato** (categoria `Cf` do Unicode) que um nome **não pode** ter: os
/// controles de direção do texto (que invertem a ordem visual e deixam um nome imitar outro), os
/// espaços e junções de largura zero e as marcas invisíveis. Ficam de fora de propósito o U+200C e o
/// U+200D (separador e junção de largura zero): sem eles um emoji composto e as escritas persa e
/// indianas quebram. Cada faixa é `(início, fim)` inclusive; `tools/verificar_formato_unicode.py`
/// confere esta tabela contra a categoria `Cf` do Unicode.
const FORMATO_RECUSADO: &[(u32, u32)] = &[
    (0x00AD, 0x00AD),
    (0x0600, 0x0605),
    (0x061C, 0x061C),
    (0x06DD, 0x06DD),
    (0x070F, 0x070F),
    (0x0890, 0x0891),
    (0x08E2, 0x08E2),
    (0x180E, 0x180E),
    (0x200B, 0x200B),
    (0x200E, 0x200F),
    (0x202A, 0x202E),
    (0x2060, 0x2064),
    (0x2066, 0x206F),
    (0xFEFF, 0xFEFF),
    (0xFFF9, 0xFFFB),
    (0x110BD, 0x110BD),
    (0x110CD, 0x110CD),
    (0x13430, 0x1343F),
    (0x1BCA0, 0x1BCA3),
    (0x1D173, 0x1D17A),
    (0xE0001, 0xE0001),
    (0xE0020, 0xE007F),
];

fn formato_recusado(c: char) -> bool {
    let c = u32::from(c);
    FORMATO_RECUSADO.iter().any(|&(a, b)| (a..=b).contains(&c))
}

pub(crate) fn formato_recusado_publico(c: char) -> bool {
    formato_recusado(c)
}

/// Caracteres que **desenham em branco** e não são `Cf` (por isso não estão em
/// [`FORMATO_RECUSADO`]): preenchimentos de hangul (U+115F, U+1160, U+3164,
/// U+FFA0) e o padrão braille vazio (U+2800). A lista de glifos invisíveis é
/// aberta por natureza; estes são os medidos na auditoria (N-14) e os únicos
/// que a regra fecha sem quebrar nome legítimo.
fn desenha_em_branco(c: char) -> bool {
    matches!(
        c,
        '\u{115F}' | '\u{1160}' | '\u{17B4}' | '\u{17B5}' | '\u{2800}' | '\u{3164}' | '\u{FFA0}'
    )
}

fn e_juncao(c: char) -> bool {
    c == '\u{200C}' || c == '\u{200D}'
}

fn nome_dentro_do_limite(nome: &str, max: usize, estrito: bool) -> Result<String, Erro> {
    let aparado = nome.trim();
    let ruim =
        |c: char| c.is_control() || (estrito && (formato_recusado(c) || desenha_em_branco(c)));
    if aparado.is_empty() || aparado.len() > max || aparado.chars().any(ruim) {
        return Err(Erro::NomeInvalido);
    }
    // Junções de largura zero ficam permitidas **entre** conteúdo visível (o
    // emoji composto e três escritas dependem delas), nunca nas pontas nem
    // sozinhas: um nome só de junções/espaços não desenha nada na lista.
    if estrito {
        let primeiro = aparado.chars().next();
        let ultimo = aparado.chars().next_back();
        if primeiro.is_some_and(e_juncao) || ultimo.is_some_and(e_juncao) {
            return Err(Erro::NomeInvalido);
        }
        if aparado.chars().all(|c| c.is_whitespace() || e_juncao(c)) {
            return Err(Erro::NomeInvalido);
        }
    }
    Ok(aparado.to_owned())
}

/// Nome de banda ou de aparelho que vem **de fora**: digitado pelo músico, num pedido de entrada ou
/// num QR. Não vazio, no máximo `max` bytes, sem caractere de controle e sem os de formato que
/// disfarçam o nome (ver [`FORMATO_RECUSADO`]).
pub(crate) fn nome_valido(nome: &str, max: usize) -> Result<String, Erro> {
    nome_dentro_do_limite(nome, max, true)
}

/// Nome que **já foi aceito** por quem é de confiança: a lista que a banda assinou e o estado que o
/// aparelho gravou no cofre. Recusa só o controle: uma banda criada antes da regra do formato não
/// pode ficar trancada do lado de fora. Quem escreve um nome novo passa por [`nome_valido`].
pub(crate) fn nome_gravado(nome: &str, max: usize) -> Result<String, Erro> {
    nome_dentro_do_limite(nome, max, false)
}

#[cfg(test)]
mod testes {
    use super::*;

    #[test]
    fn ida_e_volta() {
        let mut e = Escritor::novo();
        e.u8(7).u16(513).u32(70_000).u64(1 << 40).fixo(&[1, 2, 3]);
        e.texto("violão").unwrap();
        let b = e.fim();
        let mut l = Leitor::novo(&b);
        assert_eq!(l.u8().unwrap(), 7);
        assert_eq!(l.u16().unwrap(), 513);
        assert_eq!(l.u32().unwrap(), 70_000);
        assert_eq!(l.u64().unwrap(), 1 << 40);
        assert_eq!(l.fixo::<3>().unwrap(), [1, 2, 3]);
        assert_eq!(l.texto().unwrap(), "violão");
        l.fim().unwrap();
    }

    #[test]
    fn cortado_e_sobra_sao_recusados() {
        let mut e = Escritor::novo();
        e.u32(1);
        let b = e.fim();
        assert!(Leitor::novo(&b[..3]).u32().is_err());
        let mut l = Leitor::novo(&b);
        l.u16().unwrap();
        assert!(l.fim().is_err(), "sobrou 2 bytes");
        // um prefixo de tamanho que passa do fim
        assert!(Leitor::novo(&[0xFF, 0xFF, 1]).bytes().is_err());
    }

    #[test]
    fn comparacao_e_nomes() {
        assert!(iguais(b"abc", b"abc"));
        assert!(!iguais(b"abc", b"abd"));
        assert!(!iguais(b"abc", b"ab"));
        assert_eq!(nome_valido("  Banda do Zé ", 48).unwrap(), "Banda do Zé");
        assert!(nome_valido("", 48).is_err());
        assert!(nome_valido("   ", 48).is_err());
        assert!(nome_valido("a\nb", 48).is_err());
        assert!(nome_valido(&"x".repeat(49), 48).is_err());
    }

    #[test]
    fn nome_de_fora_recusa_o_formato_que_disfarca() {
        // Os controles de direção invertem a ordem visual; o espaço de largura zero e o joiner de
        // palavra somem; a marca de ordem de bytes e as etiquetas também.
        for ruim in [
            "Jo\u{202E}ao",
            "Jo\u{202D}ao",
            "Jo\u{2066}ao",
            "Jo\u{2069}ao",
            "Jo\u{200E}ao",
            "Jo\u{200F}ao",
            "Jo\u{061C}ao",
            "Jo\u{200B}ao",
            "Jo\u{2060}ao",
            "Jo\u{00AD}ao",
            "Jo\u{FEFF}ao",
            "Jo\u{E0041}ao",
            "\u{202E}Ana",
        ] {
            assert!(
                nome_valido(ruim, 48).is_err(),
                "{ruim:?} devia ser recusado"
            );
        }
    }

    #[test]
    fn nome_de_fora_aceita_o_que_um_nome_de_verdade_tem() {
        for bom in [
            "João da Guitarra",
            "Zoë Müller",
            "Lúcia 🎸",
            // emoji composto (junção de largura zero) e as duas escritas que dependem dela
            "👨\u{200D}🎤 Davi",
            "می\u{200C}خواهم",
            "क्\u{200D}ष",
            "李小龍",
            "O'Brien-Smith Jr.",
        ] {
            assert!(nome_valido(bom, 48).is_ok(), "{bom:?} devia ser aceito");
        }
    }

    #[test]
    fn nome_de_fora_precisa_mostrar_alguma_coisa() {
        for vazio in [
            "\u{200D}",
            "\u{200C}\u{200D}",
            "\u{200D} \u{200C}",
            " \u{200D}\u{200D} ",
        ] {
            assert!(
                nome_valido(vazio, 48).is_err(),
                "{vazio:?} não desenha nada"
            );
        }
        // Uma letra ao lado das junções basta; as junções nas pontas não.
        assert!(nome_valido("a\u{200D}b", 48).is_ok());
        assert!(nome_valido("\u{200D}a\u{200D}", 48).is_err());
        // Preenchimentos que desenham em branco (fora do Cf) são recusados (N-14).
        for branco in [
            "\u{3164}",
            "\u{2800}",
            "\u{115F}",
            "\u{FFA0}",
            "Ana\u{3164}",
        ] {
            assert!(
                nome_valido(branco, 48).is_err(),
                "{branco:?} desenha em branco"
            );
        }
        // O que já está gravado segue abrindo (a regra nova é só para o que vem de fora).
        assert!(nome_gravado("\u{200D}", 48).is_ok());
    }

    #[test]
    fn nome_ja_gravado_recusa_so_o_controle() {
        // Estado ou lista assinada de antes da regra: abre, para não trancar a banda de fora.
        assert!(nome_gravado("Jo\u{202E}ao", 48).is_ok());
        assert!(nome_gravado("Jo\u{200B}ao", 48).is_ok());
        assert!(nome_gravado("a\nb", 48).is_err());
        assert!(nome_gravado("", 48).is_err());
        assert!(nome_gravado(&"x".repeat(49), 48).is_err());
    }

    #[test]
    fn a_tabela_de_formato_esta_em_ordem_e_sem_sobreposicao() {
        for janela in FORMATO_RECUSADO.windows(2) {
            assert!(
                janela[0].0 <= janela[0].1,
                "faixa invertida {:?}",
                janela[0]
            );
            assert!(janela[0].1 < janela[1].0, "fora de ordem ou sobreposta");
        }
        let ultima = FORMATO_RECUSADO[FORMATO_RECUSADO.len() - 1];
        assert!(ultima.0 <= ultima.1);
    }
}
