//! Identidade local da banda (ADR-0067): pessoa/integrante com vários meios de
//! contato, N dispositivos por pessoa (um dispositivo pertence a uma pessoa só),
//! funções/aptidões com principal, formações reutilizáveis (lista de pessoas da
//! banda) e administração que nunca fica sem administrador.
//!
//! Tudo é local: um JSON em `<base_dir>/comunidade.json`. Nenhum contato é
//! enviado à rede; chaves de aparelho são números públicos de 64 hex (nunca a
//! chave privada). A escrita é atômica (temporário na mesma pasta + rename).

use std::path::{Path, PathBuf};

use serde::{Deserialize, Serialize};

pub(crate) const ARQUIVO: &str = "comunidade.json";

/// Um meio de contato da pessoa (`telefone` ou `email` não vazio).
#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
pub struct Pessoa {
    /// Id local estável (`p-N`), nunca o nome do aparelho.
    pub id: String,
    pub nome: String,
    #[serde(default)]
    pub telefones: Vec<String>,
    #[serde(default)]
    pub emails: Vec<String>,
    /// Aptidões/funções na banda (teclado, guitarra, bateria, voz, ministro…).
    #[serde(default)]
    pub funcoes: Vec<String>,
    /// Função principal (padrão do evento); precisa estar em `funcoes`.
    #[serde(default)]
    pub principal: Option<String>,
    /// Função de liderança (ADR-0038). Não confundir com administrador.
    #[serde(default)]
    pub lider: bool,
    /// Permissão de gestão da banda (membros, contatos, host/âncora).
    #[serde(default)]
    pub administrador: bool,
}

/// Uma função da tabela da banda (ADR-0038, emenda 2). O nome é a identidade dela:
/// é ele que viaja na agenda.
#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
pub struct Funcao {
    pub nome: String,
    /// Quem só tem funções assim só canta, e no Palco vê a letra.
    #[serde(default)]
    pub canta: bool,
}

/// Uma formação reutilizável da banda: lista de pessoas que estará num evento.
#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
pub struct Formacao {
    pub id: String,
    pub banda_id: String,
    pub nome: String,
    /// Ids de pessoas (todos precisam existir e pertencer à comunidade).
    #[serde(default)]
    pub integrantes: Vec<String>,
}

/// Vínculo local entre uma chave pública de aparelho e uma pessoa.
#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
pub struct VinculoDispositivo {
    pub chave_aparelho: String,
    pub pessoa_id: String,
    #[serde(default)]
    pub nome_aparelho: Option<String>,
}

/// O que a tela de comunidade lê.
#[derive(Debug, Clone, Default, PartialEq, Eq)]
pub struct ComunidadeVista {
    pub pessoas: Vec<Pessoa>,
    pub formacoes: Vec<Formacao>,
    pub dispositivos: Vec<VinculoDispositivo>,
    /// A tabela de funções; `None` enquanto ninguém mexeu nela, e aí valem as
    /// prontas, no idioma de quem abre.
    pub funcoes: Option<Vec<Funcao>>,
}

#[derive(Debug, Clone, Default, Serialize, Deserialize)]
#[serde(default)]
pub struct Dados {
    pub pessoas: Vec<Pessoa>,
    pub formacoes: Vec<Formacao>,
    pub vinculos: Vec<VinculoDispositivo>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub funcoes: Option<Vec<Funcao>>,
}

fn caminho(base_dir: &str) -> PathBuf {
    Path::new(base_dir).join(ARQUIVO)
}

fn carregar(base_dir: &str) -> Result<Dados, String> {
    let arquivo = caminho(base_dir);
    let texto = match std::fs::read_to_string(&arquivo) {
        Ok(texto) => texto,
        Err(erro) if erro.kind() == std::io::ErrorKind::NotFound => return Ok(Dados::default()),
        Err(erro) => {
            return Err(format!(
                "não foi possível ler {}: {erro}",
                arquivo.display()
            ));
        }
    };
    serde_json::from_str(&texto)
        .map_err(|erro| format!("comunidade ilegível em {}: {erro}", arquivo.display()))
}

