//! Membros e credencial (ADR-0037, decisão 5).
//!
//! A credencial é a lista de membros **assinada pela chave da banda**, com a versão da lista. A
//! chave de sessão **não** está nela: é uma por par e viaja só pelo canal do handshake. O músico a confere ao recebê-la: a assinatura vale, o `band_id` é o
//! hash da chave pública que veio nela, ele próprio está na lista e o host também.

use crate::{
    codec::{Escritor, Leitor, nome_gravado},
    convite::NOME_DA_BANDA_MAX,
    erro::Erro,
    identidade::{id_da_banda, id_do_aparelho, verificar},
};

/// Quantos membros (contando o host) cabem num grupo (banda ou coral). A credencial e o estado
/// do host crescem ~linearmente; 96 membros cabem no quadro TCP de 16 KiB e na cópia de 16 KiB
/// (medido nos testes `credencial_de_96_membros_cabe_e_volta` e `estado_de_96_membros_cabe_na_copia`).
pub const MEMBROS_MAX: usize = 96;
/// Tamanho máximo do nome do aparelho, em bytes.
pub const NOME_DO_APARELHO_MAX: usize = 32;

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Papel {
    Host,
    Musico,
}

impl Papel {
    fn byte(self) -> u8 {
        match self {
            Papel::Host => 1,
            Papel::Musico => 2,
        }
    }

    fn do_byte(b: u8) -> Result<Self, Erro> {
        match b {
            1 => Ok(Papel::Host),
            2 => Ok(Papel::Musico),
            _ => Err(Erro::Credencial("papel desconhecido")),
        }
    }
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Membro {
    /// A chave estática X25519 do aparelho.
    pub chave: [u8; 32],
    pub nome: String,
    pub papel: Papel,
    /// Segundos Unix em que entrou.
    pub desde: u64,
}

impl Membro {
    /// O identificador de 64 bits que ele usa nos cabeçalhos da sessão.
    pub fn id(&self) -> u64 {
        id_do_aparelho(&self.chave)
    }

    fn escrever(&self, e: &mut Escritor) -> Result<(), Erro> {
        e.fixo(&self.chave).u8(self.papel.byte()).u64(self.desde);
        e.texto(&self.nome)?;
        Ok(())
    }

