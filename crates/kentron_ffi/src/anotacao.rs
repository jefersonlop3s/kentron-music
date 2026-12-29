//! A **anotação pessoal por obra** na ponte (ADR-0060).
//!
//! Um texto livre por obra, do músico para ele mesmo, guardado **só neste
//! aparelho** em `<id>/anotacoes.json`, ao lado do `meta.json`. Não é cifra: não
//! passa pelo histórico de revisões e **nunca** entra no envio à banda, na
//! projeção nem em exportação (esses caminhos leem só o `song.cho`).
//!
//! Toda função pública que recebe `base_dir`/`id` começa por `id_de_arquivo`: o
//! `id` vira nome de diretório, e sem o guard um `..` escreveria fora da
//! biblioteca (skill `auditoria-de-seguranca`, categoria 3). A anotação **nunca
//! cria a obra**: a pasta tem de existir.

use crate::bridge::id_de_arquivo;
use serde::{Deserialize, Serialize};
use std::path::{Path, PathBuf};

/// O teto do texto, em caracteres (ADR-0060, decisão 2). Acima disso a gravação é
/// **recusada**, não truncada.
pub const LIMITE_DE_CARACTERES: usize = 20_000;

/// A versão do formato. Existe para que âncoras (compasso, seção) entrem um dia
/// sem migrar o que já foi escrito.
const VERSAO: u32 = 1;
const ARQUIVO: &str = "anotacoes.json";
const ARQUIVO_NOVO: &str = "anotacoes.json.novo";
const ARQUIVO_CORROMPIDO: &str = "anotacoes.json.corrompido";

#[derive(Serialize, Deserialize)]
struct Gravado {
    versao: u32,
    texto: String,
    atualizado_em: String,
}

/// O que a tela recebe ao abrir a anotação de uma obra.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct AnotacaoDaObra {
    /// O texto. Vazio quando a obra não tem anotação.
    pub texto: String,
    /// Quando foi gravada pela última vez (RFC 3339, UTC); `None` sem anotação.
    pub atualizado_em: Option<String>,
    /// `true` quando havia um arquivo ilegível: ele foi **preservado** como
    /// `anotacoes.json.corrompido` e a anotação abre vazia (ADR-0060, decisão 6).
    pub arquivo_ilegivel: bool,
}

/// A pasta da obra, **que já tem de existir**.
fn pasta_da_obra(base_dir: &str, id: &str) -> Result<PathBuf, String> {
    // O guard vem ANTES de montar o caminho.
    let id = id_de_arquivo(id)?;
    let pasta = Path::new(base_dir).join(&id);
    let e_obra = pasta.join("meta.json").is_file() || pasta.join("song.cho").is_file();
    if !pasta.is_dir() || !e_obra {
        return Err(format!("obra não encontrada: {id}"));
    }
    Ok(pasta)
}

/// Lê a anotação da obra.
///
/// Sem arquivo, devolve texto vazio. Arquivo que não é JSON da forma esperada é
/// **movido** para `anotacoes.json.corrompido` (nunca apagado nem sobrescrito em
/// silêncio) e a anotação abre vazia, com `arquivo_ilegivel`. Arquivo de uma
/// **versão mais nova** que esta recusa com erro e **não** é tocado.
///
/// # Errors
///
/// `id` que não serve de nome de arquivo, obra inexistente, falha de disco ou
/// versão desconhecida.
pub fn ler_anotacao_da_obra(base_dir: String, id: String) -> Result<AnotacaoDaObra, String> {
    let pasta = pasta_da_obra(&base_dir, &id)?;
    let arquivo = pasta.join(ARQUIVO);
    let bruto = match std::fs::read(&arquivo) {
        Ok(bytes) => bytes,
        Err(erro) if erro.kind() == std::io::ErrorKind::NotFound => {
            return Ok(AnotacaoDaObra {
                texto: String::new(),
                atualizado_em: None,
                arquivo_ilegivel: false,
            });
        }
        Err(erro) => return Err(format!("erro ao ler {}: {erro}", arquivo.display())),
    };
    match serde_json::from_slice::<Gravado>(&bruto) {
        Ok(g) if g.versao == VERSAO => Ok(AnotacaoDaObra {
            texto: g.texto,
            atualizado_em: Some(g.atualizado_em),
            arquivo_ilegivel: false,
        }),
        Ok(g) => Err(format!(
            "a anotação é de uma versão mais nova do formato (versão {}); atualize o app",
            g.versao
        )),
        Err(_) => {
            std::fs::rename(&arquivo, pasta.join(ARQUIVO_CORROMPIDO))
                .map_err(|erro| format!("erro ao preservar a anotação ilegível: {erro}"))?;
            Ok(AnotacaoDaObra {
                texto: String::new(),
                atualizado_em: None,
                arquivo_ilegivel: true,
            })
        }
    }
}

