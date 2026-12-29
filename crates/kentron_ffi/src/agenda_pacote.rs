//! Compartilhar agenda (E-012 B2): o pacote `.zip` de **um evento** para a banda.
//!
//! Distinto do **backup** (ADR-0034): o backup move os dados do próprio dono e se
//! restaura; o pacote de agenda leva **um evento** — a ordem, os tons daquele culto,
//! a escala, as cifras das músicas e os links de áudio que já vivem no metadado da
//! cifra — para outro músico abrir no app. **Não** leva stems, áudio pesado, o acervo
//! inteiro, tokens nem modelos.
//!
//! O pacote tem **manifesto próprio** (`agenda.json`, não `manifest.json`): um backup
//! não é aceito como agenda e uma agenda não é aceita como backup. A importação
//! **adiciona** o evento e as obras que faltarem; quando o id já existe e difere,
//! pergunta (manter local × receber), como no backup — e nunca sobrescreve sozinha.
//!
//! A cifra viaja como o bundle de texto completo (meta, `song.cho`, partitura,
//! tablaturas e histórico de revisões), **sem a gravação**: o vínculo com o áudio
//! local não vale em outro aparelho e o áudio não faz parte da agenda.

use std::collections::{BTreeMap, BTreeSet};
use std::io::{Read, Write};
use std::path::{Path, PathBuf};

use notation_bundle::bundle::{
    Atribuicao, Execucao, Library, Participante, Setlist, SetlistId, SongBundle, SongId,
};
use notation_bundle::bundle_store;
use serde::{Deserialize, Serialize};
use sha2::{Digest, Sha256};
use zip::write::SimpleFileOptions;
use zip::{CompressionMethod, ZipArchive, ZipWriter};

/// Versão do formato do pacote de agenda — sobe quando o manifesto mudar.
pub const ESQUEMA_AGENDA: u32 = 1;

/// Marca do formato no manifesto; distingue de qualquer outro JSON.
pub const FORMATO_AGENDA: &str = "kentron-agenda";

/// Nome do manifesto dentro do ZIP (o backup usa `manifest.json`).
pub const MANIFESTO_FILE: &str = "agenda.json";

/// Pasta das cifras dentro do ZIP: `cifras/<id>/...`.
const PASTA_CIFRAS: &str = "cifras";

/// Limite de um arquivo de texto do pacote (64 MiB): cifra/partitura maior que isso
/// não é cifra, e o ZIP é entrada não confiável — o tamanho declarado vira limite.
const LIMITE_ARQUIVO: u64 = 64 * 1024 * 1024;

/// Limite do total de arquivos de obras do pacote (256 MiB).
const LIMITE_TOTAL: u64 = 256 * 1024 * 1024;

/// O evento dentro do manifesto: os mesmos campos da agenda, sem depender do
/// arquivo `setlists/<id>.json` de outro aparelho.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct EventoDoPacote {
    pub id: String,
    pub nome: String,
    #[serde(default)]
    pub data: Option<String>,
    #[serde(default)]
    pub tipo: Option<String>,
    /// Horários opcionais (ADR-0066); manifesto antigo lê como dia inteiro.
    #[serde(default)]
    pub hora_inicio: Option<String>,
    #[serde(default)]
    pub hora_fim: Option<String>,
    #[serde(default)]
    pub links_reuniao: Option<String>,
    #[serde(default)]
    pub ancora: Option<String>,
    #[serde(default)]
    pub substitutos: Option<String>,
    pub execucoes: Vec<ExecucaoDoPacote>,
    #[serde(default)]
    pub participantes: Vec<ParticipanteDoPacote>,
}

/// Uma execução no manifesto.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct ExecucaoDoPacote {
    pub song: String,
    #[serde(default)]
    pub versao: Option<String>,
    #[serde(default)]
    pub tom: Option<String>,
    /// Campos do setlist operacional (F1.1); pacote antigo lê como não declarado.
    #[serde(default)]
    pub capo: Option<u8>,
    #[serde(default)]
    pub bpm: Option<u16>,
    #[serde(default)]
    pub compasso: Option<String>,
    #[serde(default)]
    pub medley: bool,
    #[serde(default)]
    pub nota_transicao: Option<String>,
    #[serde(default)]
    pub atribuicoes: Vec<AtribuicaoDoPacote>,
}

/// A escala de uma música no manifesto.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct AtribuicaoDoPacote {
    pub papel: String,
    #[serde(default)]
    pub nomes: Vec<String>,
}

/// Um participante do evento no manifesto.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct ParticipanteDoPacote {
    pub nome: String,
    #[serde(default)]
    pub papeis: Vec<String>,
}

/// Uma obra (cifra) do evento, com os arquivos de texto que viajam.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct ObraDoPacote {
    pub id: String,
    pub arquivos: Vec<ArquivoDoPacote>,
}

/// Um arquivo de uma obra no ZIP: caminho relativo ao pacote, tamanho e hash.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct ArquivoDoPacote {
    /// Caminho no ZIP (`cifras/<id>/song.cho`).
    pub caminho: String,
    pub bytes: u64,
    pub sha256: String,
}

/// O manifesto do pacote de agenda (`agenda.json`).
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct ManifestoDaAgenda {
    pub esquema: u32,
    pub formato: String,
    pub criado_em: String,
    pub programa: String,
    pub evento: EventoDoPacote,
    pub obras: Vec<ObraDoPacote>,
}

/// O estado do evento recebido em relação ao que já existe no aparelho.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum EstadoDoEvento {
    /// Não existe evento com esse id: entra sem perguntar.
    Novo,
    /// Existe e é o mesmo evento: nada muda.
    Igual,
    /// Existe e difere: a tela pergunta (manter local × receber).
    Conflito,
}

/// Uma música do evento recebido, como a pessoa a conhece: pelo nome.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct MusicaDoPacote {
    pub id: String,
    pub titulo: String,
    /// O tom deste evento ou, sem ele, o da cifra.
    pub tom: Option<String>,
    pub estado: EstadoDoEvento,
}

/// O que a conferência do pacote encontrou — a tela mostra isto antes de importar.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct PreviaDaAgenda {
    pub evento_id: String,
    pub evento_nome: String,
    pub evento_data: Option<String>,
    pub evento_tipo: Option<String>,
    pub evento_hora_inicio: Option<String>,
    pub evento_hora_fim: Option<String>,
    pub evento_links_reuniao: Option<String>,
    pub evento_ancora: Option<String>,
    pub evento_substitutos: Option<String>,
    pub evento_estado: EstadoDoEvento,
    pub obras_novas: Vec<String>,
    pub obras_iguais: Vec<String>,
    pub obras_conflito: Vec<String>,
    /// As músicas do evento, na ordem dele. As recusadas e as faltantes ficam nas
    /// listas delas.
    pub musicas: Vec<MusicaDoPacote>,
    /// Obras do pacote que o app não abriria: nada delas é escrito.
    pub obras_recusadas: Vec<crate::backup::ObraRecusada>,
    /// Execuções cuja obra não veio no pacote nem existe na biblioteca local.
    pub obras_faltantes: Vec<String>,
    /// Entradas do ZIP cujo conteúdo não confere com o manifesto.
    pub corrompidos: Vec<String>,
    pub total_arquivos: usize,
    pub pode_aplicar: bool,
}

impl PreviaDaAgenda {
    /// `true` quando o pacote pode ser aplicado: nada corrompido, nenhuma obra
    /// recusada e nenhuma obra faltante.
    #[must_use]
    pub fn pode_aplicar(&self) -> bool {
        self.corrompidos.is_empty()
            && self.obras_recusadas.is_empty()
            && self.obras_faltantes.is_empty()
    }
}

/// O que a importação fez — o relatório para a tela.
#[derive(Debug, Clone, PartialEq, Eq, Default)]
pub struct ResultadoDaImportacao {
    pub evento_gravado: bool,
    pub evento_mantido: bool,
    pub evento_igual: bool,
    pub obras_escritas: Vec<String>,
    pub obras_mantidas: Vec<String>,
    pub obras_iguais: Vec<String>,
    /// Obras que entraram no `library.json` agora.
    pub indexadas: Vec<String>,
}

/// Pasta temporária limpa ao sair do escopo.
struct Temp(PathBuf);

impl Temp {
    fn novo(rotulo: &str) -> Result<Self, String> {
        let mut bytes = [0u8; 16];
        getrandom::fill(&mut bytes).map_err(|e| format!("entropia do sistema: {e}"))?;
        let hex: String = bytes.iter().map(|b| format!("{b:02x}")).collect();
        let pasta = std::env::temp_dir().join(format!("kentron-agenda-{rotulo}-{hex}"));
        std::fs::create_dir_all(&pasta).map_err(|e| format!("{}: {e}", pasta.display()))?;
        Ok(Self(pasta))
    }
}

impl Drop for Temp {
    fn drop(&mut self) {
        let _ = std::fs::remove_dir_all(&self.0);
    }
}

fn sha256(bytes: &[u8]) -> String {
    let mut hasher = Sha256::new();
    hasher.update(bytes);
    format!("{:x}", hasher.finalize())
}

fn caminho_da_obra(id: &str, caminho: &str) -> Result<PathBuf, String> {
    let prefixo = format!("{PASTA_CIFRAS}/{id}/");
    let resto = caminho.strip_prefix(&prefixo).ok_or_else(|| {
        format!("arquivo {caminho:?} não pertence à obra {id:?} (esperado {prefixo}...)")
    })?;
    if resto.is_empty() {
        return Err(format!("caminho de arquivo vazio na obra {id:?}"));
    }
    crate::backup::caminho_seguro(resto)
}