fn gravar(base_dir: &str, dados: &Dados) -> Result<(), String> {
    let dir = Path::new(base_dir);
    std::fs::create_dir_all(dir)
        .map_err(|erro| format!("não foi possível criar {}: {erro}", dir.display()))?;
    let arquivo = dir.join(ARQUIVO);
    let tmp = dir.join(format!("{ARQUIVO}.part"));
    let json = serde_json::to_string_pretty(dados)
        .map_err(|erro| format!("comunidade não serializável: {erro}"))?;
    std::fs::write(&tmp, json)
        .map_err(|erro| format!("não foi possível gravar {}: {erro}", tmp.display()))?;
    std::fs::rename(&tmp, &arquivo)
        .map_err(|erro| format!("não foi possível publicar {}: {erro}", arquivo.display()))?;
    Ok(())
}

fn vista(dados: Dados) -> ComunidadeVista {
    ComunidadeVista {
        pessoas: dados.pessoas,
        formacoes: dados.formacoes,
        dispositivos: dados.vinculos,
        funcoes: dados.funcoes,
    }
}

fn limpar(valor: &str) -> String {
    valor.trim().to_owned()
}

fn limpar_lista(valores: Vec<String>) -> Vec<String> {
    let mut saida = Vec::new();
    for valor in valores {
        let limpo = limpar(&valor);
        if !limpo.is_empty() && !saida.contains(&limpo) {
            saida.push(limpo);
        }
    }
    saida
}

/// O mesmo nome de função, sem ligar para maiúscula nem espaço nas pontas.
fn mesma_funcao(a: &str, b: &str) -> bool {
    a.trim().to_lowercase() == b.trim().to_lowercase()
}

/// Limpa os nomes e recusa função sem nome ou repetida.
fn conferir_funcoes(funcoes: Vec<Funcao>) -> Result<Vec<Funcao>, String> {
    let mut saida: Vec<Funcao> = Vec::with_capacity(funcoes.len());
    for funcao in funcoes {
        let nome = limpar(&funcao.nome);
        if nome.is_empty() {
            return Err("nome da função não pode ser vazio".to_owned());
        }
        if saida.iter().any(|outra| mesma_funcao(&outra.nome, &nome)) {
            return Err(format!("função repetida: {nome}"));
        }
        saida.push(Funcao { nome, ..funcao });
    }
    Ok(saida)
}

fn proximo_id(prefixo: &str, usados: impl Iterator<Item = String>) -> String {
    let mut maior = 0u32;
    for id in usados {
        if let Some(resto) = id.strip_prefix(&format!("{prefixo}-")) {
            if let Ok(numero) = resto.parse::<u32>() {
                maior = maior.max(numero);
            }
        }
    }
    format!("{prefixo}-{}", maior + 1)
}

fn chave_valida(chave: &str) -> bool {
    chave.len() == 64 && chave.chars().all(|c| c.is_ascii_hexdigit())
}

/// O que o backup leva daqui: pessoas e formações, **sem os vínculos de aparelho**
/// (ADR-0067 §7 e "Validação exigida"). `None` quando não há nada para levar.
///
/// # Errors
///
/// Arquivo presente e ilegível, ou com dados que a restauração recusaria.
pub(crate) fn para_backup(base_dir: &Path) -> Result<Option<Vec<u8>>, String> {
    let mut dados = carregar(&base_dir.to_string_lossy())?;
    if dados.pessoas.is_empty() && dados.formacoes.is_empty() && dados.funcoes.is_none() {
        return Ok(None);
    }
    dados.vinculos.clear();
    validar(&dados)?;
    serde_json::to_vec_pretty(&dados)
        .map(Some)
        .map_err(|erro| format!("comunidade não serializável: {erro}"))
}

/// Lê pessoas e formações vindas de um backup. O ZIP é entrada não confiável: os
/// vínculos de aparelho que ele traga são **ignorados** (um backup não liga aparelho a
/// ninguém) e dado incoerente é recusado.
///
/// # Errors
///
/// JSON inválido, id ou nome vazio, ou id repetido.
pub(crate) fn ler_do_backup(bytes: &[u8]) -> Result<Dados, String> {
    let mut dados: Dados = serde_json::from_slice(bytes)
        .map_err(|erro| format!("pessoas ilegíveis no backup: {erro}"))?;
    dados.vinculos.clear();
    validar(&dados)?;
    Ok(dados)
}