/// Grava a anotação da obra, por arquivo temporário e `rename`.
///
/// Texto vazio (só espaço conta como vazio) **apaga** o arquivo: não ficam
/// arquivos vazios. Acima de [`LIMITE_DE_CARACTERES`] recusa, sem truncar.
///
/// # Errors
///
/// `id` que não serve de nome de arquivo, obra inexistente, texto acima do
/// limite ou falha de disco.
pub fn salvar_anotacao_da_obra(base_dir: String, id: String, texto: String) -> Result<(), String> {
    let pasta = pasta_da_obra(&base_dir, &id)?;
    let arquivo = pasta.join(ARQUIVO);
    if texto.trim().is_empty() {
        return match std::fs::remove_file(&arquivo) {
            Ok(()) => Ok(()),
            Err(erro) if erro.kind() == std::io::ErrorKind::NotFound => Ok(()),
            Err(erro) => Err(format!("erro ao apagar {}: {erro}", arquivo.display())),
        };
    }
    let tamanho = texto.chars().count();
    if tamanho > LIMITE_DE_CARACTERES {
        return Err(format!(
            "anotação longa demais: {tamanho} caracteres (o máximo é {LIMITE_DE_CARACTERES})"
        ));
    }
    let agora = std::time::SystemTime::now()
        .duration_since(std::time::UNIX_EPOCH)
        .map_or(0, |d| d.as_secs());
    let json = serde_json::to_vec_pretty(&Gravado {
        versao: VERSAO,
        texto,
        atualizado_em: rfc3339_utc(agora),
    })
    .map_err(|erro| format!("erro ao serializar a anotação: {erro}"))?;
    let temporario = pasta.join(ARQUIVO_NOVO);
    std::fs::write(&temporario, json)
        .map_err(|erro| format!("erro ao escrever {}: {erro}", temporario.display()))?;
    std::fs::rename(&temporario, &arquivo)
        .map_err(|erro| format!("erro ao promover {}: {erro}", arquivo.display()))
}

/// Segundos desde 1970-01-01 em `AAAA-MM-DDTHH:MM:SSZ` (UTC). Sem dependência de
/// calendário: algoritmo de dias civis (Howard Hinnant), válido para o epoch Unix.
fn rfc3339_utc(segundos: u64) -> String {
    let dias = i64::try_from(segundos / 86_400).unwrap_or(0);
    let resto = segundos % 86_400;
    let z = dias + 719_468;
    let era = z.div_euclid(146_097);
    let doe = z.rem_euclid(146_097);
    let yoe = (doe - doe / 1_460 + doe / 36_524 - doe / 146_096) / 365;
    let doy = doe - (365 * yoe + yoe / 4 - yoe / 100);
    let mp = (5 * doy + 2) / 153;
    let dia = doy - (153 * mp + 2) / 5 + 1;
    let mes = if mp < 10 { mp + 3 } else { mp - 9 };
    let ano = yoe + era * 400 + i64::from(mes <= 2);
    format!(
        "{ano:04}-{mes:02}-{dia:02}T{:02}:{:02}:{:02}Z",
        resto / 3_600,
        resto % 3_600 / 60,
        resto % 60
    )
}

#[cfg(test)]
mod tests {
    use super::*;

    struct Scratch(PathBuf);