fn manifesto_do_setlist(agenda: &Setlist) -> EventoDoPacote {
    EventoDoPacote {
        id: agenda.id().as_str().to_owned(),
        nome: agenda.name().to_owned(),
        data: agenda.data().map(str::to_owned),
        tipo: agenda.tipo().map(str::to_owned),
        hora_inicio: agenda.hora_inicio().map(str::to_owned),
        hora_fim: agenda.hora_fim().map(str::to_owned),
        links_reuniao: agenda.links_reuniao().map(str::to_owned),
        ancora: agenda.ancora().map(str::to_owned),
        substitutos: agenda.substitutos().map(str::to_owned),
        execucoes: agenda
            .entries()
            .iter()
            .map(|execucao| ExecucaoDoPacote {
                song: execucao.song().as_str().to_owned(),
                versao: execucao.versao().map(str::to_owned),
                tom: execucao.tom().map(str::to_owned),
                capo: execucao.capo(),
                bpm: execucao.bpm(),
                compasso: execucao.compasso().map(str::to_owned),
                medley: execucao.medley(),
                nota_transicao: execucao.nota_transicao().map(str::to_owned),
                atribuicoes: execucao
                    .atribuicoes()
                    .iter()
                    .map(|atribuicao| AtribuicaoDoPacote {
                        papel: atribuicao.papel().to_owned(),
                        nomes: atribuicao.nomes().to_vec(),
                    })
                    .collect(),
            })
            .collect(),
        participantes: agenda
            .participantes()
            .iter()
            .map(|pessoa| ParticipanteDoPacote {
                nome: pessoa.nome().to_owned(),
                papeis: pessoa.papeis().to_vec(),
            })
            .collect(),
    }
}

/// Gera o pacote `.zip` do evento `evento_id` em `destino`.
///
/// Lê o evento e as cifras da biblioteca em `base_dir`; as cifras vão completas
/// (texto), **sem a gravação** — o áudio não é parte da agenda. A cifra mantém
/// versão, revisões, tablaturas, partitura e os links de áudio do metadado.
///
/// # Errors
///
/// Biblioteca/agenda ilegível, evento inexistente, obra fora da biblioteca ou
/// falha de escrita. Em erro o `destino` não fica com um ZIP parcial.
pub fn criar(
    base_dir: &Path,
    evento_id: &str,
    destino: &Path,
) -> Result<ManifestoDaAgenda, String> {
    let evento_id = crate::bridge::id_de_arquivo(evento_id)?;
    let library = bundle_store::load_library(base_dir).map_err(|erro| {
        format!(
            "erro ao ler a biblioteca em {}: {erro} ({})",
            base_dir.display(),
            erro.message_key()
        )
    })?;
    let agendas = bundle_store::load_setlists(base_dir, &library)
        .map_err(|erro| format!("erro ao ler a agenda: {erro} ({})", erro.message_key()))?;
    let agenda = agendas
        .iter()
        .find(|agenda| agenda.id().as_str() == evento_id)
        .ok_or_else(|| format!("evento não encontrado na agenda: {evento_id:?}"))?;

    let mut entradas: Vec<(String, Vec<u8>)> = Vec::new();
    let mut obras = Vec::new();
    for execucao in agenda.entries() {
        let id = execucao.song().as_str().to_owned();
        let bundle = library
            .get(execucao.song())
            .ok_or_else(|| format!("obra {id:?} do evento não está na biblioteca"))?;
        let temp = Temp::novo("criar")?;
        let dir = temp.0.join(&id);
        let sem_gravacao = bundle
            .clone()
            .com_versao(bundle.versao().clone().sem_gravacao());
        let manifesto = bundle_store::save_bundle(&dir, &sem_gravacao, None)
            .map_err(|erro| format!("erro ao preparar a obra {id}: {erro}"))?;
        let mut arquivos = Vec::new();
        let mut relativos = vec![bundle_store::MANIFEST_FILE.to_owned()];
        relativos.extend(manifesto.files.iter().cloned());
        for relativo in relativos {
            let bytes = std::fs::read(dir.join(&relativo))
                .map_err(|erro| format!("erro ao ler {relativo} da obra {id}: {erro}"))?;
            let caminho = format!("{PASTA_CIFRAS}/{id}/{relativo}");
            let bytes_u64 = u64::try_from(bytes.len()).unwrap_or(u64::MAX);
            arquivos.push(ArquivoDoPacote {
                caminho: caminho.clone(),
                bytes: bytes_u64,
                sha256: sha256(&bytes),
            });
            entradas.push((caminho, bytes));
        }
        obras.push(ObraDoPacote { id, arquivos });
    }

    let manifesto = ManifestoDaAgenda {
        esquema: ESQUEMA_AGENDA,
        formato: FORMATO_AGENDA.to_owned(),
        criado_em: crate::backup::agora_utc(),
        programa: format!("kentron_ffi {}", env!("CARGO_PKG_VERSION")),
        evento: manifesto_do_setlist(agenda),
        obras,
    };

    let resultado = (|| -> Result<(), String> {
        if let Some(pai) = destino.parent() {
            if !pai.as_os_str().is_empty() {
                std::fs::create_dir_all(pai)
                    .map_err(|erro| format!("erro ao criar {}: {erro}", pai.display()))?;
            }
        }
        let arquivo = std::fs::File::create(destino)
            .map_err(|erro| format!("{}: {erro}", destino.display()))?;
        let mut zip = ZipWriter::new(arquivo);
        let json = serde_json::to_string_pretty(&manifesto)
            .map_err(|erro| format!("manifesto da agenda: {erro}"))?;
        zip.start_file(
            MANIFESTO_FILE,
            SimpleFileOptions::default().compression_method(CompressionMethod::Deflated),
        )
        .map_err(|erro| format!("manifesto no zip: {erro}"))?;
        zip.write_all(json.as_bytes())
            .map_err(|erro| format!("manifesto no zip: {erro}"))?;
        for (nome, bytes) in &entradas {
            zip.start_file(
                nome,
                SimpleFileOptions::default().compression_method(CompressionMethod::Deflated),
            )
            .map_err(|erro| format!("{nome}: {erro}"))?;
            zip.write_all(bytes)
                .map_err(|erro| format!("{nome}: {erro}"))?;
        }
        zip.finish().map_err(|erro| format!("fechar zip: {erro}"))?;
        Ok(())
    })();
    if resultado.is_err() {
        let _ = std::fs::remove_file(destino);
    }
    resultado.map(|()| manifesto)
}

/// Lê e valida o `agenda.json` do ZIP.
///
/// # Errors
///
/// ZIP ilegível, sem `agenda.json` (ex.: um backup), manifesto inválido ou de
/// esquema mais novo.
pub fn ler_manifesto(arquivo: &Path) -> Result<ManifestoDaAgenda, String> {
    let f = std::fs::File::open(arquivo).map_err(|e| format!("{}: {e}", arquivo.display()))?;
    let mut zip = ZipArchive::new(f)
        .map_err(|e| format!("{}: não é um pacote de agenda: {e}", arquivo.display()))?;
    let mut entrada = zip.by_name(MANIFESTO_FILE).map_err(|_| {
        format!(
            "{}: sem {MANIFESTO_FILE} — não é um pacote de agenda do Kentron",
            arquivo.display()
        )
    })?;
    let mut texto = String::new();
    entrada
        .read_to_string(&mut texto)
        .map_err(|e| format!("manifesto da agenda: {e}"))?;
    let manifesto: ManifestoDaAgenda =
        serde_json::from_str(&texto).map_err(|e| format!("manifesto da agenda inválido: {e}"))?;
    if manifesto.esquema > ESQUEMA_AGENDA {
        return Err(format!(
            "pacote de agenda de esquema {} — este app entende até {ESQUEMA_AGENDA}",
            manifesto.esquema
        ));
    }
    if manifesto.formato != FORMATO_AGENDA {
        return Err(format!(
            "manifesto com formato {:?} — esperado {FORMATO_AGENDA:?}",
            manifesto.formato
        ));
    }
    validar_manifesto(&manifesto)?;
    Ok(manifesto)
}

fn validar_manifesto(manifesto: &ManifestoDaAgenda) -> Result<(), String> {
    crate::bridge::id_de_arquivo(&manifesto.evento.id)?;
    if manifesto.evento.nome.trim().is_empty() {
        return Err("evento do pacote sem nome".to_owned());
    }
    let mut execucoes = BTreeSet::new();
    for execucao in &manifesto.evento.execucoes {
        crate::bridge::id_de_arquivo(&execucao.song)?;
        if !execucoes.insert(execucao.song.clone()) {
            return Err(format!(
                "obra {:?} repetida no evento do pacote",
                execucao.song
            ));
        }
    }
    let mut ids = BTreeSet::new();
    let mut total = 0u64;
    for obra in &manifesto.obras {
        let id = crate::bridge::id_de_arquivo(&obra.id)?;
        if !ids.insert(id) {
            return Err(format!("obra {:?} repetida no pacote", obra.id));
        }
        if obra.arquivos.is_empty() {
            return Err(format!("obra {:?} sem arquivos no pacote", obra.id));
        }
        let mut caminhos = BTreeSet::new();
        for arquivo in &obra.arquivos {
            caminho_da_obra(&obra.id, &arquivo.caminho)?;
            if !caminhos.insert(arquivo.caminho.clone()) {
                return Err(format!(
                    "arquivo {:?} repetido na obra {:?}",
                    arquivo.caminho, obra.id
                ));
            }
            if arquivo.bytes > LIMITE_ARQUIVO {
                return Err(format!(
                    "arquivo {:?} grande demais para um pacote de agenda",
                    arquivo.caminho
                ));
            }
            total = total.saturating_add(arquivo.bytes);
            if total > LIMITE_TOTAL {
                return Err("pacote de agenda grande demais".to_owned());
            }
            let hash_valido = arquivo.sha256.len() == 64
                && arquivo
                    .sha256
                    .chars()
                    .all(|c| c.is_ascii_digit() || ('a'..='f').contains(&c));
            if !hash_valido {
                return Err(format!(
                    "hash inválido para {:?} no manifesto da agenda",
                    arquivo.caminho
                ));
            }
        }
    }
    Ok(())
}

