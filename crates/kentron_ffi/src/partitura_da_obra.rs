//! A **partitura da banda** guardada com a música.
//!
//! Fica em `<id>/partitura_da_banda.musicxml`, na pasta da música, e por isso
//! vai no backup e volta na restauração junto com ela. É outro arquivo que o
//! `score.musicxml` do bundle, que é a notação que veio com a cifra.
//!
//! Como em `anotacao`, o `id` passa por `id_de_arquivo` antes de virar caminho,
//! e a partitura **nunca cria** a música: a pasta tem de existir.

use crate::bridge::id_de_arquivo;
use std::path::{Path, PathBuf};

const ARQUIVO: &str = "partitura_da_banda.musicxml";
const ARQUIVO_NOVO: &str = "partitura_da_banda.musicxml.novo";

fn pasta_da_obra(base_dir: &str, id: &str) -> Result<PathBuf, String> {
    let id = id_de_arquivo(id)?;
    let pasta = Path::new(base_dir).join(&id);
    if !pasta.join("meta.json").is_file() && !pasta.join("song.cho").is_file() {
        return Err(format!("obra não encontrada: {id}"));
    }
    Ok(pasta)
}

/// Guarda a partitura da música, trocando a anterior, por arquivo temporário e
/// `rename`.
///
/// # Errors
///
/// `id` que não serve de nome de arquivo, música inexistente, partitura vazia
/// ou falha de disco.
pub fn guardar_partitura_da_obra(
    base_dir: String,
    id: String,
    musicxml: String,
) -> Result<(), String> {
    let pasta = pasta_da_obra(&base_dir, &id)?;
    if musicxml.trim().is_empty() {
        return Err("partitura vazia".to_owned());
    }
    let novo = pasta.join(ARQUIVO_NOVO);
    std::fs::write(&novo, musicxml).map_err(|e| format!("{}: {e}", novo.display()))?;
    let arquivo = pasta.join(ARQUIVO);
    std::fs::rename(&novo, &arquivo).map_err(|e| format!("{}: {e}", arquivo.display()))
}

/// A partitura guardada da música; `None` quando ela não tem.
///
/// # Errors
///
/// `id` que não serve de nome de arquivo, música inexistente ou falha de disco.
pub fn ler_partitura_da_obra(base_dir: String, id: String) -> Result<Option<String>, String> {
    let arquivo = pasta_da_obra(&base_dir, &id)?.join(ARQUIVO);
    match std::fs::read_to_string(&arquivo) {
        Ok(texto) => Ok(Some(texto)),
        Err(erro) if erro.kind() == std::io::ErrorKind::NotFound => Ok(None),
        Err(erro) => Err(format!("{}: {erro}", arquivo.display())),
    }
}

/// Se a música tem partitura guardada, para a tela decidir se mostra o botão.
#[must_use]
#[flutter_rust_bridge::frb(sync)]
pub fn tem_partitura_da_obra(base_dir: String, id: String) -> bool {
    pasta_da_obra(&base_dir, &id).is_ok_and(|pasta| pasta.join(ARQUIVO).is_file())
}

#[cfg(test)]
mod testes {
    use super::*;

    struct Temp(PathBuf);

    impl Temp {
        fn novo(nome: &str) -> Self {
            let base = std::env::temp_dir()
                .join(format!("kentron-partitura-{}-{nome}", std::process::id()));
            let _ = std::fs::remove_dir_all(&base);
            std::fs::create_dir_all(&base).expect("pasta");
            Self(base)
        }

        fn texto(&self) -> String {
            self.0.to_string_lossy().into_owned()
        }

        fn musica(&self) -> String {
            crate::bridge::salvar_na_biblioteca(
                self.texto(),
                "santo".into(),
                "{title: Santo}\n[C]um".into(),
                None,
            )
            .expect("música");
            "santo".to_owned()
        }
    }

    impl Drop for Temp {
        fn drop(&mut self) {
            let _ = std::fs::remove_dir_all(&self.0);
        }
    }

    #[test]
    fn guarda_le_e_troca_a_partitura() {
        let t = Temp::novo("guarda");
        let id = t.musica();
        assert!(!tem_partitura_da_obra(t.texto(), id.clone()));
        assert_eq!(ler_partitura_da_obra(t.texto(), id.clone()), Ok(None));
        for texto in ["<um/>", "<dois/>"] {
            guardar_partitura_da_obra(t.texto(), id.clone(), texto.into()).expect("guarda");
            let lida = ler_partitura_da_obra(t.texto(), id.clone()).expect("lê");
            assert_eq!(lida.as_deref(), Some(texto));
        }
        assert!(tem_partitura_da_obra(t.texto(), id));
    }

    #[test]
    fn nao_cria_musica_nem_sai_da_biblioteca() {
        let t = Temp::novo("guard");
        for id in ["nao-existe", "..", "a/b"] {
            assert!(
                guardar_partitura_da_obra(t.texto(), id.into(), "<x/>".into()).is_err(),
                "{id}"
            );
        }
        assert!(!t.0.join("nao-existe").exists());
    }

    #[test]
    fn a_partitura_vai_no_backup_e_volta_na_restauracao() {
        let origem = Temp::novo("backup-origem");
        let id = origem.musica();
        guardar_partitura_da_obra(origem.texto(), id.clone(), "<partitura/>".into())
            .expect("guarda");
        let zip = origem.0.join("backup.zip");
        crate::backup::criar(&origem.0, &zip, std::slice::from_ref(&id)).expect("backup");

        let destino = Temp::novo("backup-destino");
        let previa = crate::backup::conferir(&destino.0, &zip).expect("conferir");
        assert!(previa.obras_recusadas.is_empty(), "{previa:?}");
        crate::backup::aplicar(&destino.0, &zip, &[]).expect("restaurar");

        let lida = ler_partitura_da_obra(destino.texto(), id).expect("lê");
        assert_eq!(lida.as_deref(), Some("<partitura/>"));
    }
}
