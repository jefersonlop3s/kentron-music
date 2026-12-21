//! As chaves e os identificadores (ADR-0037, decisão 2).
//!
//! - **Aparelho:** par X25519 gerado no primeiro uso; é a chave estática do Noise.
//! - **Banda:** par Ed25519 criado no host; assina a lista de membros. O `band_id` é o hash da
//!   chave pública da banda, então quem recebe uma credencial confere que ela é *daquela* banda
//!   sem confiar em campo nenhum.
//!
//! A chave privada nunca é logada (o `Debug` a esconde) e é apagada da memória ao sair de escopo.
//! Guardá-la é do cofre do sistema (Keychain, Keystore): `codificar` devolve os bytes para isso.

use std::fmt;

use ed25519_dalek::{Signature, Signer, SigningKey, Verifier, VerifyingKey};
use sha2::{Digest, Sha256};
use snow::{Builder, params::NoiseParams};
use zeroize::Zeroize;

use crate::{
    codec::{Escritor, Leitor, aleatorio},
    erro::Erro,
};

/// O protocolo Noise do pareamento, sem alteração do padrão.
pub const PROTOCOLO_NOISE: &str = "Noise_XK_25519_ChaChaPoly_BLAKE2s";

pub(crate) fn parametros() -> NoiseParams {
    // O texto é uma constante do padrão: não parsear é defeito de build, não de dado.
    PROTOCOLO_NOISE
        .parse()
        .expect("PROTOCOLO_NOISE é um nome de protocolo Noise válido")
}

/// 32 bytes secretos, apagados ao sair de escopo e escondidos do `Debug`.
#[derive(Clone, PartialEq, Eq)]
pub struct Segredo([u8; 32]);

impl Segredo {
    pub fn novo(bytes: [u8; 32]) -> Self {
        Self(bytes)
    }

    pub fn aleatorio() -> Result<Self, Erro> {
        Ok(Self(aleatorio::<32>()?))
    }

    pub fn expor(&self) -> &[u8; 32] {
        &self.0
    }
}

impl Drop for Segredo {
    fn drop(&mut self) {
        self.0.zeroize();
    }
}

impl fmt::Debug for Segredo {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        f.write_str("Segredo(…)")
    }
}

/// O par X25519 do aparelho (a chave estática do Noise).
#[derive(Clone)]
pub struct ChaveDoAparelho {
    privada: Segredo,
    publica: [u8; 32],
}

impl ChaveDoAparelho {
    pub fn gerar() -> Result<Self, Erro> {
        let par = Builder::new(parametros())
            .generate_keypair()
            .map_err(|_| Erro::Handshake)?;
        let privada: [u8; 32] = par
            .private
            .as_slice()
            .try_into()
            .map_err(|_| Erro::Handshake)?;
        let publica: [u8; 32] = par
            .public
            .as_slice()
            .try_into()
            .map_err(|_| Erro::Handshake)?;
        Ok(Self {
            privada: Segredo(privada),
            publica,
        })
    }

    pub fn publica(&self) -> &[u8; 32] {
        &self.publica
    }

    pub(crate) fn privada(&self) -> &[u8; 32] {
        self.privada.expor()
    }

    /// O identificador de 64 bits do aparelho nos cabeçalhos da sessão.
    pub fn id(&self) -> u64 {
        id_do_aparelho(&self.publica)
    }

    /// Para o cofre do sistema (versão, privada, pública).
    pub fn codificar(&self) -> Vec<u8> {
        let mut e = Escritor::novo();
        e.u8(1).fixo(self.privada.expor()).fixo(&self.publica);
        e.fim()
    }

    pub fn decodificar(bytes: &[u8]) -> Result<Self, Erro> {
        let mut l = Leitor::novo(bytes);
        if l.u8()? != 1 {
            return Err(Erro::EstadoInvalido("versão da chave do aparelho"));
        }
        let privada = l.fixo::<32>()?;
        let publica = l.fixo::<32>()?;
        l.fim()?;
        Ok(Self {
            privada: Segredo(privada),
            publica,
        })
    }
}

impl fmt::Debug for ChaveDoAparelho {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        write!(f, "ChaveDoAparelho(id={:016x})", self.id())
    }
}

/// O par Ed25519 da banda (só o host o tem).
#[derive(Clone)]
pub struct ChaveDaBanda {
    semente: Segredo,
    chave: SigningKey,
}

impl ChaveDaBanda {
    pub fn gerar() -> Result<Self, Erro> {
        Ok(Self::da_semente(Segredo::aleatorio()?))
    }

    pub(crate) fn da_semente(semente: Segredo) -> Self {
        let chave = SigningKey::from_bytes(semente.expor());
        Self { semente, chave }
    }

    pub(crate) fn semente(&self) -> &Segredo {
        &self.semente
    }

    pub fn publica(&self) -> [u8; 32] {
        self.chave.verifying_key().to_bytes()
    }

    pub fn id(&self) -> [u8; 16] {
        id_da_banda(&self.publica())
    }