/// Lê uma entrada do ZIP conferindo o tamanho declarado e o sha256, sem extrair.
fn ler_entrada_verificada(
    zip: &mut ZipArchive<std::fs::File>,
    arquivo: &ArquivoDoPacote,
) -> Result<Vec<u8>, String> {
    let mut entrada = zip
        .by_name(&arquivo.caminho)
        .map_err(|e| format!("{}: {e}", arquivo.caminho))?;
    let mut bytes = Vec::new();
    let mut bloco = vec![0u8; 64 * 1024];
    loop {
        let lidos = entrada
            .read(&mut bloco)
            .map_err(|e| format!("{}: {e}", arquivo.caminho))?;
        if lidos == 0 {
            break;
        }
        let total = u64::try_from(bytes.len())
            .unwrap_or(u64::MAX)
            .saturating_add(lidos as u64);
        if total > arquivo.bytes {
            return Err(format!(
                "{}: expande além do tamanho declarado",
                arquivo.caminho
            ));
        }
        bytes.extend_from_slice(&bloco[..lidos]);
    }
    if u64::try_from(bytes.len()).unwrap_or(u64::MAX) != arquivo.bytes {
        return Err(format!(
            "{}: tamanho diferente do declarado",
            arquivo.caminho
        ));
    }
    if sha256(&bytes) != arquivo.sha256 {
        return Err(format!("{}: hash não confere", arquivo.caminho));
    }
    Ok(bytes)
}

fn construir_setlist(manifesto: &ManifestoDaAgenda, library: &Library) -> Result<Setlist, String> {
    let evento = &manifesto.evento;
    let id = SetlistId::new(&evento.id).map_err(|erro| format!("id do evento: {erro}"))?;
    let mut setlist = Setlist::new(id, &evento.nome)
        .map_err(|erro| format!("evento inválido: {erro} ({})", erro.message_key()))?;
    if let Some(data) = &evento.data {
        setlist = setlist.com_data(data);
    }
    if let Some(tipo) = &evento.tipo {
        setlist = setlist.com_tipo(tipo);
    }
    setlist = setlist
        .com_horario(evento.hora_inicio.as_deref(), evento.hora_fim.as_deref())
        .map_err(|erro| {
            format!(
                "horário do evento inválido: {erro} ({})",
                erro.message_key()
            )
        })?;
    let mut participantes = Vec::new();
    for pessoa in &evento.participantes {
        let mut participante = Participante::novo(&pessoa.nome)
            .map_err(|erro| format!("participante inválido: {erro} ({})", erro.message_key()))?;
        for papel in &pessoa.papeis {
            participante = participante.com_papel(papel);
        }
        participantes.push(participante);
    }
    setlist = setlist.com_participantes(participantes);
    for execucao in &evento.execucoes {
        let song = SongId::new(&execucao.song)
            .map_err(|erro| format!("obra {:?}: {erro}", execucao.song))?;
        let mut nova = Execucao::new(song);
        if let Some(versao) = &execucao.versao {
            nova = nova.com_versao(versao);
        }
        if let Some(tom) = &execucao.tom {
            nova = nova.com_tom(tom);
        }
        if let Some(capo) = execucao.capo {
            nova = nova.com_capo(capo);
        }
        if let Some(bpm) = execucao.bpm {
            nova = nova.com_bpm(bpm);
        }
        if let Some(compasso) = &execucao.compasso {
            nova = nova.com_compasso(compasso);
        }
        if execucao.medley {
            nova = nova.com_medley();
        }
        if let Some(nota) = &execucao.nota_transicao {
            nova = nova.com_nota_transicao(nota);
        }
        for atribuicao in &execucao.atribuicoes {
            let mut at = Atribuicao::nova(&atribuicao.papel)
                .map_err(|erro| format!("atribuição {:?}: {erro}", atribuicao.papel))?;
            for nome in &atribuicao.nomes {
                at = at.com_nome(nome);
            }
            nova = nova.com_atribuicao(at);
        }
        setlist
            .push_execucao(library, nova)
            .map_err(|erro| format!("obra {:?} no evento: {erro}", execucao.song))?;
    }
    Ok(setlist)
}

fn atribuicoes_iguais(a: &[Atribuicao], b: &[Atribuicao]) -> bool {
    if a.len() != b.len() {
        return false;
    }
    a.iter().all(|x| {
        b.iter().any(|y| {
            x.papel().eq_ignore_ascii_case(y.papel()) && nomes_iguais(x.nomes(), y.nomes())
        })
    })
}

fn nomes_iguais(a: &[String], b: &[String]) -> bool {
    let x: BTreeSet<String> = a.iter().map(|n| n.to_lowercase()).collect();
    let y: BTreeSet<String> = b.iter().map(|n| n.to_lowercase()).collect();
    x == y
}

fn participantes_iguais(a: &[Participante], b: &[Participante]) -> bool {
    if a.len() != b.len() {
        return false;
    }
    a.iter().all(|x| {
        b.iter().any(|y| {
            x.nome().eq_ignore_ascii_case(y.nome()) && nomes_iguais(x.papeis(), y.papeis())
        })
    })
}

fn setlists_iguais(a: &Setlist, b: &Setlist) -> bool {
    a.id().as_str() == b.id().as_str()
        && a.name() == b.name()
        && a.data() == b.data()
        && a.tipo() == b.tipo()
        && a.hora_inicio() == b.hora_inicio()
        && a.hora_fim() == b.hora_fim()
        && a.links_reuniao() == b.links_reuniao()
        && a.ancora() == b.ancora()
        && a.substitutos() == b.substitutos()
        && a.entries().len() == b.entries().len()
        && a.entries().iter().zip(b.entries()).all(|(x, y)| {
            x.song() == y.song()
                && x.versao() == y.versao()
                && x.tom() == y.tom()
                && atribuicoes_iguais(x.atribuicoes(), y.atribuicoes())
        })
        && participantes_iguais(a.participantes(), b.participantes())
}

/// A obra local é a mesma do pacote? Compara o **conteúdo da cifra** (tudo menos
/// `meta.json`): gravação local, tom preferido e outros metadados não contam como
/// conflito. Se algum arquivo do pacote falta ou difere no local, há conflito.
fn obra_igual_ao_local(base_dir: &Path, obra: &ObraDoPacote) -> bool {
    for arquivo in &obra.arquivos {
        let Ok(rel) = caminho_da_obra(&obra.id, &arquivo.caminho) else {
            return false;
        };
        if rel == Path::new(bundle_store::MANIFEST_FILE) {
            continue;
        }
        let Ok(bytes) = std::fs::read(base_dir.join(&obra.id).join(&rel)) else {
            return false;
        };
        if sha256(&bytes) != arquivo.sha256 {
            return false;
        }
    }
    true
}