/// Troca as pessoas e formações daqui pelas do backup.
///
/// O id `p-N` é local: `p-1` pode ser gente diferente em cada aparelho. Por isso um
/// aparelho só continua ligado quando o id **e o nome** são os mesmos dos dois lados;
/// nos outros casos o vínculo sai, em vez de passar para outra pessoa.
///
/// # Errors
///
/// Arquivo local ilegível ou falha de disco.
pub(crate) fn restaurar_do_backup(base_dir: &Path, mut dados: Dados) -> Result<(), String> {
    let base = base_dir.to_string_lossy();
    let local = carregar(&base)?;
    let nome_de = |pessoas: &[Pessoa], id: &str| {
        pessoas
            .iter()
            .find(|pessoa| pessoa.id == id)
            .map(|pessoa| pessoa.nome.trim().to_lowercase())
    };
    dados.vinculos = local
        .vinculos
        .into_iter()
        .filter(|vinculo| {
            let aqui = nome_de(&local.pessoas, &vinculo.pessoa_id);
            aqui.is_some() && aqui == nome_de(&dados.pessoas, &vinculo.pessoa_id)
        })
        .collect();
    gravar(&base, &dados)
}

fn validar(dados: &Dados) -> Result<(), String> {
    let mut vistos = std::collections::BTreeSet::new();
    let pessoas = dados.pessoas.iter().map(|p| ("pessoa", &p.id, &p.nome));
    let formacoes = dados.formacoes.iter().map(|f| ("formação", &f.id, &f.nome));
    for (tipo, id, nome) in pessoas.chain(formacoes) {
        if id.trim().is_empty() || nome.trim().is_empty() {
            return Err(format!("{tipo} sem id ou sem nome"));
        }
        if !vistos.insert((tipo, id)) {
            return Err(format!("{tipo} repetida: {id}"));
        }
    }
    if let Some(funcoes) = &dados.funcoes {
        conferir_funcoes(funcoes.clone())?;
    }
    Ok(())
}

/// Os nomes que identificam o conjunto na tela do backup.
pub(crate) fn nomes(dados: &Dados) -> String {
    let pessoas = dados.pessoas.iter().map(|p| p.nome.as_str());
    let formacoes = dados.formacoes.iter().map(|f| f.nome.as_str());
    let funcoes = dados.funcoes.iter().flatten().map(|f| f.nome.as_str());
    let nomes: Vec<&str> = if !dados.pessoas.is_empty() {
        pessoas.collect()
    } else if !dados.formacoes.is_empty() {
        formacoes.collect()
    } else {
        funcoes.collect()
    };
    nomes.join(", ")
}

/// Lê pessoas, formações e dispositivos ligados. Pasta sem arquivo é comunidade
/// vazia (não é erro); arquivo corrompido falha alto.
///
/// # Errors
///
/// Arquivo presente e ilegível/inválido.
pub fn listar_comunidade(base_dir: String) -> Result<ComunidadeVista, String> {
    Ok(vista(carregar(&base_dir)?))
}

/// Cria (`id = None`) ou atualiza uma pessoa local e seus contatos/aptidões.
/// A primeira pessoa cadastrada (quando não há administrador) vira administradora;
/// a última administradora não pode perder a permissão neste comando.
///
/// Sem principal dita, vale a primeira função: a agenda usa a principal quando quem
/// a monta não escolhe (ADR-0038, emenda 2).
///
/// # Errors
///
/// Nome vazio, principal fora das funções, id inexistente ou falha de disco.
#[allow(clippy::too_many_arguments)]
pub fn salvar_pessoa(
    base_dir: String,
    id: Option<String>,
    nome: String,
    telefones: Vec<String>,
    emails: Vec<String>,
    funcoes: Vec<String>,
    principal: Option<String>,
    lider: bool,
    administrador: bool,
) -> Result<Pessoa, String> {
    let mut dados = carregar(&base_dir)?;
    let nome = limpar(&nome);
    if nome.is_empty() {
        return Err("nome da pessoa não pode ser vazio".to_owned());
    }
    let funcoes = limpar_lista(funcoes);
    let principal = principal.map(|p| limpar(&p)).filter(|p| !p.is_empty());
    if let Some(p) = &principal {
        if !funcoes.contains(p) {
            return Err(format!(
                "função principal {p:?} precisa estar entre as funções cadastradas"
            ));
        }
    }
    let principal = principal.or_else(|| funcoes.first().cloned());
    let telefones = limpar_lista(telefones);
    let emails = limpar_lista(emails);

    let existente = id
        .as_ref()
        .map(|id| {
            dados
                .pessoas
                .iter()
                .position(|pessoa| &pessoa.id == id)
                .ok_or_else(|| format!("pessoa não encontrada: {id}"))
        })
        .transpose()?;

    if let Some(indice) = existente {
        let era_admin = dados.pessoas[indice].administrador;
        if era_admin && !administrador {
            let admins = dados
                .pessoas
                .iter()
                .filter(|pessoa| pessoa.administrador)
                .count();
            if admins <= 1 {
                return Err("não é possível deixar a banda sem administrador".to_owned());
            }
        }
        let pessoa = &mut dados.pessoas[indice];
        pessoa.nome = nome;
        pessoa.telefones = telefones;
        pessoa.emails = emails;
        pessoa.funcoes = funcoes;
        pessoa.principal = principal;
        pessoa.lider = lider;
        pessoa.administrador = administrador;
        let saida = pessoa.clone();
        gravar(&base_dir, &dados)?;
        return Ok(saida);
    }

    let novo_id = match id {
        Some(id) => {
            let id = limpar(&id);
            if id.is_empty() {
                return Err("id da pessoa não pode ser vazio".to_owned());
            }
            if dados.pessoas.iter().any(|pessoa| pessoa.id == id) {
                return Err(format!("id de pessoa já usado: {id}"));
            }
            id
        }
        None => proximo_id("p", dados.pessoas.iter().map(|p| p.id.clone())),
    };
    let sem_admin = !dados.pessoas.iter().any(|pessoa| pessoa.administrador);
    let pessoa = Pessoa {
        id: novo_id,
        nome,
        telefones,
        emails,
        funcoes,
        principal,
        lider,
        administrador: administrador || sem_admin,
    };
    dados.pessoas.push(pessoa.clone());
    gravar(&base_dir, &dados)?;
    Ok(pessoa)
}

