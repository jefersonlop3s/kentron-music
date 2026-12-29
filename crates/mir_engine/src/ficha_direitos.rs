//! Ficha de direitos da obra, preenchida pelo usuário no aparelho (ADR-0012).
//!
//! A ficha mora em `<base_dir>/<id>/ficha_direitos.json`, ao lado do bundle da
//! obra: some junto quando a música sai da biblioteca e viaja no backup. Sem
//! ficha, o motor não afirma nada; com ficha completa, o veredito sai da mesma
//! regra única de [`crate::lyrics::veredito_pd`], com a regra que o produziu.
//!
//! A ficha **não** é parecer jurídico e o motor não chuta: campo obrigatório
//! ausente (autor, ano da obra, fonte ou falecimento) vira `Indeterminado` com o
//! motivo, nunca `Domínio público`.

use std::fs;
use std::path::{Path, PathBuf};

use serde::{Deserialize, Serialize};

use crate::lyrics::{Jurisdicao, Obra, Veredito, veredito_pd};

const ARQUIVO: &str = "ficha_direitos.json";
const ARQUIVO_NOVO: &str = "ficha_direitos.json.novo";
const VERSAO: u32 = 1;

/// Ficha de direitos de uma obra, como o usuário preencheu.
///
/// Tudo é opcional para permitir salvar o que já se sabe: a completude é cobrada
/// no [`veredito`](Self::veredito), não na gravação.
#[derive(Debug, Clone, PartialEq, Eq, Default, Serialize, Deserialize)]
pub struct FichaDireitos {
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub autor: Option<String>,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub ano_obra: Option<u16>,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub autor_morte: Option<u16>,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub adaptador: Option<String>,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub adaptador_morte: Option<u16>,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub obra_original: Option<String>,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub base: Option<String>,
}

#[derive(Serialize, Deserialize)]
struct Arquivada {
    versao: u32,
    #[serde(flatten)]
    ficha: FichaDireitos,
}

fn texto(valor: &Option<String>) -> Option<String> {
    valor
        .as_deref()
        .map(str::trim)
        .filter(|texto| !texto.is_empty())
        .map(str::to_owned)
}

fn id_seguro(id: &str) -> Result<&str, String> {
    let id = id.trim();
    if id.is_empty()
        || id == "."
        || id == ".."
        || id.chars().any(|c| matches!(c, '/' | '\\' | ':'))
        || id
            .trim_end_matches(['.', ' '])
            .eq_ignore_ascii_case(".removidas")
    {
        return Err(format!("id de obra não serve de nome de arquivo: {id:?}"));
    }
    Ok(id)
}

fn pasta_da_obra(base_dir: &Path, id: &str) -> Result<PathBuf, String> {
    let id = id_seguro(id)?;
    Ok(base_dir.join(id))
}

fn obrigatoria_ou_erro(pasta: &Path) -> Result<(), String> {
    let e_obra = pasta.join("meta.json").is_file() || pasta.join("song.cho").is_file();
    if !e_obra || !pasta.is_dir() {
        return Err("obra não encontrada na biblioteca".to_owned());
    }
    Ok(())
}

impl FichaDireitos {
    #[must_use]
    pub fn normalizada(&self) -> Self {
        Self {
            autor: texto(&self.autor),
            ano_obra: self.ano_obra,
            autor_morte: self.autor_morte,
            adaptador: texto(&self.adaptador),
            adaptador_morte: self.adaptador_morte,
            obra_original: texto(&self.obra_original),
            base: texto(&self.base),
        }
    }

    #[must_use]
    pub fn vazia(&self) -> bool {
        self.normalizada() == Self::default()
    }

    /// Veredito da ficha para o Brasil, com a regra que o produziu.
    ///
    /// `None` = não há ficha; ficha parcial devolve `Indeterminado` dizendo o que
    /// falta, em vez de fingir domínio público.
    #[must_use]
    pub fn veredito(&self, titulo: &str, ano_corrente: u16) -> Option<Veredito> {
        let ficha = self.normalizada();
        if ficha.vazia() {
            return None;
        }
        let Some(autor) = ficha.autor.clone().filter(|texto| !texto.is_empty()) else {
            return Some(Veredito::Indeterminado {
                motivo: "ficha sem autor ou compositor".to_owned(),
            });
        };
        if ficha.ano_obra.is_none() {
            return Some(Veredito::Indeterminado {
                motivo: "ficha sem ano da obra".to_owned(),
            });
        }
        let Some(base) = ficha.base.clone().filter(|texto| !texto.is_empty()) else {
            return Some(Veredito::Indeterminado {
                motivo: "ficha sem fonte (base)".to_owned(),
            });
        };
        if ficha.adaptador.is_some() && ficha.adaptador_morte.is_none() {
            return Some(Veredito::Indeterminado {
                motivo: format!(
                    "ficha sem ano de falecimento do adaptador {}",
                    ficha.adaptador.as_deref().unwrap_or("")
                ),
            });
        }
        let obra = Obra {
            titulo: titulo.to_owned(),
            autor,
            ano: ficha.ano_obra.unwrap_or(0),
            autor_morte: ficha.autor_morte,
            adaptador: ficha.adaptador.clone(),
            adaptador_morte: ficha.adaptador_morte,
            obra_original: ficha.obra_original.clone(),
            base,
        };
        Some(veredito_pd(&obra, Jurisdicao::Brasil, ano_corrente))
    }
}