/// Confere o pacote contra a biblioteca **sem escrever nada**.
///
/// Obra que o app não abre é `obras_recusadas`; execução sem obra no pacote nem
/// na biblioteca é `obras_faltantes`; entrada que não bate com o hash é
/// `corrompidos`. A conferência lê e valida as obras numa pasta temporária.
///
/// # Errors
///
/// ZIP ilegível, sem `agenda.json`, manifesto inválido, esquema novo demais,
/// biblioteca/agenda local ilegível ou evento recebido inválido (nome vazio,
/// obra repetida, atribuição sem papel).
pub fn conferir(base_dir: &Path, arquivo: &Path) -> Result<PreviaDaAgenda, String> {
    let library = bundle_store::load_library(base_dir).map_err(|erro| {
        format!(
            "erro ao ler a biblioteca em {}: {erro} ({})",
            base_dir.display(),
            erro.message_key()
        )
    })?;
    let manifesto = ler_manifesto(arquivo)?;
    let f = std::fs::File::open(arquivo).map_err(|e| format!("{}: {e}", arquivo.display()))?;
    let mut zip = ZipArchive::new(f)
        .map_err(|e| format!("{}: não é um pacote de agenda: {e}", arquivo.display()))?;
    let temp = Temp::novo("conferir")?;

    let mut previa = PreviaDaAgenda {
        evento_id: manifesto.evento.id.clone(),
        evento_nome: manifesto.evento.nome.clone(),
        evento_data: manifesto.evento.data.clone(),
        evento_tipo: manifesto.evento.tipo.clone(),
        evento_hora_inicio: manifesto.evento.hora_inicio.clone(),
        evento_hora_fim: manifesto.evento.hora_fim.clone(),
        evento_links_reuniao: manifesto.evento.links_reuniao.clone(),
        evento_ancora: manifesto.evento.ancora.clone(),
        evento_substitutos: manifesto.evento.substitutos.clone(),
        evento_estado: EstadoDoEvento::Novo,
        obras_novas: Vec::new(),
        obras_iguais: Vec::new(),
        obras_conflito: Vec::new(),
        musicas: Vec::new(),
        obras_recusadas: Vec::new(),
        obras_faltantes: Vec::new(),
        corrompidos: Vec::new(),
        total_arquivos: 0,
        pode_aplicar: false,
    };

    let mut bundles_do_pacote: BTreeMap<String, SongBundle> = BTreeMap::new();
    for obra in &manifesto.obras {
        let mut falhou = false;
        for arq in &obra.arquivos {
            previa.total_arquivos += 1;
            match ler_entrada_verificada(&mut zip, arq) {
                Ok(bytes) => {
                    if !falhou {
                        let rel = caminho_da_obra(&obra.id, &arq.caminho)?;
                        let destino = temp.0.join(&obra.id).join(rel);
                        if let Some(pai) = destino.parent() {
                            std::fs::create_dir_all(pai)
                                .map_err(|e| format!("{}: {e}", pai.display()))?;
                        }
                        std::fs::write(&destino, &bytes)
                            .map_err(|e| format!("{}: {e}", destino.display()))?;
                    }
                }
                Err(_) => {
                    previa.corrompidos.push(arq.caminho.clone());
                    falhou = true;
                }
            }
        }
        if falhou {
            continue;
        }
        match bundle_store::load_bundle(&temp.0.join(&obra.id)) {
            Ok(bundle) => {
                if base_dir.join(&obra.id).exists() {
                    if obra_igual_ao_local(base_dir, obra) {
                        previa.obras_iguais.push(obra.id.clone());
                    } else {
                        previa.obras_conflito.push(obra.id.clone());
                    }
                } else {
                    previa.obras_novas.push(obra.id.clone());
                }
                bundles_do_pacote.insert(obra.id.clone(), bundle);
            }
            Err(erro) => previa.obras_recusadas.push(crate::backup::ObraRecusada {
                obra: obra.id.clone(),
                motivo: erro.to_string(),
            }),
        }
    }

    let ids_no_pacote: BTreeSet<&str> = manifesto.obras.iter().map(|o| o.id.as_str()).collect();
    for execucao in &manifesto.evento.execucoes {
        let song = SongId::new(&execucao.song)
            .map_err(|erro| format!("obra {:?}: {erro}", execucao.song))?;
        let no_pacote = ids_no_pacote.contains(execucao.song.as_str());
        let no_local = library.get(&song).is_some();
        if !no_pacote && !no_local && !previa.obras_faltantes.contains(&execucao.song) {
            previa.obras_faltantes.push(execucao.song.clone());
        }
        // A que não veio no pacote vale pela que já está aqui.
        if let Some(bundle) = bundles_do_pacote
            .get(&execucao.song)
            .or_else(|| library.get(&song))
        {
            let estado = if previa.obras_novas.contains(&execucao.song) {
                EstadoDoEvento::Novo
            } else if previa.obras_conflito.contains(&execucao.song) {
                EstadoDoEvento::Conflito
            } else {
                EstadoDoEvento::Igual
            };
            previa.musicas.push(MusicaDoPacote {
                id: execucao.song.clone(),
                titulo: bundle.title().to_owned(),
                tom: execucao
                    .tom
                    .clone()
                    .or_else(|| bundle.song().metadata.get("key").cloned()),
                estado,
            });
        }
    }

    let mut biblioteca_para_evento = Library::new();
    for bundle in library.iter() {
        biblioteca_para_evento
            .add(bundle.clone())
            .map_err(|erro| format!("biblioteca local: {erro}"))?;
    }
    for bundle in bundles_do_pacote.values() {
        if biblioteca_para_evento.get(bundle.id()).is_none() {
            biblioteca_para_evento
                .add(bundle.clone())
                .map_err(|erro| format!("biblioteca do pacote: {erro}"))?;
        }
    }

    let caminho_local = base_dir
        .join(bundle_store::SETLISTS_DIR)
        .join(format!("{}.json", manifesto.evento.id));
    let faltam_no_evento = manifesto.evento.execucoes.iter().any(|execucao| {
        SongId::new(&execucao.song)
            .ok()
            .is_none_or(|id| biblioteca_para_evento.get(&id).is_none())
    });
    if faltam_no_evento {
        // Obras recusadas ou faltantes já foram listadas (e bloqueiam o pacote).
        previa.evento_estado = if caminho_local.is_file() {
            EstadoDoEvento::Conflito
        } else {
            EstadoDoEvento::Novo
        };
    } else {
        let recebido = construir_setlist(&manifesto, &biblioteca_para_evento)?;
        if caminho_local.is_file() {
            let local = bundle_store::load_setlist(&caminho_local, &library).map_err(|erro| {
                format!("agenda local {} ilegível: {erro}", caminho_local.display())
            })?;
            previa.evento_estado = if setlists_iguais(&local, &recebido) {
                EstadoDoEvento::Igual
            } else {
                EstadoDoEvento::Conflito
            };
        } else {
            previa.evento_estado = EstadoDoEvento::Novo;
        }
    }

    previa.pode_aplicar = previa.pode_aplicar();
    Ok(previa)
}

fn mover_pasta(origem: &Path, destino: &Path) -> Result<(), String> {
    match std::fs::rename(origem, destino) {
        Ok(()) => Ok(()),
        Err(_) => {
            crate::backup::copiar_pasta(origem, destino)?;
            std::fs::remove_dir_all(origem).map_err(|erro| format!("{}: {erro}", origem.display()))
        }
    }
}

/// Aplica o pacote: adiciona o evento e as obras faltantes; conflitos em
/// `substituir` (`"evento:<id>"`, `"obra:<id>"`) são trocados, os demais ficam
/// com a versão local.
///
/// Valida o evento recebido contra a biblioteca que resultará das decisões
/// **antes** de escrever qualquer coisa. A gravação local válida de uma obra
/// substituída é preservada no `meta.json` novo.
///
/// # Errors
///
/// Pacote corrompido ou com obra recusada/faltante (nada é escrito), caminho
/// suspeito, evento que não abriria na biblioteca resultante ou falha de disco.
pub fn aplicar(
    base_dir: &Path,
    arquivo: &Path,
    substituir: &[String],
) -> Result<ResultadoDaImportacao, String> {
    let previa = conferir(base_dir, arquivo)?;
    if !previa.pode_aplicar() {
        let mut motivos = Vec::new();
        if !previa.corrompidos.is_empty() {
            motivos.push(format!(
                "{} arquivo(s) não conferem: {}",
                previa.corrompidos.len(),
                previa.corrompidos.join(", ")
            ));
        }
        if !previa.obras_recusadas.is_empty() {
            motivos.push(format!(
                "obra(s) que o app não abre: {}",
                previa
                    .obras_recusadas
                    .iter()
                    .map(|o| format!("{} ({})", o.obra, o.motivo))
                    .collect::<Vec<_>>()
                    .join("; ")
            ));
        }
        if !previa.obras_faltantes.is_empty() {
            motivos.push(format!(
                "obra(s) faltando: {}",
                previa.obras_faltantes.join(", ")
            ));
        }
        return Err(format!(
            "pacote de agenda não pode ser importado: {}",
            motivos.join(" · ")
        ));
    }

    let manifesto = ler_manifesto(arquivo)?;
    let library = bundle_store::load_library(base_dir).map_err(|erro| {
        format!(
            "erro ao ler a biblioteca em {}: {erro} ({})",
            base_dir.display(),
            erro.message_key()
        )
    })?;
    let f = std::fs::File::open(arquivo).map_err(|e| format!("{}: {e}", arquivo.display()))?;
    let mut zip = ZipArchive::new(f)
        .map_err(|e| format!("{}: não é um pacote de agenda: {e}", arquivo.display()))?;
    let temp = Temp::novo("aplicar")?;

    let mut bundles_extraidos: BTreeMap<String, SongBundle> = BTreeMap::new();
    for obra in &manifesto.obras {
        let dir = temp.0.join(&obra.id);
        for arq in &obra.arquivos {
            let bytes = ler_entrada_verificada(&mut zip, arq)
                .map_err(|e| format!("pacote mudou durante a importação: {e}"))?;
            let rel = caminho_da_obra(&obra.id, &arq.caminho)?;
            let destino = dir.join(rel);
            if let Some(pai) = destino.parent() {
                std::fs::create_dir_all(pai).map_err(|e| format!("{}: {e}", pai.display()))?;
            }
            std::fs::write(&destino, &bytes).map_err(|e| format!("{}: {e}", destino.display()))?;
        }
        let bundle =
            bundle_store::load_bundle(&dir).map_err(|e| format!("obra {}: {e}", obra.id))?;
        bundles_extraidos.insert(obra.id.clone(), bundle);
    }

    let id_evento = manifesto.evento.id.clone();
    let chave_evento = format!("evento:{id_evento}");
    let substituir_evento = previa.evento_estado == EstadoDoEvento::Conflito
        && substituir.iter().any(|s| s == &chave_evento);
    let gravar_evento = previa.evento_estado == EstadoDoEvento::Novo || substituir_evento;
    if previa.evento_estado == EstadoDoEvento::Novo {
        let caminho_evento = base_dir
            .join(bundle_store::SETLISTS_DIR)
            .join(format!("{id_evento}.json"));
        if caminho_evento.exists() {
            return Err(format!(
                "já existe um evento com o id {id_evento} — confira de novo antes de importar"
            ));
        }
    }

    let escrita: BTreeSet<&str> = manifesto
        .obras
        .iter()
        .filter(|obra| {
            previa.obras_novas.contains(&obra.id)
                || (previa.obras_conflito.contains(&obra.id)
                    && substituir.iter().any(|s| s == &format!("obra:{}", obra.id)))
        })
        .map(|obra| obra.id.as_str())
        .collect();

    // Biblioteca que resultará das decisões: valida o evento antes de escrever.
    let mut biblioteca_final = Library::new();
    for bundle in library.iter() {
        if escrita.contains(bundle.id().as_str()) {
            continue;
        }
        biblioteca_final
            .add(bundle.clone())
            .map_err(|erro| format!("biblioteca local: {erro}"))?;
    }
    for id in &escrita {
        let bundle = bundles_extraidos
            .get(*id)
            .ok_or_else(|| format!("obra {id} extraída não encontrada"))?;
        biblioteca_final
            .add(bundle.clone())
            .map_err(|erro| format!("obra {id}: {erro}"))?;
    }
    let setlist_a_gravar = if gravar_evento {
        Some(construir_setlist(&manifesto, &biblioteca_final)?)
    } else {
        None
    };

    let mut resultado = ResultadoDaImportacao::default();
    for obra in &manifesto.obras {
        let id = obra.id.as_str();
        if previa.obras_iguais.contains(&obra.id) {
            resultado.obras_iguais.push(obra.id.clone());
            continue;
        }
        if !escrita.contains(id) {
            resultado.obras_mantidas.push(obra.id.clone());
            continue;
        }
        let origem = temp.0.join(id);
        let destino = base_dir.join(id);
        if previa.obras_conflito.contains(&obra.id) {
            // Preserva a gravação local válida: o pacote não leva áudio, e
            // substituir a cifra não pode perder o vínculo com o acervo local.
            if let Ok(local) = bundle_store::load_bundle(&destino) {
                if let Some(gravacao) = local.versao().gravacao() {
                    let arquivo_ok = Path::new(gravacao.caminho()).is_file()
                        && mir_engine::hash::hash_arquivo(Path::new(gravacao.caminho()))
                            .is_ok_and(|hash| hash == gravacao.hash());
                    if arquivo_ok {
                        if let Some(novo) = bundles_extraidos.get(id) {
                            let atualizado = novo
                                .clone()
                                .com_versao(novo.versao().clone().com_gravacao(gravacao.clone()));
                            bundle_store::save_bundle(&origem, &atualizado, None)
                                .map_err(|erro| format!("obra {id}: {erro}"))?;
                        }
                    }
                }
            }
            let antiga = temp.0.join(format!("antiga-{id}"));
            std::fs::rename(&destino, &antiga)
                .map_err(|erro| format!("{}: {erro}", destino.display()))?;
            if let Err(erro) = mover_pasta(&origem, &destino) {
                let _ = std::fs::rename(&antiga, &destino);
                return Err(format!("obra {id}: {erro}"));
            }
            let _ = std::fs::remove_dir_all(&antiga);
        } else {
            mover_pasta(&origem, &destino)?;
        }
        resultado.obras_escritas.push(obra.id.clone());
    }

    let mut ids: BTreeSet<String> = library
        .iter()
        .map(|bundle| bundle.id().as_str().to_owned())
        .collect();
    for id in &resultado.obras_escritas {
        if ids.insert(id.clone()) {
            resultado.indexadas.push(id.clone());
        }
    }
    if !resultado.indexadas.is_empty() {
        let song_ids = ids
            .iter()
            .map(|id| SongId::new(id.as_str()).map_err(|erro| format!("{id}: {erro}")))
            .collect::<Result<Vec<_>, _>>()?;
        bundle_store::write_library_ids(base_dir, song_ids)
            .map_err(|erro| format!("índice da biblioteca: {erro}"))?;
    }

    if let Some(setlist) = setlist_a_gravar {
        let agenda_dir = base_dir.join(bundle_store::SETLISTS_DIR);
        std::fs::create_dir_all(&agenda_dir)
            .map_err(|erro| format!("{}: {erro}", agenda_dir.display()))?;
        let caminho = agenda_dir.join(format!("{id_evento}.json"));
        bundle_store::save_setlist(&caminho, &setlist)
            .map_err(|erro| format!("{}: {erro}", caminho.display()))?;
        resultado.evento_gravado = true;
    } else {
        match previa.evento_estado {
            EstadoDoEvento::Igual => resultado.evento_igual = true,
            EstadoDoEvento::Conflito => resultado.evento_mantido = true,
            EstadoDoEvento::Novo => {}
        }
    }

    Ok(resultado)
}