/// Remove uma pessoa (e os vínculos de dispositivo e presenças em formações).
/// A última administradora não pode ser removida antes de passar o bastão.
///
/// # Errors
///
/// Pessoa inexistente? devolve `Ok(false)`; última administradora ou falha de
/// disco devolve `Err`.
pub fn excluir_pessoa(base_dir: String, id: String) -> Result<bool, String> {
    let mut dados = carregar(&base_dir)?;
    let Some(indice) = dados.pessoas.iter().position(|pessoa| pessoa.id == id) else {
        return Ok(false);
    };
    if dados.pessoas[indice].administrador
        && dados
            .pessoas
            .iter()
            .filter(|pessoa| pessoa.administrador)
            .count()
            <= 1
    {
        return Err("não é possível remover a última pessoa administradora".to_owned());
    }
    dados.pessoas.remove(indice);
    dados.vinculos.retain(|vinculo| vinculo.pessoa_id != id);
    for formacao in &mut dados.formacoes {
        formacao.integrantes.retain(|integrante| integrante != &id);
    }
    gravar(&base_dir, &dados)?;
    Ok(true)
}

/// Troca a tabela de funções inteira pela que a tela mostra.
///
/// # Errors
///
/// Função sem nome, repetida ou que saiu da tabela com alguém ainda nela.
pub fn guardar_funcoes(base_dir: String, funcoes: Vec<Funcao>) -> Result<(), String> {
    let mut dados = carregar(&base_dir)?;
    let funcoes = conferir_funcoes(funcoes)?;
    for pessoa in &dados.pessoas {
        for usada in &pessoa.funcoes {
            if !funcoes.iter().any(|f| mesma_funcao(&f.nome, usada)) {
                return Err(format!("função em uso: {usada} ({})", pessoa.nome));
            }
        }
    }
    dados.funcoes = Some(funcoes);
    gravar(&base_dir, &dados)
}

/// Muda o nome de uma função na tabela `funcoes` e em quem a tem. Eventos já
/// gravados ficam com o nome de antes.
///
/// # Errors
///
/// Função que não está na tabela, nome vazio ou já usado por outra.
pub fn renomear_funcao(
    base_dir: String,
    funcoes: Vec<Funcao>,
    de: String,
    para: String,
) -> Result<(), String> {
    let mut dados = carregar(&base_dir)?;
    let para = limpar(&para);
    let mut funcoes = funcoes;
    let funcao = funcoes
        .iter_mut()
        .find(|funcao| mesma_funcao(&funcao.nome, &de))
        .ok_or_else(|| format!("função não encontrada: {de}"))?;
    funcao.nome.clone_from(&para);
    dados.funcoes = Some(conferir_funcoes(funcoes)?);
    for pessoa in &mut dados.pessoas {
        for funcao in pessoa.funcoes.iter_mut().chain(&mut pessoa.principal) {
            if mesma_funcao(funcao, &de) {
                funcao.clone_from(&para);
            }
        }
    }
    gravar(&base_dir, &dados)
}