/// Lê a ficha de direitos da obra. Sem arquivo, devolve `None`.
///
/// Arquivo de versão desconhecida ou JSON inválido falha alto em vez de virar
/// "sem ficha" em silêncio: a decisão do usuário não pode sumir.
///
/// # Errors
///
/// `id` inválido, falha de leitura ou arquivo corrompido/de versão mais nova.
pub fn ler_ficha_direitos(base_dir: &Path, id: &str) -> Result<Option<FichaDireitos>, String> {
    let pasta = pasta_da_obra(base_dir, id)?;
    let arquivo = pasta.join(ARQUIVO);
    let bruto = match fs::read(&arquivo) {
        Ok(bytes) => bytes,
        Err(erro) if erro.kind() == std::io::ErrorKind::NotFound => return Ok(None),
        Err(erro) => return Err(format!("erro ao ler {}: {erro}", arquivo.display())),
    };
    let lida: Arquivada = serde_json::from_slice(&bruto).map_err(|erro| {
        format!(
            "ficha de direitos ilegível em {}: {erro}",
            arquivo.display()
        )
    })?;
    if lida.versao != VERSAO {
        return Err(format!(
            "a ficha de direitos é de uma versão mais nova do formato (versão {}); atualize o app",
            lida.versao
        ));
    }
    let ficha = lida.ficha.normalizada();
    if ficha.vazia() {
        return Ok(None);
    }
    Ok(Some(ficha))
}

/// Grava a ficha de direitos da obra; ficha vazia apaga o arquivo.
///
/// A gravação é por arquivo temporário e `rename`. Anos fora de 1–9999 são
/// recusados, sem truncar.
///
/// # Errors
///
/// `id` inválido, obra inexistente, ano inválido ou falha de disco.
pub fn gravar_ficha_direitos(
    base_dir: &Path,
    id: &str,
    ficha: &FichaDireitos,
) -> Result<Option<FichaDireitos>, String> {
    let pasta = pasta_da_obra(base_dir, id)?;
    obrigatoria_ou_erro(&pasta)?;
    let ficha = ficha.normalizada();
    for ano in [ficha.ano_obra, ficha.autor_morte, ficha.adaptador_morte]
        .into_iter()
        .flatten()
    {
        if !(1..=9999).contains(&ano) {
            return Err(format!("ano inválido na ficha de direitos: {ano}"));
        }
    }
    let arquivo = pasta.join(ARQUIVO);
    if ficha.vazia() {
        return match fs::remove_file(&arquivo) {
            Ok(()) => Ok(None),
            Err(erro) if erro.kind() == std::io::ErrorKind::NotFound => Ok(None),
            Err(erro) => Err(format!("erro ao apagar {}: {erro}", arquivo.display())),
        };
    }
    let json = serde_json::to_vec_pretty(&Arquivada {
        versao: VERSAO,
        ficha: ficha.clone(),
    })
    .map_err(|erro| format!("erro ao serializar a ficha de direitos: {erro}"))?;
    let temporario = pasta.join(ARQUIVO_NOVO);
    fs::write(&temporario, json)
        .map_err(|erro| format!("erro ao escrever {}: {erro}", temporario.display()))?;
    fs::rename(&temporario, &arquivo)
        .map_err(|erro| format!("erro ao promover {}: {erro}", arquivo.display()))?;
    Ok(Some(ficha))
}

#[cfg(test)]
mod testes {
    use super::*;
    use std::sync::atomic::{AtomicU32, Ordering};

    static CONTADOR: AtomicU32 = AtomicU32::new(0);

    fn scratch(nome: &str) -> PathBuf {
        let n = CONTADOR.fetch_add(1, Ordering::Relaxed);
        let dir = std::env::temp_dir().join(format!(
            "kentron-ficha-direitos-{}-{n}-{nome}",
            std::process::id()
        ));
        let _ = fs::remove_dir_all(&dir);
        fs::create_dir_all(dir.join("obra")).expect("pasta da obra");
        fs::write(dir.join("obra/meta.json"), b"{}").expect("meta");
        dir
    }