    impl Scratch {
        fn novo(nome: &str) -> Self {
            let base = std::env::temp_dir()
                .join(format!("kentron-anotacao-{}-{nome}", std::process::id()));
            let _ = std::fs::remove_dir_all(&base);
            std::fs::create_dir_all(&base).expect("scratch");
            Self(base)
        }

        fn base(&self) -> String {
            self.0.to_string_lossy().into_owned()
        }

        /// Uma obra mínima: a pasta com `meta.json`.
        fn obra(&self, id: &str) -> PathBuf {
            let pasta = self.0.join(id);
            std::fs::create_dir_all(&pasta).expect("pasta da obra");
            std::fs::write(pasta.join("meta.json"), b"{}").expect("meta");
            pasta
        }
    }

    impl Drop for Scratch {
        fn drop(&mut self) {
            let _ = std::fs::remove_dir_all(&self.0);
        }
    }

    #[test]
    fn data_rfc3339_confere_com_valores_conhecidos() {
        assert_eq!(rfc3339_utc(0), "1970-01-01T00:00:00Z");
        assert_eq!(rfc3339_utc(1_000_000_000), "2001-09-09T01:46:40Z");
        assert_eq!(
            rfc3339_utc(951_782_400),
            "2000-02-29T00:00:00Z",
            "dia bissexto"
        );
        assert_eq!(
            rfc3339_utc(1_709_251_199),
            "2024-02-29T23:59:59Z",
            "bissexto, fim do dia"
        );
    }

    #[test]
    fn ida_e_volta_preserva_acento_e_quebra_de_linha() {
        let s = Scratch::novo("ida");
        s.obra("obra-a");
        let texto = "Entrada suave no verso 2\nDinâmica sobe no refrão — prato aberto";
        salvar_anotacao_da_obra(s.base(), "obra-a".into(), texto.into()).expect("salvar");
        let lida = ler_anotacao_da_obra(s.base(), "obra-a".into()).expect("ler");
        assert_eq!(lida.texto, texto);
        assert!(!lida.arquivo_ilegivel);
        let quando = lida.atualizado_em.expect("data");
        assert_eq!(quando.len(), 20, "AAAA-MM-DDTHH:MM:SSZ: {quando}");
        assert!(quando.ends_with('Z'));
    }

    #[test]
    fn obra_sem_anotacao_abre_vazia() {
        let s = Scratch::novo("vazia");
        s.obra("obra-a");
        let lida = ler_anotacao_da_obra(s.base(), "obra-a".into()).expect("ler");
        assert_eq!(lida.texto, "");
        assert_eq!(lida.atualizado_em, None);
        assert!(!lida.arquivo_ilegivel);
    }

    #[test]
    fn id_que_escapa_da_biblioteca_e_recusado_e_nada_e_escrito_fora() {
        let s = Scratch::novo("guard");
        s.obra("obra-a");
        // Um alvo fora da biblioteca que a escrita NÃO pode alcançar.
        let fora =
            s.0.parent()
                .expect("pai")
                .join(format!("kentron-fora-{}", std::process::id()));
        std::fs::create_dir_all(&fora).expect("fora");
        std::fs::write(fora.join("meta.json"), b"{}").expect("meta fora");
        let nome_fora = fora
            .file_name()
            .expect("nome")
            .to_string_lossy()
            .into_owned();
        for id in [
            "..".to_owned(),
            ".".to_owned(),
            format!("../{nome_fora}"),
            "a/b".to_owned(),
            "a\\b".to_owned(),
            "c:x".to_owned(),
            String::new(),
            "   ".to_owned(),
        ] {
            assert!(
                salvar_anotacao_da_obra(s.base(), id.clone(), "x".into()).is_err(),
                "salvar com id {id:?} deveria ser recusado"
            );
            assert!(
                ler_anotacao_da_obra(s.base(), id.clone()).is_err(),
                "ler com id {id:?} deveria ser recusado"
            );
        }
        assert!(
            !fora.join(ARQUIVO).exists(),
            "nada pode ter sido escrito fora"
        );
        let _ = std::fs::remove_dir_all(&fora);
    }