/// Cria (`id = None`) ou atualiza uma formação (lista de pessoas da banda).
/// Só aceita integrantes já cadastrados, sem repetição.
///
/// # Errors
///
/// Nome/banda vazios, integrante inexistente, id inexistente ou falha de disco.
pub fn salvar_formacao(
    base_dir: String,
    id: Option<String>,
    banda_id: String,
    nome: String,
    integrantes: Vec<String>,
) -> Result<Formacao, String> {
    let mut dados = carregar(&base_dir)?;
    let nome = limpar(&nome);
    let banda_id = limpar(&banda_id);
    if nome.is_empty() {
        return Err("nome da formação não pode ser vazio".to_owned());
    }
    if banda_id.is_empty() {
        return Err("formação precisa informar a banda/grupo".to_owned());
    }
    let integrantes = limpar_lista(integrantes);
    for integrante in &integrantes {
        if !dados.pessoas.iter().any(|pessoa| &pessoa.id == integrante) {
            return Err(format!("integrante desconhecido na formação: {integrante}"));
        }
    }
    if let Some(id) = id {
        let indice = dados
            .formacoes
            .iter()
            .position(|formacao| formacao.id == id)
            .ok_or_else(|| format!("formação não encontrada: {id}"))?;
        let formacao = &mut dados.formacoes[indice];
        formacao.banda_id = banda_id;
        formacao.nome = nome;
        formacao.integrantes = integrantes;
        let saida = formacao.clone();
        gravar(&base_dir, &dados)?;
        return Ok(saida);
    }
    let novo_id = proximo_id("f", dados.formacoes.iter().map(|f| f.id.clone()));
    let formacao = Formacao {
        id: novo_id,
        banda_id,
        nome,
        integrantes,
    };
    dados.formacoes.push(formacao.clone());
    gravar(&base_dir, &dados)?;
    Ok(formacao)
}

/// Remove uma formação; `false` se não existia.
///
/// # Errors
///
/// Falha de leitura/escrita do arquivo local.
pub fn excluir_formacao(base_dir: String, id: String) -> Result<bool, String> {
    let mut dados = carregar(&base_dir)?;
    let antes = dados.formacoes.len();
    dados.formacoes.retain(|formacao| formacao.id != id);
    if dados.formacoes.len() == antes {
        return Ok(false);
    }
    gravar(&base_dir, &dados)?;
    Ok(true)
}

/// Associa uma chave pública de aparelho (64 hex) a uma pessoa. Um aparelho
/// pertence a no máximo uma pessoa por vez; outro aparelho da mesma pessoa é
/// aceito (N dispositivos por pessoa).
///
/// # Errors
///
/// Chave fora de 64 hex, pessoa inexistente, dispositivo já ligado a outra
/// pessoa ou falha de disco.
pub fn vincular_dispositivo(
    base_dir: String,
    chave_aparelho: String,
    pessoa_id: String,
    nome_aparelho: Option<String>,
) -> Result<VinculoDispositivo, String> {
    let mut dados = carregar(&base_dir)?;
    let chave = limpar(&chave_aparelho).to_ascii_lowercase();
    if !chave_valida(&chave) {
        return Err("chave do aparelho precisa ter 64 dígitos hexadecimais".to_owned());
    }
    if !dados.pessoas.iter().any(|pessoa| pessoa.id == pessoa_id) {
        return Err(format!("pessoa não encontrada: {pessoa_id}"));
    }
    if let Some(existente) = dados
        .vinculos
        .iter()
        .find(|vinculo| vinculo.chave_aparelho == chave)
    {
        if existente.pessoa_id != pessoa_id {
            return Err(
                "este dispositivo já está vinculado a outra pessoa — revogue o vínculo antes"
                    .to_owned(),
            );
        }
    }
    let nome = nome_aparelho.map(|n| limpar(&n)).filter(|n| !n.is_empty());
    let vinculo = VinculoDispositivo {
        chave_aparelho: chave,
        pessoa_id,
        nome_aparelho: nome,
    };
    if let Some(existente) = dados
        .vinculos
        .iter_mut()
        .find(|v| v.chave_aparelho == vinculo.chave_aparelho)
    {
        *existente = vinculo.clone();
    } else {
        dados.vinculos.push(vinculo.clone());
    }
    gravar(&base_dir, &dados)?;
    Ok(vinculo)
}