/// Uma linha da tabela agenda × cifra × playlist.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct LinhaMontada {
    pub indice: usize,
    pub song_id: String,
    pub titulo: String,
    pub artista: Option<String>,
    pub versao: Option<String>,
    /// Tom declarado no evento.
    pub tom: Option<String>,
    /// Tom original da cifra (metadado `{key}`).
    pub tom_original: Option<String>,
    pub tem_cifra: bool,
    pub tem_gravacao: bool,
    pub youtube: Option<String>,
    pub deezer: Option<String>,
    pub spotify: Option<String>,
    pub gravacao: Option<String>,
}

/// A tabela "o que será executado" de um evento.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct TabelaMontada {
    pub evento_id: String,
    pub evento_nome: String,
    pub data: Option<String>,
    pub tipo: Option<String>,
    pub linhas: Vec<LinhaMontada>,
}

/// Monta a tabela do evento: uma linha por execução, com o tom do evento, se a
/// cifra está presente, se há gravação do acervo e os links de áudio da obra.
///
/// # Errors
///
/// `evento_id` que não serve de nome de arquivo, biblioteca/agenda ilegível ou
/// evento inexistente.
pub fn tabela(base_dir: &Path, evento_id: &str) -> Result<TabelaMontada, String> {
    let evento_id = crate::bridge::id_de_arquivo(evento_id)?;
    let library = bundle_store::load_library(base_dir).map_err(|erro| {
        format!(
            "erro ao ler a biblioteca em {}: {erro} ({})",
            base_dir.display(),
            erro.message_key()
        )
    })?;
    let agendas = bundle_store::load_setlists(base_dir, &library)
        .map_err(|erro| format!("erro ao ler a agenda: {erro} ({})", erro.message_key()))?;
    let agenda = agendas
        .iter()
        .find(|agenda| agenda.id().as_str() == evento_id)
        .ok_or_else(|| format!("evento não encontrado na agenda: {evento_id:?}"))?;
    let linhas = agenda
        .entries()
        .iter()
        .enumerate()
        .map(|(indice, execucao)| {
            let bundle = library.get(execucao.song());
            let titulo = match bundle {
                Some(bundle) => bundle.title().to_owned(),
                None => execucao
                    .titulo_guardado()
                    .ok_or_else(|| {
                        format!(
                            "agenda {evento_id}: obra {} fora da biblioteca e sem título guardado",
                            execucao.song()
                        )
                    })?
                    .to_owned(),
            };
            let metadados = bundle.map(|bundle| &bundle.song().metadata);
            let pegar = |chave: &str| {
                metadados
                    .and_then(|metadados| metadados.get(chave))
                    .map(|valor| valor.trim().to_owned())
                    .filter(|valor| !valor.is_empty())
            };
            let tem_gravacao = bundle.is_some_and(|bundle| {
                bundle
                    .versao()
                    .gravacao()
                    .is_some_and(|gravacao| Path::new(gravacao.caminho()).is_file())
            });
            let tem_cifra = bundle.is_some()
                && base_dir
                    .join(execucao.song().as_str())
                    .join(bundle_store::SONG_FILE)
                    .is_file();
            Ok(LinhaMontada {
                indice: indice + 1,
                song_id: execucao.song().as_str().to_owned(),
                titulo,
                artista: bundle.and_then(|bundle| bundle.artist().map(str::to_owned)),
                versao: execucao.versao().map(str::to_owned),
                tom: execucao.tom().map(str::to_owned),
                tom_original: bundle
                    .and_then(|bundle| bundle.key().map(str::to_owned))
                    .or_else(|| execucao.tom().map(str::to_owned)),
                tem_cifra,
                tem_gravacao,
                youtube: pegar("audio_youtube"),
                deezer: pegar("audio_deezer"),
                spotify: pegar("audio_spotify"),
                gravacao: pegar("audio_gravacao"),
            })
        })
        .collect::<Result<Vec<_>, String>>()?;
    Ok(TabelaMontada {
        evento_id: agenda.id().as_str().to_owned(),
        evento_nome: agenda.name().to_owned(),
        data: agenda.data().map(str::to_owned),
        tipo: agenda.tipo().map(str::to_owned),
        linhas,
    })
}

#[cfg(test)]
mod tests {
    use super::*;
    use notation_bundle::chordpro::ChordProParser;
    use notation_bundle::revisao::{Destino, NovaRevisao, Origem};

    struct Scratch(PathBuf);

    impl Scratch {
        fn novo(nome: &str) -> Self {
            let base = std::env::temp_dir().join(format!(
                "kentron-agenda-pacote-{}-{nome}",
                std::process::id()
            ));
            let _ = std::fs::remove_dir_all(&base);
            std::fs::create_dir_all(&base).expect("scratch");
            Self(base)
        }

        fn biblioteca(&self) -> PathBuf {
            self.0.join("lib")
        }
    }

    impl Drop for Scratch {
        fn drop(&mut self) {
            let _ = std::fs::remove_dir_all(&self.0);
        }
    }

    fn cifra(titulo: &str, key: &str, letra: &str, links: &[(&str, &str)]) -> String {
        let mut texto = format!("{{title: {titulo}}}\n{{key: {key}}}\n");
        for (chave, valor) in links {
            texto.push_str(&format!("{{{chave}: {valor}}}\n"));
        }
        texto.push_str(&format!("\n[Verse]\n[{key}]{letra}\n"));
        texto
    }

