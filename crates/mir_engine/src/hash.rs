//! sha256 de arquivo, em blocos — a identidade de conteúdo do projeto.
//!
//! Uma implementação só, usada por quem precisa afirmar "este arquivo é
//! aquele": a ponte (áudio e pesos), o CLI (manifesto dos stems) e a importação
//! de stems feitos no host. O `sha2` já estava na árvore de dependências
//! (MIT/Apache-2.0), então não é dependência nova — é um consumidor a mais.

use sha2::{Digest, Sha256};
use std::io::Read;
use std::path::Path;

/// O sha256 do **conteúdo** do arquivo, em hex.
///
/// Lê em blocos de 1 MiB: identifica gravação de dezenas de MB e pesos de 130 MB
/// sem carregar o arquivo inteiro na memória (o pico de RAM importa no aparelho).
///
/// # Errors
///
/// Devolve erro quando o arquivo não pode ser aberto ou lido.
pub fn hash_arquivo(caminho: &Path) -> Result<String, String> {
    let mut arquivo =
        std::fs::File::open(caminho).map_err(|erro| format!("{}: {erro}", caminho.display()))?;
    let mut hasher = Sha256::new();
    let mut bloco = vec![0u8; 1 << 20];
    loop {
        let lidos = arquivo
            .read(&mut bloco)
            .map_err(|erro| format!("{}: {erro}", caminho.display()))?;
        if lidos == 0 {
            break;
        }
        hasher.update(&bloco[..lidos]);
    }
    Ok(format!("{:x}", hasher.finalize()))
}

/// O sha256 de um buffer, em hex. Usado para derivar a **chave de cache** de um
/// mixdown (conteúdo + ganhos) sem passar por disco.
#[must_use]
pub fn hash_bytes(dados: &[u8]) -> String {
    let mut hasher = Sha256::new();
    hasher.update(dados);
    format!("{:x}", hasher.finalize())
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn hash_de_conteudo_conhecido() {
        let dir = std::env::temp_dir().join(format!("kentron-hash-{}", std::process::id()));
        std::fs::create_dir_all(&dir).expect("dir");
        let caminho = dir.join("abc.txt");
        std::fs::write(&caminho, b"abc").expect("gravar");
        let hash = hash_arquivo(&caminho).expect("hash");
        assert_eq!(
            hash,
            "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"
        );
        let _ = std::fs::remove_dir_all(&dir);
    }

    #[test]
    fn hash_de_arquivo_ausente_falha() {
        assert!(hash_arquivo(Path::new("/nao/existe")).is_err());
    }
}