/// Desfaz o vínculo local de um dispositivo. Não apaga a pessoa nem outros
/// aparelhos dela; `false` se não havia vínculo.
///
/// # Errors
///
/// Falha de leitura/escrita do arquivo local.
pub fn desvincular_dispositivo(base_dir: String, chave_aparelho: String) -> Result<bool, String> {
    let mut dados = carregar(&base_dir)?;
    let chave = limpar(&chave_aparelho).to_ascii_lowercase();
    let antes = dados.vinculos.len();
    dados
        .vinculos
        .retain(|vinculo| vinculo.chave_aparelho != chave);
    if dados.vinculos.len() == antes {
        return Ok(false);
    }
    gravar(&base_dir, &dados)?;
    Ok(true)
}

#[cfg(test)]
mod tests {
    use super::*;

    struct Scratch(PathBuf);
    impl Scratch {
        fn novo(nome: &str) -> Self {
            let base = std::env::temp_dir()
                .join(format!("kentron-comunidade-{}-{nome}", std::process::id()));
            let _ = std::fs::remove_dir_all(&base);
            std::fs::create_dir_all(&base).expect("scratch");
            Self(base)
        }
        fn dir(&self) -> String {
            self.0.to_string_lossy().into_owned()
        }
    }
    impl Drop for Scratch {
        fn drop(&mut self) {
            let _ = std::fs::remove_dir_all(&self.0);
        }
    }

    const CHAVE_A: &str = "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa";
    const CHAVE_B: &str = "bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb";
    const CHAVE_C: &str = "cccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccc";

    fn pessoa(s: &Scratch, nome: &str) -> Pessoa {
        salvar_pessoa(
            s.dir(),
            None,
            nome.to_owned(),
            vec!["+55 11 9999-0000".to_owned()],
            vec!["a@exemplo.test".to_owned()],
            vec!["teclado".to_owned(), "violão".to_owned()],
            Some("teclado".to_owned()),
            false,
            false,
        )
        .expect("salvar pessoa")
    }

    #[test]
    fn pessoa_persiste_com_varios_contatos_e_principal_valido() {
        let s = Scratch::novo("pessoa");
        let p = salvar_pessoa(
            s.dir(),
            None,
            " Jeferson ".to_owned(),
            vec![
                "11999990000".to_owned(),
                "".to_owned(),
                "11988887777".to_owned(),
                "11999990000".to_owned(),
            ],
            vec!["jef@exemplo.test".to_owned(), " ".to_owned()],
            vec![
                "teclado".to_owned(),
                "violão".to_owned(),
                "teclado".to_owned(),
            ],
            Some("teclado".to_owned()),
            true,
            false,
        )
        .expect("salvar");
        assert_eq!(p.nome, "Jeferson");
        assert_eq!(p.telefones, vec!["11999990000", "11988887777"]);
        assert_eq!(p.emails, vec!["jef@exemplo.test"]);
        assert_eq!(p.funcoes, vec!["teclado", "violão"]);
        assert_eq!(p.principal.as_deref(), Some("teclado"));
        assert!(p.administrador, "primeira pessoa vira administradora");
        let lista = listar_comunidade(s.dir()).expect("ler");
        assert_eq!(lista.pessoas, vec![p]);
    }

    #[test]
    fn recusa_nome_vazio_e_principal_fora_das_funcoes() {
        let s = Scratch::novo("validacao");
        assert!(
            salvar_pessoa(
                s.dir(),
                None,
                " ".to_owned(),
                vec![],
                vec![],
                vec![],
                None,
                false,
                false
            )
            .is_err()
        );
        let erro = salvar_pessoa(
            s.dir(),
            None,
            "Ana".to_owned(),
            vec![],
            vec![],
            vec!["voz".to_owned()],
            Some("bateria".to_owned()),
            false,
            false,
        )
        .expect_err("principal precisa existir");
        assert!(erro.contains("função principal"), "{erro}");
        assert!(
            listar_comunidade(s.dir())
                .expect("vazia")
                .pessoas
                .is_empty()
        );
    }