    fn salvar_obra(base: &Path, id: &str, chordpro: &str) -> SongBundle {
        let song = ChordProParser::parse(chordpro).expect("cifra");
        let mut bundle = SongBundle::new(SongId::new(id).expect("id"), song).expect("bundle");
        if let Some(tom) = bundle.key().map(str::to_owned) {
            let versao = bundle.versao().clone().com_tom(tom);
            bundle = bundle.com_versao(versao);
        }
        let dir = base.join(id);
        bundle_store::save_bundle(&dir, &bundle, None).expect("salva obra");
        bundle
    }

    fn reindexar(base: &Path, ids: &[&str]) {
        let ids = ids
            .iter()
            .map(|id| SongId::new(*id).expect("id"))
            .collect::<Vec<_>>();
        bundle_store::write_library_ids(base, ids).expect("índice");
    }

    fn biblioteca_com_duas_obras(base: &Path) {
        std::fs::create_dir_all(base).expect("lib");
        let mut santo = salvar_obra(
            base,
            "santo",
            &cifra(
                "Santo",
                "G",
                "Santo é o Senhor",
                &[("audio_spotify", "https://open.spotify.com/track/1")],
            ),
        );
        // Histórico de revisões: a versão em uso é a segunda.
        let outra = cifra(
            "Santo",
            "G",
            "Santo é o Senhor\noutra linha",
            &[("audio_spotify", "https://open.spotify.com/track/1")],
        );
        santo
            .gravar_revisao(&outra, NovaRevisao::nova(Origem::Digitada, Destino::Atual))
            .expect("revisão");
        bundle_store::save_bundle(&base.join("santo"), &santo, None).expect("salva revisão");
        salvar_obra(
            base,
            "hino-3",
            &cifra("Hino 3", "C", "Cantai ao Senhor", &[]),
        );
        reindexar(base, &["santo", "hino-3"]);
    }

    fn evento(base: &Path, id: &str) {
        let library = bundle_store::load_library(base).expect("lib");
        let mut setlist =
            Setlist::new(SetlistId::new(id).expect("id"), "Culto da manhã").expect("setlist");
        setlist = setlist
            .com_data("2026-11-22")
            .com_tipo("culto")
            .com_participantes(vec![
                Participante::novo("Ana")
                    .expect("Ana")
                    .com_papel("voz")
                    .com_papel("violão"),
                Participante::novo("Bia").expect("Bia").com_papel("teclado"),
            ]);
        let mut primeira = Execucao::new(SongId::new("santo").expect("id"))
            .com_versao("versão do coral")
            .com_tom("D")
            .com_capo(2)
            .com_bpm(72)
            .com_compasso("6/8")
            .com_medley()
            .com_nota_transicao("Ponte direta em Em");
        let mut voz = Atribuicao::nova("voz").expect("papel");
        voz = voz.com_nome("Ana");
        primeira = primeira.com_atribuicao(voz);
        setlist.push_execucao(&library, primeira).expect("santo");
        setlist
            .push_execucao(
                &library,
                Execucao::new(SongId::new("hino-3").expect("id")).com_tom("E"),
            )
            .expect("hino");
        let dir = base.join("setlists");
        std::fs::create_dir_all(&dir).expect("setlists");
        bundle_store::save_setlist(&dir.join(format!("{id}.json")), &setlist).expect("agenda");
    }

    #[test]
    fn pacote_leva_evento_e_cifras_sem_gravacao_e_importa_em_biblioteca_nova() {
        let s = Scratch::novo("ida-e-volta");
        let origem = s.biblioteca();
        biblioteca_com_duas_obras(&origem);
        // Uma gravação local na obra: não pode viajar no pacote.
        let audio = s.0.join("ao-vivo.mp3");
        std::fs::write(&audio, b"audio de mentira").expect("audio");
        let hash = mir_engine::hash::hash_arquivo(audio.as_path()).expect("hash");
        let bundle = bundle_store::load_bundle(&origem.join("santo")).expect("bundle");
        let versao = bundle
            .versao()
            .clone()
            .com_gravacao(notation_bundle::bundle::Gravacao::nova(
                hash,
                audio.to_string_lossy(),
            ));
        let com_gravacao = bundle.com_versao(versao);
        bundle_store::save_bundle(&origem.join("santo"), &com_gravacao, None).expect("grava");
        evento(&origem, "culto-1");

        let pacote = s.0.join("agenda.zip");
        let manifesto = criar(&origem, "culto-1", &pacote).expect("cria");
        assert_eq!(manifesto.esquema, ESQUEMA_AGENDA);
        assert_eq!(manifesto.evento.id, "culto-1");
        assert_eq!(manifesto.obras.len(), 2);
        // O meta empacotado não carrega a gravação.
        let f = std::fs::File::open(&pacote).expect("abre");
        let mut zip = ZipArchive::new(f).expect("zip");
        let mut meta = String::new();
        zip.by_name("cifras/santo/meta.json")
            .expect("meta")
            .read_to_string(&mut meta)
            .expect("lê");
        assert!(
            !meta.contains("ao-vivo.mp3"),
            "meta do pacote sem gravação: {meta}"
        );

        let destino = s.0.join("novo");
        std::fs::create_dir_all(&destino).expect("novo");
        bundle_store::save_library(&destino, &Library::new()).expect("índice vazio");

        let previa = conferir(&destino, &pacote).expect("confere");
        assert_eq!(previa.evento_estado, EstadoDoEvento::Novo);
        assert_eq!(previa.obras_novas, vec!["santo", "hino-3"]);
        assert!(previa.pode_aplicar(), "{previa:?}");

        let r = aplicar(&destino, &pacote, &[]).expect("aplica");
        assert!(r.evento_gravado);
        assert_eq!(r.obras_escritas, vec!["santo", "hino-3"]);
        assert_eq!(r.indexadas, vec!["santo", "hino-3"]);

        let library = bundle_store::load_library(&destino).expect("lib nova");
        assert_eq!(library.len(), 2);
        let importada = library
            .get(&SongId::new("santo").expect("id"))
            .expect("santo importada");
        assert!(
            importada.versao().gravacao().is_none(),
            "sem gravação local"
        );
        let agenda = bundle_store::load_setlists(&destino, &library).expect("agenda");
        assert_eq!(agenda.len(), 1);
        let culto = &agenda[0];
        assert_eq!(culto.name(), "Culto da manhã");
        assert_eq!(culto.data(), Some("2026-11-22"));
        assert_eq!(culto.tipo(), Some("culto"));
        assert_eq!(culto.entries().len(), 2);
        assert_eq!(culto.entries()[0].tom(), Some("D"));
        assert_eq!(culto.entries()[0].versao(), Some("versão do coral"));
        assert_eq!(culto.entries()[0].atribuicoes()[0].papel(), "voz");
        assert_eq!(culto.entries()[0].atribuicoes()[0].nomes(), &["Ana"]);
        assert_eq!(culto.entries()[0].capo(), Some(2));
        assert_eq!(culto.entries()[0].bpm(), Some(72));
        assert_eq!(culto.entries()[0].compasso(), Some("6/8"));
        assert!(culto.entries()[0].medley());
        assert_eq!(
            culto.entries()[0].nota_transicao(),
            Some("Ponte direta em Em")
        );
        assert_eq!(culto.participantes().len(), 2);
        // O link de áudio viaja no metadado da cifra.
        let link = importada
            .song()
            .metadata
            .get("audio_spotify")
            .map(String::as_str);
        assert_eq!(link, Some("https://open.spotify.com/track/1"));
        // As revisões da cifra também viajam.
        assert!(!importada.historico().e_vazio());
    }

    #[test]
    fn importar_de_novo_e_igual_e_nao_reescreve() {
        let s = Scratch::novo("igual");
        let origem = s.biblioteca();
        biblioteca_com_duas_obras(&origem);
        evento(&origem, "culto-1");
        let pacote = s.0.join("agenda.zip");
        criar(&origem, "culto-1", &pacote).expect("cria");

        let previa = conferir(&origem, &pacote).expect("confere");
        assert_eq!(previa.evento_estado, EstadoDoEvento::Igual);
        assert_eq!(previa.obras_iguais, vec!["santo", "hino-3"]);
        assert!(previa.obras_novas.is_empty());
        assert!(previa.obras_conflito.is_empty());

        let r = aplicar(&origem, &pacote, &[]).expect("aplica");
        assert!(r.evento_igual);
        assert!(!r.evento_gravado);
        assert!(r.obras_escritas.is_empty());
        assert_eq!(r.obras_iguais, vec!["santo", "hino-3"]);
        assert!(r.indexadas.is_empty());
    }