    #[test]
    fn arquivo_vai_e_volta_e_ficha_vazia_apaga() {
        let dir = scratch("roundtrip");
        let ficha = FichaDireitos {
            autor: Some(" John Newton ".to_owned()),
            ano_obra: Some(1779),
            autor_morte: Some(1807),
            base: Some(" hinário ".to_owned()),
            ..FichaDireitos::default()
        };
        let salva = gravar_ficha_direitos(&dir, "obra", &ficha)
            .expect("grava")
            .expect("não vazia");
        assert_eq!(salva.autor.as_deref(), Some("John Newton"));
        assert_eq!(salva.base.as_deref(), Some("hinário"));
        let lida = ler_ficha_direitos(&dir, "obra")
            .expect("lê")
            .expect("existe");
        assert_eq!(lida, salva);
        assert_eq!(
            gravar_ficha_direitos(&dir, "obra", &FichaDireitos::default()).expect("apaga"),
            None
        );
        assert_eq!(ler_ficha_direitos(&dir, "obra").expect("lê"), None);
        assert!(!dir.join("obra/ficha_direitos.json").exists());
        let _ = fs::remove_dir_all(&dir);
    }

    #[test]
    fn arquivo_corrompido_falha_alto_e_nao_vira_sem_ficha() {
        let dir = scratch("corrompido");
        fs::write(dir.join("obra/ficha_direitos.json"), b"{ nao e json").expect("grava torto");
        let erro = ler_ficha_direitos(&dir, "obra").expect_err("corrompido falha");
        assert!(erro.contains("ilegível"), "{erro}");
        let _ = fs::remove_dir_all(&dir);
    }

    #[test]
    fn id_que_escapa_da_biblioteca_e_recusado() {
        let dir = scratch("id");
        for id in ["", "..", "../fora", "a/b", "a\\b", "a:b"] {
            assert!(ler_ficha_direitos(&dir, id).is_err(), "{id:?}");
            assert!(
                gravar_ficha_direitos(&dir, id, &FichaDireitos::default()).is_err(),
                "{id:?}"
            );
        }
        let _ = fs::remove_dir_all(&dir);
    }

    #[test]
    fn veredito_de_ficha_completa_usa_a_regra_unica() {
        let ficha = FichaDireitos {
            autor: Some("John Newton".to_owned()),
            ano_obra: Some(1779),
            autor_morte: Some(1807),
            base: Some("hinário".to_owned()),
            ..FichaDireitos::default()
        };
        let veredito = ficha.veredito("Amazing Grace", 2026).expect("ficha");
        assert!(veredito.eh_dominio_publico(), "{veredito:?}");
        assert!(
            veredito
                .resumo()
                .contains("vida de John Newton (1807) + 70 anos")
        );
    }

    #[test]
    fn ficha_parcial_e_indeterminada_em_vez_de_publica() {
        let sem_autor = FichaDireitos {
            ano_obra: Some(2001),
            base: Some("edição".to_owned()),
            ..FichaDireitos::default()
        };
        assert!(matches!(
            sem_autor.veredito("X", 2026),
            Some(Veredito::Indeterminado { .. })
        ));
        let sem_morte = FichaDireitos {
            autor: Some("Fulano".to_owned()),
            ano_obra: Some(2001),
            base: Some("edição".to_owned()),
            ..FichaDireitos::default()
        };
        assert!(matches!(
            sem_morte.veredito("X", 2026),
            Some(Veredito::Indeterminado { .. })
        ));
        assert!(FichaDireitos::default().veredito("X", 2026).is_none());
    }

    #[test]
    fn adaptador_manda_no_veredito_e_sem_morte_fica_indeterminado() {
        let base = FichaDireitos {
            autor: Some("Autor antigo".to_owned()),
            ano_obra: Some(1850),
            autor_morte: Some(1880),
            adaptador: Some("Tradutor novo".to_owned()),
            base: Some("hinário".to_owned()),
            ..FichaDireitos::default()
        };
        assert!(matches!(
            base.veredito("X", 2026),
            Some(Veredito::Indeterminado { .. })
        ));
        let protegida = FichaDireitos {
            adaptador_morte: Some(2000),
            ..base
        };
        let veredito = protegida.veredito("X", 2026).expect("ficha");
        assert!(
            matches!(veredito, Veredito::Protegido { .. }),
            "{veredito:?}"
        );
    }
}