    #[test]
    fn administrador_unico_nao_pode_ser_rebaixado_nem_removido_antes_do_bastao() {
        let s = Scratch::novo("admin");
        let a = pessoa(&s, "Ana");
        assert!(excluir_pessoa(s.dir(), a.id.clone()).is_err());
        let erro = salvar_pessoa(
            s.dir(),
            Some(a.id.clone()),
            "Ana".to_owned(),
            vec![],
            vec![],
            vec![],
            None,
            false,
            false,
        )
        .expect_err("não deixa zero admins");
        assert!(erro.contains("sem administrador"), "{erro}");
        let b = salvar_pessoa(
            s.dir(),
            None,
            "Bia".to_owned(),
            vec![],
            vec![],
            vec!["voz".to_owned()],
            None,
            false,
            true,
        )
        .expect("segunda admin");
        assert!(b.administrador);
        let a2 = salvar_pessoa(
            s.dir(),
            Some(a.id.clone()),
            "Ana".to_owned(),
            vec![],
            vec![],
            vec![],
            None,
            false,
            false,
        )
        .expect("agora pode passar o bastão");
        assert!(!a2.administrador);
        assert!(excluir_pessoa(s.dir(), a.id).expect("pode remover ex-admin"));
    }

    #[test]
    fn n_dispositivos_por_pessoa_e_dispositivo_nunca_em_duas_pessoas() {
        let s = Scratch::novo("dispositivos");
        let a = pessoa(&s, "Ana");
        let b = pessoa(&s, "Bia");
        vincular_dispositivo(
            s.dir(),
            CHAVE_A.to_owned(),
            a.id.clone(),
            Some("celular".into()),
        )
        .expect("primeiro de Ana");
        vincular_dispositivo(
            s.dir(),
            CHAVE_B.to_owned(),
            a.id.clone(),
            Some("tablet".into()),
        )
        .expect("segundo de Ana");
        let erro = vincular_dispositivo(s.dir(), CHAVE_A.to_owned(), b.id.clone(), None)
            .expect_err("aparelho não é compartilhado");
        assert!(erro.contains("outra pessoa"), "{erro}");
        assert_eq!(
            listar_comunidade(s.dir()).expect("ler").dispositivos.len(),
            2
        );
        assert!(desvincular_dispositivo(s.dir(), CHAVE_A.to_owned()).expect("desvincula"));
        assert_eq!(
            listar_comunidade(s.dir()).expect("ler").dispositivos.len(),
            1
        );
        // Depois de revogar, pode ir para outra pessoa.
        vincular_dispositivo(s.dir(), CHAVE_A.to_owned(), b.id.clone(), None)
            .expect("agora de Bia");
        for ruim in ["xyz", "abc", "zzzz"] {
            assert!(vincular_dispositivo(s.dir(), ruim.to_owned(), a.id.clone(), None).is_err());
        }
        assert!(
            vincular_dispositivo(s.dir(), CHAVE_C.to_owned(), "p-99".to_owned(), None).is_err()
        );
    }

    #[test]
    fn formacao_so_aceita_integrantes_existentes_e_exclusao_limpa_vinculos() {
        let s = Scratch::novo("formacao");
        let a = pessoa(&s, "Ana");
        let b = salvar_pessoa(
            s.dir(),
            None,
            "Bia".to_owned(),
            vec![],
            vec![],
            vec![],
            None,
            false,
            true,
        )
        .expect("Bia admin");
        let f = salvar_formacao(
            s.dir(),
            None,
            "banda-1".to_owned(),
            "Formação culto".to_owned(),
            vec![b.id.clone(), a.id.clone(), b.id.clone()],
        )
        .expect("formação");
        assert_eq!(f.integrantes, vec![b.id.clone(), a.id.clone()]);
        let erro = salvar_formacao(
            s.dir(),
            None,
            "banda-1".to_owned(),
            "Ruim".to_owned(),
            vec!["p-99".to_owned()],
        )
        .expect_err("integrante precisa existir");
        assert!(erro.contains("integrante desconhecido"), "{erro}");
        vincular_dispositivo(s.dir(), CHAVE_A.to_owned(), a.id.clone(), None).expect("vínculo");
        excluir_pessoa(s.dir(), a.id.clone()).expect("excluir Ana");
        let lida = listar_comunidade(s.dir()).expect("ler");
        assert!(!lida.pessoas.iter().any(|p| p.id == a.id));
        assert!(lida.dispositivos.is_empty());
        assert_eq!(lida.formacoes[0].integrantes, vec![b.id.clone()]);
    }

    #[test]
    fn arquivo_corrompido_falha_alto_em_vez_de_virar_comunidade_vazia() {
        let s = Scratch::novo("corrompido");
        std::fs::write(s.0.join(ARQUIVO), "{ não é json").expect("grave");
        let erro = listar_comunidade(s.dir()).expect_err("deve falhar");
        assert!(erro.contains("comunidade ilegível"), "{erro}");
    }

    fn funcao(nome: &str, canta: bool) -> Funcao {
        Funcao {
            nome: nome.to_owned(),
            canta,
        }
    }