    #[test]
    fn conflito_de_obra_e_de_evento_pergunta_e_so_troca_o_escolhido() {
        let s = Scratch::novo("conflito");
        let origem = s.biblioteca();
        biblioteca_com_duas_obras(&origem);
        evento(&origem, "culto-1");
        let pacote = s.0.join("agenda.zip");
        criar(&origem, "culto-1", &pacote).expect("cria");

        // Local: a cifra de santo mudou e o evento tem outro nome.
        let destino = s.0.join("local");
        std::fs::create_dir_all(&destino).expect("local");
        salvar_obra(
            &destino,
            "santo",
            &cifra("Santo", "G", "Texto local diferente", &[]),
        );
        reindexar(&destino, &["santo"]);
        let library = bundle_store::load_library(&destino).expect("lib");
        let mut local =
            Setlist::new(SetlistId::new("culto-1").expect("id"), "Culto local").expect("setlist");
        local
            .push_execucao(
                &library,
                Execucao::new(SongId::new("santo").expect("id")).com_tom("G"),
            )
            .expect("santo");
        std::fs::create_dir_all(destino.join("setlists")).expect("setlists");
        bundle_store::save_setlist(&destino.join("setlists/culto-1.json"), &local).expect("agenda");

        let previa = conferir(&destino, &pacote).expect("confere");
        assert_eq!(previa.evento_estado, EstadoDoEvento::Conflito);
        assert_eq!(previa.obras_conflito, vec!["santo"]);
        assert_eq!(previa.obras_novas, vec!["hino-3"]);
        // A tela diz cada música pelo nome, no tom do evento, e se ela muda algo.
        let ditas: Vec<_> = previa
            .musicas
            .iter()
            .map(|m| (m.titulo.as_str(), m.tom.as_deref(), m.estado))
            .collect();
        assert_eq!(
            ditas,
            vec![
                ("Santo", Some("D"), EstadoDoEvento::Conflito),
                ("Hino 3", Some("E"), EstadoDoEvento::Novo),
            ]
        );
        assert!(previa.pode_aplicar(), "{previa:?}");

        // Sem escolha: mantém a obra e o evento locais, mas importa a obra nova.
        let r = aplicar(&destino, &pacote, &[]).expect("aplica");
        assert!(r.evento_mantido);
        assert!(!r.evento_gravado);
        assert_eq!(r.obras_mantidas, vec!["santo"]);
        assert_eq!(r.obras_escritas, vec!["hino-3"]);
        assert_eq!(r.indexadas, vec!["hino-3"]);
        let library = bundle_store::load_library(&destino).expect("lib");
        let santo = library
            .get(&SongId::new("santo").expect("id"))
            .expect("santo");
        assert_eq!(santo.title(), "Santo");
        assert!(santo.song().metadata.contains_key("key"));
        let texto_local = std::fs::read_to_string(destino.join("santo/song.cho")).expect("lê");
        assert!(texto_local.contains("Texto local diferente"));
        let eventos = bundle_store::load_setlists(&destino, &library).expect("agenda");
        assert_eq!(eventos.len(), 1);
        assert_eq!(eventos[0].name(), "Culto local");
        assert_eq!(eventos[0].entries().len(), 1);

        // Escolhendo os dois: troca o evento e a obra, e o evento recebido abre.
        let r = aplicar(
            &destino,
            &pacote,
            &["evento:culto-1".to_owned(), "obra:santo".to_owned()],
        )
        .expect("aplica escolhendo");
        assert!(r.evento_gravado);
        assert!(!r.evento_mantido);
        assert_eq!(r.obras_escritas, vec!["santo"]);
        assert!(r.obras_iguais.contains(&"hino-3".to_owned()));
        let library = bundle_store::load_library(&destino).expect("lib");
        let santo = library
            .get(&SongId::new("santo").expect("id"))
            .expect("santo");
        assert_eq!(
            santo
                .song()
                .metadata
                .get("audio_spotify")
                .map(String::as_str),
            Some("https://open.spotify.com/track/1")
        );
        let eventos = bundle_store::load_setlists(&destino, &library).expect("agenda");
        assert_eq!(eventos.len(), 1);
        assert_eq!(eventos[0].name(), "Culto da manhã");
        assert_eq!(eventos[0].entries().len(), 2);
        assert_eq!(eventos[0].entries()[0].tom(), Some("D"));
    }

    #[test]
    fn pacote_corrompido_nao_e_aplicado() {
        let s = Scratch::novo("corrompido");
        let origem = s.biblioteca();
        biblioteca_com_duas_obras(&origem);
        evento(&origem, "culto-1");
        let pacote = s.0.join("agenda.zip");
        criar(&origem, "culto-1", &pacote).expect("cria");

        // Reescreve o ZIP trocando um byte de uma cifra sem atualizar o manifesto.
        let quebrado = s.0.join("quebrado.zip");
        {
            let f = std::fs::File::open(&pacote).expect("abre");
            let mut zip = ZipArchive::new(f).expect("zip");
            let out = std::fs::File::create(&quebrado).expect("cria");
            let mut writer = ZipWriter::new(out);
            for i in 0..zip.len() {
                let mut entrada = zip.by_index(i).expect("entrada");
                let nome = entrada.name().expect("nome").into_owned();
                let mut bytes = Vec::new();
                entrada.read_to_end(&mut bytes).expect("lê");
                if nome == "cifras/santo/song.cho" {
                    bytes.push(b'x');
                }
                writer
                    .start_file(nome.as_str(), SimpleFileOptions::default())
                    .expect("inicia");
                writer.write_all(&bytes).expect("escreve");
            }
            writer.finish().expect("fecha");
        }

        let destino = s.0.join("novo");
        std::fs::create_dir_all(&destino).expect("novo");
        bundle_store::save_library(&destino, &Library::new()).expect("índice");
        let previa = conferir(&destino, &quebrado).expect("confere");
        assert!(!previa.pode_aplicar());
        assert_eq!(previa.corrompidos, vec!["cifras/santo/song.cho"]);
        let erro = aplicar(&destino, &quebrado, &[]).expect_err("recusa");
        assert!(erro.contains("não pode ser importado"), "{erro}");
        assert!(
            bundle_store::load_library(&destino)
                .expect("lib")
                .is_empty()
        );
    }

    #[test]
    fn manifesto_com_caminho_suspeito_e_recusado() {
        let s = Scratch::novo("suspeito");
        let origem = s.biblioteca();
        biblioteca_com_duas_obras(&origem);
        evento(&origem, "culto-1");
        let pacote = s.0.join("agenda.zip");
        let mut manifesto = criar(&origem, "culto-1", &pacote).expect("cria");
        manifesto.obras[0].arquivos[0].caminho = "cifras/../fora.txt".to_owned();
        let f = std::fs::File::open(&pacote).expect("abre");
        let mut zip = ZipArchive::new(f).expect("zip");
        let out = std::fs::File::create(s.0.join("suspeito.zip")).expect("cria");
        let mut writer = ZipWriter::new(out);
        writer
            .start_file(MANIFESTO_FILE, SimpleFileOptions::default())
            .expect("inicia");
        writer
            .write_all(serde_json::to_string(&manifesto).expect("json").as_bytes())
            .expect("escreve");
        for i in 0..zip.len() {
            let mut entrada = zip.by_index(i).expect("entrada");
            if entrada.name().expect("nome").as_ref() == MANIFESTO_FILE {
                continue;
            }
            let nome = entrada.name().expect("nome").into_owned();
            let mut bytes = Vec::new();
            entrada.read_to_end(&mut bytes).expect("lê");
            writer
                .start_file(nome.as_str(), SimpleFileOptions::default())
                .expect("inicia");
            writer.write_all(&bytes).expect("escreve");
        }
        writer.finish().expect("fecha");

        let destino = s.0.join("novo");
        std::fs::create_dir_all(&destino).expect("novo");
        bundle_store::save_library(&destino, &Library::new()).expect("índice");
        let erro = conferir(&destino, &s.0.join("suspeito.zip")).expect_err("recusa");
        assert!(
            erro.contains("não pertence à obra") || erro.contains("suspeito"),
            "{erro}"
        );
    }

    #[test]
    fn obra_que_nao_abre_e_recusada_e_bloqueia_o_pacote() {
        let s = Scratch::novo("recusada");
        let origem = s.biblioteca();
        biblioteca_com_duas_obras(&origem);
        evento(&origem, "culto-1");
        let pacote = s.0.join("agenda.zip");
        let mut manifesto = criar(&origem, "culto-1", &pacote).expect("cria");
        // Reescreve o song.cho de santo com texto inválido e atualiza hash/bytes
        // no manifesto (o pacote está bem formado, mas a obra não abre).
        let invalido = b"{title: Santo}\n{key: HHHH}\n\n[Verse]\n[HHHH]texto\n";
        let arquivo = manifesto
            .obras
            .iter_mut()
            .find(|o| o.id == "santo")
            .expect("santo")
            .arquivos
            .iter_mut()
            .find(|a| a.caminho == "cifras/santo/song.cho")
            .expect("song.cho");
        arquivo.bytes = invalido.len() as u64;
        arquivo.sha256 = sha256(invalido);
        let quebrado = s.0.join("invalido.zip");
        {
            let f = std::fs::File::open(&pacote).expect("abre");
            let mut zip = ZipArchive::new(f).expect("zip");
            let out = std::fs::File::create(&quebrado).expect("cria");
            let mut writer = ZipWriter::new(out);
            writer
                .start_file(MANIFESTO_FILE, SimpleFileOptions::default())
                .expect("inicia");
            writer
                .write_all(serde_json::to_string(&manifesto).expect("json").as_bytes())
                .expect("escreve");
            for i in 0..zip.len() {
                let mut entrada = zip.by_index(i).expect("entrada");
                let nome = entrada.name().expect("nome").into_owned();
                if nome == MANIFESTO_FILE {
                    continue;
                }
                let mut bytes = Vec::new();
                entrada.read_to_end(&mut bytes).expect("lê");
                if nome == "cifras/santo/song.cho" {
                    bytes = invalido.to_vec();
                }
                writer
                    .start_file(nome.as_str(), SimpleFileOptions::default())
                    .expect("inicia");
                writer.write_all(&bytes).expect("escreve");
            }
            writer.finish().expect("fecha");
        }
        let destino = s.0.join("novo");
        std::fs::create_dir_all(&destino).expect("novo");
        bundle_store::save_library(&destino, &Library::new()).expect("índice");
        let previa = conferir(&destino, &quebrado).expect("confere");
        assert_eq!(previa.obras_recusadas.len(), 1);
        assert_eq!(previa.obras_recusadas[0].obra, "santo");
        assert!(!previa.pode_aplicar());
    }