    #[test]
    fn obra_inexistente_recusa_e_nao_cria_pasta() {
        let s = Scratch::novo("inexistente");
        let r = salvar_anotacao_da_obra(s.base(), "nao-existe".into(), "x".into());
        assert!(r.is_err(), "{r:?}");
        assert!(
            !s.0.join("nao-existe").exists(),
            "a anotação nunca cria a obra"
        );
        // Uma pasta qualquer que não é obra (sem meta.json nem song.cho) também não serve.
        std::fs::create_dir_all(s.0.join("so-uma-pasta")).expect("pasta");
        assert!(salvar_anotacao_da_obra(s.base(), "so-uma-pasta".into(), "x".into()).is_err());
        assert!(!s.0.join("so-uma-pasta").join(ARQUIVO).exists());
    }

    #[test]
    fn texto_vazio_ou_so_espaco_apaga_o_arquivo() {
        let s = Scratch::novo("vazio");
        let pasta = s.obra("obra-a");
        salvar_anotacao_da_obra(s.base(), "obra-a".into(), "algo".into()).expect("salvar");
        assert!(pasta.join(ARQUIVO).is_file());
        salvar_anotacao_da_obra(s.base(), "obra-a".into(), " \n\t ".into()).expect("apagar");
        assert!(!pasta.join(ARQUIVO).exists(), "não ficam arquivos vazios");
        // Apagar o que não existe não é erro.
        salvar_anotacao_da_obra(s.base(), "obra-a".into(), String::new()).expect("idempotente");
    }

    #[test]
    fn limite_recusa_sem_truncar_e_aceita_no_teto_contando_caracteres() {
        let s = Scratch::novo("limite");
        let pasta = s.obra("obra-a");
        // No teto, com acento (2 bytes cada): conta caracteres, não bytes.
        let no_teto = "é".repeat(LIMITE_DE_CARACTERES);
        salvar_anotacao_da_obra(s.base(), "obra-a".into(), no_teto.clone()).expect("no teto");
        assert_eq!(
            ler_anotacao_da_obra(s.base(), "obra-a".into())
                .expect("ler")
                .texto,
            no_teto
        );
        // Um acima: recusa e o que estava gravado fica como estava.
        let acima = "é".repeat(LIMITE_DE_CARACTERES + 1);
        let erro = salvar_anotacao_da_obra(s.base(), "obra-a".into(), acima).expect_err("recusa");
        assert!(erro.contains("longa demais"), "{erro}");
        assert_eq!(
            ler_anotacao_da_obra(s.base(), "obra-a".into())
                .expect("ler")
                .texto,
            no_teto
        );
        assert!(
            !pasta.join(ARQUIVO_NOVO).exists(),
            "sem temporário esquecido"
        );
    }

    #[test]
    fn json_quebrado_e_preservado_ao_lado_e_a_anotacao_abre_vazia() {
        let s = Scratch::novo("quebrado");
        let pasta = s.obra("obra-a");
        std::fs::write(pasta.join(ARQUIVO), b"{ isto nao e json").expect("quebrado");
        let lida = ler_anotacao_da_obra(s.base(), "obra-a".into()).expect("ler");
        assert!(lida.arquivo_ilegivel);
        assert_eq!(lida.texto, "");
        assert!(!pasta.join(ARQUIVO).exists());
        assert_eq!(
            std::fs::read(pasta.join(ARQUIVO_CORROMPIDO)).expect("preservado"),
            b"{ isto nao e json",
            "o que o músico tinha não é perdido"
        );
        // Depois disso a leitura volta ao normal.
        assert!(
            !ler_anotacao_da_obra(s.base(), "obra-a".into())
                .expect("ler")
                .arquivo_ilegivel
        );
    }

    #[test]
    fn versao_mais_nova_recusa_sem_mexer_no_arquivo() {
        let s = Scratch::novo("versao");
        let pasta = s.obra("obra-a");
        let futuro = br#"{"versao":2,"texto":"do futuro","atualizado_em":"2030-01-01T00:00:00Z"}"#;
        std::fs::write(pasta.join(ARQUIVO), futuro).expect("futuro");
        let erro = ler_anotacao_da_obra(s.base(), "obra-a".into()).expect_err("recusa");
        assert!(erro.contains("versão mais nova"), "{erro}");
        assert_eq!(std::fs::read(pasta.join(ARQUIVO)).expect("intacto"), futuro);
        assert!(!pasta.join(ARQUIVO_CORROMPIDO).exists());
    }

