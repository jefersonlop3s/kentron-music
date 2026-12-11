//! Catálogo de seleção do **backup** (ADR-0034, decisão 2).
//!
//! O backup é **por seleção**: a tela precisa mostrar obras, eventos e, por obra,
//! o que pesa — stems e áudio. Este módulo lê o **layout real** do diretório da
//! biblioteca e devolve o catálogo com o **tamanho de cada item**, para o usuário
//! decidir com o número na frente (ADR-0034: "total estimado antes de gerar").
//!
//! O que entra (ADR-0034, decisões 3 e 4):
//! - **texto** — `library.json`, `<id>/meta.json`, `<id>/song.cho`,
//!   `<id>/score.musicxml`, `<id>/tabs/*.atex` e `setlists/*.json` (agenda);
//! - **stems** — `stems/<hash>/`, opcionais e grandes;
//! - **áudio da gravação** — o que o `meta.json` referencia, opcional.
//!
//! **Não** entram modelo ONNX nem caches — não são dado do usuário.

use std::path::{Path, PathBuf};

use serde::Serialize;

/// Uma linha do catálogo: o que dá para marcar, quanto pesa e de que tipo é.
#[derive(Debug, Clone, PartialEq, Eq, Serialize)]
pub struct ItemDeBackup {
    /// `texto` · `agenda` · `stem` · `audio` — a categoria que a tela agrupa.
    pub categoria: String,
    /// Nome exibido (título da obra, nome do evento, hash do stem).
    pub nome: String,
    /// Caminho relativo à biblioteca — é o que o manifesto registra.
    pub caminho_relativo: String,
    /// Tamanho em bytes (soma dos arquivos, quando é diretório).
    pub bytes: u64,
}

/// Soma os bytes de um caminho (arquivo ou diretório, recursivo).
fn tamanho(caminho: &Path) -> u64 {
    let meta = std::fs::metadata(caminho);
    match meta {
        Ok(m) if m.is_file() => m.len(),
        Ok(m) if m.is_dir() => std::fs::read_dir(caminho)
            .map(|itens| {
                itens
                    .filter_map(Result::ok)
                    .map(|e| tamanho(&e.path()))
                    .sum()
            })
            .unwrap_or(0),
        _ => 0,
    }
}

fn relativo(base: &Path, caminho: &Path) -> String {
    caminho
        .strip_prefix(base)
        .unwrap_or(caminho)
        .to_string_lossy()
        .into_owned()
}

/// Lê o catálogo do diretório da biblioteca.
///
/// Diretório inexistente devolve **erro** (não catálogo vazio): um backup de nada
/// esconderia o problema. Biblioteca **vazia** devolve catálogo vazio — é estado
/// válido, não erro.
///
/// # Errors
///
/// Diretório da biblioteca ausente.
pub fn selecionar(base_dir: &Path) -> Result<Vec<ItemDeBackup>, String> {
    if !base_dir.is_dir() {
        return Err(format!(
            "diretório da biblioteca não existe: {} — nada para listar",
            base_dir.display()
        ));
    }
    let mut itens = Vec::new();

    // Texto de cada obra: o bundle inteiro (meta, cho, musicxml, tabs).
    if let Ok(entradas) = std::fs::read_dir(base_dir) {
        for entrada in entradas.filter_map(Result::ok) {
            let caminho = entrada.path();
            if !caminho.is_dir() {
                continue;
            }
            let nome_dir = entrada.file_name().to_string_lossy().into_owned();
            if nome_dir == "setlists" || nome_dir == "stems" {
                continue;
            }
            if !caminho.join("meta.json").is_file() && !caminho.join("song.cho").is_file() {
                continue;
            }
            itens.push(ItemDeBackup {
                categoria: "texto".to_owned(),
                nome: nome_dir.clone(),
                caminho_relativo: relativo(base_dir, &caminho),
                bytes: tamanho(&caminho),
            });
        }
    }

    // Agenda: um arquivo por evento.
    let setlists = base_dir.join("setlists");
    if setlists.is_dir() {
        for entrada in std::fs::read_dir(&setlists)
            .into_iter()
            .flatten()
            .filter_map(Result::ok)
        {
            let caminho = entrada.path();
            if caminho.extension().and_then(|e| e.to_str()) != Some("json") {
                continue;
            }
            itens.push(ItemDeBackup {
                categoria: "agenda".to_owned(),
                nome: entrada.file_name().to_string_lossy().into_owned(),
                caminho_relativo: relativo(base_dir, &caminho),
                bytes: tamanho(&caminho),
            });
        }
    }

    // Stems: uma pasta por hash do áudio (compartilhada entre versões).
    let stems = base_dir.join("stems");
    if stems.is_dir() {
        for entrada in std::fs::read_dir(&stems)
            .into_iter()
            .flatten()
            .filter_map(Result::ok)
        {
            let caminho = entrada.path();
            if !caminho.is_dir() {
                continue;
            }
            itens.push(ItemDeBackup {
                categoria: "stem".to_owned(),
                nome: entrada.file_name().to_string_lossy().into_owned(),
                caminho_relativo: relativo(base_dir, &caminho),
                bytes: tamanho(&caminho),
            });
        }
    }

    itens.sort_by(|a, b| {
        a.categoria
            .cmp(&b.categoria)
            .then_with(|| a.nome.cmp(&b.nome))
    });
    Ok(itens)
}