    #[test]
    fn evento_com_obra_ausente_do_pacote_e_da_biblioteca_e_faltante() {
        let s = Scratch::novo("faltante");
        let origem = s.biblioteca();
        biblioteca_com_duas_obras(&origem);
        evento(&origem, "culto-1");
        let pacote = s.0.join("agenda.zip");
        let mut manifesto = criar(&origem, "culto-1", &pacote).expect("cria");
        manifesto.obras.retain(|o| o.id != "hino-3");
        let sem_hino = s.0.join("sem-hino.zip");
        {
            let f = std::fs::File::open(&pacote).expect("abre");
            let mut zip = ZipArchive::new(f).expect("zip");
            let out = std::fs::File::create(&sem_hino).expect("cria");
            let mut writer = ZipWriter::new(out);
            writer
                .start_file(MANIFESTO_FILE, SimpleFileOptions::default())
                .expect("inicia");
            writer
                .write_all(serde_json::to_string(&manifesto).expect("json").as_bytes())
                .expect("escreve");
            for i in 0..zip.len() {
                let mut entrada = zip.by_index(i).expect("entrada");
                let nome = entrada.name().expect("nome").into_owned();
                if nome == MANIFESTO_FILE || nome.starts_with("cifras/hino-3/") {
                    continue;
                }
                let mut bytes = Vec::new();
                entrada.read_to_end(&mut bytes).expect("lê");
                writer
                    .start_file(nome.as_str(), SimpleFileOptions::default())
                    .expect("inicia");
                writer.write_all(&bytes).expect("escreve");
            }
            writer.finish().expect("fecha");
        }
        let destino = s.0.join("novo");
        std::fs::create_dir_all(&destino).expect("novo");
        bundle_store::save_library(&destino, &Library::new()).expect("índice");
        let previa = conferir(&destino, &sem_hino).expect("confere");
        assert_eq!(previa.obras_faltantes, vec!["hino-3"]);
        assert!(!previa.pode_aplicar());
    }

    #[test]
    fn pacote_de_backup_nao_e_aceito_como_agenda() {
        let s = Scratch::novo("outro-formato");
        let origem = s.biblioteca();
        std::fs::create_dir_all(&origem).expect("lib");
        bundle_store::save_library(&origem, &Library::new()).expect("índice");
        let backup = s.0.join("backup.zip");
        {
            let out = std::fs::File::create(&backup).expect("cria");
            let mut writer = ZipWriter::new(out);
            writer
                .start_file("manifest.json", SimpleFileOptions::default())
                .expect("inicia");
            writer.write_all(b"{}").expect("escreve");
            writer.finish().expect("fecha");
        }
        let erro = conferir(&origem, &backup).expect_err("recusa");
        assert!(erro.contains("não é um pacote de agenda"), "{erro}");
    }

    #[test]
    fn tabela_traz_tom_do_evento_cifra_gravacao_e_links() {
        let s = Scratch::novo("tabela");
        let base = s.biblioteca();
        biblioteca_com_duas_obras(&base);
        evento(&base, "culto-1");
        // Gravação local de santo (arquivo existente).
        let audio = s.0.join("santo.mp3");
        std::fs::write(&audio, b"audio").expect("audio");
        let hash = mir_engine::hash::hash_arquivo(audio.as_path()).expect("hash");
        let bundle = bundle_store::load_bundle(&base.join("santo")).expect("bundle");
        let versao = bundle
            .versao()
            .clone()
            .com_gravacao(notation_bundle::bundle::Gravacao::nova(
                hash,
                audio.to_string_lossy(),
            ));
        let com_gravacao = bundle.com_versao(versao);
        bundle_store::save_bundle(&base.join("santo"), &com_gravacao, None).expect("grava");

        let t = tabela(&base, "culto-1").expect("tabela");
        assert_eq!(t.evento_nome, "Culto da manhã");
        assert_eq!(t.linhas.len(), 2);
        let santo = &t.linhas[0];
        assert_eq!(santo.indice, 1);
        assert_eq!(santo.song_id, "santo");
        assert_eq!(santo.titulo, "Santo");
        assert_eq!(santo.tom.as_deref(), Some("D"));
        assert_eq!(santo.tom_original.as_deref(), Some("G"));
        assert_eq!(santo.versao.as_deref(), Some("versão do coral"));
        assert!(santo.tem_cifra);
        assert!(santo.tem_gravacao);
        assert_eq!(
            santo.spotify.as_deref(),
            Some("https://open.spotify.com/track/1")
        );
        let hino = &t.linhas[1];
        assert_eq!(hino.song_id, "hino-3");
        assert_eq!(hino.tom.as_deref(), Some("E"));
        assert!(!hino.tem_gravacao);
        assert!(hino.spotify.is_none());
        assert!(hino.tem_cifra);
    }

    #[test]
    fn id_do_evento_com_caminho_e_recusado() {
        let s = Scratch::novo("id");
        let base = s.biblioteca();
        std::fs::create_dir_all(&base).expect("lib");
        bundle_store::save_library(&base, &Library::new()).expect("índice");
        assert!(criar(&base, "../fora", &s.0.join("x.zip")).is_err());
        assert!(tabela(&base, "../fora").is_err());
    }

    #[test]
    fn sem_gravacao_remove_so_a_gravacao() {
        let mut versao = notation_bundle::bundle::Versao::nova()
            .com_tom("G")
            .com_gravacao(notation_bundle::bundle::Gravacao::nova("abc", "/tmp/a.mp3"));
        assert!(versao.gravacao().is_some());
        versao = versao.sem_gravacao();
        assert!(versao.gravacao().is_none());
        assert_eq!(versao.tom(), Some("G"));
    }

    #[test]
    fn pacote_leva_horarios_e_importa_em_biblioteca_nova() {
        let s = Scratch::novo("horarios");
        let origem = s.biblioteca();
        biblioteca_com_duas_obras(&origem);
        let library = bundle_store::load_library(&origem).expect("lib");
        let mut setlist = Setlist::new(SetlistId::new("culto-hora").expect("id"), "Culto com hora")
            .expect("setlist")
            .com_data("2026-12-27")
            .com_tipo("culto")
            .com_horario(Some("17:00"), Some("18:30"))
            .expect("horário válido");
        setlist
            .push_execucao(
                &library,
                Execucao::new(SongId::new("santo").expect("id")).com_tom("G"),
            )
            .expect("execução");
        let dir = origem.join("setlists");
        std::fs::create_dir_all(&dir).expect("setlists");
        bundle_store::save_setlist(&dir.join("culto-hora.json"), &setlist).expect("salva agenda");

        let pacote = s.0.join("agenda.zip");
        let manifesto = criar(&origem, "culto-hora", &pacote).expect("cria");
        assert_eq!(manifesto.evento.hora_inicio.as_deref(), Some("17:00"));
        assert_eq!(manifesto.evento.hora_fim.as_deref(), Some("18:30"));

        let destino = s.0.join("novo");
        std::fs::create_dir_all(&destino).expect("novo");
        bundle_store::save_library(&destino, &Library::new()).expect("índice vazio");
        let previa = conferir(&destino, &pacote).expect("confere");
        assert_eq!(previa.evento_hora_inicio.as_deref(), Some("17:00"));
        assert_eq!(previa.evento_hora_fim.as_deref(), Some("18:30"));
        assert!(previa.pode_aplicar(), "{previa:?}");
        aplicar(&destino, &pacote, &[]).expect("aplica");
        let library = bundle_store::load_library(&destino).expect("lib nova");
        let agenda = bundle_store::load_setlists(&destino, &library).expect("agenda");
        assert_eq!(agenda.len(), 1);
        assert_eq!(agenda[0].hora_inicio(), Some("17:00"));
        assert_eq!(agenda[0].hora_fim(), Some("18:30"));
    }

    #[test]
    fn importar_manifesto_com_horario_invalido_falha_sem_gravar() {
        let s = Scratch::novo("horario-invalido");
        let origem = s.biblioteca();
        biblioteca_com_duas_obras(&origem);
        evento(&origem, "culto-1");
        let pacote = s.0.join("agenda.zip");
        let mut manifesto = criar(&origem, "culto-1", &pacote).expect("cria");
        manifesto.evento.hora_inicio = Some("25:00".to_owned());
        let quebrado = s.0.join("invalido.zip");
        let f = std::fs::File::open(&pacote).expect("abre");
        let mut zip = ZipArchive::new(f).expect("zip");
        let out = std::fs::File::create(&quebrado).expect("cria");
        let mut writer = ZipWriter::new(out);
        writer
            .start_file(MANIFESTO_FILE, SimpleFileOptions::default())
            .expect("inicia");
        writer
            .write_all(serde_json::to_string(&manifesto).expect("json").as_bytes())
            .expect("escreve");
        for i in 0..zip.len() {
            let mut entrada = zip.by_index(i).expect("entrada");
            let nome = entrada.name().expect("nome").into_owned();
            if nome == MANIFESTO_FILE {
                continue;
            }
            let mut bytes = Vec::new();
            entrada.read_to_end(&mut bytes).expect("lê");
            writer
                .start_file(nome.as_str(), SimpleFileOptions::default())
                .expect("inicia");
            writer.write_all(&bytes).expect("escreve");
        }
        writer.finish().expect("fecha");

        let destino = s.0.join("novo");
        std::fs::create_dir_all(&destino).expect("novo");
        bundle_store::save_library(&destino, &Library::new()).expect("índice vazio");
        let erro = aplicar(&destino, &quebrado, &[]).expect_err("horário inválido recusa");
        assert!(erro.contains("horário do evento inválido"), "{erro}");
        assert!(
            bundle_store::load_library(&destino)
                .expect("lib")
                .is_empty(),
            "nada importado"
        );
    }
}
