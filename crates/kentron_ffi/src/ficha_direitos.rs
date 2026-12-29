//! Ficha de direitos da obra na ponte (ADR-0012, E-016 GAP de produto).
//!
//! Lê e grava `<base_dir>/<id>/ficha_direitos.json` junto do bundle. O veredito
//! continua sendo do motor (`mir_engine::ficha_direitos` → `lyrics::veredito_pd`);
//! a ponte só leva os campos e o texto pronto para a tela.

use std::path::Path;

use mir_engine::ficha_direitos::FichaDireitos;
use mir_engine::lyrics::Veredito;

use crate::bridge::id_de_arquivo;

/// Os campos que a tela envia ao salvar a ficha de direitos.
#[derive(Debug, Clone, Default)]
pub struct DadosDaFichaDeDireitos {
    pub autor: Option<String>,
    pub ano_obra: Option<u16>,
    pub autor_morte: Option<u16>,
    pub adaptador: Option<String>,
    pub adaptador_morte: Option<u16>,
    pub obra_original: Option<String>,
    pub base: Option<String>,
}

/// A ficha de direitos devolvida à tela, com o veredito já em texto.
#[derive(Debug, Clone, Default)]
pub struct FichaDeDireitos {
    pub autor: Option<String>,
    pub ano_obra: Option<u16>,
    pub autor_morte: Option<u16>,
    pub adaptador: Option<String>,
    pub adaptador_morte: Option<u16>,
    pub obra_original: Option<String>,
    pub base: Option<String>,
    /// Veredito da ficha (ADR-0012) em texto. `None` = sem ficha.
    pub veredito: Option<String>,
    /// A ficha resolve domínio público.
    pub publica: bool,
}

fn de_ficha(ficha: Option<&FichaDireitos>, veredito: Option<Veredito>) -> FichaDeDireitos {
    let publica = veredito
        .as_ref()
        .is_some_and(mir_engine::lyrics::Veredito::eh_dominio_publico);
    FichaDeDireitos {
        autor: ficha.and_then(|f| f.autor.clone()),
        ano_obra: ficha.and_then(|f| f.ano_obra),
        autor_morte: ficha.and_then(|f| f.autor_morte),
        adaptador: ficha.and_then(|f| f.adaptador.clone()),
        adaptador_morte: ficha.and_then(|f| f.adaptador_morte),
        obra_original: ficha.and_then(|f| f.obra_original.clone()),
        base: ficha.and_then(|f| f.base.clone()),
        veredito: veredito.as_ref().map(Veredito::resumo),
        publica,
    }
}

fn titulo_da_obra(base_dir: &Path, id: &str) -> Result<String, String> {
    let bundle = notation_bundle::bundle_store::load_bundle(&base_dir.join(id))
        .map_err(|erro| format!("erro ao carregar a obra {id}: {erro}"))?;
    Ok(bundle.title().to_owned())
}

/// Lê a ficha de direitos da obra; sem ficha devolve campos vazios e
/// `veredito = None`.
///
/// # Errors
///
/// `id` inválido, obra/arquivo ilegível ou ficha de versão mais nova.
pub fn ler_ficha_de_direitos(
    base_dir: String,
    id: String,
    ano_corrente: u16,
) -> Result<FichaDeDireitos, String> {
    let id = id_de_arquivo(&id)?;
    let base_dir = Path::new(&base_dir);
    let ficha = mir_engine::ficha_direitos::ler_ficha_direitos(base_dir, &id)?;
    let titulo = titulo_da_obra(base_dir, &id)?;
    let veredito = ficha
        .as_ref()
        .and_then(|ficha| ficha.veredito(&titulo, ano_corrente));
    Ok(de_ficha(ficha.as_ref(), veredito))
}

/// Grava a ficha de direitos da obra; todos os campos vazios apagam a ficha.
///
/// # Errors
///
/// `id` inválido, obra inexistente, ano inválido ou falha de disco.
pub fn salvar_ficha_de_direitos(
    base_dir: String,
    id: String,
    dados: DadosDaFichaDeDireitos,
    ano_corrente: u16,
) -> Result<FichaDeDireitos, String> {
    let id = id_de_arquivo(&id)?;
    let base_dir = Path::new(&base_dir);
    let ficha = FichaDireitos {
        autor: dados.autor,
        ano_obra: dados.ano_obra,
        autor_morte: dados.autor_morte,
        adaptador: dados.adaptador,
        adaptador_morte: dados.adaptador_morte,
        obra_original: dados.obra_original,
        base: dados.base,
    };
    let salva = mir_engine::ficha_direitos::gravar_ficha_direitos(base_dir, &id, &ficha)?;
    let titulo = titulo_da_obra(base_dir, &id)?;
    let veredito = salva
        .as_ref()
        .and_then(|ficha| ficha.veredito(&titulo, ano_corrente));
    Ok(de_ficha(salva.as_ref(), veredito))
}