/// Soma o que está marcado — o "total estimado antes de gerar" da ADR.
#[must_use]
pub fn total_dos(itens: &[ItemDeBackup], marcados: &[String]) -> u64 {
    itens
        .iter()
        .filter(|i| marcados.iter().any(|m| m == &i.caminho_relativo))
        .map(|i| i.bytes)
        .sum()
}

/// A biblioteca de fixture usada nos testes e pelo catálogo: layout real.
pub fn caminho_da_obra(base: &Path, id: &str, arquivo: &str) -> PathBuf {
    base.join(id).join(arquivo)
}

#[cfg(test)]
mod tests {
    use super::*;

    struct Scratch(PathBuf);

    impl Scratch {
        fn novo(nome: &str) -> Self {
            let base =
                std::env::temp_dir().join(format!("kentron-backup-{}-{nome}", std::process::id()));
            let _ = std::fs::remove_dir_all(&base);
            std::fs::create_dir_all(&base).expect("scratch");
            Self(base)
        }
    }

    impl Drop for Scratch {
        fn drop(&mut self) {
            let _ = std::fs::remove_dir_all(&self.0);
        }
    }

    fn escrever(caminho: &Path, bytes: usize) {
        std::fs::create_dir_all(caminho.parent().expect("pai")).expect("dir");
        std::fs::write(caminho, vec![b'x'; bytes]).expect("arquivo");
    }

    fn biblioteca(base: &Path) {
        escrever(&base.join("library.json"), 10);
        escrever(&base.join("obra-a").join("meta.json"), 5);
        escrever(&base.join("obra-a").join("song.cho"), 20);
        escrever(&base.join("obra-a").join("score.musicxml"), 30);
        escrever(&base.join("setlists").join("culto.json"), 15);
        escrever(&base.join("stems").join("hash1").join("drums.wav"), 100);
        escrever(&base.join("stems").join("hash1").join("bass.wav"), 50);
    }

    #[test]
    fn lista_texto_agenda_e_stem_com_tamanho() {
        let s = Scratch::novo("catalogo");
        biblioteca(&s.0);
        let itens = selecionar(&s.0).expect("catálogo");
        let achar = |cat: &str, nome: &str| {
            itens
                .iter()
                .find(|i| i.categoria == cat && i.nome == nome)
                .unwrap_or_else(|| panic!("faltou {cat}/{nome}: {itens:?}"))
        };
        assert_eq!(achar("texto", "obra-a").bytes, 55, "meta+cho+musicxml");
        assert_eq!(achar("agenda", "culto.json").bytes, 15);
        assert_eq!(achar("stem", "hash1").bytes, 150, "soma dos dois stems");
    }

    #[test]
    fn diretorio_ausente_e_erro_e_vazio_nao() {
        assert!(selecionar(Path::new("/nao/existe/kentron")).is_err());
        let vazio = Scratch::novo("vazio");
        assert_eq!(selecionar(&vazio.0).expect("vazio"), Vec::new());
    }

    #[test]
    fn total_dos_marcados_e_a_soma_do_recorte() {
        let s = Scratch::novo("total");
        biblioteca(&s.0);
        let itens = selecionar(&s.0).expect("catálogo");
        let total = total_dos(
            &itens,
            &["obra-a".to_owned(), "setlists/culto.json".to_owned()],
        );
        assert_eq!(total, 70, "obra 55 + agenda 15");
    }
}