    #[test]
    fn a_escrita_e_atomica_e_nao_deixa_temporario() {
        let s = Scratch::novo("atomica");
        let pasta = s.obra("obra-a");
        salvar_anotacao_da_obra(s.base(), "obra-a".into(), "um".into()).expect("1");
        salvar_anotacao_da_obra(s.base(), "obra-a".into(), "dois".into()).expect("2");
        assert!(!pasta.join(ARQUIVO_NOVO).exists());
        assert_eq!(
            ler_anotacao_da_obra(s.base(), "obra-a".into())
                .expect("ler")
                .texto,
            "dois"
        );
    }

    #[test]
    fn pelo_ciclo_real_da_obra_a_anotacao_nao_vaza_e_acompanha_a_obra() {
        use crate::bridge::{
            apagar_removida, carregar_da_biblioteca, listar_biblioteca, remover_da_biblioteca,
            renomear_obra, salvar_cifra_texto, salvar_na_biblioteca,
        };
        const SEGREDO: &str = "SEGREDO-DO-MUSICO-9f3a";
        let s = Scratch::novo("ciclo");
        salvar_na_biblioteca(
            s.base(),
            "obra-a".into(),
            "{title: Obra A}\n[C]Ola".into(),
            None,
        )
        .expect("criar a obra pelo caminho real");
        salvar_anotacao_da_obra(s.base(), "obra-a".into(), SEGREDO.into()).expect("anotar");

        // A biblioteca inteira continua legível com o arquivo novo na pasta da obra.
        let lista = listar_biblioteca(s.base()).expect("listar não pode recusar a biblioteca");
        assert_eq!(lista.len(), 1);

        // O que o envio à banda e a projeção leem é o texto da cifra: sem a anotação.
        let cifra = carregar_da_biblioteca(s.base(), "obra-a".into()).expect("carregar");
        assert!(
            !cifra.contains(SEGREDO),
            "a anotação vazou para o texto da cifra"
        );
        assert!(cifra.contains("Obra A"));

        // Editar a cifra (o caminho único de escrita) não perde nem mistura a anotação.
        salvar_cifra_texto(
            s.base(),
            "obra-a".into(),
            "{title: Obra A}\n[G]Nova".into(),
            None,
        )
        .expect("editar a cifra");
        assert_eq!(
            ler_anotacao_da_obra(s.base(), "obra-a".into())
                .expect("ler")
                .texto,
            SEGREDO
        );
        assert!(
            !carregar_da_biblioteca(s.base(), "obra-a".into())
                .expect("carregar")
                .contains(SEGREDO)
        );

        // Renomear a obra mantém a anotação (o id não muda).
        renomear_obra(s.base(), "obra-a".into(), "Outro nome".into()).expect("renomear");
        assert_eq!(
            ler_anotacao_da_obra(s.base(), "obra-a".into())
                .expect("ler")
                .texto,
            SEGREDO
        );
        listar_biblioteca(s.base()).expect("listar depois de renomear");

        // Remover a obra leva a anotação junto, e ela some quando o prazo de
        // desfazer acaba.
        remover_da_biblioteca(s.base(), "obra-a".into(), None).expect("remover");
        assert!(!s.0.join("obra-a").exists());
        assert!(ler_anotacao_da_obra(s.base(), "obra-a".into()).is_err());
        apagar_removida(s.base(), "obra-a".into()).expect("apagar");
        assert!(!s.0.join(".removidas/obra-a").exists());
    }