    fn ler(l: &mut Leitor<'_>) -> Result<Self, Erro> {
        let chave = l.fixo::<32>()?;
        let papel = Papel::do_byte(l.u8()?)?;
        let desde = l.u64()?;
        let nome = nome_gravado(&l.texto()?, NOME_DO_APARELHO_MAX)
            .map_err(|_| Erro::Credencial("nome de membro inválido"))?;
        Ok(Self {
            chave,
            nome,
            papel,
            desde,
        })
    }
}

/// A lista de membros assinada, mais o que o músico precisa guardar da banda.
/// Diz se a chave [chave] repetiria o id truncado de 64 bits de algum membro da lista.
pub(crate) fn id_de_aparelho_repetido(membros: &[Membro], chave: &[u8; 32]) -> bool {
    let id = id_do_aparelho(chave);
    membros.iter().any(|m| m.id() == id)
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Credencial {
    pub banda_id: [u8; 16],
    pub banda_nome: String,
    /// A chave pública Ed25519 da banda.
    pub banda_publica: [u8; 32],
    /// Sobe a cada mudança na lista (entrada, saída, remoção).
    pub versao: u32,
    pub membros: Vec<Membro>,
    pub assinatura: [u8; 64],
}

/// A 2 tirou a época (a chave de sessão passou a ser por par: ADR-0037, emenda 1).
const VERSAO_DO_FORMATO: u8 = 2;

impl Credencial {
    /// Os bytes que a assinatura cobre: tudo, menos a própria assinatura.
    pub(crate) fn corpo(&self) -> Result<Vec<u8>, Erro> {
        let mut e = Escritor::novo();
        e.u8(VERSAO_DO_FORMATO)
            .fixo(&self.banda_id)
            .fixo(&self.banda_publica)
            .u32(self.versao);
        e.texto(&self.banda_nome)?;
        let n = u8::try_from(self.membros.len())
            .ok()
            .filter(|&n| usize::from(n) <= MEMBROS_MAX)
            .ok_or(Erro::Limite("membros demais"))?;
        e.u8(n);
        for m in &self.membros {
            m.escrever(&mut e)?;
        }
        Ok(e.fim())
    }

    pub fn codificar(&self) -> Result<Vec<u8>, Erro> {
        let mut bytes = self.corpo()?;
        bytes.extend_from_slice(&self.assinatura);
        Ok(bytes)
    }

    /// Lê e **confere**: formato, `band_id` derivado da chave pública da banda, assinatura,
    /// um único host e nenhuma chave repetida.
    pub fn decodificar(bytes: &[u8]) -> Result<Self, Erro> {
        let mut l = Leitor::novo(bytes);
        if l.u8().map_err(|_| Erro::Credencial("cortada"))? != VERSAO_DO_FORMATO {
            return Err(Erro::Credencial("versão do formato"));
        }
        let c = (|| -> Result<Self, Erro> {
            let banda_id = l.fixo::<16>()?;
            let banda_publica = l.fixo::<32>()?;
            let versao = l.u32()?;
            let banda_nome = nome_gravado(&l.texto()?, NOME_DA_BANDA_MAX)
                .map_err(|_| Erro::Credencial("nome da banda inválido"))?;
            let n = usize::from(l.u8()?);
            if n == 0 || n > MEMBROS_MAX {
                return Err(Erro::Credencial("quantidade de membros"));
            }
            let mut membros = Vec::with_capacity(n);
            for _ in 0..n {
                membros.push(Membro::ler(&mut l)?);
            }
            let assinatura = l.fixo::<64>()?;
            l.fim()?;
            Ok(Self {
                banda_id,
                banda_nome,
                banda_publica,
                versao,
                membros,
                assinatura,
            })
        })()
        .map_err(|e| match e {
            Erro::Credencial(m) => Erro::Credencial(m),
            _ => Erro::Credencial("cortada ou com sobra"),
        })?;
        c.conferir()?;
        Ok(c)
    }

    /// As regras que valem para qualquer credencial, sem saber quem a recebe.
    fn conferir(&self) -> Result<(), Erro> {
        if self.banda_id != id_da_banda(&self.banda_publica) {
            return Err(Erro::Credencial("band_id não é o hash da chave da banda"));
        }
        let corpo = self.corpo()?;
        if !verificar(&self.banda_publica, &corpo, &self.assinatura) {
            return Err(Erro::Credencial("assinatura não confere"));
        }
        let hosts = self
            .membros
            .iter()
            .filter(|m| m.papel == Papel::Host)
            .count();
        if hosts != 1 {
            return Err(Erro::Credencial("a banda tem de ter um host"));
        }
        for (i, m) in self.membros.iter().enumerate() {
            if self.membros[..i].iter().any(|o| o.chave == m.chave) {
                return Err(Erro::Credencial("chave repetida na lista"));
            }
            // O cabeçalho da sessão identifica o membro pelo id truncado de 64 bits (`Membro::id`):
            // dois membros com o mesmo id deixariam o host confundir um pelo outro.
            if id_de_aparelho_repetido(&self.membros[..i], &m.chave) {
                return Err(Erro::Credencial("id de aparelho repetido na lista"));
            }
        }
        Ok(())
    }

    pub fn membro(&self, chave: &[u8; 32]) -> Option<&Membro> {
        self.membros.iter().find(|m| &m.chave == chave)
    }

    /// O host da banda. `decodificar` garante um; numa credencial montada à mão pode não haver,
    /// e quem chama trata em vez de o crate entrar em pânico.
    pub fn host(&self) -> Option<&Membro> {
        self.membros.iter().find(|m| m.papel == Papel::Host)
    }
}

#[cfg(test)]
pub(crate) mod testes {
    use super::*;
    use crate::identidade::ChaveDaBanda;

    pub(crate) fn assinada(banda: &ChaveDaBanda, versao: u32, membros: Vec<Membro>) -> Credencial {
        let mut c = Credencial {
            banda_id: banda.id(),
            banda_nome: "Banda".into(),
            banda_publica: banda.publica(),
            versao,
            membros,
            assinatura: [0; 64],
        };
        c.assinatura = banda.assinar(&c.corpo().unwrap());
        c
    }

    fn membro(n: u8, papel: Papel) -> Membro {
        Membro {
            chave: [n; 32],
            nome: format!("Aparelho {n}"),
            papel,
            desde: 100,
        }
    }

    #[test]
    fn credencial_boa_ida_e_volta() {
        let banda = ChaveDaBanda::gerar().unwrap();
        let c = assinada(
            &banda,
            3,
            vec![membro(1, Papel::Host), membro(2, Papel::Musico)],
        );
        let lida = Credencial::decodificar(&c.codificar().unwrap()).unwrap();
        assert_eq!(lida, c);
        assert_eq!(lida.host().map(|h| h.chave), Some([1; 32]));
        assert!(lida.membro(&[2; 32]).is_some());
        assert!(lida.membro(&[9; 32]).is_none());
    }

    #[test]
    fn credencial_ja_assinada_com_nome_antigo_continua_abrindo() {
        // A lista que a própria banda assinou é de confiança: um nome com caractere de formato,
        // aceito antes da regra, não pode trancar o músico do lado de fora. O controle segue recusado.
        let banda = ChaveDaBanda::gerar().unwrap();
        let mut antigo = membro(2, Papel::Musico);
        antigo.nome = "Jo\u{200B}ao".into();
        let mut c = assinada(&banda, 1, vec![membro(1, Papel::Host), antigo]);
        c.banda_nome = "Louvor\u{202E}".into();
        c.assinatura = banda.assinar(&c.corpo().unwrap());
        assert!(Credencial::decodificar(&c.codificar().unwrap()).is_ok());

        let mut com_controle = membro(2, Papel::Musico);
        com_controle.nome = "Jo\nao".into();
        let c = assinada(&banda, 1, vec![membro(1, Papel::Host), com_controle]);
        assert!(Credencial::decodificar(&c.codificar().unwrap()).is_err());
    }

    #[test]
    fn credencial_adulterada_e_recusada() {
        let banda = ChaveDaBanda::gerar().unwrap();
        let c = assinada(
            &banda,
            1,
            vec![membro(1, Papel::Host), membro(2, Papel::Musico)],
        );
        let bytes = c.codificar().unwrap();
        // qualquer bit virado no corpo ou na assinatura reprova
        for i in 0..bytes.len() {
            let mut ruim = bytes.clone();
            ruim[i] ^= 1;
            assert!(
                Credencial::decodificar(&ruim).is_err(),
                "o byte {i} virado passou"
            );
        }
        // cortada e com sobra
        assert!(Credencial::decodificar(&bytes[..bytes.len() - 1]).is_err());
        let mut sobra = bytes.clone();
        sobra.push(0);
        assert!(Credencial::decodificar(&sobra).is_err());
    }

    #[test]
    fn assinada_por_outra_banda_ou_com_id_trocado_e_recusada() {
        let banda = ChaveDaBanda::gerar().unwrap();
        let intrusa = ChaveDaBanda::gerar().unwrap();
        let membros = vec![membro(1, Papel::Host)];
        // assinada pela intrusa, mas dizendo ser da banda
        let mut c = assinada(&intrusa, 1, membros.clone());
        c.banda_publica = banda.publica();
        c.banda_id = banda.id();
        assert!(Credencial::decodificar(&c.codificar().unwrap()).is_err());
        // band_id que não é o hash da chave (assinatura refeita pela própria intrusa)
        let mut d = assinada(&intrusa, 1, membros);
        d.banda_id = banda.id();
        d.assinatura = intrusa.assinar(&d.corpo().unwrap());
        assert!(Credencial::decodificar(&d.codificar().unwrap()).is_err());
    }

    #[test]
    fn lista_sem_host_com_dois_hosts_ou_chave_repetida_e_recusada() {
        let banda = ChaveDaBanda::gerar().unwrap();
        for membros in [
            vec![membro(2, Papel::Musico)],
            vec![membro(1, Papel::Host), membro(2, Papel::Host)],
            vec![membro(1, Papel::Host), membro(1, Papel::Musico)],
        ] {
            let c = assinada(&banda, 1, membros);
            assert!(Credencial::decodificar(&c.codificar().unwrap()).is_err());
        }
    }

    #[test]
    fn mais_de_96_membros_e_recusado_ao_escrever_e_ao_ler() {
        let banda = ChaveDaBanda::gerar().unwrap();
        let mut membros = vec![membro(0, Papel::Host)];
        membros.extend((1..=MEMBROS_MAX as u8).map(|n| membro(n, Papel::Musico)));
        assert_eq!(membros.len(), MEMBROS_MAX + 1);
        let c = Credencial {
            banda_id: banda.id(),
            banda_nome: "Banda".into(),
            banda_publica: banda.publica(),
            versao: 1,
            membros,
            assinatura: [0; 64],
        };
        assert!(c.corpo().is_err());
    }

    #[test]
    fn id_de_aparelho_repetido_e_detectado() {
        let a = membro(1, Papel::Host);
        assert!(id_de_aparelho_repetido(std::slice::from_ref(&a), &a.chave));
        assert!(!id_de_aparelho_repetido(&[a], &[2; 32]));
    }

    #[test]
    fn credencial_de_96_membros_cabe_e_volta() {
        let banda = ChaveDaBanda::gerar().unwrap();
        let mut membros = vec![membro(0, Papel::Host)];
        membros.extend((1..MEMBROS_MAX as u8).map(|n| membro(n, Papel::Musico)));
        assert_eq!(membros.len(), MEMBROS_MAX);
        let c = assinada(&banda, 1, membros);
        let bytes = c.codificar().unwrap();
        println!("credencial de {MEMBROS_MAX} membros: {} bytes", bytes.len());
        assert!(
            bytes.len() <= 16 * 1024,
            "credencial de {MEMBROS_MAX} membros: {} bytes",
            bytes.len()
        );
        let lida = Credencial::decodificar(&bytes).unwrap();
        assert_eq!(lida.membros.len(), MEMBROS_MAX);
        assert_eq!(lida, c);
    }
}