    #[test]
    fn a_tabela_de_funcoes_nasce_intocada_e_guarda_o_que_a_banda_mudou() {
        let s = Scratch::novo("funcoes");
        assert_eq!(listar_comunidade(s.dir()).expect("vazia").funcoes, None);
        guardar_funcoes(
            s.dir(),
            vec![funcao(" voz ", true), funcao("zabumba", false)],
        )
        .expect("guardar");
        assert_eq!(
            listar_comunidade(s.dir()).expect("ler").funcoes,
            Some(vec![funcao("voz", true), funcao("zabumba", false)])
        );
        for ruim in [
            vec![funcao(" ", false)],
            vec![funcao("voz", true), funcao("VOZ", false)],
        ] {
            assert!(guardar_funcoes(s.dir(), ruim).is_err());
        }
        assert_eq!(
            listar_comunidade(s.dir())
                .expect("ler")
                .funcoes
                .map(|f| f.len()),
            Some(2),
            "recusa não muda a tabela"
        );
    }

    #[test]
    fn funcao_em_uso_nao_sai_da_tabela() {
        let s = Scratch::novo("em-uso");
        pessoa(&s, "Ana");
        let erro = guardar_funcoes(s.dir(), vec![funcao("Teclado", false)])
            .expect_err("violão está em uso");
        assert!(erro.starts_with("função em uso: violão"), "{erro}");
        guardar_funcoes(
            s.dir(),
            vec![funcao("Teclado", false), funcao("violão", false)],
        )
        .expect("as duas estão lá");
    }

    #[test]
    fn renomear_muda_a_tabela_e_quem_tem_a_funcao() {
        let s = Scratch::novo("renomear");
        pessoa(&s, "Ana");
        let tabela = vec![funcao("teclado", false), funcao("violão", false)];
        assert!(
            renomear_funcao(s.dir(), tabela.clone(), "teclado".into(), "Violão".into()).is_err()
        );
        assert!(renomear_funcao(s.dir(), tabela.clone(), "sax".into(), "x".into()).is_err());
        renomear_funcao(s.dir(), tabela, "teclado".into(), " teclas ".into()).expect("renomear");
        let vista = listar_comunidade(s.dir()).expect("ler");
        assert_eq!(vista.pessoas[0].funcoes, vec!["teclas", "violão"]);
        assert_eq!(vista.pessoas[0].principal.as_deref(), Some("teclas"));
        assert_eq!(vista.funcoes.expect("tabela")[0], funcao("teclas", false));
    }

    #[test]
    fn sem_principal_dita_vale_a_primeira_funcao() {
        let s = Scratch::novo("principal");
        let com = |funcoes: Vec<String>| {
            salvar_pessoa(
                s.dir(),
                None,
                "Ana".to_owned(),
                vec![],
                vec![],
                funcoes,
                None,
                false,
                false,
            )
            .expect("salvar")
            .principal
        };
        assert_eq!(
            com(vec!["baixo".into(), "voz".into()]).as_deref(),
            Some("baixo")
        );
        assert_eq!(com(vec![]), None);
    }

    #[test]
    fn a_tabela_vai_no_backup_e_arquivo_antigo_continua_lendo() {
        let s = Scratch::novo("backup");
        assert!(para_backup(&s.0).expect("vazia").is_none());
        guardar_funcoes(s.dir(), vec![funcao("zabumba", false)]).expect("guardar");
        let bytes = para_backup(&s.0).expect("backup").expect("tem tabela");
        let lido = ler_do_backup(&bytes).expect("ler");
        assert_eq!(nomes(&lido), "zabumba");
        let novo = s.0.join("novo");
        restaurar_do_backup(&novo, lido).expect("restaurar");
        assert_eq!(
            listar_comunidade(novo.to_string_lossy().into_owned())
                .expect("novo")
                .funcoes,
            Some(vec![funcao("zabumba", false)])
        );

        let antigo = br#"{"pessoas":[{"id":"p-1","nome":"Ana"}],"formacoes":[],"vinculos":[]}"#;
        let dados = ler_do_backup(antigo).expect("antigo");
        assert_eq!(dados.funcoes, None);
        assert!(
            !serde_json::to_string(&dados)
                .expect("json")
                .contains("funcoes\":null")
        );
        assert!(
            ler_do_backup(br#"{"funcoes":[{"nome":"voz"},{"nome":"Voz"}]}"#).is_err(),
            "tabela repetida no zip é recusada"
        );
    }
}