    pub(crate) fn assinar(&self, mensagem: &[u8]) -> [u8; 64] {
        self.chave.sign(mensagem).to_bytes()
    }
}

impl fmt::Debug for ChaveDaBanda {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        f.write_str("ChaveDaBanda(…)")
    }
}

/// Confere uma assinatura da banda (modo estrito: rejeita assinaturas maleáveis).
pub(crate) fn verificar(publica: &[u8; 32], mensagem: &[u8], assinatura: &[u8; 64]) -> bool {
    let Ok(chave) = VerifyingKey::from_bytes(publica) else {
        return false;
    };
    let assinatura = Signature::from_bytes(assinatura);
    chave.verify(mensagem, &assinatura).is_ok()
}

fn resumo(dominio: &[u8], publica: &[u8; 32]) -> [u8; 32] {
    let mut h = Sha256::new();
    h.update(dominio);
    h.update(publica);
    h.finalize().into()
}

/// O `band_id`: 16 bytes do hash da chave pública da banda.
pub fn id_da_banda(publica: &[u8; 32]) -> [u8; 16] {
    let r = resumo(b"kentron-band-id-v1", publica);
    let mut id = [0u8; 16];
    id.copy_from_slice(&r[..16]);
    id
}

/// O identificador de 64 bits de um aparelho, derivado da chave pública (sem coordenação).
pub fn id_do_aparelho(publica: &[u8; 32]) -> u64 {
    let r = resumo(b"kentron-device-id-v1", publica);
    let mut id = [0u8; 8];
    id.copy_from_slice(&r[..8]);
    u64::from_be_bytes(id)
}

#[cfg(test)]
mod testes {
    use super::*;

    /// O único `expect` de produção do crate (A-8 da auditoria) parseia uma
    /// constante: este teste prova que ela é um nome de protocolo Noise válido e
    /// que é o padrão XK de curva 25519, ChaChaPoly e BLAKE2s, sem alteração.
    #[test]
    fn o_nome_do_protocolo_noise_e_valido_e_e_o_do_padrao() {
        assert_eq!(PROTOCOLO_NOISE, "Noise_XK_25519_ChaChaPoly_BLAKE2s");
        let parametros = parametros();
        assert_eq!(parametros.name, PROTOCOLO_NOISE);
    }

    #[test]
    fn chaves_sao_distintas_e_ida_e_volta() {
        let (a, b) = (
            ChaveDoAparelho::gerar().unwrap(),
            ChaveDoAparelho::gerar().unwrap(),
        );
        assert_ne!(a.publica(), b.publica());
        assert_ne!(a.id(), b.id());
        let c = ChaveDoAparelho::decodificar(&a.codificar()).unwrap();
        assert_eq!(c.publica(), a.publica());
        assert_eq!(c.privada(), a.privada());
        assert!(ChaveDoAparelho::decodificar(&a.codificar()[..40]).is_err());
        let mut ruim = a.codificar();
        ruim[0] = 9;
        assert!(ChaveDoAparelho::decodificar(&ruim).is_err());
    }

    #[test]
    fn debug_nao_vaza_a_privada() {
        let a = ChaveDoAparelho::gerar().unwrap();
        let texto = format!("{a:?} {:?}", Segredo::novo([0xAB; 32]));
        let hex_privada: String = a.privada().iter().map(|b| format!("{b:02x}")).collect();
        assert!(!texto.contains(&hex_privada));
        assert!(!texto.to_lowercase().contains("abab"));
    }

    #[test]
    fn assinatura_da_banda() {
        let banda = ChaveDaBanda::gerar().unwrap();
        let outra = ChaveDaBanda::gerar().unwrap();
        let sig = banda.assinar(b"lista");
        assert!(verificar(&banda.publica(), b"lista", &sig));
        assert!(!verificar(&banda.publica(), b"outra lista", &sig));
        assert!(!verificar(&outra.publica(), b"lista", &sig));
        let mut torta = sig;
        torta[0] ^= 1;
        assert!(!verificar(&banda.publica(), b"lista", &torta));
    }

    #[test]
    fn band_id_deriva_da_chave_publica() {
        let banda = ChaveDaBanda::gerar().unwrap();
        assert_eq!(banda.id(), id_da_banda(&banda.publica()));
        assert_ne!(banda.id(), ChaveDaBanda::gerar().unwrap().id());
        // a mesma semente dá a mesma banda
        let de_novo = ChaveDaBanda::da_semente(banda.semente().clone());
        assert_eq!(de_novo.publica(), banda.publica());
    }

    #[test]
    fn ids_gerados_em_serie_nao_se_repetem() {
        use std::collections::HashSet;
        let mut bandas = HashSet::new();
        let mut aparelhos = HashSet::new();
        for _ in 0..256 {
            assert!(bandas.insert(ChaveDaBanda::gerar().unwrap().id()));
            assert!(aparelhos.insert(ChaveDoAparelho::gerar().unwrap().id()));
        }
    }
}
