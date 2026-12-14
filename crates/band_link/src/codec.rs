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

/// Nome de banda ou de aparelho: não vazio, no máximo `max` bytes, sem caractere de controle.
pub(crate) fn nome_valido(nome: &str, max: usize) -> Result<String, Erro> {
    let aparado = nome.trim();
    if aparado.is_empty() || aparado.len() > max || aparado.chars().any(char::is_control) {
        return Err(Erro::NomeInvalido);
    }
    Ok(aparado.to_owned())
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
}