    #[test]
    fn a_anotacao_vai_no_backup_volta_na_restauracao_e_o_conflito_e_por_arquivo() {
        use crate::backup::{aplicar, conferir, criar};
        use crate::bridge::{listar_biblioteca, salvar_na_biblioteca};
        let s = Scratch::novo("backup");
        let origem = s.0.join("origem");
        let destino = s.0.join("destino");
        let (o, d) = (
            origem.to_string_lossy().into_owned(),
            destino.to_string_lossy().into_owned(),
        );
        salvar_na_biblioteca(
            o.clone(),
            "obra-a".into(),
            "{title: Obra A}\n[C]Ola".into(),
            None,
        )
        .expect("criar a obra");
        salvar_anotacao_da_obra(o.clone(), "obra-a".into(), "do aparelho antigo".into())
            .expect("anotar");

        let zip = s.0.join("backup.zip");
        criar(&origem, &zip, &["obra-a".to_owned()]).expect("criar o backup");

        // Aparelho novo, vazio: a anotação volta com a obra.
        std::fs::create_dir_all(&destino).expect("destino");
        let previa = conferir(&destino, &zip).expect("conferir");
        assert!(
            previa.novos.iter().any(|c| c == "obra-a/anotacoes.json"),
            "a anotação tem de estar entre os arquivos do backup: {previa:?}"
        );
        aplicar(&destino, &zip, &[]).expect("restaurar");
        assert_eq!(
            ler_anotacao_da_obra(d.clone(), "obra-a".into())
                .expect("ler")
                .texto,
            "do aparelho antigo"
        );
        listar_biblioteca(d.clone()).expect("a biblioteca restaurada abre");

        // O músico escreve outra coisa aqui; restaurar de novo é conflito POR ARQUIVO.
        salvar_anotacao_da_obra(d.clone(), "obra-a".into(), "escrita neste aparelho".into())
            .expect("reanotar");
        let previa = conferir(&destino, &zip).expect("conferir de novo");
        assert!(
            previa
                .conflitos
                .iter()
                .any(|c| c.caminho == "obra-a/anotacoes.json"),
            "{previa:?}"
        );
        aplicar(&destino, &zip, &[]).expect("sem decisão");
        assert_eq!(
            ler_anotacao_da_obra(d.clone(), "obra-a".into())
                .expect("ler")
                .texto,
            "escrita neste aparelho",
            "sem decisão, a anotação local é preservada"
        );
        aplicar(&destino, &zip, &["obra-a/anotacoes.json".to_owned()]).expect("decidido");
        assert_eq!(
            ler_anotacao_da_obra(d, "obra-a".into()).expect("ler").texto,
            "do aparelho antigo",
            "decidido, a do backup substitui"
        );
    }

    /// A privacidade da ADR-0060 (decisão 4) como invariante do código: o envio à
    /// banda, a projeção e as exportações leem o texto da cifra e o modelo dela, e
    /// **nenhum** outro módulo dos crates sabe que existe um `anotacoes.json`. Quem
    /// passar a ler o arquivo (para exportar, projetar ou enviar) reprova aqui e
    /// obriga a abrir uma ADR, em vez de vazar a anotação em silêncio.
    #[test]
    fn so_este_modulo_conhece_o_arquivo_da_anotacao() {
        fn varrer(dir: &Path, achados: &mut Vec<String>) {
            let Ok(entradas) = std::fs::read_dir(dir) else {
                return;
            };
            for e in entradas.filter_map(Result::ok) {
                let caminho = e.path();
                if caminho.is_dir() {
                    varrer(&caminho, achados);
                } else if caminho.extension().is_some_and(|x| x == "rs") {
                    let nome = caminho
                        .file_name()
                        .map(|n| n.to_string_lossy().into_owned());
                    if matches!(nome.as_deref(), Some("anotacao.rs" | "frb_generated.rs")) {
                        continue;
                    }
                    let texto = std::fs::read_to_string(&caminho).unwrap_or_default();
                    if texto.contains("anotacoes.json") {
                        achados.push(caminho.display().to_string());
                    }
                }
            }
        }
        let crates = Path::new(env!("CARGO_MANIFEST_DIR")).join("..");
        let mut achados = Vec::new();
        for crate_ in ["kentron_ffi", "notation_bundle", "mir_engine", "band_link"] {
            varrer(&crates.join(crate_).join("src"), &mut achados);
        }
        assert!(
            achados.is_empty(),
            "outro módulo referencia o arquivo da anotação (privacidade, ADR-0060): {achados:?}"
        );
    }
}
