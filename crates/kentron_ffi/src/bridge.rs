//! A superfície que o Dart enxerga (ADR-0007).
//!
//! Aqui só há Rust puro: funções e tipos. O código de cola (`frb_generated.rs`
//! e o equivalente em Dart) é gerado por `flutter_rust_bridge_codegen` a partir
//! deste módulo — não se escreve FFI à mão.

use crate::frb_generated::StreamSink;
use notation_bundle::bundle::{Execucao, Library, Setlist, SetlistId, SongId};
use notation_bundle::chord_naming::{Chord, Note};
use notation_bundle::chordpro::{ChordProParser, Song};
use notation_bundle::harmony::HarmonyEngine;
use notation_bundle::musicxml;
use notation_bundle::revisao::{Destino, NovaRevisao, Origem};

use crate::revisoes::{
    OrigemDaCifra, ResultadoDaCifra, gravar_a_cifra, obra_nova_so_com_titulo, origem_do_pedido,
    persistir,
};

// ── Áudio: a análise do motor até a tela (E-005, F1) ───────────────────────
//
// O motor (`mir_engine`) calcula; aqui só se adapta o `report::Report` ao que a
// tela desenha — **nenhuma regra é copiada**. As **abstenções** do motor são
// preservadas: quando ele não decide o compasso, `batidas` é 0 e `nome_sugerido`
// é `None`, e a tela mostra a abstenção em vez de um palpite.

/// O compasso lido: batidas, sugestão de nome e a barra — quando confiável.
#[derive(Debug, Clone, serde::Serialize, serde::Deserialize)]
pub struct CompassoResumo {
    /// Batidas por compasso. **0 = o motor não decidiu** (abstenção honesta).
    pub batidas: u32,
    /// Nome sugerido (`4/4`, `6/8`, …); `None` quando não há leitura.
    pub nome_sugerido: Option<String>,
    /// Duração da barra, em segundos (0 = indeterminado).
    pub compasso_s: f32,
    /// Segundo em que cai o tempo 1 do primeiro compasso **com música** (0 = não
    /// medido). A prévia do compasso começa aqui para o acento cair no tempo 1.
    #[serde(default)]
    pub inicio_s: f32,
    /// O tempo 1 veio do rastreador de batidas (ADR-0075): a revisão da cifra
    /// não o muda. Vazio numa análise do DSP ou salva antes do campo.
    #[serde(default)]
    pub tempo_um_ouvido: Option<bool>,
    /// O instante de cada batida a partir do tempo 1, para a cifra revista
    /// acompanhar o andamento da gravação.
    #[serde(default)]
    pub tempos_s: Option<Vec<f32>>,
    /// `true` só quando o motor decidiu, a margem sustenta e o nível concorda
    /// (`Compasso::grade_confiavel`) — a tela só traça a grade quando confiável.
    pub confiavel: bool,
    /// Aviso de nível (a barra pode estar na oitava/composto), quando houver.
    pub aviso_de_nivel: Option<String>,
    /// A **outra** barra que empata (o dobro ou o triplo de `batidas`), quando o
    /// nível métrico é ambíguo. A tela diz "2 ou 4" em vez de "sem leitura".
    pub nivel_ambiguo_batidas: Option<u32>,
    /// As leituras **consistentes com a barra medida** (`Leitura::alternativas`),
    /// como `3/4` e `6/8`: o motor não escolhe entre elas, o músico sim. Vazio
    /// quando a barra só comporta uma leitura. `serde(default)`: uma análise
    /// salva antes deste campo continua abrindo, com a lista vazia.
    #[serde(default)]
    pub alternativas: Vec<String>,
    /// Distância da leitura vencedora para a segunda (`Compasso::margem`): baixa
    /// é decisão frágil. É o número que o `confiavel` (booleano) esconde, e o que
    /// o registro local das escolhas do músico precisa para calibrar a confiança.
    /// `serde(default)`: análise salva antes do campo abre com 0.
    #[serde(default)]
    pub margem: f32,
    /// Acento médio no tempo 1 menos o dos outros tempos (`Compasso::confianca`).
    #[serde(default)]
    pub confianca: f32,
    /// `|A(T/2) - A(T/3)|` (`Compasso::margem_dobra`): o quanto a dobra decide
    /// entre `3/4` e `6/8`. Margem fina é abstenção disfarçada.
    #[serde(default)]
    pub margem_dobra: f32,
}

/// Um trecho sem acorde por abstenção do motor (solo/breakdown sem suporte
/// harmônico no grave), com o relógio preservado (ADR-0042).
#[derive(Debug, Clone, serde::Serialize, serde::Deserialize)]
pub struct AbstencaoResumo {
    pub inicio_s: f32,
    pub fim_s: f32,
    pub motivo: String,
}

/// A **grade rítmica expressiva** (ADR-0042) no formato da tela: BPM local,
/// faixa de período, compasso/tatum e confiança. `None` quando nem percussão
/// nem harmonia sustentaram um pulso (a tela não mostra grade inventada).
#[derive(Debug, Clone, serde::Serialize, serde::Deserialize)]
pub struct GradeRitmicaResumo {
    /// `mix+percussao`, `stem+percussao` ou `harmonia_fallback`.
    pub fonte: String,
    pub bpm_mediano: f32,
    pub periodo_min_s: f32,
    pub periodo_max_s: f32,
    pub batidas_por_compasso: u8,
    pub fase_compasso: u8,
    pub tatum_divisor: u8,
    pub confianca: f32,
    /// `true` quando o compasso venceu por margem ≥ `MARGEM_MINIMA`: o mesmo
    /// critério para a tela não anunciar "grade fraca" sempre.
    pub confiavel: bool,
    pub batidas: u32,
    pub compassos: usize,
}

/// O centro tonal por perfil (ADR-0014), com a segunda opção e a fragilidade.
#[derive(Debug, Clone, serde::Serialize, serde::Deserialize)]
pub struct TonalidadeResumo {
    /// O tom lido (`Tonalidade::rotulo()`); `—` quando não há evidência.
    pub nome: String,
    /// A segunda opção da leitura, quando existe.
    pub segunda_nome: Option<String>,
    pub correlacao: f32,
    pub margem: f32,
    /// `true` quando a margem é baixa (< 0,10): decisão frágil, dita como tal.
    pub fragil: bool,
}

/// Um trecho de acorde e a evidência da terça.
#[derive(Debug, Clone, serde::Serialize, serde::Deserialize)]
pub struct TrechoAcorde {
    pub inicio_s: f32,
    pub fim_s: f32,
    pub acorde: String,
    pub confianca: f32,
    /// `template` · `croma` · `melodia` · `ausente` — de onde veio a terça.
    pub origem_terca: String,
    /// O grau no tom (0 = tônica), quando o tom foi estimado.
    #[serde(default)]
    pub grau: Option<u8>,
    /// `true` quando o acorde é diatônico ao tom; `false` = empréstimo/secundária.
    #[serde(default)]
    pub diatonico: Option<bool>,
    /// O nome **avançado**, com as extensões detectadas — o que o simplificado
    /// pode ter reduzido (ADR-0030). Igual a `acorde` quando não há extensão.
    #[serde(default)]
    pub acorde_avancado: String,
    /// As extensões (6ª/7ª/9ª/11ª) com a evidência de sustentação.
    #[serde(default)]
    pub extensoes: Vec<ExtensaoResumo>,
    /// `true` para **micro-acorde** (curto e envolvido pelo mesmo acorde): o
    /// avançado o mostra em outra cor, o simplificado o absorve.
    #[serde(default)]
    pub micro: bool,
    /// Posição do início no compasso expressivo, em batidas (0 = tempo 1;
    /// 2,5 = `3&`). `None` quando não há grade.
    #[serde(default)]
    pub posicao_compasso: Option<f32>,
    /// Offset expressivo do início em fração de tatum (negativo = push;
    /// positivo = laid-back), preservado sem quantizar.
    #[serde(default)]
    pub deslocamento_tatum: Option<f32>,
}

/// Uma extensão do acorde com a evidência (espelho de `chords::Extensao`).
#[derive(Debug, Clone, serde::Serialize, serde::Deserialize)]
pub struct ExtensaoResumo {
    /// Classe de altura (0–11).
    pub classe: u8,
    /// O grau que o músico lê: 6, 7, 9 ou 11.
    pub grau: u8,
    /// Fração dos quadros do trecho em que a nota sustentou.
    pub sustentacao: f32,
    /// `true` quando é a nota do baixo — a barra do acorde.
    pub no_baixo: bool,
    /// `true` quando sobrevive ao modo simplificado.
    pub sobrevive: bool,
}

/// Uma seção da estrutura (`rotulo` é repetição; `papel` é inferência).
#[derive(Debug, Clone, serde::Serialize, serde::Deserialize)]
pub struct SecaoAnalise {
    pub inicio_s: f32,
    pub fim_s: f32,
    pub rotulo: String,
    pub papel: String,
    pub energia_relativa: f32,
}

/// A dinâmica global (EBU R128).
#[derive(Debug, Clone, serde::Serialize, serde::Deserialize)]
pub struct DynamicsResumo {
    pub lufs: f32,
    pub lra_lu: f32,
    pub pico_dbfs: f32,
    /// Pico verdadeiro estimado (4×), em dBTP. `None` em análise salva antes
    /// deste campo; o app não deve converter ausência em 0 dBTP.
    #[serde(default)]
    pub pico_verdadeiro_dbfs: Option<f32>,
}

/// Um trecho do **baixo** lido pelo motor (F3.4): a nota que sustenta o trecho.
#[derive(Debug, Clone, serde::Serialize, serde::Deserialize)]
pub struct BaixoTrecho {
    pub inicio_s: f32,
    pub fim_s: f32,
    /// Nota MIDI (`28` = E1).
    pub midi: u8,
    /// Nome com oitava, como o músico lê (`E2`).
    pub nota: String,
    /// Fração dos quadros do trecho que sustentam esta nota.
    pub confianca: f32,
    /// A cifra com a barra quando o baixo é terça, quinta ou sétima (`C/E`).
    /// `None` quando a barra não informaria nada.
    pub cifra: Option<String>,
}

/// A **textura** de um trecho (fração percussiva do HPSS e o rótulo G/A/S).
///
/// Validada contra os rótulos do dono em 2026-12-04 (Spearman 0,95, n=14): a
/// fração percussiva é um **eixo**, não uma classe — uma peça tem golpes e
/// sustentação ao mesmo tempo, e uma que começa sustentada pode terminar golpeada.
#[derive(Debug, Clone, serde::Serialize, serde::Deserialize)]
pub struct TexturaTrechoResumo {
    pub inicio_s: f32,
    pub fim_s: f32,
    /// Fração da energia que está na componente percussiva (0 a 1).
    pub percussiva: f32,
    /// `G` (golpeada) · `A` (articulada) · `S` (sustentada).
    pub rotulo: String,
}

/// Uma nota da **linha do baixo** (a corrida por quadro, não o trecho de acorde).
///
/// É a leitura que o músico quer do baixo: o que ele toca e por quanto tempo,
/// com a confiança de que aquilo é nota e não ruído/golpe.
#[derive(Debug, Clone, serde::Serialize, serde::Deserialize)]
pub struct NotaLinhaBaixo {
    pub inicio_s: f32,
    pub fim_s: f32,
    /// Nota MIDI (`28` = E1).
    pub midi: u8,
    /// Nome com oitava (`E2`).
    pub nota: String,
    /// HNR mediano do trecho: a confiança de que é nota, não ruído.
    pub confianca: f32,
    /// Energia no fim da nota / pico (quanto ela sustentou).
    pub sustentacao: f32,
}

/// Um tom estimado, no formato que a tela lê (espelho de
/// `mir_engine::ciclo::Estimativa` — o FRB só enxerga o crate da ponte).
#[derive(Debug, Clone, serde::Serialize, serde::Deserialize)]
pub struct EstimativaResumo {
    pub tonica: u8,
    pub menor: bool,
    pub nome: String,
    pub forca: f32,
    pub margem: f32,
    /// A mediante confirmou o modo (`true` = menor); `None` = ausente.
    pub mediante: Option<bool>,
}

impl From<&mir_engine::ciclo::Estimativa> for EstimativaResumo {
    fn from(e: &mir_engine::ciclo::Estimativa) -> Self {
        Self {
            tonica: e.tonica as u8,
            menor: e.menor,
            nome: e.nome.clone(),
            forca: e.forca,
            margem: e.margem,
            mediante: e.mediante,
        }
    }
}

/// Um candidato do confronto tônica × quinta × quarta.
#[derive(Debug, Clone, serde::Serialize, serde::Deserialize)]
pub struct CandidatoResumo {
    pub nome: String,
    pub forca: f32,
}

/// O confronto tônica × quinta × quarta, no formato da tela.
#[derive(Debug, Clone, serde::Serialize, serde::Deserialize)]
pub struct ConfrontoResumo {
    pub candidatos: Vec<CandidatoResumo>,
    /// `true` quando a diferença entre o 1º e o 2º é pequena.
    pub ambiguo: bool,
}

/// O que a tela de importação mostra depois de analisar um arquivo.
#[derive(Debug, Clone, serde::Serialize, serde::Deserialize)]
pub struct ResumoAnalise {
    pub duracao_s: f32,
    pub taxa: u32,
    /// Desvio de afinação global, em cents (0 = A440); corrigido no croma.
    pub afinacao_cents: f32,
    pub bpm: f32,
    /// O andamento que o músico escolheu contando o dobro ou a metade do medido
    /// (ADR-0075); a cifra e a partitura seguem a escolha.
    #[serde(default)]
    pub andamento_escolhido: Option<f32>,
    pub compasso: CompassoResumo,
    pub tonalidade: TonalidadeResumo,
    /// Tom pela **presença** de I/IV/V (ciclo de quintas). Medido: 0,744 de
    /// MIREX contra 0,633 do perfil — é o que a cifra usa. `default` preserva as
    /// análises salvas antes do campo.
    #[serde(default)]
    pub ciclo: Option<EstimativaResumo>,
    /// Tom pela **cadência** (padrão em graus, peso na chegada).
    #[serde(default)]
    pub cadencia: Option<EstimativaResumo>,
    /// O tom **fundido** (ciclo × cadência, desempate pela margem relativa) — o
    /// que o modo simplificado usa.
    #[serde(default)]
    pub fundida: Option<EstimativaResumo>,
    /// `true` quando ciclo e cadência concordam; sem consenso, a tela marca
    /// **ambíguo** em vez de afirmar.
    #[serde(default)]
    pub consenso: bool,
    /// Fração do tempo de acorde **com terça** — o teto do que os acordes podem
    /// decidir. Baixa = a ambiguidade é do dado.
    #[serde(default)]
    pub terca_cobertura: f32,
    /// O confronto tônica × quinta × quarta, quando houve discordância.
    #[serde(default)]
    pub confronto: Option<ConfrontoResumo>,
    /// A grade rítmica expressiva do perfil popular (ADR-0042). `None` em
    /// análise antiga/`default` preserva o histórico salvo.
    #[serde(default)]
    pub grade_ritmica: Option<GradeRitmicaResumo>,
    /// Trechos sem acorde por abstenção (solo/breakdown), com relógio. `default`
    /// preserva análises salvas antes do campo.
    #[serde(default)]
    pub abstencoes: Vec<AbstencaoResumo>,
    pub acordes: Vec<TrechoAcorde>,
    pub secoes: Vec<SecaoAnalise>,
    pub dynamics: DynamicsResumo,
    /// O **baixo** por trecho (clave de fá na tela, F3.4). Análises salvas antes
    /// deste campo existir voltam com a lista vazia — `default` preserva o
    /// histórico em vez de invalidá-lo.
    #[serde(default)]
    pub baixo: Vec<BaixoTrecho>,
    /// A **linha do baixo** por nota (não por trecho de acorde): o que o
    /// baixista toca, com o tempo de cada nota. `default` preserva as análises
    /// salvas antes do campo.
    #[serde(default)]
    pub linha_baixo: Vec<NotaLinhaBaixo>,
    /// A **textura por trecho** (fração percussiva + rótulo G/A/S). `default`
    /// preserva as análises salvas antes do campo.
    #[serde(default)]
    pub textura: Vec<TexturaTrechoResumo>,
    /// Qual núcleo respondeu, no formato `mir_engine <versão>`.
    pub motor: String,
    /// **sha256 do arquivo analisado** — o que liga a análise à entrada (F1.3).
    /// Se o áudio mudar, o hash muda e a análise salva é **invalidada**.
    pub hash_entrada: String,
    /// As **tags** do arquivo (`title`, `artist`, `album`, `date`), quando o
    /// decodificador as leu. É o que permite nomear a obra como "Artista, Música
    /// (Álbum, Ano)" em vez de usar o nome do arquivo. Análises salvas antes deste
    /// campo voltam com o mapa vazio — `default` preserva o histórico.
    #[serde(default)]
    pub metadados: std::collections::HashMap<String, String>,
}

/// Analisa um arquivo de áudio do usuário e devolve o resumo musical.
///
/// É a análise inteira do motor (`mir_engine::analyze`) exposta à tela: o
/// arquivo é aberto por **caminho** (ADR-0016 — sem `ffmpeg`) e a resposta é o
/// relatório adaptado. O motor **abstém** onde não tem evidência, e a abstenção
/// viaja no resumo (ver [`CompassoResumo`]).
///
/// # Errors
///
/// Arquivo inexistente, formato fora da matriz do Symphonia e análise que falhe
/// devolvem mensagem legível — o Dart recebe exceção, nunca um resumo parcial.
pub fn analisar_audio(caminho: String) -> Result<ResumoAnalise, String> {
    analisar_audio_com_grafia(caminho, "bemois".to_owned())
}

/// As opções da análise, com a **grafia das notas fora da escala** escolhida pelo
/// usuário (`bemois` ou `sustenidos`). Dentro da escala a armadura manda.
/// O peso do rastreador de batidas, entregue pelo app ao abrir (ADR-0075).
static RASTREADOR: std::sync::OnceLock<mir_engine::batidas::PesoDeBatidas> =
    std::sync::OnceLock::new();

/// Recebe o peso que vai empacotado no app. Sem ele, o andamento e o compasso
/// saem só do DSP.
///
/// # Errors
///
/// Quando o peso não é o aprovado.
pub fn carregar_rastreador_de_batidas(peso: Vec<u8>) -> Result<(), String> {
    let peso = mir_engine::batidas::PesoDeBatidas::novo(peso)?;
    // Chamada repetida entrega o mesmo peso: vale o primeiro.
    let _ = RASTREADOR.set(peso);
    Ok(())
}

fn opts_com_grafia(acidentes: &str) -> mir_engine::Opts {
    let mut opts = mir_engine::Opts {
        batidas: RASTREADOR.get().cloned(),
        ..mir_engine::Opts::default()
    };
    if acidentes.eq_ignore_ascii_case("sustenidos") {
        opts.acidentes = mir_engine::chords::Acidentes::Sustenidos;
    }
    opts
}

/// Como [`analisar_audio`], com a preferência de acidentes do usuário.
///
/// # Errors
///
/// As mesmas de [`analisar_audio`].
pub fn analisar_audio_com_grafia(
    caminho: String,
    acidentes: String,
) -> Result<ResumoAnalise, String> {
    let caminho = caminho.trim();
    let path = std::path::Path::new(caminho);
    if !path.is_file() {
        return Err(format!("arquivo não encontrado: {caminho}"));
    }
    let hash = hash_do_arquivo(caminho)?;
    let audio = mir_engine::decode::abrir(path)?;
    let relatorio = mir_engine::analyze(&audio, &opts_com_grafia(&acidentes));
    Ok(resumo_de_analise(&relatorio, hash, audio.metadados))
}

/// A etapa da análise, para a barra de progresso da tela.
#[derive(Debug, Clone, Copy)]
pub enum EtapaAnalise {
    /// Lendo e decodificando o arquivo (Symphonia, sem `ffmpeg`).
    Decodificar,
    /// Analisando: tempo, compasso, tom, acordes, estrutura e dinâmica.
    Analisar,
    /// Terminou — com `resumo` ou com `erro` (ver [`ProgressoAnalise`]).
    Concluida,
}

/// Um evento da análise por streaming: progresso e o desfecho.
///
/// O **último** evento traz `etapa = Concluida` e, em `resumo`/`erro`, o
/// resultado ou o motivo da falha. A tela desenha a barra com `fracao` e, ao
/// fim, os números — ou a abstenção, quando o motor não decide.
#[derive(Debug, Clone)]
pub struct ProgressoAnalise {
    pub etapa: EtapaAnalise,
    pub fracao: f32,
    /// Preenchido só no evento final de sucesso.
    pub resumo: Option<ResumoAnalise>,
    /// Preenchido só no evento final de falha.
    pub erro: Option<String>,
}

/// A etapa real da separação de stems, para a tela explicar o 0% inicial.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum EtapaSeparacao {
    /// Conferindo pesos/entrada e preparando o trabalho.
    Preparando,
    /// Abrindo/decodificando o áudio.
    Decodificando,
    /// Reamostrando a entrada para 44,1 kHz (quando a taxa difere).
    Reamostrando,
    /// Carregando/compilando o modelo ONNX.
    CarregandoModelo,
    /// Inferência dos chunks; `fracao` é `chunks concluídos / total`.
    Separando,
    /// Evento final (sucesso com `stems` ou falha com `erro`).
    Concluida,
}

/// Um evento da separação de stems por streaming.
///
/// `fracao` é o progresso **real** por chunk concluído (`0.0` a `1.0`); nas
/// etapas de preparação ela é 0 e a tela mostra a barra indeterminada com o
/// nome da etapa. O último evento traz `stems` (sucesso) ou `erro` (falha).
#[derive(Debug, Clone)]
pub struct ProgressoStems {
    pub fracao: f32,
    pub etapa: EtapaSeparacao,
    /// Preenchido só no evento final de sucesso (inclusive cache hit).
    pub stems: Option<Stems>,
    /// Preenchido só no evento final de falha.
    pub erro: Option<String>,
}

/// Como [`analisar_audio`], mas **emite o progresso** por um `Stream` do Dart.
///
/// A análise é longa e a tela do brief pede as etapas; este é o primeiro uso de
/// `stream` desta ponte (E-005 F1.1b). O último evento carrega o resultado —
/// a tela não precisa de uma segunda chamada. Fechar o stream no Dart não
/// interrompe a análise: o aviso se perde, o trabalho termina.
pub fn analisar_audio_com_progresso(caminho: String, sink: StreamSink<ProgressoAnalise>) {
    analisar_audio_com_progresso_com_grafia(caminho, "bemois".to_owned(), sink);
}

/// Como [`analisar_audio_com_progresso`], com a preferência de acidentes.
pub fn analisar_audio_com_progresso_com_grafia(
    caminho: String,
    acidentes: String,
    sink: StreamSink<ProgressoAnalise>,
) {
    let emitir =
        |etapa: EtapaAnalise, fracao: f32, resumo: Option<ResumoAnalise>, erro: Option<String>| {
            // Se o Dart fechou o stream, a análise segue; só o aviso se perde.
            let _ = sink.add(ProgressoAnalise {
                etapa,
                fracao,
                resumo,
                erro,
            });
        };

    emitir(EtapaAnalise::Decodificar, 0.1, None, None);
    let caminho = caminho.trim();
    let path = std::path::Path::new(caminho);
    if !path.is_file() {
        emitir(
            EtapaAnalise::Concluida,
            1.0,
            None,
            Some(format!("arquivo não encontrado: {caminho}")),
        );
        return;
    }
    let audio = match mir_engine::decode::abrir(path) {
        Ok(audio) => audio,
        Err(erro) => {
            emitir(EtapaAnalise::Concluida, 1.0, None, Some(erro));
            return;
        }
    };
    let hash = match hash_do_arquivo(caminho) {
        Ok(hash) => hash,
        Err(erro) => {
            emitir(EtapaAnalise::Concluida, 1.0, None, Some(erro));
            return;
        }
    };
    emitir(EtapaAnalise::Analisar, 0.4, None, None);
    let relatorio = mir_engine::analyze(&audio, &opts_com_grafia(&acidentes));
    emitir(
        EtapaAnalise::Concluida,
        1.0,
        Some(resumo_de_analise(&relatorio, hash, audio.metadados)),
        None,
    );
}

/// **sha256** do conteúdo do arquivo, em hex — a identidade da entrada (F1.3).
///
/// Lê em blocos, em vez de carregar o arquivo inteiro: a mesma função identifica
/// a gravação (dezenas de MB) **e** os pesos do separador (130 MB) no aparelho,
/// onde o pico de memória importa.
///
/// # Errors
///
/// Devolve erro quando o arquivo não pode ser aberto ou lido.
pub(crate) fn hash_do_arquivo(caminho: &str) -> Result<String, String> {
    // Uma implementação só, no motor: a ponte não mantém uma segunda cópia do
    // sha256 (antes ela lia o arquivo inteiro; o motor lê em blocos).
    mir_engine::hash::hash_arquivo(std::path::Path::new(caminho))
}

/// `Artista, Música (Álbum, Ano)` — o título que as **listas** mostram.
///
/// Decisão do dono (2026-12-02): o nome do arquivo não manda no título; o que
/// identifica a obra é artista + música (+ álbum e ano quando existem). A
/// composição fica **num lugar só** — a lista, a agenda e o diálogo de edição não
/// remontam a string cada um do seu jeito.
fn compor_titulo(
    artista: Option<&str>,
    titulo: &str,
    album: Option<&str>,
    ano: Option<&str>,
) -> String {
    let titulo = caixa_de_titulo(titulo.trim());
    let artista = artista
        .map(|a| caixa_de_titulo(a.trim()))
        .filter(|a| !a.is_empty());
    let album = album
        .map(|a| caixa_de_titulo(a.trim()))
        .filter(|a| !a.is_empty());
    let cauda: Vec<&str> = [
        album.as_deref(),
        ano.map(str::trim).filter(|a| !a.is_empty()),
    ]
    .into_iter()
    .flatten()
    .collect();
    let inicio = match artista {
        Some(artista) => format!("{artista}, {titulo}"),
        None => titulo,
    };
    if cauda.is_empty() {
        inicio
    } else {
        format!("{inicio} ({})", cauda.join(", "))
    }
}

/// Conectores que ficam em **minúscula** no meio do título (padrão brasileiro,
/// decisão do dono em 2026-12-02). A primeira palavra é sempre capitalizada.
const CONECTORES: [&str; 16] = [
    "a", "o", "as", "os", "de", "da", "do", "das", "dos", "e", "em", "no", "na", "para", "com",
    "por",
];

/// Caixa de título no padrão brasileiro: primeira letra de cada palavra em
/// maiúscula, o resto em minúscula — **exceto os conectores** (`de`, `para`, `e`
/// …), que ficam em minúscula no meio do título: "Extraordinário Amor de Deus",
/// "Um Lugar para 2". Mantém símbolos iniciais (`(cd` → `(Cd`).
fn caixa_de_titulo(texto: &str) -> String {
    texto
        .split(' ')
        .enumerate()
        .map(|(indice, palavra)| {
            let minuscula = palavra.to_lowercase();
            // A parte alfabética decide se é conector (a palavra pode vir com
            // pontuação/símbolo na frente).
            let nucleo: String = minuscula.chars().filter(|c| c.is_alphabetic()).collect();
            if indice > 0 && CONECTORES.contains(&nucleo.as_str()) {
                return minuscula;
            }
            match minuscula.char_indices().find(|(_, c)| c.is_alphabetic()) {
                Some((i, c)) => {
                    let mut saida = String::with_capacity(minuscula.len());
                    saida.push_str(&minuscula[..i]);
                    saida.extend(c.to_uppercase());
                    saida.push_str(&minuscula[i + c.len_utf8()..]);
                    saida
                }
                None => minuscula,
            }
        })
        .collect::<Vec<_>>()
        .join(" ")
}

/// O título de exibição a partir dos metadados da obra.
fn titulo_de_exibicao(song: &Song) -> String {
    let artista = song
        .metadata
        .get("artist")
        .or_else(|| song.metadata.get("album_artist"));
    let album = song.metadata.get("album");
    let ano: Option<&str> = song
        .metadata
        .get("date")
        .and_then(|data| data.trim().get(..4))
        .filter(|ano| ano.chars().all(|c| c.is_ascii_digit()));
    let titulo = song.metadata.get("title").map_or("", String::as_str);
    compor_titulo(
        artista.map(String::as_str),
        titulo,
        album.map(String::as_str),
        ano,
    )
}

/// Adapta o relatório do motor ao que a tela desenha — sem regra nova.
fn resumo_de_analise(
    relatorio: &mir_engine::report::Report,
    hash_entrada: String,
    metadados: std::collections::HashMap<String, String>,
) -> ResumoAnalise {
    let compasso = &relatorio.compasso;
    let tonalidade = &relatorio.tonalidade;
    ResumoAnalise {
        duracao_s: relatorio.audio.duracao_s,
        taxa: relatorio.audio.taxa,
        afinacao_cents: relatorio.audio.afinacao_cents,
        bpm: relatorio.tempo.bpm,
        andamento_escolhido: None,
        compasso: CompassoResumo {
            batidas: u32::from(compasso.leitura.batidas),
            nome_sugerido: compasso.leitura.nome.clone(),
            compasso_s: compasso.compasso_s,
            inicio_s: compasso.inicio_s,
            tempo_um_ouvido: compasso.concordancia.map(|_| compasso.tempo_um_ouvido()),
            tempos_s: (!compasso.tempos_s.is_empty()).then(|| compasso.tempos_s.clone()),
            confiavel: compasso.grade_confiavel(),
            aviso_de_nivel: compasso.aviso_de_nivel.clone(),
            nivel_ambiguo_batidas: compasso.nivel_ambiguo_batidas.map(u32::from),
            alternativas: compasso.leitura.alternativas.clone(),
            margem: compasso.margem,
            confianca: compasso.confianca,
            margem_dobra: compasso.margem_dobra,
        },
        tonalidade: TonalidadeResumo {
            nome: tonalidade.rotulo().to_owned(),
            segunda_nome: tonalidade.segunda_nome.clone(),
            correlacao: tonalidade.correlacao,
            margem: tonalidade.margem,
            fragil: tonalidade.margem < 0.10,
        },
        ciclo: relatorio.ciclo.as_ref().map(EstimativaResumo::from),
        cadencia: relatorio.cadencia.as_ref().map(EstimativaResumo::from),
        fundida: relatorio.fundida.as_ref().map(EstimativaResumo::from),
        consenso: relatorio.consenso,
        terca_cobertura: relatorio.terca_cobertura,
        confronto: relatorio.confronto.as_ref().map(|c| ConfrontoResumo {
            candidatos: c
                .candidatos
                .iter()
                .map(|e| CandidatoResumo {
                    nome: e.nome.clone(),
                    forca: e.forca,
                })
                .collect(),
            ambiguo: c.ambiguo,
        }),
        grade_ritmica: relatorio
            .grade_ritmica
            .as_ref()
            .map(|g| GradeRitmicaResumo {
                fonte: g.fonte.clone(),
                bpm_mediano: g.bpm_mediano,
                periodo_min_s: g.periodo_min_s,
                periodo_max_s: g.periodo_max_s,
                batidas_por_compasso: g.batidas_por_compasso,
                fase_compasso: g.fase_compasso,
                tatum_divisor: g.tatum_divisor,
                confianca: g.confianca,
                confiavel: g.confiavel(),
                batidas: g.batidas_s.len() as u32,
                compassos: g.compassos_estimados,
            }),
        abstencoes: relatorio
            .abstencoes
            .iter()
            .map(|a| AbstencaoResumo {
                inicio_s: a.inicio_s,
                fim_s: a.fim_s,
                motivo: a.motivo.clone(),
            })
            .collect(),
        acordes: relatorio
            .chords
            .iter()
            .map(|trecho| TrechoAcorde {
                inicio_s: trecho.inicio_s,
                fim_s: trecho.fim_s,
                acorde: trecho.acorde.clone(),
                confianca: trecho.confianca,
                origem_terca: origem_da_terca(trecho.origem_terca).to_owned(),
                grau: trecho.grau,
                diatonico: trecho.diatonico,
                acorde_avancado: trecho.acorde_avancado.clone(),
                extensoes: trecho
                    .extensoes
                    .iter()
                    .map(|extensao| ExtensaoResumo {
                        classe: extensao.classe as u8,
                        grau: extensao.grau,
                        sustentacao: extensao.sustentacao,
                        no_baixo: extensao.no_baixo,
                        sobrevive: extensao.sobrevive,
                    })
                    .collect(),
                micro: trecho.micro,
                posicao_compasso: trecho.posicao_compasso,
                deslocamento_tatum: trecho.deslocamento_tatum,
            })
            .collect(),
        secoes: relatorio
            .sections
            .iter()
            .map(|secao| SecaoAnalise {
                inicio_s: secao.inicio_s,
                fim_s: secao.fim_s,
                rotulo: secao.rotulo.clone(),
                papel: secao.papel.clone(),
                energia_relativa: secao.energia_relativa,
            })
            .collect(),
        dynamics: DynamicsResumo {
            lufs: relatorio.dynamics.lufs_integrado as f32,
            lra_lu: relatorio.dynamics.lra_lu as f32,
            pico_dbfs: relatorio.dynamics.pico_amostra_dbfs as f32,
            pico_verdadeiro_dbfs: Some(relatorio.dynamics.pico_verdadeiro_dbfs as f32),
        },
        textura: relatorio
            .textura
            .iter()
            .map(|trecho| TexturaTrechoResumo {
                inicio_s: trecho.inicio_s,
                fim_s: trecho.fim_s,
                percussiva: trecho.percussiva,
                rotulo: trecho.rotulo.clone(),
            })
            .collect(),
        linha_baixo: relatorio
            .linha_baixo
            .iter()
            .map(|nota| NotaLinhaBaixo {
                inicio_s: nota.inicio_s,
                fim_s: nota.fim_s,
                midi: nota.midi,
                nota: nota.nota.clone(),
                confianca: nota.confianca,
                sustentacao: nota.sustentacao,
            })
            .collect(),
        baixo: relatorio
            .baixo
            .iter()
            .map(|trecho| BaixoTrecho {
                inicio_s: trecho.inicio_s,
                fim_s: trecho.fim_s,
                midi: trecho.midi,
                nota: trecho.nota.clone(),
                confianca: trecho.confianca,
                cifra: trecho.cifra.clone(),
            })
            .collect(),
        // A versão vem da própria crate; `kentron_ffi` e `mir_engine` compartilham
        // a versão do workspace, então o rótulo é fiel ao motor que respondeu.
        motor: format!("mir_engine {}", env!("CARGO_PKG_VERSION")),
        hash_entrada,
        metadados,
    }
}

/// O nome estável da origem da terça, para a tela não depender do enum do motor.
fn origem_da_terca(origem: mir_engine::chords::OrigemDaTerca) -> &'static str {
    use mir_engine::chords::OrigemDaTerca as O;
    match origem {
        O::Template => "template",
        O::Croma => "croma",
        O::Melodia => "melodia",
        O::Ausente => "ausente",
    }
}

/// O resumo de uma cifra: o que a tela precisa para listar e abrir a música.
#[derive(Debug, Clone)]
pub struct SongSummary {
    /// Identificador da obra na biblioteca. **Vazio** quando o resumo não vem de
    /// um bundle ([`parse_song`], [`parse_musicxml`]): aí não há id a declarar.
    /// A tela que monta a agenda o usa para gravar a execução — adivinhar o id
    /// pelo título erraria toda obra cujo id não é o slug do título.
    pub id: String,
    /// Título vindo de `{title: ...}`; vazio quando a cifra não declara um.
    pub title: String,
    /// Tom original (`{key: ...}`), quando declarado.
    pub key: Option<String>,
    /// Artista (`{artist: ...}`), quando declarado.
    pub artist: Option<String>,
    /// Compasso (`{time: ...}`), quando declarado.
    pub time: Option<String>,
    /// Quantidade de seções (estrofes, refrões, pontes).
    pub sections: u32,
    /// Acordes distintos, na ordem em que aparecem na cifra.
    pub chords: Vec<String>,
    /// O agrupador da composição (ADR-0025), quando a versão o declara — a
    /// biblioteca agrupa por ele. `None` = a própria obra é o agrupador.
    pub obra: Option<String>,
    /// O intérprete da versão, quando declarado (pode diferir do autor).
    pub interprete: Option<String>,
    /// Se a **versão** já tem uma gravação anexada — é o badge "tem áudio".
    pub tem_gravacao: bool,
    /// O **título cru da música** (`{title:}`), sem artista/álbum: é a coluna
    /// "Título da obra" da tabela. [`Self::title`] continua sendo o **composto**
    /// de exibição (`Artista, Música (Álbum, Ano)`) para as telas de uma linha.
    pub titulo: String,
    /// O álbum/coletânea da versão (`{album:}`).
    pub album: Option<String>,
    /// A faixa no álbum (`{track:}`), quando declarada.
    pub faixa: Option<u16>,
    /// O ano da gravação (`{date:}`), quando declarado.
    pub ano: Option<u16>,
    /// O andamento lido/declarado (`{tempo:}`), em BPM.
    pub bpm: Option<f32>,
    /// A **tonalidade preferida** do músico (`{preferred_key:}`), quando ele
    /// escolheu uma diferente da original.
    pub tom_preferido: Option<String>,
    /// O estado declarado da cifra (`{cifra_estado: ...}`), quando houver.
    /// `Some("em_revisao")` = o músico avançou sem confirmar a cifra; a
    /// biblioteca e a banda mostram "Cifra em revisão". `None` = sem marca.
    pub cifra_estado: Option<String>,
    /// O idioma oficial da letra (`{language: ...}` ou `{lang: ...}`), quando
    /// declarado (E-006 F4.2). Ausente = não declarado, nunca presumido.
    pub language: Option<String>,
    /// Qual núcleo respondeu, no formato `notation_bundle <versão>`: a tela usa
    /// isto para provar que a resposta atravessou a ponte.
    pub core: String,
}

/// Lê uma cifra ChordPro e devolve o resumo que a interface usa.
///
/// # Errors
///
/// Recusa texto vazio (cifra vazia não é cifra) e propaga o que o parser
/// devolver — o Dart recebe exceção, nunca um resultado parcial.
pub fn parse_song(input: String) -> Result<SongSummary, String> {
    if input.trim().is_empty() {
        return Err("cifra vazia: nada para ler".to_owned());
    }
    let song = ChordProParser::parse(&input)?;
    Ok(summary(&song))
}

/// Onde um acorde cai sobre a letra: a coluna e o acorde.
#[derive(Debug, Clone)]
pub struct ChordMark {
    /// Coluna da letra onde o acorde começa (0 = primeiro caractere).
    pub position: u32,
    /// O acorde em notação Common, como está escrito na cifra.
    pub chord: String,
    /// A articulação anotada no acorde — `^` (push), `>` (acento) e `<>`
    /// (let ring) —, quando existe: `"push"`, `"acento"` ou `"let_ring"`.
    pub articulacao: Option<String>,
}

/// Uma linha da cifra: a letra e os acordes sobre ela.
#[derive(Debug, Clone)]
pub struct SongLine {
    /// A letra, sem os acordes.
    pub text: String,
    /// Os acordes e suas colunas, na ordem em que aparecem.
    pub chords: Vec<ChordMark>,
}

/// Uma seção da cifra: estrofe, refrão, ponte.
#[derive(Debug, Clone)]
pub struct SongSection {
    /// O nome dado entre colchetes (`[Verse]`), quando existe.
    pub name: Option<String>,
    /// As linhas da seção.
    pub lines: Vec<SongLine>,
}

/// A cifra inteira, pronta para o Modo Palco desenhar.
#[derive(Debug, Clone)]
pub struct SongDetail {
    /// Título vindo de `{title: ...}`.
    pub title: String,
    /// Tom corrente; muda quando a cifra é transposta.
    pub key: Option<String>,
    /// Artista, quando declarado.
    pub artist: Option<String>,
    /// Compasso (`{time: ...}`), quando declarado.
    pub time: Option<String>,
    /// O idioma oficial da letra (`{language: ...}` ou `{lang: ...}`), quando
    /// declarado (E-006 F4.2). Ausente = não declarado.
    pub language: Option<String>,
    /// As seções, na ordem do arquivo.
    pub sections: Vec<SongSection>,
    /// Qual núcleo respondeu, no formato `kentron_ffi <versão>`.
    pub core: String,
}

/// Lê a cifra e devolve a estrutura completa, linha a linha.
///
/// É o que o Modo Palco precisa: o resumo de [`parse_song`] conta acordes, mas
/// não diz onde cada um cai sobre a letra.
///
/// # Errors
///
/// Propaga o que o parser devolver — o Dart recebe exceção, nunca estrutura
/// parcial.
pub fn read_song(input: String) -> Result<SongDetail, String> {
    let song = ChordProParser::parse(&input)?;
    Ok(detail(&song))
}

/// Transpõe a cifra para outro tom e devolve a estrutura completa.
///
/// O tom de origem vem do metadado `{key: ...}`. Sem ele não existe intervalo a
/// aplicar, e a função recusa em vez de adivinhar.
///
/// # Errors
///
/// Recusa cifra sem tom, tom inválido e acorde que o parser não entenda.
pub fn transpose_song(input: String, to_key: String) -> Result<SongDetail, String> {
    let song = ChordProParser::parse(&input)?;
    let from = song_key(&song)?;
    let to = key_note(&to_key)?;
    let transposed =
        HarmonyEngine::transpose(&song, from, to).map_err(|error| error.to_string())?;
    Ok(detail(&transposed))
}

/// Lê uma cifra MusicXML e devolve o resumo que a interface usa.
///
/// Converte o MusicXML para o modelo interno [`Song`] e extrai o mesmo
/// resumo de [`parse_song`].
///
/// # Errors
///
/// Devolve erro quando o XML é inválido ou o formato não é score-partwise.
pub fn parse_musicxml(input: String) -> Result<SongSummary, String> {
    let song = musicxml::parse(&input)?;
    Ok(summary(&song))
}

/// Lê um MusicXML e devolve a estrutura completa, linha a linha.
///
/// # Errors
///
/// Devolve erro quando o XML é inválido ou o formato não é score-partwise.
pub fn read_musicxml(input: String) -> Result<SongDetail, String> {
    let song = musicxml::parse(&input)?;
    Ok(detail(&song))
}

// ── Notação: da análise à partitura/tablatura (R4 B/C) ─────────────────────

/// Uma nota da partitura/tablatura, já com corda e traste quando há tablatura.
#[derive(Debug, Clone)]
pub struct NotaNotacao {
    /// Altura MIDI.
    pub midi: u8,
    /// Nome com oitava, na convenção do motor (`C2`, `Bb1`).
    pub nota: String,
    /// Corda na numeração GPIF/ATEX (1 = mais aguda); `None` sem afinação.
    pub corda: Option<u8>,
    /// Traste na corda; `None` sem afinação.
    pub traste: Option<u8>,
    /// `true` quando o motor escreveu a nota com dúvida (soou fraca, ou não coube
    /// inteira no compasso): a tela marca e leva o músico até ela.
    pub conferir: bool,
}

/// Um evento no compasso: notas (e/ou o acorde acima do tempo).
#[derive(Debug, Clone)]
pub struct EventoNotacao {
    /// Posição no compasso, em ticks de semicolcheia.
    pub inicio_ticks: u32,
    /// Duração em ticks; zero em evento só de acorde.
    pub duracao_ticks: u32,
    /// Cifra do acorde no ponto do evento, quando há.
    pub acorde: Option<String>,
    /// Notas do evento (vazio em evento só de acorde).
    pub notas: Vec<NotaNotacao>,
}

/// Um compasso da partitura, em ordem.
#[derive(Debug, Clone)]
pub struct CompassoNotacao {
    /// O segundo da gravação em que o compasso começa.
    pub inicio_s: f32,
    /// Eventos posicionados dentro da barra.
    pub eventos: Vec<EventoNotacao>,
}

/// A notação que a tela desenha: o resultado de `mir_engine::notacao::transcrever`.
#[derive(Debug, Clone)]
pub struct NotacaoResumo {
    /// Título da obra.
    pub titulo: String,
    /// Tom quando o motor decidiu.
    pub tom: Option<String>,
    /// Numerador da fórmula de compasso.
    pub compasso_num: u8,
    /// Denominador da fórmula de compasso (figura de nota).
    pub compasso_den: u8,
    /// Andamento em semínimas por minuto.
    pub bpm: f32,
    /// Nome do instrumento da pauta.
    pub instrumento: String,
    /// Afinação em MIDI, da corda mais grave para a mais aguda (vazia sem tablatura).
    pub afinacao: Vec<u8>,
    /// Compassos completos.
    pub compassos: Vec<CompassoNotacao>,
    /// O segundo da gravação em que o último compasso termina.
    pub fim_s: f32,
    /// Notas da linha do baixo fora da afinação da tablatura.
    pub notas_fora_da_afinacao: u32,
    /// Notas fora dos compassos completos transcritos.
    pub notas_fora_da_grade: u32,
    /// Notas cortadas na borda do compasso.
    pub notas_cortadas_no_compasso: u32,
    /// Notas com ativação de ataque abaixo de `ATAQUE_BAIXA_CONFIANCA` na
    /// transcrição polifônica. Contadas e mantidas (o músico vê o que é
    /// frágil); zero no caminho legado de cifra + linha do baixo.
    pub notas_baixa_confianca: u32,
    /// `true` quando a partitura veio do rastreador polifônico (Basic Pitch +
    /// grade contínua), e não do caminho legado `notacao::transcrever`.
    pub polifonica: bool,
}

/// A partitura da banda, ou o que falta para ela sair.
#[derive(Debug, Clone)]
pub struct PartituraDaBanda {
    /// O MusicXML; vazio quando falta algo abaixo.
    pub musicxml: String,
    /// O leitor de notas não está instalado.
    pub falta_o_leitor: bool,
    /// O motor não tem certeza do compasso: o músico escolhe e pede de novo.
    pub compasso_incerto: bool,
}

/// A partitura da banda (ADR-0074) de uma gravação **já separada**: voz,
/// guitarra, solo, arranjo, harmonia com cifra, baixo e bateria. `compasso`
/// vazio deixa o motor decidir; `titulo` é o nome que a partitura leva.
///
/// # Errors
///
/// Arquivo inexistente, gravação sem stems, compasso inválido ou leitura que
/// falha devolvem mensagem legível.
pub fn partitura_da_banda(
    base_dir: String,
    caminho: String,
    compasso: String,
    titulo: String,
) -> Result<PartituraDaBanda, String> {
    use mir_engine::partitura_banda::{Falha, Pedido, gerar};
    let musica = std::path::Path::new(caminho.trim());
    if !musica.is_file() {
        return Err(format!("arquivo não encontrado: {}", musica.display()));
    }
    let compasso = match compasso.trim() {
        "" => None,
        texto => Some(notation_bundle::chordpro::metro_valido(texto)?),
    };
    let vazia = |falta_o_leitor, compasso_incerto| PartituraDaBanda {
        musicxml: String::new(),
        falta_o_leitor,
        compasso_incerto,
    };
    let peso = caminho_do_peso_polifonico(&base_dir);
    if conferir_peso_polifonico(&peso).is_err() {
        return Ok(vazia(true, false));
    }
    let hash = mir_engine::hash::hash_arquivo(musica)?;
    let bpm = andamento_escolhido(&base_dir, &hash);
    let stems = std::path::Path::new(&base_dir).join("stems").join(hash);
    // O manifesto é o último arquivo: sem ele a separação não terminou.
    if !stems.join("manifest.json").is_file() {
        return Err("a gravação ainda não foi separada em instrumentos".to_owned());
    }
    let pedido = Pedido {
        musica,
        titulo: &titulo,
        stems: &stems,
        peso_notas: &peso,
        batidas: RASTREADOR.get().cloned(),
        compasso,
        bpm,
        conferir: None,
    };
    match gerar(&pedido, &|_| {}) {
        Ok(saida) => Ok(PartituraDaBanda {
            musicxml: saida.musicxml,
            ..vazia(false, false)
        }),
        Err(Falha::CompassoIncerto) => Ok(vazia(false, true)),
        Err(outra) => Err(outra.to_string()),
    }
}

/// Transcreve uma gravação para a partitura/tablatura que a `ScorePage` desenha.
///
/// É a fronteira fina do corte B: o motor decide (grade confiável, acordes,
/// linha do baixo, corda/traste pela afinação de contrabaixo de 4 cordas) e a
/// ponte só adapta o `Partitura` ao que o Dart precisa. **Sem grade confiável o
/// motor abstém** e a função devolve erro legível — a tela não desenha compasso
/// inventado.
///
/// # Errors
///
/// Arquivo inexistente, áudio inválido, grade não confiável ou título vazio
/// (sem fallback de nome do arquivo) devolvem mensagem legível.
pub fn notacao_da_analise(caminho: String, titulo: String) -> Result<NotacaoResumo, String> {
    let caminho = caminho.trim();
    let path = std::path::Path::new(caminho);
    if !path.is_file() {
        return Err(format!("arquivo não encontrado: {caminho}"));
    }
    let audio = mir_engine::decode::abrir(path)?;
    let relatorio = mir_engine::analyze(&audio, &opts_com_grafia("bemois"));
    let titulo_final = titulo_ou_nome(&titulo, path);
    let transcricao = mir_engine::notacao::transcrever(&relatorio, &titulo_final)?;
    Ok(resumo_de_partitura(
        transcricao.partitura,
        transcricao.notas_fora_da_afinacao as u32,
        transcricao.notas_fora_da_grade as u32,
        transcricao.notas_cortadas_no_compasso as u32,
        0,
        false,
        &transcricao.relogio,
    ))
}

fn titulo_ou_nome(titulo: &str, path: &std::path::Path) -> String {
    if titulo.trim().is_empty() {
        path.file_stem().map_or_else(
            || "sem título".to_owned(),
            |s| s.to_string_lossy().into_owned(),
        )
    } else {
        titulo.trim().to_owned()
    }
}

fn resumo_de_partitura(
    p: notation_bundle::notacao::Partitura,
    notas_fora_da_afinacao: u32,
    notas_fora_da_grade: u32,
    notas_cortadas_no_compasso: u32,
    notas_baixa_confianca: u32,
    polifonica: bool,
    relogio: &mir_engine::notacao::RelogioDosCompassos,
) -> NotacaoResumo {
    let borda = |indice: usize| relogio.bordas_s.get(indice).copied().unwrap_or_default();
    let fim_s = borda(p.compassos.len());
    NotacaoResumo {
        titulo: p.titulo,
        tom: p.tom,
        compasso_num: p.compasso.0,
        compasso_den: p.compasso.1,
        bpm: p.bpm,
        instrumento: p.instrumento.nome,
        afinacao: p.instrumento.cordas.unwrap_or_default(),
        compassos: p
            .compassos
            .into_iter()
            .enumerate()
            .map(|(barra, c)| CompassoNotacao {
                inicio_s: borda(barra),
                eventos: c
                    .eventos
                    .into_iter()
                    .map(|e| EventoNotacao {
                        inicio_ticks: e.inicio_ticks,
                        duracao_ticks: e.duracao_ticks,
                        acorde: e.acorde,
                        notas: e
                            .notas
                            .into_iter()
                            .map(|n| NotaNotacao {
                                midi: n.midi,
                                nota: mir_engine::baixo::nome(n.midi),
                                corda: n.corda,
                                traste: n.traste,
                                conferir: relogio.a_conferir.contains(&(
                                    barra,
                                    e.inicio_ticks,
                                    n.midi,
                                )),
                            })
                            .collect(),
                    })
                    .collect(),
            })
            .collect(),
        fim_s,
        notas_fora_da_afinacao,
        notas_fora_da_grade,
        notas_cortadas_no_compasso,
        notas_baixa_confianca,
        polifonica,
    }
}

/// Onde o peso do Basic Pitch mora no aparelho, dentro da biblioteca
/// (`<base_dir>/modelos/basic_pitch/nmp.onnx`), como os pesos do separador.
fn caminho_do_peso_polifonico(base_dir: &str) -> std::path::PathBuf {
    std::path::Path::new(base_dir)
        .join("modelos")
        .join("basic_pitch")
        .join(mir_engine::pitch_polifonico::PESOS_ARQUIVO)
}

/// Confere que o peso do Basic Pitch está no lugar e é o aprovado (sha256).
///
/// # Errors
///
/// Devolve erro quando o arquivo não existe ou quando o sha256 não confere.
fn conferir_peso_polifonico(caminho: &std::path::Path) -> Result<(), String> {
    use mir_engine::pitch_polifonico::{PESOS_BYTES, PESOS_SHA256};
    if !caminho.is_file() {
        return Err(format!(
            "o modelo da transcrição polifônica não está em {} ({}, {PESOS_BYTES} bytes, sha256 {PESOS_SHA256}). Instale-o pelo app — o download vai para essa pasta, não para /tmp",
            caminho.display(),
            mir_engine::pitch_polifonico::PESOS_ARQUIVO,
        ));
    }
    let hash = hash_do_arquivo(&caminho.to_string_lossy())?;
    if hash != PESOS_SHA256 {
        return Err(format!(
            "o modelo em {} não é o aprovado: sha256 {hash}, esperado {PESOS_SHA256} — arquivo corrompido ou truncado; baixe de novo",
            caminho.display()
        ));
    }
    Ok(())
}

/// Diz à tela se o peso da transcrição polifônica está instalado, quanto pesa
/// e de onde vem. O download é do app (Dart), que confere e promove pelo
/// [`instalar_peso_polifonico`]; a ponte só responde o estado.
#[must_use]
pub fn informacoes_peso_polifonico(base_dir: String) -> PesosInfo {
    let caminho = caminho_do_peso_polifonico(&base_dir);
    let instalado = conferir_peso_polifonico(&caminho).is_ok();
    PesosInfo {
        url: mir_engine::pitch_polifonico::PESOS_URL.to_owned(),
        sha256: mir_engine::pitch_polifonico::PESOS_SHA256.to_owned(),
        bytes: mir_engine::pitch_polifonico::PESOS_BYTES,
        instalado,
        caminho: caminho.to_string_lossy().into_owned(),
    }
}

/// Instala o peso do Basic Pitch já baixado: confere o sha256 e só então
/// promove para `<base_dir>/modelos/basic_pitch/nmp.onnx`.
///
/// # Errors
///
/// Devolve erro quando o arquivo não existe, quando o sha256 não confere ou
/// quando não é possível gravar.
pub fn instalar_peso_polifonico(base_dir: String, arquivo: String) -> Result<PesosInfo, String> {
    let origem = std::path::Path::new(&arquivo);
    if !origem.is_file() {
        return Err(format!("o arquivo para instalar não existe: {arquivo}"));
    }
    conferir_peso_polifonico(origem)?;
    let destino = caminho_do_peso_polifonico(&base_dir);
    if origem != destino {
        let pasta = destino
            .parent()
            .ok_or_else(|| format!("caminho de destino sem diretório: {}", destino.display()))?;
        std::fs::create_dir_all(pasta)
            .map_err(|erro| format!("erro ao criar {}: {erro}", pasta.display()))?;
        let temporario = pasta.join(format!(
            "{}.novo",
            mir_engine::pitch_polifonico::PESOS_ARQUIVO
        ));
        std::fs::copy(origem, &temporario)
            .map_err(|erro| format!("erro ao copiar para {}: {erro}", temporario.display()))?;
        std::fs::rename(&temporario, &destino)
            .map_err(|erro| format!("erro ao promover {}: {erro}", destino.display()))?;
        let _ = std::fs::remove_file(origem);
    }
    Ok(informacoes_peso_polifonico(base_dir))
}

/// Transcreve as notas polifônicas da gravação (Basic Pitch + grade contínua)
/// para a partitura de piano que a `ScorePage` desenha.
///
/// O peso vive em `<base_dir>/modelos/basic_pitch/nmp.onnx` (ADR-0041) e é
/// conferido por sha256 antes da inferência. A notação **abstém** quando a
/// grade contínua não é confiável, quando não há notas, quando a densidade
/// passa do teto de sanidade ou quando o peso falta/está errado — nunca
/// desenha compasso inventado nem esconde a ausência do modelo.
///
/// # Errors
///
/// Arquivo inexistente, áudio inválido, peso ausente/incorreto, grade não
/// confiável, zero notas ou densidade acima do teto devolvem mensagem legível.
pub fn notacao_polifonica_da_analise(
    base_dir: String,
    caminho: String,
    titulo: String,
) -> Result<NotacaoResumo, String> {
    let caminho = caminho.trim();
    let path = std::path::Path::new(caminho);
    if !path.is_file() {
        return Err(format!("arquivo não encontrado: {caminho}"));
    }
    let peso = caminho_do_peso_polifonico(&base_dir);
    conferir_peso_polifonico(&peso)?;
    let audio = mir_engine::decode::abrir(path)?;
    let titulo_final = titulo_ou_nome(&titulo, path);
    let transcricao = mir_engine::notacao::transcrever_polifonico(
        &audio,
        &titulo_final,
        &peso,
        &mir_engine::pitch_polifonico::Limiares::medido(),
    )?;
    Ok(resumo_de_partitura(
        transcricao.partitura,
        0,
        transcricao.notas_fora_da_grade as u32,
        transcricao.notas_cortadas_no_compasso as u32,
        transcricao.notas_baixa_confianca as u32,
        true,
        &transcricao.relogio,
    ))
}
/// O portão de publicação da letra: o motor decide, o app obedece.
///
/// A regra mora em `mir_engine::sheet::pode_publicar` — não é copiada aqui. O
/// app pergunta antes de exportar ou de gerar um link de projeção: cifra cuja
/// letra nasceu de extração pelo usuário circula no grupo, não em publicação.
///
/// # Errors
///
/// Devolve o motivo do bloqueio, pronto para a tela mostrar.
pub fn pode_publicar(input: String) -> Result<(), String> {
    if input.trim().is_empty() {
        return Err("cifra vazia: nada a publicar".to_owned());
    }
    let song = ChordProParser::parse(&input)?;
    mir_engine::sheet::pode_publicar(&song)
}

/// Os doze tons que o Modo Palco oferece, na ordem em que a interface os mostra.
///
/// A grafia é convenção de tela: nas teclas pretas a interface escreve bemóis
/// (`Db`, `Eb`, `Ab`, `Bb`), que é como a cifra popular costuma escrever.
#[must_use]
pub fn key_choices() -> Vec<String> {
    [
        "C", "Db", "D", "Eb", "E", "F", "Gb", "G", "Ab", "A", "Bb", "B",
    ]
    .iter()
    .map(|key| (*key).to_owned())
    .collect()
}
/// O bundle que já está gravado em `dir`, se houver.
///
/// Quem regrava uma obra que já existe parte **dele**, e não de um bundle novo: o
/// bundle novo descarta a versão (a gravação vinculada), a partitura e as
/// tablaturas, e o manifesto regravado sem elas deixa os arquivos órfãos no disco,
/// o que faz o núcleo recusar ler a biblioteca inteira
/// (`store.manifest.undeclared_file`). A obra que existe e **não pode ser lida** não
/// é sobrescrita: reescrevê-la às cegas apagaria o que não se consegue ver.
pub(crate) fn bundle_gravado(
    dir: &std::path::Path,
) -> Result<Option<notation_bundle::bundle::SongBundle>, String> {
    if !dir
        .join(notation_bundle::bundle_store::MANIFEST_FILE)
        .is_file()
    {
        return Ok(None);
    }
    notation_bundle::bundle_store::load_bundle(dir)
        .map(Some)
        .map_err(|erro| {
            format!("a obra que já existe não pôde ser lida e não foi sobrescrita: {erro}")
        })
}

/// Salva uma cifra no diretório da biblioteca local.
///
/// Cria o diretório `base_dir/id/` com `meta.json` e `song.cho`, e **mantém o
/// índice** (`library.json`) que a biblioteca e a agenda leem. O `id` é um
/// identificador estável (slug do título, por exemplo); salvar de novo o mesmo
/// `id` atualiza a obra em vez de duplicá-la no índice.
///
/// **Nada se perde ao regravar** (ADR-0040): a cifra é uma *revisão* da obra, e a
/// que estava em uso continua no histórico. `origem` diz como a cifra chegou
/// (`colada` por padrão; `arquivo`, `banda`…) e fica registrada nela.
///
/// # Errors
///
/// Devolve erro quando o `id` não serve de nome de arquivo, quando o diretório
/// não pode ser criado, o JSON não pode ser escrito, o ChordPro não é válido ou
/// o índice existente está corrompido (índice ilegível não é recriado em
/// silêncio: recriá-lo apagaria as obras que ele lista).
pub fn salvar_na_biblioteca(
    base_dir: String,
    id: String,
    chordpro: String,
    origem: Option<OrigemDaCifra>,
) -> Result<ResultadoDaCifra, String> {
    // O `id` vira nome de diretório (`base_dir/<id>`): sem este guard, um id com
    // `..`/`/` escreveria FORA do diretório-base (achado 1 da auditoria de segurança).
    let id = id_de_arquivo(&id)?;
    let origem = origem_do_pedido(origem, Origem::Colada)?;
    let song = ChordProParser::parse(&chordpro).map_err(|e| format!("ChordPro inválido: {e}"))?;
    let song_id =
        notation_bundle::bundle::SongId::new(&id).map_err(|e| format!("id inválido: {e}"))?;
    let path: &std::path::Path = base_dir.as_ref();
    // Obra que já existe: só a música troca. A versão (gravação), a partitura e as
    // tablaturas ficam como estavam. Obra nova nasce só com o título, para a cifra
    // ser a primeira revisão, com a origem verdadeira.
    let bundle = match bundle_gravado(&path.join(&id))? {
        Some(existente) => existente,
        None => obra_nova_so_com_titulo(&song_id, titulo_da_cifra(&song))?,
    };
    gravar_a_cifra(path, &id, bundle, &chordpro, origem, None)
}

/// O que o núcleo entendeu de uma cifra **colada do jeito que veio**.
#[derive(Debug, Clone)]
pub struct CifraReconhecida {
    /// O texto pronto para guardar; passe por [`cifra_com_dados`] com o título, o
    /// artista e o tom que a pessoa confirmou.
    pub chordpro: String,
    /// Vazio quando o texto não diz o nome da música.
    pub titulo: String,
    pub artista: Option<String>,
    pub tom: Option<String>,
    /// `true` quando o tom saiu dos acordes, e não do texto.
    pub tom_deduzido: bool,
    /// Quantos acordes diferentes há na cifra.
    pub acordes: u32,
}

/// Lê uma cifra em `ChordPro` ou com o acorde em cima da letra, sem gravar nada.
///
/// # Errors
///
/// Texto vazio ou compasso que não existe.
pub fn reconhecer_cifra(texto: String) -> Result<CifraReconhecida, String> {
    let lida = notation_bundle::texto_colado::reconhecer(&texto)?;
    Ok(CifraReconhecida {
        chordpro: lida.chordpro,
        titulo: lida.titulo,
        artista: lida.artista,
        tom: lida.tom,
        tom_deduzido: lida.tom_deduzido,
        acordes: u32::try_from(lida.acordes).unwrap_or(u32::MAX),
    })
}

/// O texto de [`reconhecer_cifra`] com o título, o artista e o tom confirmados.
#[must_use]
pub fn cifra_com_dados(chordpro: String, titulo: String, artista: String, tom: String) -> String {
    notation_bundle::texto_colado::com_dados(&chordpro, &titulo, &artista, &tom)
}

/// O título que a cifra declara (vazio quando não declara: o núcleo recusa).
fn titulo_da_cifra(song: &Song) -> &str {
    song.metadata.get("title").map_or("", String::as_str)
}

/// Importa uma cifra **MusicXML** para a biblioteca.
///
/// A partitura é **guardada verbatim** (`score.musicxml`) e o parser do núcleo
/// cria o `Song` (título, seções, acordes) — o mesmo `SongBundle` que o leitor
/// desenha. O `id` é o mesmo guard das outras escritas (`id_de_arquivo`).
///
/// # Errors
///
/// XML inválido, id que não serve de diretório, ou falha ao gravar o bundle/índice.
pub fn salvar_musicxml_na_biblioteca(
    base_dir: String,
    id: String,
    fonte: String,
) -> Result<ResultadoDaCifra, String> {
    let id = id_de_arquivo(&id)?;
    let song = musicxml::parse(&fonte).map_err(|erro| format!("MusicXML inválido: {erro}"))?;
    let song_id =
        notation_bundle::bundle::SongId::new(&id).map_err(|erro| format!("id inválido: {erro}"))?;
    let path: &std::path::Path = base_dir.as_ref();
    // A música que o MusicXML vira entra pelo mesmo caminho de toda cifra: uma
    // revisão de origem `musicxml`. A partitura é guardada verbatim, ao lado.
    let cifra = notation_bundle::chordpro::write(&song);
    // Obra que já existe: a partitura e a música trocam; a versão e as tablaturas ficam.
    let bundle = match bundle_gravado(&path.join(&id))? {
        Some(existente) => existente,
        None => obra_nova_so_com_titulo(&song_id, titulo_da_cifra(&song))?,
    }
    .com_musicxml(fonte);
    gravar_a_cifra(path, &id, bundle, &cifra, Origem::Musicxml, None)
}

/// O `id` de uma gravação avulsa: `<slug do título>-<8 primeiros do sha256>`.
///
/// O hash no id faz o **mesmo áudio cair sempre na mesma versão** (reimportar
/// atualiza em vez de duplicar) e impede que dois arquivos diferentes com o mesmo
/// título se sobrescrevam.
fn id_da_gravacao(titulo: &str, hash: &str) -> String {
    let sufixo: String = hash.chars().take(8).collect();
    format!("{}-{sufixo}", slug_do_titulo(titulo))
}

/// Slug estável para nome de diretório: minúsculas, sem acento, `-` no lugar de
/// qualquer coisa que não seja letra/número.
fn slug_do_titulo(texto: &str) -> String {
    let mut saida = String::new();
    let mut ultimo_traco = false;
    for original in texto.chars() {
        let c = match original {
            'á' | 'à' | 'â' | 'ã' | 'ä' | 'Á' | 'À' | 'Â' | 'Ã' | 'Ä' => 'a',
            'é' | 'è' | 'ê' | 'ë' | 'É' | 'È' | 'Ê' | 'Ë' => 'e',
            'í' | 'ì' | 'î' | 'ï' | 'Í' | 'Ì' | 'Î' | 'Ï' => 'i',
            'ó' | 'ò' | 'ô' | 'õ' | 'ö' | 'Ó' | 'Ò' | 'Ô' | 'Õ' | 'Ö' => 'o',
            'ú' | 'ù' | 'û' | 'ü' | 'Ú' | 'Ù' | 'Û' | 'Ü' => 'u',
            'ç' | 'Ç' => 'c',
            'ñ' | 'Ñ' => 'n',
            outro => outro,
        };
        if c.is_ascii_alphanumeric() {
            saida.push(c.to_ascii_lowercase());
            ultimo_traco = false;
        } else if !ultimo_traco && !saida.is_empty() {
            saida.push('-');
            ultimo_traco = true;
        }
    }
    let saida = saida.trim_matches('-').to_owned();
    if saida.is_empty() {
        "gravacao".to_owned()
    } else {
        saida
    }
}

/// Salva uma **gravação importada** como versão da biblioteca, **mesmo sem
/// notação** — o caso que o dono cobrou em 2026-12-01: *"ao importar um áudio,
/// ele deve ser salvo, mesmo que eu não tenha separado stems. Fecho o app e perco
/// todo o trabalho"*.
///
/// É a execução da [ADR-0025](../../docs/adr/0025-vinculo-audio-obra.md) §5: o
/// áudio avulso **é permitido**, e a unidade é a **versão** (um `SongBundle`). A
/// versão criada tem o título (do arquivo, quando o usuário não deu outro), o tom
/// quando o motor decidiu, e a **gravação no manifesto** (referenciada por
/// caminho + sha256, nunca copiada — ADR-0013). O bundle nasce sem seções: a
/// notação pode chegar depois sem trocar a identidade.
///
/// # Errors
///
/// Devolve erro quando o áudio não pode ser lido (hash), quando o título não vira
/// identificador, quando o bundle não pode ser criado ou o índice não pode ser
/// gravado.
pub fn salvar_gravacao_na_biblioteca(
    base_dir: String,
    caminho_audio: String,
    titulo: String,
    tom: Option<String>,
    rotulo: Option<String>,
) -> Result<SongSummary, String> {
    let hash = hash_do_arquivo(&caminho_audio)?;
    let titulo = titulo.trim();
    let titulo = if titulo.is_empty() {
        std::path::Path::new(&caminho_audio)
            .file_stem()
            .map_or_else(
                || "Gravação".to_owned(),
                |n| n.to_string_lossy().into_owned(),
            )
    } else {
        titulo.to_owned()
    };
    let path: &std::path::Path = base_dir.as_ref();
    // A mesma gravação é a mesma música, mesmo que o nome lido do arquivo tenha
    // mudado ou que o músico a tenha renomeado: procura pelo conteúdo antes de
    // criar outra.
    let id = match indice_atual(path)?.iter().find(|obra| {
        obra.versao()
            .gravacao()
            .is_some_and(|gravada| gravada.hash() == hash)
    }) {
        Some(obra) => obra.id().as_str().to_owned(),
        None => id_de_arquivo(&id_da_gravacao(&titulo, &hash))?,
    };

    // `{title}` é o mínimo que o bundle exige; o tom só entra quando o motor o
    // decidiu (a tela não inventa).
    let mut chordpro = format!("{{title: {titulo}}}\n");
    if let Some(tom) = tom.as_deref().map(str::trim).filter(|t| !t.is_empty()) {
        chordpro.push_str(&format!("{{key: {tom}}}\n"));
    }
    let song =
        ChordProParser::parse(&chordpro).map_err(|e| format!("cifra mínima inválida: {e}"))?;
    let song_id =
        notation_bundle::bundle::SongId::new(&id).map_err(|e| format!("id inválido: {e}"))?;

    let mut versao = notation_bundle::bundle::Versao::nova();
    if let Some(tom) = tom.as_deref().map(str::trim).filter(|t| !t.is_empty()) {
        versao = versao.com_tom(tom);
    }
    let caminho_audio = caminho_da_gravacao(&base_dir, &id, caminho_audio, &hash)?;
    let mut gravacao = notation_bundle::bundle::Gravacao::nova(hash, caminho_audio);
    if let Some(rotulo) = rotulo.as_deref().map(str::trim).filter(|r| !r.is_empty()) {
        gravacao = gravacao.com_rotulo(rotulo);
    }
    versao = versao.com_gravacao(gravacao);

    // Importar de novo a mesma gravação não zera a obra: a cifra
    // que ela já ganhou, a partitura e as tablaturas ficam; só a versão se refaz.
    let bundle = match bundle_gravado(&path.join(&id))? {
        Some(existente) => existente.com_versao(versao),
        None => notation_bundle::bundle::SongBundle::new(song_id.clone(), song)
            .map_err(|e| format!("bundle inválido: {e}"))?
            .com_versao(versao),
    };
    notation_bundle::bundle_store::save_bundle(&path.join(&id), &bundle, None)
        .map_err(|e| format!("erro ao salvar a gravação: {e}"))?;

    let mut library = indice_atual(path)?;
    library.remove(&song_id);
    library
        .add(bundle.clone())
        .map_err(|e| format!("erro ao indexar a gravação: {e}"))?;
    notation_bundle::bundle_store::save_library(path, &library)
        .map_err(|e| format!("erro ao salvar o índice: {e}"))?;

    Ok(summary_do_bundle(&bundle))
}

/// A **gravação** de uma versão, como a tela precisa vê-la (ADR-0025).
#[derive(Debug, Clone)]
pub struct GravacaoDaVersao {
    /// Caminho do arquivo, como foi importado.
    pub caminho: String,
    /// sha256 do conteúdo — a identidade do áudio.
    pub hash: String,
    /// Rótulo declarado (ex.: `ao vivo`), quando houver.
    pub rotulo: Option<String>,
    /// `false` quando o arquivo **não está mais** no caminho: é o caso que pede
    /// relocalização em vez de fingir que sumiu (ADR-0025 §3).
    pub existe: bool,
}

/// Lê a gravação vinculada a uma versão.
///
/// Sem isso a biblioteca não tinha como **voltar ao Estudo**: a obra persistia,
/// mas o caminho do áudio ficava só no manifesto. Devolve `None` quando a versão
/// não tem gravação (a cifra pura).
///
/// # Errors
///
/// Devolve erro quando o `id` não serve de nome de arquivo ou o bundle não pode
/// ser lido.
pub fn gravacao_da_versao(
    base_dir: String,
    versao_id: String,
) -> Result<Option<GravacaoDaVersao>, String> {
    let versao_id = id_de_arquivo(&versao_id)?;
    let dir = std::path::Path::new(&base_dir).join(&versao_id);
    let bundle = notation_bundle::bundle_store::load_bundle(&dir)
        .map_err(|erro| format!("erro ao carregar a versão {versao_id}: {erro}"))?;
    let Some(gravacao) = bundle.versao().gravacao() else {
        return Ok(None);
    };
    Ok(Some(GravacaoDaVersao {
        caminho: gravacao.caminho().to_owned(),
        hash: gravacao.hash().to_owned(),
        rotulo: gravacao.rotulo().map(str::to_owned),
        existe: std::path::Path::new(gravacao.caminho()).is_file(),
    }))
}

/// **Relocaliza** a gravação de uma versão após o arquivo mudar de lugar.
///
/// O vínculo é *caminho + sha256*; aceitar um arquivo só pelo nome transformaria
/// "o áudio mudou de pasta" em "outro áudio virou esta versão". Por isso o
/// `sha256` do novo caminho tem de ser **o mesmo** — arquivo diferente é recusado
/// com a razão.
///
/// # Errors
///
/// Devolve erro quando o `id` não serve de nome de arquivo, a versão não tem
/// gravação, o arquivo novo não pode ser lido/hasheado ou o conteúdo **não é o
/// mesmo** da gravação vinculada.
pub fn relocalizar_gravacao(
    base_dir: String,
    versao_id: String,
    novo_caminho: String,
) -> Result<GravacaoDaVersao, String> {
    let versao_id = id_de_arquivo(&versao_id)?;
    let dir = std::path::Path::new(&base_dir).join(&versao_id);
    let bundle = notation_bundle::bundle_store::load_bundle(&dir)
        .map_err(|erro| format!("erro ao carregar a versão {versao_id}: {erro}"))?;
    let Some(gravacao) = bundle.versao().gravacao() else {
        return Err(format!("a versão {versao_id} não tem gravação vinculada"));
    };
    let esperado = gravacao.hash().to_owned();
    let hash = hash_do_arquivo(&novo_caminho)?;
    if hash != esperado {
        return Err(format!(
            "o arquivo escolhido não é a mesma gravação: sha256 {hash}, esperado {esperado}"
        ));
    }
    let rotulo = gravacao.rotulo().map(str::to_owned);
    let novo_caminho = caminho_da_gravacao(&base_dir, &versao_id, novo_caminho, &hash)?;
    let mut nova = notation_bundle::bundle::Gravacao::nova(hash.clone(), novo_caminho.clone());
    if let Some(rotulo) = rotulo.as_deref() {
        nova = nova.com_rotulo(rotulo);
    }
    let versao = bundle.versao().clone().com_gravacao(nova);
    let bundle = bundle.com_versao(versao);
    notation_bundle::bundle_store::save_bundle(&dir, &bundle, None)
        .map_err(|erro| format!("erro ao salvar a versão {versao_id}: {erro}"))?;
    Ok(GravacaoDaVersao {
        caminho: novo_caminho,
        hash,
        rotulo,
        existe: true,
    })
}

/// Os dados editáveis de uma obra (o que o editor mostra antes de salvar).
pub struct DadosDaObra {
    /// O **título da música** (não o composto de exibição).
    pub titulo: String,
    pub artista: Option<String>,
    pub album: Option<String>,
    pub ano: Option<u16>,
    /// A faixa no álbum (`{track:}`).
    pub faixa: Option<u16>,
    /// A tonalidade preferida do músico (`{preferred_key:}`).
    pub tom_preferido: Option<String>,
    /// O idioma oficial da letra (`{language:}` / `{lang:}`), quando declarado.
    pub idioma: Option<String>,
    /// Quem adaptou/traduziu esta versão (`{adaptador:}`), quando declarado.
    pub adaptador: Option<String>,
    /// Obra de origem (`{obra_original:}`), quando esta é derivada.
    pub obra_original: Option<String>,
}

/// Lê os dados editáveis da obra — sem compor título nem normalizar caixa: é o
/// que o usuário vai editar, tem de ser o que ele digitou.
///
/// # Errors
///
/// Devolve erro quando o `id` não serve de nome de arquivo ou o bundle não lê.
pub fn dados_da_obra(base_dir: String, id: String) -> Result<DadosDaObra, String> {
    let id = id_de_arquivo(&id)?;
    let path: &std::path::Path = base_dir.as_ref();
    let bundle = notation_bundle::bundle_store::load_bundle(&path.join(&id))
        .map_err(|erro| format!("erro ao carregar a obra {id}: {erro}"))?;
    let song = bundle.song();
    Ok(DadosDaObra {
        titulo: song.metadata.get("title").cloned().unwrap_or_default(),
        artista: song.metadata.get("artist").cloned(),
        album: song.metadata.get("album").cloned(),
        ano: song
            .metadata
            .get("date")
            .and_then(|data| data.trim().get(..4))
            .and_then(|ano| ano.parse::<u16>().ok()),
        faixa: song
            .metadata
            .get("track")
            .and_then(|t| t.trim().parse::<u16>().ok()),
        tom_preferido: song.metadata.get("preferred_key").cloned(),
        idioma: song
            .metadata
            .get("language")
            .or_else(|| song.metadata.get("lang"))
            .cloned(),
        adaptador: song.metadata.get("adaptador").cloned(),
        obra_original: song.metadata.get("obra_original").cloned(),
    })
}

/// Um valor de metadado do ChordPro fica em **uma linha**: quebra de linha ou
/// controle viraria uma diretiva nova no writer (`{chave: valor}`), então é
/// reduzida a espaço antes de entrar no `Song`.
fn metadado_em_linha(valor: &str) -> String {
    valor
        .trim()
        .chars()
        .map(|c| if c.is_control() { ' ' } else { c })
        .collect::<String>()
        .trim()
        .to_owned()
}

/// Declara (ou remove, com `None`/vazio) os campos de **identidade da versão**:
/// idioma oficial da letra, adaptador/tradutor e obra de origem (E-006 F4.2 /
/// E-007 A2). A cifra e a versão (gravação, partitura) ficam intactas; é a
/// mesma regra de [`editar_obra`] sem virar revisão da cifra.
///
/// # Errors
///
/// Devolve erro quando o `id` não serve de nome de arquivo, a obra não existe ou
/// o bundle/índice não pode ser gravado.
pub fn definir_campos_da_obra(
    base_dir: String,
    id: String,
    idioma: Option<String>,
    adaptador: Option<String>,
    obra_original: Option<String>,
) -> Result<SongSummary, String> {
    let id = id_de_arquivo(&id)?;
    let path: &std::path::Path = base_dir.as_ref();
    let dir = path.join(&id);
    let bundle = notation_bundle::bundle_store::load_bundle(&dir)
        .map_err(|erro| format!("erro ao carregar a obra {id}: {erro}"))?;
    let mut song = bundle.song().clone();
    for (chave, valor) in [
        ("language", idioma.as_deref()),
        ("adaptador", adaptador.as_deref()),
        ("obra_original", obra_original.as_deref()),
    ] {
        match valor.map(metadado_em_linha).filter(|v| !v.is_empty()) {
            Some(valor) => {
                song.metadata.insert(chave.to_owned(), valor);
                if chave == "language" {
                    song.metadata.remove("lang");
                }
            }
            None => {
                song.metadata.remove(chave);
            }
        }
    }
    let bundle = bundle
        .com_song(song)
        .map_err(|erro| format!("bundle inválido: {erro}"))?;
    persistir(path, &id, &bundle, &format!("erro ao salvar a obra {id}"))?;
    Ok(summary_do_bundle(&bundle))
}

/// Edita os **dados da obra** (título da música, artista, álbum, ano) e mantém a
/// versão (gravação, tom) intacta.
///
/// O que muda na tela é o **título de exibição** composto
/// (`Artista, Música (Álbum, Ano)`), sem tocar no nome do arquivo — a obra é do
/// app, não do MP3. Escrever nas tags do arquivo mudaria o sha256 e invalidaria
/// o vínculo da gravação (ADR-0025): é outra decisão, registrada em GAP.
///
/// # Errors
///
/// Devolve erro quando o `id` não serve de nome de arquivo, o título fica vazio,
/// a obra não existe ou o índice não pode ser gravado.
// 8 argumentos porque é a **fronteira FFI**: o binding gerado (flutter_rust_bridge)
// expõe a assinatura achatada para o Dart, e agrupar num struct mudaria a API da
// tela sem ganho de clareza. O lint de estilo não se aplica ao contrato gerado.
#[allow(clippy::too_many_arguments)]
pub fn editar_obra(
    base_dir: String,
    id: String,
    titulo: String,
    artista: Option<String>,
    album: Option<String>,
    ano: Option<u16>,
    faixa: Option<u16>,
    tom_preferido: Option<String>,
) -> Result<SongSummary, String> {
    let id = id_de_arquivo(&id)?;
    let titulo = titulo.trim();
    if titulo.is_empty() {
        return Err("o título não pode ficar vazio".to_owned());
    }
    let path: &std::path::Path = base_dir.as_ref();
    let dir = path.join(&id);
    let bundle = notation_bundle::bundle_store::load_bundle(&dir)
        .map_err(|erro| format!("erro ao carregar a obra {id}: {erro}"))?;
    let tom_anterior = bundle
        .song()
        .metadata
        .get("preferred_key")
        .map(|t| t.trim().to_owned());
    let mut song = bundle.song().clone();
    song.metadata.insert("title".to_owned(), titulo.to_owned());
    // Campo em branco **sai** do metadado: string vazia mentiria "tem álbum".
    for (chave, valor) in [
        ("artist", artista.as_deref()),
        ("album", album.as_deref()),
        ("preferred_key", tom_preferido.as_deref()),
        (
            "date", None, // o ano entra como número, abaixo
        ),
        (
            "track", None, // a faixa entra como número, abaixo
        ),
    ] {
        match valor.map(str::trim).filter(|v| !v.is_empty()) {
            Some(valor) => {
                song.metadata.insert(chave.to_owned(), valor.to_owned());
            }
            None => {
                song.metadata.remove(chave);
            }
        }
    }
    if let Some(ano) = ano {
        song.metadata.insert("date".to_owned(), ano.to_string());
    }
    if let Some(faixa) = faixa {
        song.metadata.insert("track".to_owned(), faixa.to_string());
    }
    // **Editor de tom** (ADR-0030): mudar o tom preferido re-renderiza a cifra
    // pela **análise salva** — transposta pelos graus, não reanalisada. O dado
    // fica onde o músico o colocou. A edição é **atômica**: ou o tom e a cifra
    // mudam juntos, ou nada muda (análise corrompida estoura em vez de deixar a
    // cifra no tom velho em silêncio).
    let tom_novo = song
        .metadata
        .get("preferred_key")
        .map(|t| t.trim().to_owned());
    // De onde vem a cifra nova, se o tom a trocar: transposta da que o músico tinha
    // (ação dele) ou regerada da análise.
    let mut origem_da_troca = Origem::Digitada;
    if tom_anterior != tom_novo {
        let analise = if let Some(hash) = bundle.versao().gravacao().map(|g| g.hash().to_owned()) {
            ler_analise(base_dir.clone(), hash)?
        } else {
            None
        };
        // Com a **estrutura em graus** a cifra é reconstruída da análise (grafia
        // pelo tom). Sem ela — análise antiga ou ausente — a cifra é transposta
        // pelo **intervalo** a partir do tom que ela declara: trocar só o `{key}`
        // deixaria o `{key: C}` mentindo sobre acordes em A.
        let com_graus = analise.as_ref().is_some_and(|a| {
            a.resumo.fundida.is_some() && a.resumo.acordes.iter().all(|t| t.grau.is_some())
        });
        let mut regerada = if let (Some(analise), true) = (analise.as_ref(), com_graus) {
            origem_da_troca = Origem::Gerada;
            ChordProParser::parse(&chordpro_da_analise(
                titulo,
                tom_novo.as_deref(),
                &analise.resumo,
            ))
            .map_err(|e| format!("cifra inválida: {e}"))?
        } else {
            let tem_acordes = song
                .sections
                .iter()
                .any(|secao| secao.lines.iter().any(|linha| !linha.chords.is_empty()));
            // Limpar o tom preferido volta ao tom detectado, quando conhecido.
            let alvo = tom_novo.clone().or_else(|| {
                analise
                    .as_ref()
                    .map(|a| a.resumo.tonalidade.nome.trim().to_owned())
            });
            match (tem_acordes, alvo.filter(|t| !t.is_empty() && t != "—")) {
                (true, Some(alvo)) => {
                    let delta = (key_note(&alvo)?.pitch_class() - song_key(&song)?.pitch_class())
                        .rem_euclid(12) as usize;
                    let mut transposta = song.clone();
                    for secao in &mut transposta.sections {
                        for linha in &mut secao.lines {
                            for marca in &mut linha.chords {
                                marca.chord =
                                    mir_engine::sheet::transpor_por_intervalo(&marca.chord, delta);
                            }
                        }
                    }
                    transposta.metadata.insert("key".to_owned(), alvo);
                    transposta
                }
                _ => song.clone(),
            }
        };
        // Os dados da obra (artista, álbum, ano, faixa) não estão na cifra:
        // entram de volta, e o que a cifra escreveu vence.
        for (chave, valor) in &song.metadata {
            regerada
                .metadata
                .entry(chave.clone())
                .or_insert_with(|| valor.clone());
        }
        song = regerada;
    }

    // A versão continua a mesma — só o intérprete e o ano acompanham os dados.
    let mut versao = bundle.versao().clone();
    if let Some(artista) = artista.as_deref() {
        versao = versao.com_interprete(artista);
    }
    if let Some(ano) = ano {
        versao = versao.com_ano(ano);
    }

    // Parte do bundle que já estava gravado: a partitura e as tablaturas ficam.
    let mut bundle = bundle.com_versao(versao);
    if song.sections == bundle.song().sections {
        // Só os **dados da obra** mudaram (título, artista, álbum, ano, links): a
        // cifra é a mesma, e não vira uma revisão.
        bundle = bundle
            .com_song(song)
            .map_err(|erro| format!("bundle inválido: {erro}"))?;
    } else {
        // A cifra mudou (o tom): o que o músico tinha fica no histórico, e a nova é
        // a em uso — foi ele quem pediu a troca.
        let cifra = notation_bundle::chordpro::write(&song);
        let dados =
            NovaRevisao::nova(origem_da_troca, Destino::Atual).com_em(crate::backup::agora_utc());
        bundle
            .gravar_revisao(&cifra, dados)
            .map_err(|erro| format!("bundle inválido: {erro}"))?;
    }
    persistir(path, &id, &bundle, &format!("erro ao salvar a obra {id}"))?;
    Ok(summary_do_bundle(&bundle))
}

/// Renomeia só o título da obra — atalho de [`editar_obra`] que preserva os
/// demais campos.
///
/// # Errors
///
/// As mesmas de [`editar_obra`].
pub fn renomear_obra(base_dir: String, id: String, titulo: String) -> Result<SongSummary, String> {
    let atuais = dados_da_obra(base_dir.clone(), id.clone())?;
    editar_obra(
        base_dir,
        id,
        titulo,
        atuais.artista,
        atuais.album,
        atuais.ano,
        atuais.faixa,
        atuais.tom_preferido,
    )
}

/// Um canal do **mixdown** do Estudo: o stem e o ganho linear.
pub struct CanalDeMix {
    /// O WAV do stem.
    pub caminho: String,
    /// Ganho linear: 0 = fora (mute), 1 = como está. O fader e o solo/mute já
    /// chegam resolvidos da tela — o núcleo não decide quem toca.
    pub ganho: f32,
}

/// Mixa os stems conforme o mixer do Estudo e devolve o WAV resultante.
///
/// **Por que existe:** tocar N players independentes soma N relógios — a
/// defasagem vira *flam* e deforma o timbre (o defeito de 2026-12-01). O Estudo
/// passa a tocar **um arquivo só**, renderizado aqui com os ganhos da seleção;
/// loop e velocidade voltam a ser operações de um player.
///
/// O resultado é **cacheado por conteúdo + ganhos** em
/// `<base_dir>/mixdown/<hash do áudio>/<chave>.wav`: mexer no mixer gera outra
/// chave, voltar ao mesmo estado reaproveita o arquivo. O diretório por gravação
/// é o que deixa `excluir_stems` apagar os mixdowns daquela gravação (N-32).
///
/// # Errors
///
/// Devolve erro quando o áudio não pode ser hasheado, quando a seleção está
/// vazia, quando os canais divergem em taxa/canais ou quando o disco falha.
pub fn mixar_stems(
    base_dir: String,
    caminho_audio: String,
    canais: Vec<CanalDeMix>,
) -> Result<String, String> {
    let hash = hash_do_arquivo(&caminho_audio)?;
    let ganhos: Vec<(String, f32)> = canais
        .iter()
        .map(|canal| (canal.caminho.clone(), canal.ganho))
        .collect();
    let chave = mir_engine::mixdown::chave_do_mixdown(&hash, &ganhos);
    let destino = std::path::Path::new(&base_dir)
        .join("mixdown")
        .join(&hash)
        .join(format!("{chave}.wav"));
    if destino.is_file() {
        return Ok(destino.to_string_lossy().into_owned());
    }
    let canais_do_motor: Vec<mir_engine::mixdown::CanalMix> = canais
        .iter()
        .map(|canal| mir_engine::mixdown::CanalMix {
            caminho: std::path::PathBuf::from(&canal.caminho),
            ganho: canal.ganho,
        })
        .collect();
    // Grava num temporário e renomeia: um mixdown interrompido não pode virar
    // um WAV "cacheado" pela metade.
    let temporario = destino.with_extension("wav.part");
    mir_engine::mixdown::mixar(&canais_do_motor, &temporario)?;
    std::fs::rename(&temporario, &destino)
        .map_err(|erro| format!("erro ao promover {}: {erro}", destino.display()))?;
    Ok(destino.to_string_lossy().into_owned())
}

/// `{time: nome}` na notação — a decisão do músico viaja com a cifra.
fn com_time(chordpro: String, nome: &str) -> String {
    let mut saida = String::with_capacity(chordpro.len() + nome.len() + 10);
    let mut injetou = false;
    for linha in chordpro.lines() {
        saida.push_str(linha);
        saida.push('\n');
        if !injetou && linha.starts_with("{key:") {
            saida.push_str(&format!("{{time: {nome}}}\n"));
            injetou = true;
        }
    }
    if !injetou {
        saida = format!("{{time: {nome}}}\n{saida}");
    }
    saida
}

/// Aplica o compasso **indicado pelo usuário** ao relatório.
///
/// `3/4`, `4/4`, `6/8` — o **numerador** é a contagem da barra e o denominador
/// diz a figura. A barra é `(60/bpm) × numerador × 4/denominador` segundos; a
/// "batida" da grade é a fração que o músico conta. O `inicio_s` medido pelo
/// motor é preservado; sem ele (motor absteve), a grade começa em 0.
fn forcar_compasso(relatorio: &mut mir_engine::report::Report, nome: &str) -> Result<(), String> {
    // O período da grade é mais preciso que `tempo.bpm`: 0,3% de diferença
    // desloca a barra quase um segundo em quatro minutos. Só vale quando os
    // dois falam do mesmo pulso; em metade ou dobro fica o `bpm`.
    let periodo_s = relatorio.compasso.periodo_s;
    let medido = 60.0 / periodo_s;
    let bpm = if periodo_s > 0.0 && (medido / relatorio.tempo.bpm - 1.0).abs() < 0.02 {
        medido
    } else {
        relatorio.tempo.bpm
    };
    let (numerador, barra) = barra_do_compasso(nome, bpm)?;
    let compasso = &mut relatorio.compasso;
    // Outra contagem: o tempo 1 que o rastreador ouviu não serve mais.
    if compasso.batidas_por_compasso != numerador {
        compasso.concordancia = None;
        compasso.tempos_s.clear();
    }
    compasso.batidas_por_compasso = numerador;
    compasso.compasso_s = barra;
    // A batida da grade é a figura do numerador (semínima em 4/4, colcheia em 6/8).
    compasso.periodo_s = barra / f32::from(numerador);
    compasso.forcado = true;
    compasso.leitura.batidas = numerador;
    compasso.leitura.compasso_s = barra;
    compasso.leitura.nome = Some(nome.to_owned());
    Ok(())
}

/// Numerador e duração da barra (s) de um compasso `N/D` no andamento `bpm`.
///
/// É **a** conta da grade forçada e da prévia que o músico ouve: as duas usam esta
/// função, então o que ele ouve é a grade que a cifra vai ter. A grade forçada
/// afina o andamento pelo período medido, o que a prévia, curta, não distingue.
fn barra_do_compasso(nome: &str, bpm: f32) -> Result<(u8, f32), String> {
    let (numerador, denominador) = nome
        .split_once('/')
        .ok_or_else(|| format!("compasso inválido: {nome} (esperado 3/4, 4/4 ou 6/8)"))?;
    let numerador: u8 = numerador
        .trim()
        .parse()
        .map_err(|_| format!("compasso inválido: {nome}"))?;
    let denominador: u8 = denominador
        .trim()
        .parse()
        .map_err(|_| format!("compasso inválido: {nome}"))?;
    if numerador == 0 || denominador == 0 {
        return Err(format!("compasso inválido: {nome}"));
    }
    if bpm <= 0.0 {
        return Err("sem andamento para montar a grade".to_owned());
    }
    // Semínima = 60/bpm. A barra tem `numerador` figuras de `4/denominador`
    // semínimas.
    let barra = (60.0 / bpm) * f32::from(numerador) * 4.0 / f32::from(denominador);
    Ok((numerador, barra))
}

/// As notas que a gravação deixa ler para rever a cifra (ADR-0073): dos stems,
/// quando já foi separada; senão, da mixagem. `None` sem o leitor de notas
/// instalado ou quando a leitura falha: aí vale a cifra do detector.
fn notas_para_a_cifra(
    base_dir: &str,
    caminho: &std::path::Path,
    audio: Option<&mir_engine::wav::Audio>,
    baixo_da_mixagem: impl FnOnce() -> Vec<mir_engine::cifra_harmonica::Nota>,
) -> Option<mir_engine::cifra_harmonica::Notas> {
    use mir_engine::cifra_harmonica::{Notas, notas_do_audio, notas_dos_stems};
    let peso = caminho_do_peso_polifonico(base_dir);
    conferir_peso_polifonico(&peso).ok()?;
    let ler = || -> Result<Notas, String> {
        let hash = mir_engine::hash::hash_arquivo(caminho)?;
        let pasta = std::path::Path::new(base_dir).join("stems").join(hash);
        // O manifesto é o último arquivo: sem ele a separação não terminou.
        if pasta.join("manifest.json").is_file() {
            if let Some(notas) = notas_dos_stems(&pasta, &peso)? {
                return Ok(notas);
            }
        }
        let soltas = match audio {
            Some(audio) => notas_do_audio(audio, &peso)?,
            None => notas_do_audio(&mir_engine::decode::abrir(caminho)?, &peso)?,
        };
        Ok(Notas {
            soltas,
            baixo: baixo_da_mixagem(),
            voz: Vec::new(),
        })
    };
    ler()
        .map_err(|erro| eprintln!("cifra pelas notas indisponível: {erro}"))
        .ok()
}

/// As opções da análise de uma gravação da biblioteca: com os stems dela já
/// separados, o detector de acordes não ouve a bateria.
fn opts_da_gravacao(
    base_dir: &str,
    caminho: &std::path::Path,
    acidentes: &str,
) -> mir_engine::Opts {
    let mut opts = opts_com_grafia(acidentes);
    opts.stems = mir_engine::hash::hash_arquivo(caminho)
        .ok()
        .map(|hash| std::path::Path::new(base_dir).join("stems").join(hash));
    opts
}

/// A análise salva pode ser anterior à separação, com a bateria dentro dos
/// acordes: com os stems prontos, eles são ouvidos de novo sem ela. O resto da
/// análise (andamento, compasso e tom escolhidos) fica como está. `None` sem
/// stems ou quando a gravação não abre.
fn ouvir_sem_bateria(
    base_dir: &str,
    caminho: &std::path::Path,
    resumo: &ResumoAnalise,
) -> Option<ResumoAnalise> {
    // A preferência de acidentes já está nos nomes que a análise gravou.
    let acidentes = match acidentes_do_resumo(resumo) {
        mir_engine::chords::Acidentes::Sustenidos => "sustenidos",
        mir_engine::chords::Acidentes::Bemois => "bemois",
    };
    let opts = opts_da_gravacao(base_dir, caminho, acidentes);
    if !opts.stems.as_ref()?.join("manifest.json").is_file() {
        return None;
    }
    let audio = mir_engine::decode::abrir(caminho).ok()?;
    let relatorio = mir_engine::analyze(&audio, &opts);
    let ouvido = resumo_de_analise(&relatorio, resumo.hash_entrada.clone(), audio.metadados);
    let mut novo = resumo.clone();
    novo.acordes = ouvido.acordes;
    Some(novo)
}

/// A grafia em que a análise salva foi escrita.
fn acidentes_do_resumo(resumo: &ResumoAnalise) -> mir_engine::chords::Acidentes {
    let com = |sinal: char| {
        resumo
            .acordes
            .iter()
            .any(|c| c.acorde.chars().skip(1).any(|letra| letra == sinal))
    };
    if com('#') && !com('b') {
        mir_engine::chords::Acidentes::Sustenidos
    } else {
        mir_engine::chords::Acidentes::Bemois
    }
}

/// O resumo salvo com os acordes revistos pelas notas. `None` mantém o resumo
/// como está: sem grade ou nenhum acorde.
fn rever_resumo(
    resumo: &ResumoAnalise,
    notas: &mir_engine::cifra_harmonica::Notas,
) -> Option<ResumoAnalise> {
    use mir_engine::cifra_harmonica::{Entrada, Grade, Ouvido, grafia, rever};
    let compasso = &resumo.compasso;
    // O mesmo tom que grafou os acordes do detector.
    let tom = resumo
        .fundida
        .as_ref()
        .or(resumo.ciclo.as_ref())
        .map_or(resumo.tonalidade.nome.as_str(), |e| e.nome.as_str());
    let ouvidos: Vec<Ouvido> = resumo
        .acordes
        .iter()
        .map(|c| Ouvido {
            inicio_s: c.inicio_s,
            fim_s: c.fim_s,
            nome: &c.acorde,
        })
        .collect();
    let revisao = rever(&Entrada {
        soltas: &notas.soltas,
        voz: &notas.voz,
        baixo: &notas.baixo,
        ouvidos: &ouvidos,
        tom: Some(tom),
        grade: Grade {
            inicio_s: compasso.inicio_s,
            compasso_s: compasso.compasso_s,
            batidas: u8::try_from(compasso.batidas).ok()?,
            tempo_um_ouvido: compasso.tempo_um_ouvido == Some(true),
            tempos_s: compasso.tempos_s.as_deref().unwrap_or_default(),
        },
        duracao_s: resumo.duracao_s,
    });
    if revisao.acordes.is_empty() {
        return None;
    }
    let grafia = grafia(Some(tom), acidentes_do_resumo(resumo));
    let tonica_do_tom = resumo.fundida.as_ref().map(|e| usize::from(e.tonica));
    let mut revisto = resumo.clone();
    revisto.compasso.inicio_s = revisao.inicio_s;
    revisto.acordes = revisao
        .acordes
        .iter()
        .map(|a| {
            let nome = a.nome(grafia);
            TrechoAcorde {
                inicio_s: a.inicio_s,
                fim_s: a.fim_s,
                acorde: nome.clone(),
                confianca: a.confianca,
                origem_terca: "notas".to_owned(),
                grau: tonica_do_tom.map(|t| ((a.tonica + 12 - t % 12) % 12) as u8),
                diatonico: None,
                acorde_avancado: nome,
                extensoes: Vec::new(),
                micro: false,
                posicao_compasso: None,
                deslocamento_tatum: None,
            }
        })
        .collect();
    Some(revisto)
}

/// Salva um **ChordPro** como a notação da obra, preservando a versão (gravação).
///
/// É o escritor do editor e das cifras que chegam prontas (a da banda, a gerada
/// com a letra): cada uma é uma *revisão* (ADR-0040), com a `origem` que a tela
/// declarar (`digitada` por padrão). A cifra **gerada** só passa a ser a em uso se a
/// obra não tinha cifra ou se a em uso já era uma gerada; senão fica guardada ao
/// lado, e o `ResultadoDaCifra` diz isso.
///
/// # Errors
///
/// Devolve erro quando o `id` não serve de nome de arquivo, o ChordPro não
/// parseia ou o índice não pode ser gravado.
pub fn salvar_cifra_texto(
    base_dir: String,
    id: String,
    chordpro: String,
    origem: Option<OrigemDaCifra>,
) -> Result<ResultadoDaCifra, String> {
    let id = id_de_arquivo(&id)?;
    let origem = origem_do_pedido(origem, Origem::Digitada)?;
    let path: &std::path::Path = base_dir.as_ref();
    let dir = path.join(&id);
    // Troca só a **música**: a versão (gravação), a partitura MusicXML, as
    // tablaturas e as tags ficam como estavam. Reconstruir o bundle os descartava,
    // e o manifesto sem a partitura deixava o arquivo dela órfão no disco, o que
    // faz o núcleo recusar ler a biblioteca inteira (`undeclared_file`).
    let bundle = notation_bundle::bundle_store::load_bundle(&dir)
        .map_err(|erro| format!("erro ao carregar a obra {id}: {erro}"))?;
    gravar_a_cifra(path, &id, bundle, &chordpro, origem, None)
}

/// Salva na obra a **cifra de acordes** que o motor já leu — o import deixa de
/// criar uma obra sem notação.
///
/// # Errors
///
/// Devolve erro quando o `id` não serve de nome de arquivo, a obra não existe, a
/// cifra gerada não é ChordPro válido ou o índice não pode ser gravado.
pub fn salvar_cifra_da_analise(
    base_dir: String,
    id: String,
    resumo: ResumoAnalise,
) -> Result<ResultadoDaCifra, String> {
    let id = id_de_arquivo(&id)?;
    let path: &std::path::Path = base_dir.as_ref();
    let dir = path.join(&id);
    let bundle = notation_bundle::bundle_store::load_bundle(&dir)
        .map_err(|erro| format!("erro ao carregar a obra {id}: {erro}"))?;
    gravar_cifra_no_bundle(path, &id, bundle, &resumo)
}

/// O ChordPro que a análise vira, no **tom da obra** (`preferred_key`) ou no
/// melhor tom medido.
///
/// O músico corrige o tom (editor de tom, ADR-0030): a cifra é **transposta pela
/// estrutura em graus**, não reanalisada. O grau é relativo ao tom da análise (o
/// fundido, que o relatório gravou em cada acorde); o destino é o tom da obra.
/// Sem o grau, não se inventa — o nome fica como veio.
fn chordpro_da_analise(titulo: &str, preferido: Option<&str>, resumo: &ResumoAnalise) -> String {
    let classe = |rotulo: &str| -> Option<usize> {
        mir_engine::chords::classe_do_nome(rotulo.trim().trim_end_matches('m'))
    };
    let preferido = preferido
        .map(str::trim)
        .filter(|t| !t.is_empty() && *t != "—");
    let tom = {
        let nome = preferido
            .or_else(|| {
                resumo
                    .fundida
                    .as_ref()
                    .or(resumo.ciclo.as_ref())
                    .map(|e| e.nome.as_str())
            })
            .unwrap_or(resumo.tonalidade.nome.as_str())
            .trim();
        if nome.is_empty() || nome == "—" {
            None
        } else {
            Some(nome)
        }
    };
    let de = resumo.fundida.as_ref().map(|e| usize::from(e.tonica));
    let para = preferido.and_then(classe);
    let acordes: Vec<(f32, String)> = resumo
        .acordes
        .iter()
        // O micro-acorde não entra na cifra simplificada: ele é subordinado ao
        // acorde do compasso (ADR-0030); o avançado o mostra na análise.
        .filter(|trecho| !trecho.micro)
        .map(|trecho| {
            let nome = match (de, para, trecho.grau) {
                (Some(de), Some(para), Some(grau)) if de != para => {
                    mir_engine::sheet::transpor_nome(&trecho.acorde, grau, de, para)
                }
                _ => trecho.acorde.clone(),
            };
            (
                trecho.inicio_s,
                mir_engine::sheet::nome_do_acorde_no_tom(&nome, tom.unwrap_or("—")),
            )
        })
        .collect();
    let secoes: Vec<(f32, f32, Option<String>)> = resumo
        .secoes
        .iter()
        .map(|secao| (secao.inicio_s, secao.fim_s, Some(secao.rotulo.clone())))
        .collect();
    mir_engine::sheet::cifra_de_acordes(&mir_engine::sheet::CifraDeAcordes {
        titulo,
        tom: tom.unwrap_or("—"),
        bpm: resumo.bpm,
        compasso: resumo.compasso.nome_sugerido.as_deref(),
        acordes: &acordes,
        secoes: &secoes,
    })
}

/// Grava a cifra que a análise gerou numa obra já carregada: uma revisão de origem
/// `gerada` (ADR-0040).
///
/// Os **dados da obra** que a cifra não escreve (artista, álbum, ano, faixa,
/// `preferred_key`) são preservados: a cifra é notação, não a ficha inteira. E a
/// gerada **não troca o trabalho do músico**: com uma cifra dele em uso, ela fica
/// guardada ao lado, e o resultado diz `em_uso: false`.
fn gravar_cifra_no_bundle(
    path: &std::path::Path,
    id: &str,
    bundle: notation_bundle::bundle::SongBundle,
    resumo: &ResumoAnalise,
) -> Result<ResultadoDaCifra, String> {
    let titulo = bundle.title().to_owned();
    let preferido = bundle.song().metadata.get("preferred_key").cloned();
    let gravacao = bundle
        .versao()
        .gravacao()
        // Só a gravação que foi analisada: outro arquivo daria outras notas.
        .filter(|g| g.hash() == resumo.hash_entrada)
        .map(|g| std::path::Path::new(g.caminho()))
        .filter(|caminho| caminho.is_file());
    let ouvido =
        gravacao.and_then(|caminho| ouvir_sem_bateria(&path.to_string_lossy(), caminho, resumo));
    let resumo = ouvido.as_ref().unwrap_or(resumo);
    let revisto = gravacao
        .filter(|_| resumo.compasso.compasso_s > 0.0)
        .and_then(|caminho| {
            let baixo = || {
                resumo
                    .linha_baixo
                    .iter()
                    .map(|n| mir_engine::cifra_harmonica::Nota {
                        inicio_s: n.inicio_s,
                        fim_s: n.fim_s,
                        midi: n.midi,
                        forca: n.confianca,
                    })
                    .collect()
            };
            let notas = notas_para_a_cifra(&path.to_string_lossy(), caminho, None, baixo)?;
            rever_resumo(resumo, &notas)
        });
    let resumo = revisto.as_ref().unwrap_or(resumo);
    let chordpro = chordpro_da_analise(&titulo, preferido.as_deref(), resumo);
    let mut song = ChordProParser::parse(&chordpro).map_err(|e| format!("cifra inválida: {e}"))?;
    for (chave, valor) in &bundle.song().metadata {
        song.metadata
            .entry(chave.clone())
            .or_insert_with(|| valor.clone());
    }
    // A **versão** (gravação vinculada, tom, intérprete), a partitura e as
    // tablaturas são preservadas: a cifra é notação nova da mesma manifestação,
    // não uma obra nova.
    let cifra = notation_bundle::chordpro::write(&song);
    gravar_a_cifra(path, id, bundle, &cifra, Origem::Gerada, None)
}

/// Lê o índice da biblioteca tratando **apenas** o índice ausente como vazio.
///
/// A primeira gravação acontece num diretório sem `library.json`, então ausência
/// ali é o caso normal. Qualquer outro erro — JSON corrompido, `schema_version`
/// desconhecido, bundle que o índice lista e não existe — sobe como erro: tratar
/// isso como "biblioteca vazia" recriaria o índice por cima e perderia as obras.
pub(crate) fn indice_atual(dir: &std::path::Path) -> Result<Library, String> {
    let ausente = notation_bundle::bundle_store::LIBRARY_FILE;
    match notation_bundle::bundle_store::load_library(dir) {
        Ok(library) => Ok(library),
        Err(notation_bundle::bundle_store::StoreError::MissingFile { path })
            if path == dir.join(ausente) =>
        {
            Ok(Library::new())
        }
        Err(erro) => Err(format!(
            "erro ao ler a biblioteca: {erro} ({})",
            erro.message_key()
        )),
    }
}

/// Carrega uma cifra da biblioteca local e devolve o ChordPro.
///
/// # Errors
///
/// Devolve erro quando o `id` não serve de nome de arquivo, quando o diretório
/// não existe ou o bundle está corrompido.
pub fn carregar_da_biblioteca(base_dir: String, id: String) -> Result<String, String> {
    let id = id_de_arquivo(&id)?;
    let path: &std::path::Path = base_dir.as_ref();
    let bundle = notation_bundle::bundle_store::load_bundle(&path.join(&id))
        .map_err(|e| format!("erro ao carregar: {e}"))?;
    Ok(notation_bundle::chordpro::write(bundle.song()))
}

/// Lista os IDs das músicas na biblioteca local.
///
/// Lê o arquivo `library.json` no diretório base. Cada resumo traz o `id` da
/// obra, que é o identificador que a agenda grava — o título não o substitui.
///
/// # Errors
///
/// Devolve erro quando o índice não existe ou está corrompido.
pub fn listar_biblioteca(base_dir: String) -> Result<Vec<SongSummary>, String> {
    let path: &std::path::Path = base_dir.as_ref();
    let library = notation_bundle::bundle_store::load_library(path)
        .map_err(|e| format!("erro ao listar: {e}"))?;

    Ok(library.iter().map(summary_do_bundle).collect())
}

/// Onde a obra removida espera, inteira, enquanto a remoção ainda tem volta. A
/// pasta fica fora do índice e nenhuma leitura da biblioteca ou do backup a trata
/// como obra: ela não tem `meta.json`.
const PASTA_DAS_REMOVIDAS: &str = ".removidas";

/// Este nome abre a [`PASTA_DAS_REMOVIDAS`]? O disco do Mac e o do Windows não
/// distinguem maiúsculas, e o Windows ignora o ponto e o espaço do fim.
pub(crate) fn e_a_pasta_das_removidas(nome: &str) -> bool {
    nome.trim_end_matches(['.', ' '])
        .eq_ignore_ascii_case(PASTA_DAS_REMOVIDAS)
}

/// Apaga uma pasta e o que houver dentro. Pasta que não existe já está apagada.
fn apagar_pasta(pasta: &std::path::Path) -> Result<(), String> {
    match std::fs::remove_dir_all(pasta) {
        Err(erro) if erro.kind() != std::io::ErrorKind::NotFound => {
            Err(format!("erro ao apagar {}: {erro}", pasta.display()))
        }
        _ => Ok(()),
    }
}

/// `true` quando o evento é anterior a `hoje` (dois `AAAA-MM-DD` válidos).
///
/// Sem data ou sem relógio do chamador, o evento **bloqueia** a remoção: o
/// núcleo só libera o que consegue provar que já passou.
fn evento_anterior_a(data: Option<&str>, hoje: Option<&str>) -> bool {
    let (Some(data), Some(hoje)) = (data, hoje) else {
        return false;
    };
    let (Some(dia), Some(hoje)) = (
        crate::agenda_ics::partes_da_data(data),
        crate::agenda_ics::partes_da_data(hoje),
    ) else {
        return false;
    };
    dia < hoje
}

/// Tira uma obra da biblioteca, **com volta** (E-016 F0.7).
///
/// A pasta inteira (cifra, histórico, anotação, ficha de direitos e o vínculo da
/// gravação) passa para `.removidas/<id>`. Dali, [`desfazer_remocao`] a devolve, e
/// [`apagar_removida`] a apaga. O que sobrar sai na próxima abertura do app
/// ([`garantir_biblioteca`]).
///
/// Evento que ainda vai acontecer (ou sem data, ou sem `hoje` do chamador) bloqueia
/// a remoção e é nomeado no erro. Evento **passado** não bloqueia: antes de apagar
/// da biblioteca, cada execução dele guarda o título e o tom da obra (o tom da
/// cifra entra quando o evento não declarou um), e a agenda continua legível sem
/// depender do bundle. A agenda não é reescrita se a obra não estiver nela.
///
/// O índice é gravado **antes** de a pasta sair. Um corte no meio deixa uma pasta
/// que ninguém lista; na ordem contrária, deixaria um índice que cita uma obra
/// ausente, e a biblioteca inteira não abriria.
///
/// # Errors
///
/// Devolve erro quando o `id` não serve de nome de arquivo ou não é de uma obra,
/// quando a obra é usada por evento não passado, quando `hoje` não é uma data
/// válida, quando o índice/agenda não pode ser lido/gravado ou quando a pasta não
/// pode sair do lugar.
pub fn remover_da_biblioteca(
    base_dir: String,
    id: String,
    hoje: Option<String>,
) -> Result<(), String> {
    // CRÍTICO: com um id como `..`, a pasta movida seria outra. O guard tem de vir
    // ANTES de montar o caminho.
    let id = id_de_arquivo(&id)?;
    if let Some(data) = hoje.as_deref() {
        if crate::agenda_ics::partes_da_data(data).is_none() {
            return Err(format!(
                "data de hoje inválida (esperado AAAA-MM-DD): {data:?}"
            ));
        }
    }
    let path: &std::path::Path = base_dir.as_ref();
    let song_id =
        notation_bundle::bundle::SongId::new(&id).map_err(|e| format!("id inválido: {e}"))?;

    let mut library = indice_atual(path)?;
    let mut agendas =
        notation_bundle::bundle_store::load_setlists(path, &library).map_err(|erro| {
            format!(
                "erro ao ler a agenda em {}: {erro} ({})",
                path.join("setlists").display(),
                erro.message_key()
            )
        })?;
    let referenciam = |agenda: &notation_bundle::bundle::Setlist| {
        agenda
            .entries()
            .iter()
            .any(|execucao| execucao.song() == &song_id)
    };
    if let Some(evento) = agendas
        .iter()
        .find(|agenda| referenciam(agenda) && !evento_anterior_a(agenda.data(), hoje.as_deref()))
    {
        return Err(format!(
            "obra usada na agenda: {} — remova a execução do evento primeiro",
            evento.name()
        ));
    }

    let obra = library
        .get(&song_id)
        .ok_or_else(|| format!("obra não encontrada: {id}"))?;
    let titulo = obra.title().to_owned();
    let tom = obra.key().map(str::to_owned);
    // Primeiro fixa o que os eventos passados precisam; se a gravação de uma
    // agenda falhar, o bundle ainda está intacto e nada se perde.
    for agenda in &mut agendas {
        if !referenciam(agenda) {
            continue;
        }
        if agenda.fixar_obra_removida(&song_id, &titulo, tom.as_deref()) > 0 {
            let arquivo = path
                .join(notation_bundle::bundle_store::SETLISTS_DIR)
                .join(format!("{}.json", agenda.id().as_str()));
            notation_bundle::bundle_store::save_setlist(&arquivo, agenda).map_err(|erro| {
                format!(
                    "erro ao guardar a música no evento {}: {erro}",
                    agenda.name()
                )
            })?;
        }
    }

    let ids: Vec<_> = library.iter().map(|obra| obra.id().clone()).collect();
    // `setlists` e `stems` também servem de nome de pasta: só sai o que é obra.
    if library.remove(&song_id).is_none() {
        return Err(format!("obra não encontrada: {id}"));
    }
    let removidas = path.join(PASTA_DAS_REMOVIDAS);
    let destino = removidas.join(&id);
    apagar_pasta(&destino)?;
    std::fs::create_dir_all(&removidas).map_err(|e| format!("erro ao remover: {e}"))?;
    notation_bundle::bundle_store::save_library(path, &library)
        .map_err(|e| format!("erro ao salvar o índice: {e}"))?;
    std::fs::rename(path.join(&id), &destino).map_err(|erro| {
        // A pasta não saiu do lugar: a obra continua na biblioteca.
        match notation_bundle::bundle_store::write_library_ids(path, ids) {
            Ok(()) => format!("erro ao remover: {erro}"),
            Err(indice) => format!("erro ao remover: {erro}; e ao refazer o índice: {indice}"),
        }
    })
}

/// Desfaz a remoção: a pasta volta inteira para o lugar, e a obra, para o índice.
///
/// # Errors
///
/// Devolve erro quando o `id` não serve de nome de arquivo, quando não há obra
/// removida com ele, quando outra obra já ocupou o lugar ou quando o disco recusa.
/// Nesses casos nada muda, e a obra continua entre as removidas.
pub fn desfazer_remocao(base_dir: String, id: String) -> Result<(), String> {
    let id = id_de_arquivo(&id)?;
    let path: &std::path::Path = base_dir.as_ref();
    let removida = path.join(PASTA_DAS_REMOVIDAS).join(&id);
    if !removida.is_dir() {
        return Err(format!("não há obra removida com o id {id}"));
    }
    let lugar = path.join(&id);
    if lugar.exists() {
        return Err(format!("já existe outra obra com o id {id}"));
    }
    let mut ids = Vec::new();
    for outra in notation_bundle::bundle_store::read_library_ids(path)
        .map_err(|e| format!("erro ao ler o índice: {e}"))?
        .into_iter()
        .chain([id])
    {
        ids.push(
            notation_bundle::bundle::SongId::new(outra).map_err(|e| format!("id inválido: {e}"))?,
        );
    }
    std::fs::rename(&removida, &lugar).map_err(|e| format!("erro ao devolver a obra: {e}"))?;
    notation_bundle::bundle_store::write_library_ids(path, ids).map_err(|erro| {
        // Fora do índice, a pasta no lugar seria uma obra que ninguém vê.
        match std::fs::rename(&lugar, &removida) {
            Ok(()) => format!("erro ao salvar o índice: {erro}"),
            Err(volta) => format!("erro ao salvar o índice: {erro}; e ao recuar: {volta}"),
        }
    })
}

/// Apaga de vez uma obra removida: é o fim do prazo de desfazer. Obra que já foi
/// apagada, ou que voltou para a biblioteca, não é erro.
///
/// # Errors
///
/// Devolve erro quando o `id` não serve de nome de arquivo ou quando a pasta não
/// pode ser apagada.
pub fn apagar_removida(base_dir: String, id: String) -> Result<(), String> {
    let id = id_de_arquivo(&id)?;
    let base = std::path::Path::new(&base_dir);
    apagar_pasta(&base.join(PASTA_DAS_REMOVIDAS).join(&id))?;
    apagar_audio_sem_obra(base, &id)
}

// ── Análise persistida: o `analise.json` lateral (E-005 F1.3) ──────────────
//
// A análise fica FORA do diretório do bundle (`<base_dir>/analises/<id>.json`),
// em irmão dele: o `bundle_store` recusa arquivo não declarado no manifesto, e
// acoplar `notation_bundle` aos tipos do MIR seria o caminho errado. O `hash`
// de entrada é o que liga a análise ao áudio e a **invalida** quando ele muda.

/// A análise de uma música como volta do disco, com a validade do hash.
#[derive(Debug, Clone)]
pub struct AnaliseSalva {
    pub resumo: ResumoAnalise,
    /// O arquivo de áudio analisado, como foi declarado.
    pub caminho_audio: String,
    /// O sha256 da entrada no momento da análise.
    pub hash_entrada: String,
    /// `true` só quando o áudio ainda existe **e** o hash confere — senão a
    /// análise está desatualizada e a tela deve reanalisar.
    pub valida: bool,
}

/// O que vai no `analise.json` — o formato em disco, versionado.
#[derive(Debug, serde::Serialize, serde::Deserialize)]
struct AnaliseNoDisco {
    schema_version: u32,
    hash_entrada: String,
    caminho_audio: String,
    resumo: ResumoAnalise,
}

/// O caminho do `analise.json` de uma obra, validando o `id` (nome de arquivo).
fn caminho_da_analise(base_dir: &str, id: &str) -> Result<std::path::PathBuf, String> {
    let id = id_de_arquivo(id)?;
    Ok(std::path::Path::new(base_dir)
        .join("analises")
        .join(format!("{id}.json")))
}

/// A leitura contada pelo dobro ou pela metade: o andamento, a barra e as
/// batidas mudam juntos (ADR-0075).
#[flutter_rust_bridge::frb(sync)]
pub fn andamento_na_oitava(mut resumo: ResumoAnalise, dobrar: bool) -> ResumoAnalise {
    let fator = if dobrar { 2.0 } else { 0.5 };
    resumo.bpm *= fator;
    resumo.andamento_escolhido = Some(resumo.bpm);
    resumo.compasso.compasso_s /= fator;
    if let Some(tempos) = &mut resumo.compasso.tempos_s {
        *tempos = mir_engine::batidas::na_oitava(tempos, dobrar);
    }
    resumo
}

/// O andamento que o músico escolheu para esta gravação, se escolheu.
fn andamento_escolhido(base_dir: &str, hash: &str) -> Option<f32> {
    let salva = ler_analise(base_dir.to_owned(), hash.to_owned()).ok()??;
    salva.resumo.andamento_escolhido
}

/// Salva a análise de uma música no `analise.json` lateral (F1.3).
///
/// O `id` identifica a obra na biblioteca; o arquivo fica em
/// `<base_dir>/analises/<id>.json`. Salvar de novo o mesmo `id` atualiza.
///
/// # Errors
///
/// Devolve erro quando o `id` não serve de nome de arquivo, o diretório não pode
/// ser criado, o JSON não serializa ou o arquivo não pode ser gravado.
pub fn salvar_analise(
    base_dir: String,
    caminho_audio: String,
    resumo: ResumoAnalise,
) -> Result<(), String> {
    // A chave é o **hash do conteúdo** (ADR-0025): o mesmo áudio não guarda duas
    // análises. O id deixou de ser o nome do arquivo.
    let arquivo = caminho_da_analise(&base_dir, &resumo.hash_entrada)?;
    if let Some(pai) = arquivo.parent() {
        std::fs::create_dir_all(pai)
            .map_err(|erro| format!("erro ao criar {}: {erro}", pai.display()))?;
    }
    let conteudo = AnaliseNoDisco {
        schema_version: 1,
        hash_entrada: resumo.hash_entrada.clone(),
        caminho_audio,
        resumo,
    };
    let json = serde_json::to_string_pretty(&conteudo)
        .map_err(|erro| format!("erro ao serializar a análise: {erro}"))?;
    std::fs::write(&arquivo, json)
        .map_err(|erro| format!("erro ao gravar {}: {erro}", arquivo.display()))
}

/// Lê a análise salva de uma música, com a validade do hash (F1.3).
///
/// `Ok(None)` é o caso normal de "ainda não há análise para esta obra" — **não**
/// é erro. A `valida` é `false` quando o áudio sumiu ou o hash mudou: a tela usa
/// isso para decidir reanalisar em vez de mostrar número velho.
///
/// # Errors
///
/// Devolve erro quando o `id` não serve de nome de arquivo, o arquivo existe e
/// não pode ser lido, ou o JSON está corrompido.
pub fn ler_analise(base_dir: String, hash: String) -> Result<Option<AnaliseSalva>, String> {
    let arquivo = caminho_da_analise(&base_dir, &hash)?;
    if !arquivo.is_file() {
        return Ok(None);
    }
    let texto = std::fs::read_to_string(&arquivo)
        .map_err(|erro| format!("erro ao ler {}: {erro}", arquivo.display()))?;
    let conteudo: AnaliseNoDisco = serde_json::from_str(&texto)
        .map_err(|erro| format!("análise inválida em {hash}: {erro}"))?;
    // O arquivo analisado pode ter saído do cache do celular: a gravação
    // guardada na biblioteca é o mesmo conteúdo.
    let caminho_audio = if std::path::Path::new(&conteudo.caminho_audio).is_file() {
        conteudo.caminho_audio
    } else {
        gravacao_de_mesmo_conteudo(&base_dir, &conteudo.hash_entrada)
            .unwrap_or(conteudo.caminho_audio)
    };
    let valida = hash_do_arquivo(&caminho_audio)
        .map(|hash| hash == conteudo.hash_entrada)
        .unwrap_or(false);
    Ok(Some(AnaliseSalva {
        resumo: conteudo.resumo,
        caminho_audio,
        hash_entrada: conteudo.hash_entrada,
        valida,
    }))
}

// ── Stems: separação com cache por hash (E-005 F2.1) ───────────────────────
//
// A doutrina de 2026-11-30: o separador **não é determinístico** (difere em 1 LSB
// entre execuções), então separa-se **uma vez por faixa** e guarda-se sob o hash
// da entrada; com o stem fixo, tudo a jusante é determinístico. O cache é o que
// torna a não-determinação inócua — e o que evita pagar a separação de novo.

/// O sha256 do ONNX `htdemucs_6s` — **alias da constante do motor**, para não
/// existir uma segunda verdade entre a ponte e o `models/MANIFEST.toml`
/// (o teste `pesos_do_manifest_concordam_com_as_constantes` prova as três).
/// O relatório declara QUAL modelo separou — previsibilidade por versão.
const HASH_MODELO_HTDEMUCS_6S: &str = mir_engine::stems_onnx::PESOS_SHA256;
const SEPARADOR: &str = "htdemucs_6s";

/// Os stems separados, com o separador e o hash da entrada (previsibilidade).
#[derive(Debug, Clone)]
pub struct Stems {
    /// O diretório do cache desta entrada (`<base_dir>/stems/<hash>`).
    pub diretorio: String,
    pub voz: String,
    pub bateria: String,
    pub baixo: String,
    pub outros: String,
    pub guitarra: String,
    pub piano: String,
    /// O sha256 da entrada — a chave do cache.
    pub hash_entrada: String,
    /// O sha256 do modelo que separou.
    pub hash_modelo: String,
    /// Qual separador (`htdemucs_6s`).
    pub separador: String,
    /// `true` quando veio do cache (não separou de novo).
    pub cacheado: bool,
}

/// O manifesto do cache — invalida quando o **modelo** muda.
#[derive(Debug, serde::Serialize, serde::Deserialize)]
struct ManifestStems {
    schema_version: u32,
    /// Revisão do pipeline (ausente nos manifestos antigos = 0). O hash dos
    /// pesos não muda quando o código de entrada/chunk é corrigido; sem esta
    /// revisão um cache pré-2026-12-08 continuaria servindo stems trocados.
    #[serde(default)]
    revisao: u32,
    hash_entrada: String,
    hash_modelo: String,
    separador: String,
}

/// Monta o `Stems` a partir do diretório de cache e dos hashes.
fn stems_do_diretorio(diretorio: &std::path::Path, hash_entrada: &str, cacheado: bool) -> Stems {
    let arq = |nome: &str| {
        diretorio
            .join(format!("{nome}.wav"))
            .to_string_lossy()
            .into_owned()
    };
    Stems {
        diretorio: diretorio.to_string_lossy().into_owned(),
        bateria: arq("drums"),
        baixo: arq("bass"),
        outros: arq("other"),
        voz: arq("vocals"),
        guitarra: arq("guitar"),
        piano: arq("piano"),
        hash_entrada: hash_entrada.to_owned(),
        hash_modelo: HASH_MODELO_HTDEMUCS_6S.to_owned(),
        separador: SEPARADOR.to_owned(),
        cacheado,
    }
}

/// Os **cinco stems do produto** (ADR-0033), com o aviso medido do stem de
/// cordas.
#[derive(Debug, Clone)]
pub struct Grupos {
    pub drums: String,
    pub baixo: String,
    pub voz: String,
    /// `piano + other` — o que o tecladista toca (órgão, piano, pads, strings).
    pub teclado: String,
    /// `guitar` — guitarra e violão.
    pub cordas: String,
    /// `Some` quando o stem de cordas contém conteúdo de teclado. Piano e
    /// guitarra são **cordofones**: um piano brilhante cai em `guitar` (medido:
    /// `ig_Clm`, centroide 957 Hz × 922 Hz da guitarra, 80,2% em `guitar`).
    pub aviso_cordas: Option<String>,
    /// `Some` quando o stem de teclado **não é teclado**: a regra de identidade
    /// leu `Corda` (é vazamento de corda/voz, não teclado). A tela entrega o stem
    /// **mudo por padrão**, com opção de ouvir mesmo assim.
    pub aviso_teclado: Option<String>,
    /// Realce de **presença** de escuta para o teclado, em dB (0 quando não há
    /// teclado). Aplicado ao ouvir, nunca ao arquivo.
    pub presenca_teclado_db: f32,
    /// Ganho de **escuta** por stem, em dB — para ouvir os cinco no mesmo nível.
    /// **Não** altera os arquivos: é preset de audição, com portão de conteúdo
    /// e teto, medido em LUFS (ADR-0033).
    pub ganhos: Ganhos,
}

/// Ganho de escuta por stem, em dB. `0,0` = sem alteração (já no alvo, ou o
/// stem está abaixo do piso de silêncio).
#[derive(Debug, Clone, Copy)]
pub struct Ganhos {
    pub drums: f32,
    pub baixo: f32,
    pub voz: f32,
    pub teclado: f32,
    pub cordas: f32,
}

/// Teto do ganho de escuta: um stem quase mudo não é amplificado 30 dB (isso
/// levantaria artefato de extração junto com o conteúdo).
const GANHO_MAX_DB: f32 = 12.0;

/// LUFS integrado do arquivo; `-120` quando não dá para ler.
fn lufs_do_arquivo(caminho: &std::path::Path) -> f64 {
    mir_engine::wav::ler_arquivo(caminho).map_or(-120.0, |audio| {
        mir_engine::dynamics::analyze(&audio.amostras, audio.taxa).lufs_integrado
    })
}

/// Calcula os ganhos de escuta a partir dos LUFS: o mais forte fica em 0 dB e os
/// outros sobem até ele, com **teto** e **portão** (`SILENCIO_LUFS`).
fn ganhos_de_escuta(niveis: [f64; 5]) -> Ganhos {
    let silencio = mir_engine::stems::SILENCIO_LUFS;
    let alvo = niveis
        .iter()
        .copied()
        .filter(|l| *l > silencio)
        .fold(-120.0f64, f64::max);
    let ganho = |l: f64| -> f32 {
        if l <= silencio {
            0.0
        } else {
            ((alvo - l) as f32).clamp(0.0, GANHO_MAX_DB)
        }
    };
    Ganhos {
        drums: ganho(niveis[0]),
        baixo: ganho(niveis[1]),
        voz: ganho(niveis[2]),
        teclado: ganho(niveis[3]),
        cordas: ganho(niveis[4]),
    }
}

/// Agrupa os seis stems nos **cinco** do produto (ADR-0033).
///
/// `teclado = piano + other` e `cordas = guitar`; `drums`, `bass` e `vocals` são
/// entregues **como estão** — bateria, baixo e voz não se tocam. O `bass` **não**
/// entra no teclado: a variante que somava baixo recuperava 1,4 dB num piano e
/// foi recusada.
/// Aplica a **presença de escuta** do teclado (ADR-0033, item 6) e grava
/// `saida`.
///
/// O arquivo do stem continua **cru**: o realce vai para um arquivo ao lado
/// (`<stem>_presenca.wav`), que o player abre no lugar do cru quando o toggle
/// está ligado na tela. `ganho_db` é o ganho no centro da banda de 1,2–5 kHz —
/// o A/B de escuta validou **+6 dB** (3/3 com teclado), e o valor vem do
/// `Grupos::presenca_teclado_db`.
///
/// Fica na ponte (e não no app) porque o `just_audio` **não tem EQ no iOS** —
/// `DarwinAudioEffect` é mixin vazio (medido em 2026-12-09). O render no núcleo
/// vale nos três alvos e é provado por teste.
///
/// # Errors
///
/// Decodificação não suportada ou falha de escrita.
pub fn aplicar_presenca(entrada: String, saida: String, ganho_db: f64) -> Result<(), String> {
    mir_engine::presenca::aplicar_em_arquivo(
        std::path::Path::new(&entrada),
        std::path::Path::new(&saida),
        ganho_db as f32,
    )
}

pub fn agrupar_stems(stems: Stems) -> Result<Grupos, String> {
    let dir = std::path::PathBuf::from(&stems.diretorio);
    agrupar_em(&dir, &stems)
}

fn agrupar_em(dir: &std::path::Path, stems: &Stems) -> Result<Grupos, String> {
    let teclado = dir.join("teclado.wav");
    let cordas = dir.join("cordas.wav");
    if !teclado.is_file() {
        let canais = [
            mir_engine::mixdown::CanalMix {
                caminho: std::path::PathBuf::from(&stems.piano),
                ganho: 1.0,
            },
            mir_engine::mixdown::CanalMix {
                caminho: std::path::PathBuf::from(&stems.outros),
                ganho: 1.0,
            },
        ];
        // Grava num temporário e renomeia: um agrupamento interrompido não pode
        // virar um WAV "cacheado" pela metade.
        let temporario = teclado.with_extension("wav.part");
        mir_engine::mixdown::mixar(&canais, &temporario)?;
        std::fs::rename(&temporario, &teclado)
            .map_err(|erro| format!("erro ao promover {}: {erro}", teclado.display()))?;
    }
    if !cordas.is_file() {
        std::fs::copy(&stems.guitarra, &cordas)
            .map_err(|erro| format!("erro ao copiar o stem de cordas: {erro}"))?;
    }
    let aviso_cordas = aviso_de_cordas(&cordas);
    let familia_teclado = familia_do_arquivo(&teclado);
    let aviso_teclado = aviso_de_teclado(familia_teclado);
    let presenca_teclado_db = if aviso_teclado.is_some() { 0.0 } else { 6.0 };
    let ganhos = ganhos_de_escuta([
        lufs_do_arquivo(std::path::Path::new(&stems.bateria)),
        lufs_do_arquivo(std::path::Path::new(&stems.baixo)),
        lufs_do_arquivo(std::path::Path::new(&stems.voz)),
        lufs_do_arquivo(&teclado),
        lufs_do_arquivo(&cordas),
    ]);
    Ok(Grupos {
        drums: stems.bateria.clone(),
        baixo: stems.baixo.clone(),
        voz: stems.voz.clone(),
        teclado: teclado.to_string_lossy().into_owned(),
        cordas: cordas.to_string_lossy().into_owned(),
        aviso_cordas,
        aviso_teclado,
        presenca_teclado_db,
        ganhos,
    })
}

/// O aviso a partir da família medida. Função **pura**, provada nos dois sentidos.
fn aviso_por_familia(familia: mir_engine::identidade::Familia) -> Option<String> {
    use mir_engine::identidade::Familia;
    matches!(familia, Familia::Teclado | Familia::TecladoSustentado)
        .then(|| "o stem de cordas contém conteúdo de teclado (piano brilhante ou pad)".to_owned())
}

fn familia_do_arquivo(caminho: &std::path::Path) -> Option<mir_engine::identidade::Familia> {
    let audio = mir_engine::decode::abrir(caminho).ok()?;
    Some(mir_engine::identidade::familia(&audio).familia)
}

fn aviso_de_cordas(caminho: &std::path::Path) -> Option<String> {
    aviso_por_familia(familia_do_arquivo(caminho)?)
}

/// Quando a regra lê `Corda`, o stem de teclado **pode** ser vazamento de corda
/// ou de voz: a tela avisa e não bloqueia, porque a regra também lê `Corda` em
/// teclado de verdade (medido em 2026-12-27). `Indefinido` não avisa — o órgão
/// real mede assim.
fn aviso_de_teclado(familia: Option<mir_engine::identidade::Familia>) -> Option<String> {
    matches!(familia, Some(mir_engine::identidade::Familia::Corda))
        .then(|| "teclado incerto: pode ser vazamento de corda/voz".to_owned())
}

/// O que o descritor de material afirma para o **músico** (ADR-0019, emenda
/// 2026-12-13): `Violao` cobre nylon e aço; a subdivisão fica em `detalhe`.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum MaterialPublico {
    Piano,
    Violao,
    Guitarra,
    Indefinido,
}

/// O detalhe interno do violão, só quando o motor tem evidência forte.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum MaterialDetalhe {
    Nylon,
    Aco,
}

/// O resultado do descritor de material para uma gravação.
#[derive(Debug, Clone, PartialEq)]
pub struct MaterialResumo {
    pub publico: MaterialPublico,
    pub detalhe: Option<MaterialDetalhe>,
    /// Probabilidade média do binário **piano × corda**.
    pub piano: f32,
    /// Probabilidade média de **violão** (nylon + aço) no modelo de 4 classes.
    pub violao: f32,
    /// Probabilidade média de **guitarra elétrica** no modelo de 4 classes.
    pub guitarra: f32,
    /// A probabilidade da classe pública escolhida (ou a maior, se indefinido).
    pub confianca: f32,
    /// Quantas notas entraram na decisão.
    pub notas: u32,
}

/// A regra pública **piano primeiro**: p(piano) ≥ 0,50 → piano; senão violão
/// (nylon + aço) ou guitarra, com **abstenção** quando nenhum passa de 0,45.
/// Calibração multinomial da confiança pública (piano/violão/guitarra),
/// ajustada nos 92 arquivos OOF: ECE 0,131 → 0,010. A **decisão** continua nas
/// regras de `material_publico` (scores crus); só a confiança exibida muda.
/// Entrada: `[logit(p_piano), logit(p_violao), logit(p_guitarra)]`.
fn calibrar_publico(p_piano: f32, p_violao: f32, p_guitarra: f32) -> [f32; 3] {
    const W: [[f32; 3]; 3] = [
        [0.951_487, -0.578_162, -0.192_536],
        [-0.794_299, 0.874_053, -1.017_656],
        [-0.157_188, -0.295_892, 1.210_191],
    ];
    const B: [f32; 3] = [0.066_016, -2.155_281, 2.089_266];
    let logit = |v: f32| {
        let v = v.clamp(1e-6, 1.0 - 1e-6);
        (v / (1.0 - v)).ln()
    };
    let x = [logit(p_piano), logit(p_violao), logit(p_guitarra)];
    let mut z = [0.0f32; 3];
    for (i, zi) in z.iter_mut().enumerate() {
        *zi = B[i] + (0..3).map(|j| W[i][j] * x[j]).sum::<f32>();
    }
    let max = z.iter().copied().fold(f32::NEG_INFINITY, f32::max);
    let mut e = [0.0f32; 3];
    let mut soma = 0.0f32;
    for (i, ei) in e.iter_mut().enumerate() {
        *ei = (z[i] - max).exp();
        soma += *ei;
    }
    [e[0] / soma, e[1] / soma, e[2] / soma]
}

fn material_publico(p_piano: f32, p4: [f32; 4], notas: u32) -> MaterialResumo {
    let p_violao = p4[0] + p4[2]; // aço + nylon
    let p_guitarra = p4[1];
    let maior = p_piano.max(p_violao).max(p_guitarra);
    if p_piano >= 0.50 {
        return MaterialResumo {
            publico: MaterialPublico::Piano,
            detalhe: None,
            piano: p_piano,
            violao: p_violao,
            guitarra: p_guitarra,
            confianca: p_piano,
            notas,
        };
    }
    if p_violao >= 0.45 && p_violao >= p_guitarra {
        let detalhe = if p4[0] >= 0.45 && p4[0] >= p4[2] {
            Some(MaterialDetalhe::Aco)
        } else if p4[2] >= 0.45 {
            Some(MaterialDetalhe::Nylon)
        } else {
            None
        };
        return MaterialResumo {
            publico: MaterialPublico::Violao,
            detalhe,
            piano: p_piano,
            violao: p_violao,
            guitarra: p_guitarra,
            confianca: p_violao,
            notas,
        };
    }
    if p_guitarra >= 0.45 {
        return MaterialResumo {
            publico: MaterialPublico::Guitarra,
            detalhe: None,
            piano: p_piano,
            violao: p_violao,
            guitarra: p_guitarra,
            confianca: p_guitarra,
            notas,
        };
    }
    MaterialResumo {
        publico: MaterialPublico::Indefinido,
        detalhe: None,
        piano: p_piano,
        violao: p_violao,
        guitarra: p_guitarra,
        confianca: maior,
        notas,
    }
}

/// O veredito do gate de mix (regra medida em 2026-12-09/12): voz ≥ 8% é
/// canção com seção rítmica; bateria ≥ 5% é mix instrumental; piano e guitarra
/// ≥ 25% juntos é duo instrumental. Devolve `(rótulo, razão)`.
fn veredito_de_mix(voz: f32, bateria: f32, piano: f32, guitarra: f32) -> (String, String) {
    if voz >= 0.08 {
        (
            "mix".to_owned(),
            format!("voz {:.1}% — canção com seção rítmica", voz * 100.0),
        )
    } else if voz >= 0.04 {
        (
            "suspeita".to_owned(),
            format!("voz {:.1}% — ouvir antes de aceitar", voz * 100.0),
        )
    } else if bateria >= 0.05 {
        (
            "mix".to_owned(),
            format!("bateria {:.1}% — mix instrumental (banda)", bateria * 100.0),
        )
    } else if piano >= 0.25 && guitarra >= 0.25 {
        (
            "mix".to_owned(),
            format!(
                "piano {:.0}% e guitarra {:.0}% — mix de dois instrumentos",
                piano * 100.0,
                guitarra * 100.0
            ),
        )
    } else {
        (
            "aceita".to_owned(),
            format!("voz {:.1}% e bateria {:.1}%", voz * 100.0, bateria * 100.0),
        )
    }
}

fn rms_das_amostras(amostras: &[f32]) -> f32 {
    if amostras.is_empty() {
        return 0.0;
    }
    let passo = 8;
    let mut soma = 0.0f64;
    let mut contados = 0usize;
    for v in amostras.iter().step_by(passo) {
        soma += f64::from(*v) * f64::from(*v);
        contados += 1;
    }
    if contados == 0 {
        0.0
    } else {
        (soma / contados as f64).sqrt() as f32
    }
}

/// Resultado do gate de mix por stems.
#[derive(Debug, Clone)]
pub struct TriagemDeMix {
    /// `mix`, `suspeita`, `aceita` ou `sem_stems`.
    pub rotulo: String,
    pub razao: String,
    pub voz: f32,
    pub bateria: f32,
    pub piano: f32,
    pub guitarra: f32,
}

/// Gate de mix **por stems** (o único confiável: densidade/HPSS não separam).
/// Lê o cache `<base_dir>/stems/<hash>/`; sem stems, devolve `sem_stems` — o
/// descritor de material não deve julgar um mix sem evidência.
///
/// # Errors
///
/// Devolve erro quando o áudio não pode ser lido para o hash.
pub fn triagem_de_mix(base_dir: String, caminho: String) -> Result<TriagemDeMix, String> {
    let hash = hash_do_arquivo(&caminho)?;
    let dir = std::path::Path::new(&base_dir).join("stems").join(&hash);
    let nomes = ["drums", "bass", "vocals", "other", "guitar", "piano"];
    let mut rms = [0.0f32; 6];
    let mut algum = false;
    for (i, nome) in nomes.iter().enumerate() {
        let p = dir.join(format!("{nome}.wav"));
        if p.exists() {
            let audio = mir_engine::decode::abrir(&p)?;
            rms[i] = rms_das_amostras(&audio.amostras);
            algum = true;
        }
    }
    let total: f32 = rms.iter().sum();
    if !algum || total <= 0.0 {
        return Ok(TriagemDeMix {
            rotulo: "sem_stems".to_owned(),
            razao: "sem stems no cache; o mix não foi medido".to_owned(),
            voz: 0.0,
            bateria: 0.0,
            piano: 0.0,
            guitarra: 0.0,
        });
    }
    let voz = rms[2] / total;
    let bateria = rms[0] / total;
    let piano = rms[5] / total;
    let guitarra = rms[4] / total;
    let (rotulo, razao) = veredito_de_mix(voz, bateria, piano, guitarra);
    Ok(TriagemDeMix {
        rotulo,
        razao,
        voz,
        bateria,
        piano,
        guitarra,
    })
}

/// Classifica o **material** de uma gravação: piano, violão ou guitarra
/// elétrica, com abstenção. Os modelos ONNX vêm **em memória** (o app os
/// empacota como assets); a entrada é o arquivo já decodificado pelo núcleo.
///
/// # Errors
///
/// Arquivo inexistente/formato fora da matriz, nenhuma nota isolada ou modelo
/// inválido devolvem mensagem legível.
pub fn classificar_material(
    caminho: String,
    modelo_piano: Vec<u8>,
    modelo_quatro: Vec<u8>,
) -> Result<MaterialResumo, String> {
    let audio = mir_engine::decode::abrir(std::path::Path::new(&caminho))?;
    let notas = mir_engine::identidade::notas_isoladas(&audio);
    if notas.is_empty() {
        return Err("nenhuma nota isolada para classificar o material".to_owned());
    }
    // Reamostra UMA vez: `features_da_nota` reamostraria a gravação inteira por
    // nota (até 200 vezes), o que dominava o custo do import.
    const TAXA: u32 = mir_engine::identidade_descritor::TAXA;
    let mut amostras = if audio.taxa == TAXA {
        audio.amostras.clone()
    } else {
        mir_engine::resample::reamostrar(&audio.amostras, audio.taxa, TAXA)
    };
    // O modelo global foi treinado com a gravação normalizada por pico; sem isso
    // o MFCC[0] (log-energia) sai fora da distribuição de treino.
    let pico = amostras.iter().fold(0.0f32, |m, v| m.max(v.abs()));
    if pico > 0.0 {
        for v in &mut amostras {
            *v /= pico;
        }
    }
    let features: Vec<Vec<f32>> = notas
        .iter()
        .take(200)
        .map(|nota| {
            let ini = (nota.inicio_s * TAXA as f32).round().max(0.0) as usize;
            let fim = (ini + (0.6 * TAXA as f32) as usize).min(amostras.len());
            let trecho = if ini < fim { &amostras[ini..fim] } else { &[] };
            mir_engine::identidade_descritor::features_do_trecho(trecho)
        })
        .collect();
    let binario =
        mir_engine::identidade_descritor::classificar_notas_bytes(&modelo_piano, &features)?;
    let quatro =
        mir_engine::identidade_descritor::classificar_notas_bytes(&modelo_quatro, &features)?;
    if binario.is_empty() || quatro.is_empty() {
        return Err("modelo devolveu nenhuma probabilidade".to_owned());
    }
    // Gate de registro (conservador): um baixo tem energia real abaixo de A1
    // (55 Hz); a guitarra em C2 (65,4) e o violão em D2 (73,4) não. A nota sem
    // energia abaixo do corte mantém a evidência de corda — a guitarra em
    // C/Eb/D e o violão em DADGAD/D não são bloqueados.
    const CORTE_HZ: f32 = 55.0;
    const LIMIAR_BAIXO: f32 = 0.05;
    let evidencia_corda: Vec<bool> = notas
        .iter()
        .take(200)
        .map(|nota| {
            mir_engine::identidade_descritor::energia_abaixo(&amostras, nota.inicio_s, CORTE_HZ)
                <= LIMIAR_BAIXO
        })
        .collect();
    let probs_bin: Vec<Vec<f32>> = binario.iter().map(|v| v.probabilidades.clone()).collect();
    let probs_qua: Vec<Vec<f32>> = quatro.iter().map(|v| v.probabilidades.clone()).collect();
    let (p_piano, p4, _tem_corda) = mir_engine::identidade_descritor::agregar_com_gate(
        &probs_bin,
        &probs_qua,
        &evidencia_corda,
    );
    let mut resumo = material_publico(p_piano, p4, binario.len() as u32);
    let cal = calibrar_publico(p_piano, p4[0] + p4[2], p4[1]);
    resumo.piano = cal[0];
    resumo.violao = cal[1];
    resumo.guitarra = cal[2];
    resumo.confianca = match resumo.publico {
        MaterialPublico::Piano => cal[0],
        MaterialPublico::Violao => cal[1],
        MaterialPublico::Guitarra => cal[2],
        MaterialPublico::Indefinido => cal[0].max(cal[1]).max(cal[2]),
    };
    // A caixa do DI limpo (ataque+centroide+AM) identifica a guitarra que o
    // modelo confunde com piano. É uma regra medida, não um retreino.
    let mut atk = Vec::with_capacity(notas.len().min(200));
    let mut cen = Vec::with_capacity(notas.len().min(200));
    let mut am = Vec::with_capacity(notas.len().min(200));
    for (i, nota) in notas.iter().take(200).enumerate() {
        let Some(midi) = mir_engine::identidade::midi_do_audio(&amostras, nota.inicio_s) else {
            continue;
        };
        let inv = mir_engine::invariantes::invariantes_do_audio(&amostras, nota.inicio_s, midi);
        atk.push(inv[9]);
        am.push(inv[7]);
        cen.push(features[i].get(40).copied().unwrap_or(f32::INFINITY));
    }
    let fracao = mir_engine::identidade_descritor::fracao_na_caixa_do_di(&atk, &cen, &am);
    if fracao >= 0.30 {
        resumo.publico = MaterialPublico::Guitarra;
        resumo.detalhe = None;
        resumo.confianca = fracao;
    }
    Ok(resumo)
}

/// O núcleo, com o separador **injetável** (em produção, o `stems_onnx`; nos
/// testes, um dublê — os pesos de 136 MB não entram no repositório).
fn separar_com_separador<F>(base_dir: &str, caminho: &str, separar: F) -> Result<Stems, String>
where
    // O separador escreve os stems **no diretório de destino** e devolve os
    // nomes: o motor não acumula seis stems em memória (E-005, medido em
    // 2026-12-01), então a ponte não recebe mais `Audio` para gravar.
    F: FnOnce(&str, &std::path::Path) -> Result<Vec<String>, String>,
{
    separar_com_separador_com_progresso(
        base_dir,
        caminho,
        |caminho_audio, destino, _progresso| separar(caminho_audio, destino),
        &mut |_| {},
    )
}

/// Como [`separar_com_separador`], encaminhando o progresso real do separador.
fn separar_com_separador_com_progresso<F, P>(
    base_dir: &str,
    caminho: &str,
    separar: F,
    progresso: &mut P,
) -> Result<Stems, String>
where
    F: FnOnce(
        &str,
        &std::path::Path,
        &mut dyn FnMut(mir_engine::stems_onnx::EventoProgresso),
    ) -> Result<Vec<String>, String>,
    P: FnMut(mir_engine::stems_onnx::EventoProgresso),
{
    let hash = hash_do_arquivo(caminho)?;
    let diretorio = std::path::Path::new(base_dir).join("stems").join(&hash);
    let manifesto = diretorio.join("manifest.json");

    // Cache HIT: manifesto existe e é do MESMO modelo e da MESMA entrada.
    if let Ok(texto) = std::fs::read_to_string(&manifesto) {
        if let Ok(m) = serde_json::from_str::<ManifestStems>(&texto) {
            if m.hash_modelo == HASH_MODELO_HTDEMUCS_6S
                && m.hash_entrada == hash
                && m.revisao == mir_engine::stems_onnx::REVISAO_PIPELINE
            {
                return Ok(stems_do_diretorio(&diretorio, &hash, true));
            }
        }
        // Manifesto ilegível ou de outro modelo: refaz por cima (não é erro).
    }

    // Refazer do zero: além dos seis stems e do manifesto, o diretório pode
    // guardar derivados (`teclado.wav`, `cordas.wav`, `*_presenca.wav`). Se
    // ficassem, o agrupamento os reutilizaria junto com stems novos.
    if diretorio.exists() {
        std::fs::remove_dir_all(&diretorio).map_err(|erro| {
            format!(
                "erro ao limpar o cache antigo {}: {erro}",
                diretorio.display()
            )
        })?;
    }
    // Marcador de tentativa em andamento: se o Android matar o processo (LMK)
    // durante a preparação/inferência, o arquivo fica e a próxima abertura da
    // tela avisa que a separação anterior foi interrompida. Em sucesso ou erro
    // capturado, é removido no mesmo caminho.
    let marcador = std::path::Path::new(base_dir).join(".separacao_em_andamento");
    if let Err(erro) = std::fs::write(&marcador, b"separacao em andamento\n") {
        eprintln!(
            "aviso: não gravou o marcador de separação em andamento {}: {erro}",
            marcador.display()
        );
    }
    let resultado = separar(caminho, &diretorio, &mut |evento| progresso(evento));
    if let Err(erro) = resultado {
        if let Err(erro_rm) = std::fs::remove_file(&marcador) {
            if erro_rm.kind() != std::io::ErrorKind::NotFound {
                eprintln!(
                    "aviso: não removeu o marcador de separação {}: {erro_rm}",
                    marcador.display()
                );
            }
        }
        return Err(erro);
    }
    let manifesto_conteudo = ManifestStems {
        schema_version: 1,
        revisao: mir_engine::stems_onnx::REVISAO_PIPELINE,
        hash_entrada: hash.clone(),
        hash_modelo: HASH_MODELO_HTDEMUCS_6S.to_owned(),
        separador: SEPARADOR.to_owned(),
    };
    let json = serde_json::to_string_pretty(&manifesto_conteudo)
        .map_err(|erro| format!("erro ao serializar o manifesto: {erro}"))?;
    std::fs::write(&manifesto, json)
        .map_err(|erro| format!("erro ao gravar {}: {erro}", manifesto.display()))?;
    if let Err(erro) = std::fs::remove_file(&marcador) {
        if erro.kind() != std::io::ErrorKind::NotFound {
            eprintln!(
                "aviso: não removeu o marcador de separação {}: {erro}",
                marcador.display()
            );
        }
    }
    Ok(stems_do_diretorio(&diretorio, &hash, false))
}

/// O **aviso de memória** para a separação local (E-005; ADR-0062).
///
/// O separador custa ~3 GB de *working set* (é o modelo, não o arquivo) e no
/// aparelho o pico medido é ~4 GB. Este diagnóstico informa os números e
/// orienta o usuário a liberar memória; ele **não bloqueia** a separação —
/// decisão do dono em 2026-12-20: o separador avisa, não limita.
#[derive(Debug, Clone)]
pub struct MemoriaParaSeparar {
    /// O que o sistema informa disponível; `None` no desktop (aviso não se aplica).
    pub disponivel_bytes: Option<u64>,
    /// O requisito recomendado da separação local (4 GB).
    pub requisito_bytes: u64,
    /// `true` quando a memória atinge o requisito recomendado (só informa; não bloqueia).
    pub pode: bool,
    /// Por que está abaixo do recomendado — pronto para a tela mostrar.
    pub motivo: Option<String>,
}

/// A memória que o sistema informa **agora**.
///
/// - **Android/Linux:** `MemAvailable` do `/proc/meminfo` — a estimativa do
///   kernel do que pode ser entregue sem trocar (é o número que o sistema usa
///   para decidir quem matar).
/// - **iOS:** `os_proc_available_memory()`, a API pública do iOS (13+) para
///   exatamente isto.
/// - **Desktop:** `None` — a guarda não se aplica, e o `mir` precisa rodar.
///
/// Mora na **ponte** porque o iOS exige um bloco `extern`: o workspace proíbe
/// `unsafe` (`forbid`) e a fronteira usa `deny`, que aceita um `allow` local.
fn disponivel_bytes() -> Option<u64> {
    disponivel_bytes_impl()
}

#[cfg(any(target_os = "android", target_os = "linux"))]
fn disponivel_bytes_impl() -> Option<u64> {
    let texto = std::fs::read_to_string("/proc/meminfo").ok()?;
    for linha in texto.lines() {
        if let Some(resto) = linha.strip_prefix("MemAvailable:") {
            let kb: u64 = resto.trim().trim_end_matches(" kB").trim().parse().ok()?;
            return Some(kb * 1024);
        }
    }
    None
}

#[cfg(target_os = "ios")]
#[allow(unsafe_code)]
fn disponivel_bytes_impl() -> Option<u64> {
    unsafe extern "C" {
        /// Quanto o processo ainda pode alocar antes de o sistema finalizá-lo.
        fn os_proc_available_memory() -> usize;
    }
    // `os_proc_available_memory` é somente leitura e não toca memória do
    // processo: é o contrato documentado da API.
    let bytes = unsafe { os_proc_available_memory() };
    (bytes > 0).then_some(bytes as u64)
}

#[cfg(not(any(target_os = "android", target_os = "linux", target_os = "ios")))]
fn disponivel_bytes_impl() -> Option<u64> {
    None
}

/// Diz se este aparelho está abaixo da memória recomendada para separar.
///
/// A tela usa isto para **avisar** o usuário (e orientar a liberar memória);
/// não é uma trava: a decisão de tentar continua sendo do usuário (ADR-0062).
pub fn diagnostico_de_memoria() -> MemoriaParaSeparar {
    avaliar_memoria(disponivel_bytes())
}

/// Avalia o aviso de memória a partir de bytes já lidos pela plataforma.
///
/// O Android usa `ActivityManager.MemoryInfo.availMem` (o número oficial do
/// sistema) e entrega aqui; o desktop/iOS e o fallback continuam passando pelo
/// `disponivel_bytes()` da ponte. A política (4 GiB recomendados, aviso sem
/// bloquear) fica num lugar só, em `mir_engine::memoria`.
pub fn avaliar_memoria(disponivel_bytes: Option<u64>) -> MemoriaParaSeparar {
    let avaliado = mir_engine::memoria::avaliar(disponivel_bytes);
    MemoriaParaSeparar {
        disponivel_bytes: avaliado.disponivel_bytes,
        requisito_bytes: avaliado.requisito_bytes,
        pode: avaliado.pode,
        motivo: avaliado.mensagem(),
    }
}

/// O estado de um peso de modelo (separador ou transcrição polifônica), para a tela decidir o que oferecer.
#[derive(Debug, Clone)]
pub struct PesosInfo {
    /// A URL da origem oficial — de onde o app baixa.
    pub url: String,
    /// O sha256 esperado (o mesmo que a origem publica como `x-linked-etag`).
    pub sha256: String,
    /// O tamanho exato em bytes, para a tela dizer quanto vai baixar.
    pub bytes: u64,
    /// Já está instalado **e** com o hash certo.
    pub instalado: bool,
    /// O caminho canônico no aparelho.
    pub caminho: String,
}

/// Onde os pesos do separador moram, **dentro da biblioteca** (`<base_dir>/modelos`).
///
/// Antes, a ponte usava `stems_onnx::caminho_padrao()`, que é **relativo ao
/// diretório de trabalho** (`models/weights/htdemucs_6s/htdemucs_6s.onnx`): no
/// CLI funciona porque se roda da raiz do repositório; no aparelho não existe
/// diretório de trabalho — a separação reprovava sem dizer onde o arquivo devia
/// estar. A biblioteca é o único diretório gravável e estável nos três alvos
/// (Android, iOS, desktop), então os pesos passam a viver ao lado das análises.
fn caminho_dos_pesos(base_dir: &str) -> std::path::PathBuf {
    std::path::Path::new(base_dir)
        .join("modelos")
        .join(mir_engine::stems_onnx::PESOS_ARQUIVO)
}

/// Diz à tela se o peso está instalado, quanto pesa e de onde vem.
///
/// Não baixa nada: o download é do app (Dart), com progresso e retomada; a
/// ponte só responde o estado e, depois, confere e promove o arquivo.
pub fn informacoes_dos_pesos(base_dir: String) -> PesosInfo {
    let caminho = caminho_dos_pesos(&base_dir);
    let instalado = conferir_pesos(&caminho).is_ok();
    PesosInfo {
        url: mir_engine::stems_onnx::PESOS_URL.to_owned(),
        sha256: mir_engine::stems_onnx::PESOS_SHA256.to_owned(),
        bytes: mir_engine::stems_onnx::PESOS_BYTES,
        instalado,
        caminho: caminho.to_string_lossy().into_owned(),
    }
}

/// Instala o peso já baixado: **confere o sha256 e só então promove**.
///
/// O app baixa para um arquivo temporário (com progresso e `Range`) e entrega o
/// caminho aqui — a verificação fica num lugar só, a mesma que a separação usa
/// antes de carregar o modelo. A promoção é `rename` a partir de uma cópia no
/// diretório de destino, então nunca existe um `htdemucs_6s.onnx` pela metade.
///
/// # Errors
///
/// Devolve erro quando o arquivo não existe, quando o sha256 não confere
/// (download truncado, arquivo trocado) ou quando não é possível gravar.
pub fn instalar_pesos(base_dir: String, arquivo: String) -> Result<PesosInfo, String> {
    let origem = std::path::Path::new(&arquivo);
    if !origem.is_file() {
        return Err(format!("o arquivo para instalar não existe: {arquivo}"));
    }
    conferir_pesos(origem)?;

    let destino = caminho_dos_pesos(&base_dir);

    // Se já é o arquivo canônico, não há o que mover.
    if origem != destino {
        promover_pesos(origem, &destino)?;
    }
    Ok(informacoes_dos_pesos(base_dir))
}

/// Copia para um temporário **no diretório de destino** e renomeia — a promoção
/// é atômica no mesmo sistema de arquivos, então nunca existe um peso pela
/// metade no caminho canônico. A origem (o `.part` do download) é apagada depois.
fn promover_pesos(origem: &std::path::Path, destino: &std::path::Path) -> Result<(), String> {
    let pasta = destino
        .parent()
        .ok_or_else(|| format!("caminho de destino sem diretório: {}", destino.display()))?;
    std::fs::create_dir_all(pasta)
        .map_err(|erro| format!("erro ao criar {}: {erro}", pasta.display()))?;
    let temporario = pasta.join(format!("{}.novo", mir_engine::stems_onnx::PESOS_ARQUIVO));
    std::fs::copy(origem, &temporario)
        .map_err(|erro| format!("erro ao copiar para {}: {erro}", temporario.display()))?;
    std::fs::rename(&temporario, destino)
        .map_err(|erro| format!("erro ao promover {}: {erro}", destino.display()))?;
    let _ = std::fs::remove_file(origem);
    Ok(())
}

/// Confere que os pesos estão no lugar **e** são os pesos certos (sha256).
///
/// O hash não é enfeite: é o que garante que a inferência rodou com o modelo que
/// a [ADR-0017] aprovou e cujo separador o manifesto de stems declara. Um
/// download truncado passa por "arquivo existe" e falharia no meio da
/// inferência, com erro de tensor — aqui reprova antes, dizendo o que fazer.
///
/// [ADR-0017]: ../../docs/adr/0017-separacao-de-bateria-por-modelo.md
///
/// # Errors
///
/// Devolve erro quando o arquivo não existe ou quando o sha256 não confere.
fn conferir_pesos(caminho: &std::path::Path) -> Result<(), String> {
    if !caminho.is_file() {
        return Err(format!(
            "os pesos do separador não estão em {} (htdemucs_6s.onnx, ~130 MB, \
             sha256 {HASH_MODELO_HTDEMUCS_6S}). Instale os pesos nesse caminho \
             (no host: `scripts/baixar-pesos.sh` e copie; no aparelho: a tela de \
             importação baixa e confere)",
            caminho.display()
        ));
    }
    let hash = hash_do_arquivo(&caminho.to_string_lossy())?;
    if hash != HASH_MODELO_HTDEMUCS_6S {
        return Err(format!(
            "os pesos em {} não são os aprovados: sha256 {hash}, esperado \
             {HASH_MODELO_HTDEMUCS_6S} — arquivo corrompido ou truncado; baixe de novo",
            caminho.display()
        ));
    }
    Ok(())
}

/// Separa os stems de um áudio, com **cache por hash** (F2.1).
///
/// Separa **uma vez** por faixa: o resultado fica em `<base_dir>/stems/<hash>/`
/// e a chamada seguinte devolve o cache (`cacheado = true`). O relatório declara
/// o **separador** (`htdemucs_6s`) e o **hash do modelo** — previsibilidade por
/// versão.
///
/// Os pesos vivem em `<base_dir>/modelos/htdemucs_6s.onnx` (ver
/// [`caminho_dos_pesos`]) e são conferidos por sha256 antes da inferência.
///
/// # Errors
///
/// Devolve erro quando o áudio não pode ser lido/decodificado, quando os pesos
/// não estão no lugar ou não são os aprovados, ou quando um stem não pode ser
/// gravado.
pub fn separar_stems(base_dir: String, caminho: String) -> Result<Stems, String> {
    let pesos = caminho_dos_pesos(&base_dir);
    separar_com_separador(&base_dir, &caminho, |caminho_audio, destino| {
        // A memória é **avisada** na tela, mas não bloqueia a separação
        // (decisão do dono, ADR-0062): quem decide tentar é o usuário.
        // Um *cache hit* também não paga a leitura dos pesos abaixo.
        // Só quem vai separar de verdade precisa dos pesos: o cache hit não paga
        // a leitura de 130 MB, e a conferência de sha256 fica no mesmo lugar em
        // que o modelo é usado.
        conferir_pesos(&pesos)?;
        let (audio, estereo) =
            mir_engine::decode::abrir_estereo(std::path::Path::new(caminho_audio))?;
        mir_engine::stems_onnx::separar_para_diretorio_estereo(
            &audio,
            estereo.as_deref(),
            &pesos,
            destino,
        )
    })
}

/// Como [`separar_stems`], mas **emite o progresso real** por um `Stream` do
/// Dart: a fração é `chunks concluídos / chunks totais` (não um cronômetro).
///
/// O primeiro evento é `0.0`; cada chunk concluído avança a fração; o último
/// traz `stems` (sucesso, inclusive cache hit) ou `erro` (falha). Em erro, a
/// tela mostra o alerta de falha com o motivo devolvido pelo motor.
pub fn separar_stems_com_progresso(
    base_dir: String,
    caminho: String,
    sink: StreamSink<ProgressoStems>,
) {
    let emitir =
        |etapa: EtapaSeparacao, fracao: f32, stems: Option<Stems>, erro: Option<String>| {
            let _ = sink.add(ProgressoStems {
                fracao,
                etapa,
                stems,
                erro,
            });
        };
    emitir(EtapaSeparacao::Preparando, 0.0, None, None);
    let pesos = caminho_dos_pesos(&base_dir);
    let resultado = separar_com_separador_com_progresso(
        &base_dir,
        &caminho,
        |caminho_audio, destino, _progresso| {
            conferir_pesos(&pesos)?;
            emitir(EtapaSeparacao::Decodificando, 0.0, None, None);
            let (audio, estereo) =
                mir_engine::decode::abrir_estereo(std::path::Path::new(caminho_audio))?;
            mir_engine::stems_onnx::separar_para_diretorio_estereo_com_progresso(
                &audio,
                estereo.as_deref(),
                &pesos,
                destino,
                &mut |evento| match evento {
                    mir_engine::stems_onnx::EventoProgresso::Reamostrando => {
                        emitir(EtapaSeparacao::Reamostrando, 0.0, None, None);
                    }
                    mir_engine::stems_onnx::EventoProgresso::CarregandoModelo => {
                        emitir(EtapaSeparacao::CarregandoModelo, 0.0, None, None);
                    }
                    mir_engine::stems_onnx::EventoProgresso::Chunk { atual, total } => {
                        let fracao = if total > 0 {
                            (atual as f32 / total as f32).clamp(0.0, 1.0)
                        } else {
                            0.0
                        };
                        emitir(EtapaSeparacao::Separando, fracao, None, None);
                    }
                },
            )
        },
        &mut |_| {},
    );
    match resultado {
        Ok(stems) => emitir(EtapaSeparacao::Concluida, 1.0, Some(stems), None),
        Err(erro) => emitir(EtapaSeparacao::Concluida, 1.0, None, Some(erro)),
    }
}

/// Exclui os stems guardados em cache para uma gravação (`<base>/stems/<hash>`).
///
/// O próximo `separar_stems` (ou `importar_stems`) refaz a separação do zero.
/// O cache é por hash do áudio: apagar aqui não toca a mix original, a análise,
/// a cifra nem os mixdowns — o mixdown já carrega a revisão do pipeline na
/// chave, então um arquivo antigo não é servido para stems novos.
///
/// Devolve `true` quando havia um diretório de stems para excluir.
///
/// # Errors
///
/// Falha ao calcular o hash do áudio ou ao remover o diretório.
pub fn excluir_stems(base_dir: String, caminho_audio: String) -> Result<bool, String> {
    let hash = hash_do_arquivo(&caminho_audio)?;
    let base = std::path::Path::new(&base_dir);
    // Os mixdowns derivados desses stems saem junto (N-32): `mixdown/<hash>/` é
    // da gravação, e os arquivos soltos de `mixdown/` são do layout anterior
    // (nenhum código os serve mais, e não dá para saber de quem eram).
    limpar_mixdowns(base, &hash)?;
    let diretorio = base.join("stems").join(&hash);
    if !diretorio.exists() {
        return Ok(false);
    }
    std::fs::remove_dir_all(&diretorio)
        .map_err(|erro| format!("erro ao excluir {}: {erro}", diretorio.display()))?;
    Ok(true)
}

/// Apaga um **stem guardado pelo caminho relativo do catálogo** (`stems/<hash>`),
/// sem precisar do áudio original — é o que a tela de remoção de stems e a
/// lixeira do Backup usam, inclusive para cache antigo/órfão.
///
/// Também limpa os mixdowns daquela gravação (`mixdown/<hash>/`), como
/// [`excluir_stems`]. O caminho é validado: só aceita exatamente
/// `stems/<nome>` relativo, sem `..`, raiz nem subpasta.
///
/// # Errors
///
/// Caminho inválido/suspeito ou falha ao apagar no disco.
pub fn excluir_stem(base_dir: String, caminho: String) -> Result<bool, String> {
    let base = std::path::Path::new(&base_dir);
    let relativo = crate::backup::caminho_seguro(&caminho)?;
    let texto = relativo.to_string_lossy().replace('\\', "/");
    let partes: Vec<&str> = texto.split('/').collect();
    if partes.len() != 2 || partes[0] != "stems" || partes[1].is_empty() {
        return Err(format!(
            "caminho de stem inválido: {caminho} — esperado stems/<hash>"
        ));
    }
    let hash = partes[1];
    limpar_mixdowns(base, hash)?;
    let diretorio = base.join("stems").join(hash);
    if !diretorio.exists() {
        return Ok(false);
    }
    std::fs::remove_dir_all(&diretorio)
        .map_err(|erro| format!("erro ao excluir {}: {erro}", diretorio.display()))?;
    Ok(true)
}

/// Apaga os mixdowns de uma gravação (`mixdown/<hash>/`) e os `.wav`/`.wav.part`
/// soltos de `mixdown/`, que são do layout antigo e já não são servidos.
/// Nunca toca em diretório de outra gravação.
fn limpar_mixdowns(base: &std::path::Path, hash: &str) -> Result<(), String> {
    let raiz = base.join("mixdown");
    let da_gravacao = raiz.join(hash);
    if da_gravacao.is_dir() {
        std::fs::remove_dir_all(&da_gravacao)
            .map_err(|erro| format!("erro ao excluir {}: {erro}", da_gravacao.display()))?;
    }
    let Ok(entradas) = std::fs::read_dir(&raiz) else {
        return Ok(());
    };
    for entrada in entradas.flatten() {
        let caminho = entrada.path();
        let antigo = caminho.is_file()
            && caminho
                .file_name()
                .and_then(|n| n.to_str())
                .is_some_and(|n| n.ends_with(".wav") || n.ends_with(".wav.part"));
        if antigo {
            std::fs::remove_file(&caminho)
                .map_err(|erro| format!("erro ao excluir {}: {erro}", caminho.display()))?;
        }
    }
    Ok(())
}

/// Importa um **pacote de stems** produzido no host (E-005 — o caminho para
/// quem não separa no aparelho).
///
/// O pacote é o que o `mir --stems onnx` escreve: os seis WAV canônicos
/// (`drums.wav`, `bass.wav`, `other.wav`, `vocals.wav`, `guitar.wav`,
/// `piano.wav`) mais um `manifest.json` com o **hash da entrada** e o **hash do
/// modelo**. A ponte confere os dois antes de registrar: um stem de outra
/// gravação (ou de outro modelo) é recusado, porque o acorde sobre a sílaba
/// depende de os stems serem daquele áudio.
///
/// Registra no mesmo cache que a separação local usa (`<base>/stems/<hash>/`),
/// então o Estudo e a biblioteca funcionam sem saber de onde vieram.
///
/// # Errors
///
/// Devolve erro quando falta o manifesto, quando ele não declara esta entrada ou
/// este modelo, quando falta algum dos seis stems ou quando não é possível
/// gravar.
pub fn importar_stems(
    base_dir: String,
    caminho_audio: String,
    arquivos: Vec<String>,
) -> Result<Stems, String> {
    let hash = hash_do_arquivo(&caminho_audio)?;

    let manifesto_arquivo = arquivos
        .iter()
        .find(|a| {
            std::path::Path::new(a)
                .file_name()
                .is_some_and(|n| n == "manifest.json")
        })
        .ok_or_else(|| {
            "o pacote precisa do manifest.json (gerado junto com os stems no host)".to_owned()
        })?;
    let texto = std::fs::read_to_string(manifesto_arquivo)
        .map_err(|erro| format!("erro ao ler {manifesto_arquivo}: {erro}"))?;
    let manifesto: ManifestStems = serde_json::from_str(&texto)
        .map_err(|erro| format!("manifesto inválido em {manifesto_arquivo}: {erro}"))?;
    if manifesto.schema_version != 1 {
        return Err(format!(
            "manifesto com schema_version {} — esta versão lê a 1",
            manifesto.schema_version
        ));
    }
    if manifesto.revisao != mir_engine::stems_onnx::REVISAO_PIPELINE {
        return Err(format!(
            "pacote de stems de revisão antiga (revisão {}, atual {}): os stems \
             anteriores à correção de entrada do separador foram gerados errados — \
             regere o pacote com o `mir --stems onnx` atual",
            manifesto.revisao,
            mir_engine::stems_onnx::REVISAO_PIPELINE
        ));
    }
    if manifesto.hash_entrada != hash {
        return Err(format!(
            "os stems são de outra gravação: o manifesto declara {} e o áudio é {}",
            manifesto.hash_entrada, hash
        ));
    }
    if manifesto.hash_modelo != HASH_MODELO_HTDEMUCS_6S {
        return Err(format!(
            "os stems foram feitos com outro modelo: o manifesto declara {} e o              aprovado é {}",
            manifesto.hash_modelo, HASH_MODELO_HTDEMUCS_6S
        ));
    }

    // Os seis nomes canônicos — o pacote é recusado se faltar algum.
    let mut origens = Vec::with_capacity(mir_engine::stems_onnx::STEMS.len());
    for nome in mir_engine::stems_onnx::STEMS {
        let procurado = format!("{nome}.wav");
        let origem = arquivos
            .iter()
            .find(|a| {
                std::path::Path::new(a)
                    .file_name()
                    .is_some_and(|n| n == procurado.as_str())
            })
            .ok_or_else(|| format!("falta o stem {procurado} no pacote"))?;
        origens.push((nome, origem.clone()));
    }

    let diretorio = std::path::Path::new(&base_dir).join("stems").join(&hash);
    std::fs::create_dir_all(&diretorio)
        .map_err(|erro| format!("erro ao criar {}: {erro}", diretorio.display()))?;
    for (nome, origem) in &origens {
        std::fs::copy(origem, diretorio.join(format!("{nome}.wav")))
            .map_err(|erro| format!("erro ao copiar {origem}: {erro}"))?;
    }
    let manifesto_conteudo = ManifestStems {
        schema_version: 1,
        revisao: mir_engine::stems_onnx::REVISAO_PIPELINE,
        hash_entrada: hash.clone(),
        hash_modelo: HASH_MODELO_HTDEMUCS_6S.to_owned(),
        separador: SEPARADOR.to_owned(),
    };
    let json = serde_json::to_string_pretty(&manifesto_conteudo)
        .map_err(|erro| format!("erro ao serializar o manifesto: {erro}"))?;
    std::fs::write(diretorio.join("manifest.json"), json)
        .map_err(|erro| format!("erro ao gravar o manifesto: {erro}"))?;
    Ok(stems_do_diretorio(&diretorio, &hash, false))
}

// ── Modelo do Whisper (ASR experimental) ─────────────────────────────────
//
// A transcrição é de **desktop** e o `whisper-cli` é do usuário; o que o app faz
// é baixar o **modelo escolhido** para a pasta de dados do app. Antes ele exigia
// `/tmp/whisper.cpp/models/`, que o sistema apaga — e a tela estourava com
// "modelo não encontrado". O **padrão é o small q5_1** (181 MiB), o de melhor
// erro medido; o turbo existe como opção, não como caminho fixo.

/// O estado de um modelo do catálogo, para a tela decidir o que oferecer.
#[derive(Debug, Clone)]
pub struct ModeloWhisper {
    /// Identificador curto (`small-q5_1`).
    pub id: String,
    /// Rótulo para a tela.
    pub rotulo: String,
    /// Por que escolher (ou não) este modelo.
    pub nota: String,
    /// A URL da origem oficial.
    pub url: String,
    /// O sha256 esperado (metadado LFS da origem).
    pub sha256: String,
    /// O tamanho exato em bytes.
    pub bytes: u64,
    /// Nome do arquivo canônico dentro de `<raiz>/whisper/`.
    pub arquivo: String,
    /// Já está instalado **e** com o hash certo.
    pub instalado: bool,
    /// `true` no modelo padrão.
    pub padrao: bool,
    /// O caminho canônico (`<raiz>/whisper/<arquivo>`).
    pub caminho: String,
}

/// Onde um modelo do catálogo mora, dentro da **pasta de dados do app**.
fn caminho_do_modelo_whisper(raiz: &str, arquivo: &str) -> std::path::PathBuf {
    std::path::Path::new(raiz).join("whisper").join(arquivo)
}

fn conferir_modelo_whisper(caminho: &std::path::Path, esperado: &str) -> Result<(), String> {
    if !caminho.is_file() {
        return Err(format!(
            "o modelo do Whisper não está em {} (sha256 {esperado}). Baixe pelo \\
             app — o download vai para essa pasta, não para /tmp",
            caminho.display()
        ));
    }
    let hash = hash_do_arquivo(&caminho.to_string_lossy())?;
    if hash != esperado {
        return Err(format!(
            "o modelo em {} não é o aprovado: sha256 {hash}, esperado {esperado} — \\
             arquivo corrompido ou truncado; baixe de novo",
            caminho.display()
        ));
    }
    Ok(())
}

fn descrever_modelo(modelo: &mir_engine::whisper::Modelo, raiz: &str) -> ModeloWhisper {
    let caminho = caminho_do_modelo_whisper(raiz, modelo.arquivo);
    let instalado = conferir_modelo_whisper(&caminho, modelo.sha256).is_ok();
    ModeloWhisper {
        id: modelo.id.to_owned(),
        rotulo: modelo.rotulo.to_owned(),
        nota: modelo.nota.to_owned(),
        url: modelo.url.to_owned(),
        sha256: modelo.sha256.to_owned(),
        bytes: modelo.bytes,
        arquivo: modelo.arquivo.to_owned(),
        instalado,
        padrao: modelo.padrao,
        caminho: caminho.to_string_lossy().into_owned(),
    }
}

/// O catálogo de modelos com o estado de cada um na pasta de dados do app.
pub fn modelos_whisper(raiz: String) -> Vec<ModeloWhisper> {
    mir_engine::whisper::MODELOS
        .iter()
        .map(|m| descrever_modelo(m, &raiz))
        .collect()
}

/// Instala o modelo **escolhido**: confere o sha256 e só então promove.
///
/// # Errors
///
/// Devolve erro quando o id não existe, o arquivo não existe, o sha256 não
/// confere ou não é possível gravar.
pub fn instalar_modelo_whisper(
    raiz: String,
    id: String,
    arquivo: String,
) -> Result<ModeloWhisper, String> {
    let modelo =
        mir_engine::whisper::por_id(&id).ok_or_else(|| format!("modelo desconhecido: {id}"))?;
    let origem = std::path::Path::new(&arquivo);
    if !origem.is_file() {
        return Err(format!("o arquivo para instalar não existe: {arquivo}"));
    }
    conferir_modelo_whisper(origem, modelo.sha256)?;
    let destino = caminho_do_modelo_whisper(&raiz, modelo.arquivo);
    if origem != destino {
        promover_pesos(origem, &destino)?;
    }
    Ok(descrever_modelo(modelo, &raiz))
}

// ── Cohere Transcribe 2.0 Nano (ASR experimental, ADR-0072) ──────────────
//
// O motor `mir_engine::cohere` roda encoder/decoder/alinhamento ONNX int8 via
// `ort` (sem Python, sem `whisper-cli`). Os pesos ficam fora do repo, na pasta
// de dados do app (`<raiz>/cohere/nano`), baixados do repositório público
// `jefersonlop3s/kentron-cohere-transcribe-2.0-nano-onnx` (Apache-2.0, revisão
// pinada) e conferidos por sha256.

/// Resultado da transcrição Cohere Nano (texto + palavras com tempo + avisos).
#[derive(Debug, Clone)]
pub struct TranscricaoCohere {
    pub texto: String,
    pub palavras: Vec<PalavraTempo>,
    pub avisos: Vec<String>,
}

/// Estado de um arquivo do conjunto Cohere Nano, para a tela baixar/conferir.
#[derive(Debug, Clone)]
pub struct ArquivoCohere {
    /// Nome relativo dentro de `<raiz>/cohere/nano` (ex.: `alignment_head.onnx`).
    pub nome: String,
    /// URL pública na revisão pinada do Hugging Face.
    pub url: String,
    pub sha256: String,
    pub bytes: u64,
    /// Presente **e** com o sha256 esperado.
    pub instalado: bool,
    /// Caminho canônico no disco.
    pub caminho: String,
}

/// Pasta canônica de um modelo Cohere dentro da pasta de dados do app
/// (`cohere/nano` ou `cohere/2b`).
fn pasta_do_modelo_cohere(raiz: &str, variante: &str) -> std::path::PathBuf {
    std::path::Path::new(raiz).join("cohere").join(variante)
}

fn arquivo_cohere_por_nome(
    catalogo: &[mir_engine::cohere::ArquivoCohere],
    nome: &str,
) -> Option<mir_engine::cohere::ArquivoCohere> {
    catalogo.iter().copied().find(|a| a.nome == nome)
}

fn conferir_arquivo_cohere(caminho: &std::path::Path, esperado: &str) -> Result<(), String> {
    if !caminho.is_file() {
        return Err(format!(
            "arquivo do Cohere ausente em {} (sha256 {esperado})",
            caminho.display()
        ));
    }
    let hash = hash_do_arquivo(&caminho.to_string_lossy())?;
    if hash != esperado {
        return Err(format!(
            "arquivo em {} com sha256 {hash}, esperado {esperado} — corrompido ou truncado; baixe de novo",
            caminho.display()
        ));
    }
    Ok(())
}

fn arquivos_cohere(
    raiz: &str,
    variante: &str,
    catalogo: &[mir_engine::cohere::ArquivoCohere],
    url: fn(&str) -> String,
) -> Vec<ArquivoCohere> {
    let pasta = pasta_do_modelo_cohere(raiz, variante);
    catalogo
        .iter()
        .map(|a| {
            let caminho = pasta.join(a.nome);
            ArquivoCohere {
                nome: a.nome.to_owned(),
                url: url(a.nome),
                sha256: a.sha256.to_owned(),
                bytes: a.bytes,
                instalado: conferir_arquivo_cohere(&caminho, a.sha256).is_ok(),
                caminho: caminho.to_string_lossy().into_owned(),
            }
        })
        .collect()
}

fn cohere_faltando(
    raiz: &str,
    variante: &str,
    catalogo: &[mir_engine::cohere::ArquivoCohere],
) -> Vec<String> {
    let pasta = pasta_do_modelo_cohere(raiz, variante);
    catalogo
        .iter()
        .filter(|arquivo| !pasta.join(arquivo.nome).is_file())
        .map(|arquivo| arquivo.nome.to_owned())
        .collect()
}

fn instalar_arquivo_cohere(
    raiz: &str,
    variante: &str,
    catalogo: &[mir_engine::cohere::ArquivoCohere],
    arquivo: &str,
    nome: &str,
) -> Result<(), String> {
    let esperado = arquivo_cohere_por_nome(catalogo, nome)
        .ok_or_else(|| format!("arquivo desconhecido do conjunto Cohere ({variante}): {nome}"))?;
    let origem = std::path::Path::new(arquivo);
    if !origem.is_file() {
        return Err(format!("arquivo para instalar não existe: {arquivo}"));
    }
    let hash = hash_do_arquivo(arquivo)?;
    if hash != esperado.sha256 {
        return Err(format!(
            "sha256 do arquivo Cohere {nome} não confere: {hash}, esperado {}",
            esperado.sha256
        ));
    }
    let destino = pasta_do_modelo_cohere(raiz, variante).join(esperado.nome);
    if origem != destino {
        promover_pesos(origem, &destino)?;
    }
    Ok(())
}

fn remover_modelo_cohere(
    raiz: &str,
    variante: &str,
    catalogo: &[mir_engine::cohere::ArquivoCohere],
) -> Result<(), String> {
    let pasta = pasta_do_modelo_cohere(raiz, variante);
    for a in catalogo {
        let caminho = pasta.join(a.nome);
        if caminho.is_file() {
            std::fs::remove_file(&caminho)
                .map_err(|e| format!("remover {}: {e}", caminho.display()))?;
        }
        let parcial = pasta.join(format!("{}.part", a.nome));
        if parcial.is_file() {
            std::fs::remove_file(&parcial)
                .map_err(|e| format!("remover parcial {}: {e}", parcial.display()))?;
        }
    }
    let sub = pasta.join("alignment_tokenizer");
    if sub.is_dir()
        && std::fs::read_dir(&sub)
            .map(|mut d| d.next().is_none())
            .unwrap_or(false)
    {
        let _ = std::fs::remove_dir(&sub);
    }
    if pasta.is_dir()
        && std::fs::read_dir(&pasta)
            .map(|mut d| d.next().is_none())
            .unwrap_or(false)
    {
        let _ = std::fs::remove_dir(&pasta);
    }
    Ok(())
}

/// O catálogo dos oito arquivos do conjunto Cohere Nano, com URL, hash e
/// estado de instalação (o mesmo `SHA256SUMS` do repositório público).
#[must_use]
pub fn arquivos_cohere_nano(raiz: String) -> Vec<ArquivoCohere> {
    arquivos_cohere(
        &raiz,
        "nano",
        &mir_engine::cohere::ARQUIVOS,
        mir_engine::cohere::url_arquivo,
    )
}

/// Arquivos do conjunto Nano que faltam em `<raiz>/cohere/nano`.
#[must_use]
pub fn cohere_nano_faltando(raiz: String) -> Vec<String> {
    cohere_faltando(&raiz, "nano", &mir_engine::cohere::ARQUIVOS)
}

/// `true` quando todos os arquivos do conjunto Cohere Nano existem na pasta.
#[must_use]
pub fn cohere_nano_pronto(raiz: String) -> bool {
    cohere_nano_faltando(raiz).is_empty()
}

/// Instala um arquivo do conjunto Cohere Nano já baixado: confere o sha256 e
/// só então promove para `<raiz>/cohere/nano/<nome>`.
///
/// # Errors
///
/// Nome fora do catálogo, origem ausente, sha256 divergente ou falha ao gravar.
pub fn instalar_arquivo_cohere_nano(
    raiz: String,
    arquivo: String,
    nome: String,
) -> Result<(), String> {
    instalar_arquivo_cohere(
        &raiz,
        "nano",
        &mir_engine::cohere::ARQUIVOS,
        &arquivo,
        &nome,
    )
}

/// Remove os arquivos do Cohere Nano (e `.part`) em `<raiz>/cohere/nano`.
///
/// # Errors
///
/// Devolve erro quando algum arquivo não pode ser removido.
pub fn remover_modelo_cohere_nano(raiz: String) -> Result<(), String> {
    remover_modelo_cohere(&raiz, "nano", &mir_engine::cohere::ARQUIVOS)
}

/// O catálogo dos oito arquivos do conjunto Cohere 2.0 (2B, desktop), com URL
/// na revisão pinada, hash e estado conferido por sha256.
#[must_use]
pub fn arquivos_cohere_2b(raiz: String) -> Vec<ArquivoCohere> {
    arquivos_cohere(
        &raiz,
        "2b",
        &mir_engine::cohere::ARQUIVOS_2B,
        mir_engine::cohere::url_arquivo_2b,
    )
}

/// Arquivos do conjunto Cohere 2B que faltam em `<raiz>/cohere/2b`.
#[must_use]
pub fn cohere_2b_faltando(raiz: String) -> Vec<String> {
    cohere_faltando(&raiz, "2b", &mir_engine::cohere::ARQUIVOS_2B)
}

/// `true` quando todos os arquivos do conjunto Cohere 2B existem na pasta.
#[must_use]
pub fn cohere_2b_pronto(raiz: String) -> bool {
    cohere_2b_faltando(raiz).is_empty()
}

/// Instala um arquivo do conjunto Cohere 2B já baixado (sha256 conferido).
///
/// # Errors
///
/// Nome fora do catálogo, origem ausente, sha256 divergente ou falha ao gravar.
pub fn instalar_arquivo_cohere_2b(
    raiz: String,
    arquivo: String,
    nome: String,
) -> Result<(), String> {
    instalar_arquivo_cohere(
        &raiz,
        "2b",
        &mir_engine::cohere::ARQUIVOS_2B,
        &arquivo,
        &nome,
    )
}

/// Remove os arquivos do Cohere 2B (e `.part`) em `<raiz>/cohere/2b`.
///
/// # Errors
///
/// Devolve erro quando algum arquivo não pode ser removido.
pub fn remover_modelo_cohere_2b(raiz: String) -> Result<(), String> {
    remover_modelo_cohere(&raiz, "2b", &mir_engine::cohere::ARQUIVOS_2B)
}

fn idioma_cohere(idioma: &str) -> Result<mir_engine::cohere::Idioma, String> {
    match idioma.trim().to_lowercase().as_str() {
        "pt" => Ok(mir_engine::cohere::Idioma::Pt),
        "en" => Ok(mir_engine::cohere::Idioma::En),
        "es" => Ok(mir_engine::cohere::Idioma::Es),
        "auto" => Ok(mir_engine::cohere::Idioma::Auto),
        outro => Err(format!(
            "idioma do Cohere não suportado: {outro:?} (use pt, en, es ou auto)"
        )),
    }
}

fn transcrever_cohere_em(
    raiz: &str,
    variante: &str,
    catalogo: &[mir_engine::cohere::ArquivoCohere],
    audio: &str,
    idioma: &str,
) -> Result<TranscricaoCohere, String> {
    let idioma = idioma_cohere(idioma)?;
    let caminho_audio = std::path::Path::new(audio.trim());
    if !caminho_audio.is_file() {
        return Err(format!("áudio não encontrado: {}", caminho_audio.display()));
    }
    let faltando = cohere_faltando(raiz, variante, catalogo);
    if !faltando.is_empty() {
        return Err(format!(
            "modelo Cohere ({variante}) incompleto em {}: faltam {}",
            pasta_do_modelo_cohere(raiz, variante).display(),
            faltando.join(", ")
        ));
    }
    let leitura = mir_engine::decode::abrir(caminho_audio)?;
    let mut motor =
        mir_engine::cohere::CohereNano::carregar(&pasta_do_modelo_cohere(raiz, variante))?;
    let resultado = motor.transcrever(&leitura, idioma)?;
    Ok(TranscricaoCohere {
        texto: resultado.texto,
        palavras: resultado
            .palavras
            .into_iter()
            .map(|p| PalavraTempo {
                texto: p.texto,
                inicio_s: p.inicio_s,
                fim_s: p.fim_s,
            })
            .collect(),
        avisos: resultado.avisos,
    })
}

/// Transcreve um arquivo de áudio com o **Cohere Transcribe 2.0 Nano** local
/// (ONNX int8 em `ort`), devolvendo texto, palavras com início/fim e avisos.
///
/// # Errors
///
/// Devolve erro quando o idioma não é pt/en/es/auto, o áudio não abre, falta
/// arquivo do conjunto em `<raiz>/cohere/nano` ou a inferência/alinhamento falha.
pub fn transcrever_cohere(
    raiz: String,
    audio: String,
    idioma: String,
) -> Result<TranscricaoCohere, String> {
    transcrever_cohere_em(
        &raiz,
        "nano",
        &mir_engine::cohere::ARQUIVOS,
        &audio,
        &idioma,
    )
}

/// Transcreve um arquivo de áudio com o **Cohere Transcribe 2.0 (2B)** local
/// (opcional desktop). Mesmo contrato do Nano, lendo `<raiz>/cohere/2b`.
///
/// # Errors
///
/// Devolve erro quando o idioma não é pt/en/es/auto, o áudio não abre, falta
/// arquivo do conjunto em `<raiz>/cohere/2b` ou a inferência/alinhamento falha.
pub fn transcrever_cohere_2b(
    raiz: String,
    audio: String,
    idioma: String,
) -> Result<TranscricaoCohere, String> {
    transcrever_cohere_em(
        &raiz,
        "2b",
        &mir_engine::cohere::ARQUIVOS_2B,
        &audio,
        &idioma,
    )
}

/// Gera a **trilha de click** (metrônomo) e grava em `<base_dir>/clicks/<id>.wav`,
/// devolvendo o caminho — o click toca em sincronia com os stems (E-005 F3.3).
///
/// A trilha é gerada com o `compasso_s`/`batidas` do motor; onde ele **abstém**
/// (um dos dois é zero), a trilha sai **muda** — a tela mostra a abstenção.
///
/// # Errors
///
/// Devolve erro quando o `id` não serve de nome de arquivo, o diretório não pode
/// ser criado ou o WAV não pode ser gravado.
pub fn gerar_click(
    base_dir: String,
    id: String,
    compasso_s: f32,
    batidas: u32,
    duracao_s: f32,
) -> Result<String, String> {
    let id = id_de_arquivo(&id)?;
    let dir = std::path::Path::new(&base_dir).join("clicks");
    std::fs::create_dir_all(&dir)
        .map_err(|erro| format!("erro ao criar {}: {erro}", dir.display()))?;
    let caminho = dir.join(format!("{id}.wav"));
    let audio = mir_engine::click::gerar(compasso_s, batidas, duracao_s, 44_100);
    mir_engine::wav::escrever(&audio, &caminho)
        .map_err(|erro| format!("erro ao gravar o click: {erro}"))?;
    Ok(caminho.to_string_lossy().into_owned())
}

/// Mistura o trecho da música com o click do compasso escolhido, para o músico
/// **ouvir** a grade antes de decidir. Pura: o limite de `±1` é o do WAV.
fn misturar_previa(trecho: &[f32], click: &[f32]) -> Vec<f32> {
    trecho
        .iter()
        .enumerate()
        .map(|(i, m)| (0.7 * m + 0.8 * click.get(i).copied().unwrap_or(0.0)).clamp(-1.0, 1.0))
        .collect()
}

/// Gera a **prévia do compasso**: até `duracao_s` (1–30 s) da música a partir do
/// tempo 1 (`inicio_s`) com o click no compasso `compasso` (`N/D`) por cima, e grava
/// em `<base_dir>/previas/<id>.wav`, devolvendo o caminho.
///
/// A grade do click é **a mesma conta** de `forcar_compasso` (`barra_do_compasso`):
/// o que o músico ouve é a grade que a cifra terá se ele escolher esse compasso.
///
/// # Errors
///
/// `id` que não serve de nome de arquivo, compasso inválido, andamento ausente,
/// arquivo de áudio inexistente/ilegível, `inicio_s` depois do fim do áudio ou
/// falha de escrita.
pub fn previa_de_compasso(
    base_dir: String,
    id: String,
    caminho: String,
    compasso: String,
    bpm: f32,
    inicio_s: f32,
    duracao_s: f32,
) -> Result<String, String> {
    let id = id_de_arquivo(&id)?;
    let (numerador, barra) = barra_do_compasso(&compasso, bpm)?;
    let origem = std::path::Path::new(caminho.trim());
    if !origem.is_file() {
        return Err(format!("arquivo não encontrado: {caminho}"));
    }
    let audio = mir_engine::decode::abrir(origem)?;
    let taxa = audio.taxa as f32;
    let inicio = (inicio_s.max(0.0) * taxa) as usize;
    if inicio >= audio.amostras.len() {
        return Err("o áudio acaba antes do início da música".to_owned());
    }
    let fim = (inicio + (duracao_s.clamp(1.0, 30.0) * taxa) as usize).min(audio.amostras.len());
    let trecho = &audio.amostras[inicio..fim];
    let click = mir_engine::click::gerar(
        barra,
        u32::from(numerador),
        trecho.len() as f32 / taxa,
        audio.taxa,
    );
    let dir = std::path::Path::new(&base_dir).join("previas");
    std::fs::create_dir_all(&dir)
        .map_err(|erro| format!("erro ao criar {}: {erro}", dir.display()))?;
    let destino = dir.join(format!("{id}.wav"));
    let mistura = mir_engine::wav::Audio {
        metadados: std::collections::HashMap::new(),
        amostras: misturar_previa(trecho, &click.amostras),
        taxa: audio.taxa,
        canais: 1,
    };
    mir_engine::wav::escrever(&mistura, &destino)
        .map_err(|erro| format!("erro ao gravar a prévia: {erro}"))?;
    Ok(destino.to_string_lossy().into_owned())
}

// ── Aderência da letra do usuário (E-005 F4.2) ────────────────────────────
//
// A letra é do **usuário** (ADR-0012) e a comparação é contra a **transcrição**
// (do ASR, F4.3, ou colada). A métrica é a **dupla** que o motor mede: cobertura
// (o que a transcrição deixou de entregar da letra) e fora-da-letra (o conteúdo
// que a letra não lista — fala, vocalização, outro idioma) — mais o **aviso** de
// letra incompleta. O motor decide; a ponte só adapta.

/// Uma palavra transcrita **com o segundo em que foi cantada**.
///
/// É o que o whisper entrega (`-ojf`) e o que permite a cifra alinhar a letra
/// ao que se canta, em vez de só à energia do trecho (2026-12-06).
#[derive(Debug, Clone)]
pub struct PalavraTempo {
    pub texto: String,
    pub inicio_s: f32,
    pub fim_s: f32,
}

/// O resumo da aderência da letra à transcrição (E-005 F4.2).
#[derive(Debug, Clone)]
pub struct AderenciaResumo {
    pub palavras_letra: u32,
    pub casadas: u32,
    /// `casadas / palavras_letra` — o que a transcrição deixou de entregar.
    pub cobertura: f32,
    /// Palavras da transcrição **sem par** na letra.
    pub fora_da_letra: u32,
    /// As que estão em **blocos** (fala/vocalização/outro idioma — conteúdo, não erro).
    pub fora_da_letra_em_bloco: u32,
    /// Ocorrências múltiplas da mesma linha (repetição, não sobra).
    pub repeticoes: u32,
    pub linhas_derrubadas: u32,
    /// O **diagnóstico** da letra (E-001 F2): `fecha`, `conteudo_fora`,
    /// `cobertura_baixa` ou `ambos`. A tela traduz; a ponte não redige.
    pub diagnostico: String,
    /// A letra fornecida **não fecha** com esta gravação.
    pub aviso_letra_incompleta: bool,
    /// De onde veio a transcrição (`voz` | `mix`).
    pub fonte: String,
}

/// Mede a aderência da **letra do usuário** à **transcrição** (E-005 F4.2).
///
/// A `letra` é texto livre ou ChordPro — a **ordem cantada** (`{bloco}`/`{canta}`)
/// é respeitada. A `transcricao` é o texto que o usuário obteve (do ASR, ou de
/// outra fonte). `fonte` declara de onde ela veio: `voz` é a confiável para a
/// letra; `mix` conflaciona voz e instrumental.
///
/// # Errors
///
/// Devolve erro quando a letra não parseia (diretiva malformada) ou a transcrição
/// está vazia — sem ela não há aderência a medir.
pub fn medir_aderencia(
    letra: String,
    transcricao: String,
    fonte: String,
) -> Result<AderenciaResumo, String> {
    let letra = mir_engine::lyrics::do_usuario(&letra, None)
        .map_err(|erro| format!("letra inválida: {erro}"))?;
    let palavras = palavras_da_transcricao(&transcricao);
    if palavras.is_empty() {
        return Err("transcrição vazia: sem ela não há aderência a medir".to_owned());
    }
    let fonte_enum = match fonte.trim().to_lowercase().as_str() {
        "voz" => mir_engine::aderencia::Fonte::Voz,
        _ => mir_engine::aderencia::Fonte::Mix,
    };
    let aderencia = mir_engine::aderencia::medir_com_fonte(&letra, &palavras, fonte_enum);
    Ok(AderenciaResumo {
        palavras_letra: aderencia.palavras_letra as u32,
        casadas: aderencia.casadas as u32,
        cobertura: aderencia.cobertura,
        fora_da_letra: aderencia.fora_da_letra as u32,
        fora_da_letra_em_bloco: aderencia.fora_da_letra_em_bloco as u32,
        repeticoes: aderencia.repeticoes as u32,
        linhas_derrubadas: aderencia.linhas_derrubadas as u32,
        diagnostico: aderencia.diagnostico().rotulo().to_owned(),
        aviso_letra_incompleta: aderencia.aviso_letra_incompleta,
        fonte: match aderencia.fonte {
            mir_engine::aderencia::Fonte::Voz => "voz".to_owned(),
            mir_engine::aderencia::Fonte::Mix => "mix".to_owned(),
        },
    })
}

/// Gera a **cifra com as barras traçadas** a partir do áudio e da letra do
/// usuário (E-005 F4.1; `base_dir` é a biblioteca, onde ficam os stems e o
/// leitor de notas): o motor analisa, alinha a letra e desenha o `|` na
/// **régua da linha** — e só quando a grade é **confiável** (senão, sem barra:
/// contar errado é pior que não contar).
///
/// # Errors
///
/// Devolve erro quando a letra não parseia, o arquivo não existe ou a análise /
/// o alinhamento falha.
pub fn cifra_com_grade(
    base_dir: String,
    caminho: String,
    letra: String,
    titulo: String,
    compasso: Option<String>,
    acidentes: String,
    palavras: Vec<PalavraTempo>,
) -> Result<String, String> {
    let letra = mir_engine::lyrics::do_usuario(&letra, None)
        .map_err(|erro| format!("letra inválida: {erro}"))?;
    let path = std::path::Path::new(caminho.trim());
    if !path.is_file() {
        return Err(format!("arquivo não encontrado: {caminho}"));
    }
    let audio = mir_engine::decode::abrir(path)?;
    // A preferência de acidentes do usuário vale aqui **também**: esta função
    // reanalisa o áudio para gerar a cifra e usava `Opts::default()` — com a
    // preferência em sustenidos a cifra saía `Db5` em G (visto no aparelho,
    // 2026-12-06). A análise da tela já usava `opts_com_grafia`; a geração não.
    let opts = opts_da_gravacao(&base_dir, path, &acidentes);
    // Com o tempo das palavras transcritas, a letra cai no **segundo cantado**
    // (e no trecho dele); sem elas, o alinhamento por energia de sempre.
    let (mut relatorio, alinhadas) = if palavras.is_empty() {
        mir_engine::analyze_com_letra(&audio, &opts, Some(&letra), None, None)
    } else {
        let tempos: Vec<mir_engine::aderencia::PalavraAsr> = palavras
            .iter()
            .map(|p| mir_engine::aderencia::PalavraAsr {
                texto: p.texto.clone(),
                inicio_s: p.inicio_s,
                fim_s: p.fim_s,
            })
            .collect();
        mir_engine::analyze_com_letra_e_tempos(&audio, &opts, &letra, &tempos, None, None)
    };
    // A contagem que o músico escolheu na tela, em dobro ou pela metade.
    if let Some(bpm) = mir_engine::hash::hash_arquivo(path)
        .ok()
        .and_then(|hash| andamento_escolhido(&base_dir, &hash))
    {
        relatorio.escolher_andamento(bpm);
    }
    // O **usuário** indicou o compasso: a grade passa a ser a dele (é a decisão
    // do músico; o motor só propunha). Sem isso a cifra não cai na batida.
    let compasso_indicado = compasso
        .as_deref()
        .map(str::trim)
        .filter(|c| !c.is_empty() && *c != "auto" && *c != "motor");
    if let Some(nome) = compasso_indicado {
        forcar_compasso(&mut relatorio, nome)?;
    }
    // Um acorde por compasso, pelas notas e pelo baixo (ADR-0073). Sem o leitor
    // de notas ou com métrica instável, ficam os acordes do detector.
    if mir_engine::cifra_harmonica::grade_serve(&relatorio.compasso) {
        let baixo = || mir_engine::cifra_harmonica::notas_do_baixo(&relatorio.linha_baixo);
        if let Some(notas) = notas_para_a_cifra(&base_dir, path, Some(&audio), baixo) {
            mir_engine::cifra_harmonica::revisar(&mut relatorio, &notas, opts.acidentes);
        }
    }
    // Sem letra (“Deixar para depois”, transcrição que falhou), `montar` não tem
    // linha onde pôr acorde e devolveria só o cabeçalho, que salvo por cima
    // apagava a cifra em uso. A cifra sai por compasso, como a da importação.
    if alinhadas.is_empty() {
        let resumo = resumo_de_analise(&relatorio, String::new(), audio.metadados);
        return Ok(chordpro_da_analise(&titulo, None, &resumo));
    }
    let ficha = mir_engine::sheet::Ficha {
        titulo,
        origem: mir_engine::lyrics::Origem::DoUsuario { licenca: None },
        fonograma: None,
        ano_corrente: 2026,
    };
    // **A cifra completa**, não só a letra: `montar` coloca o acorde na sílaba
    // (posição medida no áudio) e o `chordpro::write` serializa. Até 2026-12-02
    // esta função chamava `cifra_com_barras`, que escreve **só a letra com as
    // barras** — daí a tela mostrar "cifra" sem nenhum acorde.
    let musica = mir_engine::sheet::montar(&relatorio, &alinhadas, &ficha);
    let mut chordpro = notation_bundle::chordpro::write(&musica);
    // O compasso indicado vai para a notação — é o que o leitor e o Estudo leem.
    if let Some(nome) = compasso_indicado {
        chordpro = com_time(chordpro, nome);
    }
    Ok(chordpro)
}

/// Leitura de **uma corda** pelo afinador (E-005 F5.1, ADR-0026).
#[derive(Debug, Clone, serde::Serialize, serde::Deserialize)]
pub struct CordaAfinada {
    /// Frequência-alvo (a da afinação escolhida).
    pub alvo_hz: f32,
    /// Frequência medida. `None` = **abstenção** (sem periodicidade no alvo).
    pub medido_hz: Option<f32>,
    /// Desvio em cents (positivo = agudo). `None` = abstenção.
    pub cents: Option<f32>,
    /// Fração de quadros com energia e periodicidade válidas.
    pub confianca: f32,
    /// Dispersão (MAD) das leituras, em cents. Alta = altura instável (mix) ⇒
    /// a leitura foi **abstida**.
    pub dispersao_cents: f32,
}

/// O resultado do **afinador por corda** (E-005 F5.1, ADR-0026).
#[derive(Debug, Clone, serde::Serialize, serde::Deserialize)]
pub struct AfinacaoResumo {
    /// Desvio **global** da gravação, em cents (0 = A440).
    pub global_cents: f32,
    /// Uma leitura por corda-alvo, na ordem recebida.
    pub cordas: Vec<CordaAfinada>,
}

/// Mede a **afinação** da gravação contra os alvos (Hz) da afinação escolhida
/// (E-005 F5.1). O motor decide e **abstém** onde não há evidência; a ponte só
/// adapta. O catálogo de afinações é dado da tela — o motor recebe as
/// frequências-alvo (ADR-0026).
///
/// # Errors
///
/// Arquivo inexistente ou que o Symphonia não decodifica devolvem mensagem
/// legível — o Dart recebe exceção, nunca um resultado parcial.
pub fn medir_afinacao(caminho: String, alvos_hz: Vec<f32>) -> Result<AfinacaoResumo, String> {
    let caminho = caminho.trim();
    let path = std::path::Path::new(caminho);
    if !path.is_file() {
        return Err(format!("arquivo não encontrado: {caminho}"));
    }
    let audio = mir_engine::decode::abrir(path)?;
    let medida = mir_engine::afinacao::medir(&audio, &alvos_hz);
    Ok(AfinacaoResumo {
        global_cents: medida.global_cents,
        cordas: medida
            .cordas
            .iter()
            .map(|corda| CordaAfinada {
                alvo_hz: corda.alvo_hz,
                medido_hz: corda.medido_hz,
                cents: corda.cents,
                confianca: corda.confianca,
                dispersao_cents: corda.dispersao_cents,
            })
            .collect(),
    })
}

/// O envelope de **pico** por balde, para a grade do Estudo desenhar a onda
/// (E-005 F3.4).
///
/// A tela não lê áudio: pede os picos e desenha. `baldes` é limitado a
/// [`mir_engine::onda::MAX_BALDES`].
///
/// # Errors
///
/// Arquivo inexistente ou que o decodificador recusa devolvem mensagem legível.
pub fn picos_do_audio(caminho: String, baldes: u32) -> Result<Vec<f32>, String> {
    let caminho = caminho.trim();
    let path = std::path::Path::new(caminho);
    if !path.is_file() {
        return Err(format!("arquivo não encontrado: {caminho}"));
    }
    let audio = mir_engine::decode::abrir(path)?;
    Ok(mir_engine::onda::picos(&audio, baldes))
}

/// Um golpe de bateria identificado no stem (F3.4).
#[derive(Debug, Clone, serde::Serialize, serde::Deserialize)]
pub struct GolpePeca {
    /// Instante do golpe, em segundos.
    pub tempo_s: f32,
    /// `kick` · `snare` · `hihat` · `floor_tom` · `rack_tom` · `crash`.
    pub peca: String,
    /// Pico na banda da peça.
    pub energia: f32,
}

/// Identifica os **golpes de bateria** no stem de percussão (E-005 F3.4).
///
/// Roda no stem **isolado** (o `drums.wav` da separação): no mix, o bumbo e o
/// baixo disputam a mesma banda e o gráfico vira palpite. Devolve os golpes em
/// ordem cronológica, com o tipo de peça que o motor reconheceu.
///
/// # Errors
///
/// Arquivo inexistente ou que o decodificador recusa devolvem mensagem legível.
pub fn mapear_pecas(caminho: String) -> Result<Vec<GolpePeca>, String> {
    let caminho = caminho.trim();
    let path = std::path::Path::new(caminho);
    if !path.is_file() {
        return Err(format!("arquivo não encontrado: {caminho}"));
    }
    let audio = mir_engine::decode::abrir(path)?;
    let opts = mir_engine::Opts::default();
    let espectro = mir_engine::spectrum::Spectrogram::new(&audio, opts.janela, opts.salto);
    let mapa = mir_engine::pecas::identificar(&espectro, audio.taxa);
    Ok(mapa
        .hits
        .iter()
        .map(|golpe| GolpePeca {
            tempo_s: golpe.tempo_s,
            peca: golpe.peca.clone(),
            energia: golpe.energia,
        })
        .collect())
}

/// Posições de acorde no braço (E-005 F5.2). O motor desenha; a ponte só adapta.
///
/// `casas` e `notas` vão na ordem das cordas (**grave → aguda**) — o índice que a
/// tela usa para desenhar o braço. `-1` em `casas` e `""` em `notas` significam
/// **corda abafada** (`x`).
#[derive(Debug, Clone, serde::Serialize, serde::Deserialize)]
pub struct PosicaoAcorde {
    pub casas: Vec<i32>,
    pub notas: Vec<String>,
    /// A pestana, quando a posição tem uma.
    pub pestana: Option<PestanaAcorde>,
    /// A casa mais grave pisada (0 quando só há cordas soltas).
    pub casa_min: u8,
    /// Dedos necessários (a pestana conta um).
    pub dedos: u8,
}

/// A pestana de uma posição: o dedo que atravessa, e onde.
#[derive(Debug, Clone, serde::Serialize, serde::Deserialize)]
pub struct PestanaAcorde {
    pub casa: u8,
    /// Índice da corda mais grave sob a pestana (0 = a mais grave da afinação).
    pub da_corda: u8,
    /// Índice da corda mais aguda sob a pestana.
    pub ate_corda: u8,
}

/// Uma nota do acorde com o grau que ela exerce (`1`, `♭3`, `5`, `♭7`…).
#[derive(Debug, Clone, serde::Serialize, serde::Deserialize)]
pub struct NotaDoAcorde {
    pub nota: String,
    pub grau: String,
}

/// O acorde no dicionário: as notas que o formam e as posições no braço.
#[derive(Debug, Clone, serde::Serialize, serde::Deserialize)]
pub struct AcordeComPosicoes {
    pub acorde: String,
    pub raiz: String,
    pub sufixo: String,
    pub notas: Vec<NotaDoAcorde>,
    /// A nota do baixo, quando a cifra escreve a barra (`F#` em `D/F#`).
    pub baixo: Option<String>,
    pub posicoes: Vec<PosicaoAcorde>,
    /// Por que não há posição (abstenção) — `None` quando há.
    pub motivo: Option<String>,
}

/// Desenha o **dicionário de acordes** para uma afinação (E-005 F5.2, ADR-0026).
///
/// `abertura_hz` são as cordas soltas da afinação escolhida (**grave → aguda**),
/// em Hz — o mesmo catálogo do afinador. Acordes desconhecidos ou sem posição
/// voltam com `posicoes` vazias e `motivo`: a tela mostra a abstenção.
#[must_use]
pub fn dicionario_de_acordes(
    acordes: Vec<String>,
    abertura_hz: Vec<f32>,
) -> Vec<AcordeComPosicoes> {
    acordes
        .iter()
        .map(|acorde| {
            let desenhado = mir_engine::shapes::desenhar(acorde, &abertura_hz);
            AcordeComPosicoes {
                acorde: desenhado.acorde,
                raiz: desenhado.raiz,
                sufixo: desenhado.sufixo,
                notas: desenhado
                    .notas
                    .iter()
                    .map(|nota| NotaDoAcorde {
                        nota: nota.nota.clone(),
                        grau: nota.grau.clone(),
                    })
                    .collect(),
                baixo: desenhado.baixo,
                posicoes: desenhado
                    .posicoes
                    .iter()
                    .map(|posicao| PosicaoAcorde {
                        casas: posicao
                            .casas
                            .iter()
                            .map(|casa| casa.map_or(-1, i32::from))
                            .collect(),
                        notas: posicao
                            .notas
                            .iter()
                            .map(|nota| nota.clone().unwrap_or_default())
                            .collect(),
                        pestana: posicao.pestana.as_ref().map(|pestana| PestanaAcorde {
                            casa: pestana.casa,
                            da_corda: u8::try_from(pestana.da_corda).unwrap_or(u8::MAX),
                            ate_corda: u8::try_from(pestana.ate_corda).unwrap_or(u8::MAX),
                        }),
                        casa_min: posicao.casa_min,
                        dedos: posicao.dedos,
                    })
                    .collect(),
                motivo: desenhado.motivo,
            }
        })
        .collect()
}

/// Tokeniza a transcrição em palavras (tempo zero — a métrica não o usa).
fn palavras_da_transcricao(texto: &str) -> Vec<mir_engine::aderencia::PalavraAsr> {
    texto
        .split(|c: char| !c.is_alphanumeric())
        .filter(|palavra| !palavra.is_empty())
        .map(|palavra| mir_engine::aderencia::PalavraAsr {
            texto: palavra.to_owned(),
            inicio_s: 0.0,
            fim_s: 0.0,
        })
        .collect()
}

/// Uma execução da agenda: a obra **e a versão tocada naquele evento**.
///
/// A obra vem identificada pelo `song_id` (não pelo título): é esse identificador
/// que a tela passa de volta à biblioteca para abrir a cifra. O título acompanha
/// porque a lista da agenda o mostra na ordem do evento.
#[derive(Debug, Clone)]
pub struct ExecucaoAgenda {
    /// Identificador da obra na biblioteca — por ele a tela abre a cifra.
    pub song_id: String,
    /// Título da obra, lido do bundle correspondente.
    pub titulo: String,
    /// Versão declarada para o evento (arranjo, gravação), quando existe.
    pub versao: Option<String>,
    /// Tom declarado para o evento, quando existe. É o tom **daquele culto**,
    /// não o tom original da cifra.
    pub tom: Option<String>,
    /// Capotraste declarado para a execução (0–12), quando existe (F1.1).
    pub capo: Option<u8>,
    /// Andamento declarado em BPM (20–400), quando existe (F1.1).
    pub bpm: Option<u16>,
    /// Compasso declarado (`4/4`, `6/8`…), quando existe (F1.1).
    pub compasso: Option<String>,
    /// `true` quando a execução faz parte de um medley (F1.1). Ausente = não.
    pub medley: Option<bool>,
    /// Nota de transição para a próxima música, quando existe (F1.1).
    pub nota_transicao: Option<String>,
    /// A escala **desta música**: papel → quem toca (v3). Vazio = a música usa a
    /// escala geral do evento.
    pub atribuicoes: Vec<AtribuicaoAgenda>,
}

/// A escala de uma música da agenda: o papel e quem o toca naquela execução.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct AtribuicaoAgenda {
    /// `voz`, `violão`, `teclado`, `som`…
    pub papel: String,
    /// Os participantes escalados nesse papel nesta música.
    pub nomes: Vec<String>,
}

/// Garante que a biblioteca existe: cria o diretório e um **índice vazio** na
/// primeira execução (E-005, achado da prova em dispositivo de 2026-12-01).
///
/// É o que faz o app **novo** mostrar *"nada ainda"* em vez de *"não foi possível
/// carregar"*: sem o índice, a leitura reprova por desenho (fail-loud), e o
/// primeiro uso viraria um erro. Diretório/índice que já existem não são tocados.
///
/// É a abertura do app: a obra removida que o app fechou sem apagar sai aqui, porque
/// o aviso que a devolveria já não existe (E-016 F0.7).
///
/// # Errors
///
/// Devolve erro quando o diretório não pode ser criado ou o índice não pode ser
/// gravado.
pub fn garantir_biblioteca(base_dir: String) -> Result<(), String> {
    let dir = std::path::Path::new(&base_dir);
    std::fs::create_dir_all(dir)
        .map_err(|erro| format!("erro ao criar {}: {erro}", dir.display()))?;
    let indice = dir.join(notation_bundle::bundle_store::LIBRARY_FILE);
    if !indice.exists() {
        notation_bundle::bundle_store::save_library(dir, &notation_bundle::bundle::Library::new())
            .map_err(|erro| format!("erro ao criar o índice em {}: {erro}", indice.display()))?;
    }
    // Uma sobra que o disco não deixa apagar não impede o app de abrir: a próxima
    // abertura tenta de novo.
    for removida in std::fs::read_dir(dir.join(PASTA_DAS_REMOVIDAS))
        .into_iter()
        .flatten()
        .filter_map(Result::ok)
    {
        if let Some(id) = removida.file_name().to_str() {
            let _ = apagar_audio_sem_obra(dir, id);
        }
    }
    let _ = apagar_pasta(&dir.join(PASTA_DAS_REMOVIDAS));
    Ok(())
}

/// Um participante do evento: nome e papéis (vários).
#[derive(Debug, Clone)]
pub struct ParticipanteAgenda {
    pub nome: String,
    pub papeis: Vec<String>,
}

/// Um evento da agenda: a playlist do culto, do ensaio ou do evento.
#[derive(Debug, Clone)]
pub struct EventoAgenda {
    /// Identificador do evento, como declarado na agenda.
    pub id: String,
    /// Nome do evento.
    pub nome: String,
    /// Data do evento (`AAAA-MM-DD`), quando declarada.
    pub data: Option<String>,
    /// Tipo do evento (`culto`, `ensaio`, `evento`), quando declarado.
    pub tipo: Option<String>,
    /// Hora de início declarada (`HH:MM`, hora local), quando houver.
    pub hora_inicio: Option<String>,
    /// Hora de encerramento declarada (`HH:MM`, hora local), quando houver.
    pub hora_fim: Option<String>,
    /// Links de reunião (`http(s)`, um por linha), quando houver.
    pub links_reuniao: Option<String>,
    /// Pessoa/integrante designado como âncora do evento, quando houver.
    pub ancora: Option<String>,
    /// Até dois substitutos do âncora (separados por linha), quando houver.
    pub substitutos: Option<String>,
    /// As execuções na ordem da agenda. O **número de músicas é
    /// `execucoes.len()`** — a contagem não é um campo à parte para não poder
    /// divergir da lista que a tela desenha.
    pub execucoes: Vec<ExecucaoAgenda>,
    /// Quem toca neste evento, com os papéis de cada um (escala da v3).
    pub participantes: Vec<ParticipanteAgenda>,
    /// Qual núcleo respondeu, no formato `kentron_ffi <versão>`.
    pub core: String,
}

/// Lista a agenda local: os eventos e as execuções de cada um.
///
/// Lê a biblioteca (`library.json` + um diretório por obra) e as agendas
/// (`setlists/*.json`) do diretório base, reusando `notation_bundle` — a ponte
/// não reconstrói o modelo. A ordem dos eventos é a do nome do arquivo, e a das
/// músicas, a do evento. Quem mostra a agenda ordena pela data, porque o que é
/// próximo depende da hora de quem olha.
///
/// # Errors
///
/// Falha — em vez de devolver lista vazia — quando o diretório base não existe,
/// quando a biblioteca não pode ser lida (índice ausente, JSON corrompido,
/// `schema_version` não suportado) ou quando uma agenda é ilegível ou aponta
/// para obra fora da biblioteca. **Lista vazia significa, e só significa,
/// biblioteca sem agenda**: é o estado "nenhum evento ainda", não um erro
/// disfarçado.
pub fn listar_agenda(base_dir: String) -> Result<Vec<EventoAgenda>, String> {
    let path: &std::path::Path = base_dir.as_ref();
    if !path.is_dir() {
        return Err(format!(
            "diretório da biblioteca não existe: {base_dir} — nada para listar"
        ));
    }

    let library = biblioteca_atual(path)?;
    let agendas = ler_agendas(path, &library)?;

    agendas
        .iter()
        .map(|agenda| evento(agenda, &library))
        .collect()
}

/// Lê a biblioteca e **exige** o índice.
///
/// Sem índice não há obra a que uma execução possa se referir; gravar a partir
/// daí seria gravar uma agenda pendurada. Índice ilegível sobe como erro — tratá-lo
/// como biblioteca vazia recriaria por cima o que ele lista.
fn biblioteca_atual(dir: &std::path::Path) -> Result<Library, String> {
    notation_bundle::bundle_store::load_library(dir).map_err(|erro| {
        format!(
            "erro ao ler a biblioteca em {}: {erro} ({})",
            dir.display(),
            erro.message_key()
        )
    })
}

/// Lê as agendas do diretório, acrescentando **onde** elas foram procuradas.
///
/// O `StoreError` de uma execução pendurada não carrega caminho; quem lê a tela
/// precisa saber qual pasta procurar.
fn ler_agendas(dir: &std::path::Path, library: &Library) -> Result<Vec<Setlist>, String> {
    notation_bundle::bundle_store::load_setlists(dir, library).map_err(|erro| {
        format!(
            "erro ao ler a agenda em {}: {erro} ({})",
            dir.join(notation_bundle::bundle_store::SETLISTS_DIR)
                .display(),
            erro.message_key()
        )
    })
}

fn evento(agenda: &Setlist, library: &Library) -> Result<EventoAgenda, String> {
    // O título vem do bundle enquanto a obra está na biblioteca; da execução
    // guardada quando ela só sobrou em evento passado. Sem nem um dos dois, a
    // agenda é ilegível e o erro nomeia o evento.
    let titulos = agenda
        .titulos(library)
        .map_err(|erro| format!("agenda {}: {erro}", agenda.id().as_str()))?;

    let execucoes = agenda
        .entries()
        .iter()
        .zip(titulos)
        .map(|(entrada, titulo)| ExecucaoAgenda {
            song_id: entrada.song().as_str().to_owned(),
            titulo,
            versao: entrada.versao().map(str::to_owned),
            tom: entrada.tom().map(str::to_owned),
            capo: entrada.capo(),
            bpm: entrada.bpm(),
            compasso: entrada.compasso().map(str::to_owned),
            medley: if entrada.medley() { Some(true) } else { None },
            nota_transicao: entrada.nota_transicao().map(str::to_owned),
            atribuicoes: entrada
                .atribuicoes()
                .iter()
                .map(|atribuicao| AtribuicaoAgenda {
                    papel: atribuicao.papel().to_owned(),
                    nomes: atribuicao.nomes().to_vec(),
                })
                .collect(),
        })
        .collect();

    let participantes = agenda
        .participantes()
        .iter()
        .map(|pessoa| ParticipanteAgenda {
            nome: pessoa.nome().to_owned(),
            papeis: pessoa.papeis().to_vec(),
        })
        .collect();

    Ok(EventoAgenda {
        id: agenda.id().as_str().to_owned(),
        nome: agenda.name().to_owned(),
        data: agenda.data().map(str::to_owned),
        tipo: agenda.tipo().map(str::to_owned),
        hora_inicio: agenda.hora_inicio().map(str::to_owned),
        hora_fim: agenda.hora_fim().map(str::to_owned),
        links_reuniao: agenda.links_reuniao().map(str::to_owned),
        ancora: agenda.ancora().map(str::to_owned),
        substitutos: agenda.substitutos().map(str::to_owned),
        execucoes,
        participantes,
        core: format!("{} {}", env!("CARGO_PKG_NAME"), env!("CARGO_PKG_VERSION")),
    })
}

// ── Escrever a agenda ──────────────────────────────────────────────────────
//
// O modelo é o do núcleo (`Setlist` = evento, `Execucao` = obra + versão + tom):
// aqui só se valida o que vem da tela e se grava pelo `bundle_store` — a ponte
// não reconstrói o modelo nem inventa campo que o núcleo não tem.

/// O que a tela declara para uma execução: a obra e a versão/tom daquele evento.
///
/// O título **não** entra: ele é do bundle, e um título vindo da tela poderia
/// divergir da obra que o `song_id` identifica.
#[derive(Debug, Clone)]
pub struct EntradaAgenda {
    /// Identificador da obra na biblioteca.
    pub song_id: String,
    /// Versão declarada para o evento (arranjo, gravação), quando existe.
    pub versao: Option<String>,
    /// Tom declarado para o evento, quando existe.
    pub tom: Option<String>,
    /// Capotraste declarado para a execução (0–12), quando existe (F1.1).
    pub capo: Option<u8>,
    /// Andamento declarado em BPM (20–400), quando existe (F1.1).
    pub bpm: Option<u16>,
    /// Compasso declarado (`4/4`, `6/8`…), quando existe (F1.1).
    pub compasso: Option<String>,
    /// `true` quando a execução faz parte de um medley (F1.1).
    pub medley: Option<bool>,
    /// Nota de transição para a próxima música, quando existe (F1.1).
    pub nota_transicao: Option<String>,
    /// A escala desta música (papel → nomes). Vazio = escala do evento.
    pub atribuicoes: Vec<AtribuicaoAgenda>,
}

/// Grava um evento da agenda: cria, ou **atualiza** o evento que já usa o mesmo
/// `id` (é o arquivo `<base_dir>/setlists/<id>.json` — o mesmo lugar e o mesmo
/// formato que [`listar_agenda`] lê).
///
/// A obra de cada execução é conferida contra a biblioteca **antes** de gravar:
/// execução pendurada é recusada aqui, em vez de virar uma agenda que a leitura
/// seguinte recusaria inteira.
///
/// # Errors
///
/// Recusa quando o `id` não serve de um único nome de arquivo, quando o nome do
/// evento é vazio, quando a biblioteca não pode ser lida, quando uma execução
/// aponta para obra fora da biblioteca ou repete obra já no evento, e quando o
/// arquivo não pode ser escrito.
#[allow(clippy::too_many_arguments)]
pub fn salvar_evento_agenda(
    base_dir: String,
    id: String,
    nome: String,
    data: Option<String>,
    tipo: Option<String>,
    hora_inicio: Option<String>,
    hora_fim: Option<String>,
    links_reuniao: Option<String>,
    ancora: Option<String>,
    substitutos: Option<String>,
    execucoes: Vec<EntradaAgenda>,
    participantes: Vec<ParticipanteAgenda>,
) -> Result<EventoAgenda, String> {
    let path: &std::path::Path = base_dir.as_ref();
    let id = id_de_arquivo(&id)?;
    let library = biblioteca_atual(path)?;
    let anterior = {
        let arquivo = path
            .join(notation_bundle::bundle_store::SETLISTS_DIR)
            .join(format!("{id}.json"));
        if arquivo.is_file() {
            Some(
                notation_bundle::bundle_store::load_setlist(&arquivo, &library)
                    .map_err(|erro| format!("agenda atual {id} ilegível: {erro}"))?,
            )
        } else {
            None
        }
    };

    let mut agenda = Setlist::new(
        SetlistId::new(&id).map_err(|erro| format!("id inválido: {erro}"))?,
        nome,
    )
    .map_err(|erro| format!("agenda inválida: {erro} ({})", erro.message_key()))?;
    if let Some(data) = data {
        agenda = agenda.com_data(data);
    }
    if let Some(tipo) = tipo {
        agenda = agenda.com_tipo(tipo);
    }
    agenda = agenda
        .com_horario(hora_inicio.as_deref(), hora_fim.as_deref())
        .map_err(|erro| format!("horário inválido: {erro} ({})", erro.message_key()))?;
    agenda = agenda
        .com_extras(
            links_reuniao.as_deref(),
            ancora.as_deref(),
            substitutos.as_deref(),
        )
        .map_err(|erro| format!("link inválido: {erro} ({})", erro.message_key()))?;
    let mut lista = Vec::with_capacity(participantes.len());
    for pessoa in participantes {
        let mut participante = notation_bundle::bundle::Participante::novo(pessoa.nome)
            .map_err(|erro| format!("participante inválido: {erro} ({})", erro.message_key()))?;
        for papel in pessoa.papeis {
            participante = participante.com_papel(papel);
        }
        lista.push(participante);
    }
    // A atribuição por música recorta a escala do evento: nome que não está
    // nela é erro de digitação, não um músico novo — recusa em vez de gravar
    // uma agenda que mente sobre quem toca.
    let escala: Vec<String> = lista
        .iter()
        .map(|pessoa| pessoa.nome().to_lowercase())
        .collect();
    for (indice, entrada) in execucoes.iter().enumerate() {
        for atribuicao in &entrada.atribuicoes {
            for nome in &atribuicao.nomes {
                if !escala.contains(&nome.trim().to_lowercase()) {
                    return Err(format!(
                        "execução {}: {:?} não está na escala do evento ({:?})",
                        indice + 1,
                        nome,
                        atribuicao.papel
                    ));
                }
            }
        }
    }
    agenda = agenda.com_participantes(lista);
    for (indice, entrada) in execucoes.iter().enumerate() {
        let mut execucao = execucao_da_entrada(entrada)?;
        // Editar um evento passado que cita música já removida preserva o título
        // e o tom guardados na agenda anterior: a obra não volta só para editar.
        if library.get(execucao.song()).is_none() {
            if let Some(antiga) = anterior.as_ref().and_then(|agenda| {
                agenda
                    .entries()
                    .iter()
                    .find(|item| item.song() == execucao.song())
            }) {
                if let Some(titulo) = antiga.titulo_guardado() {
                    execucao = execucao.com_titulo_guardado(titulo);
                }
                if execucao.tom().is_none() {
                    if let Some(tom) = antiga.tom() {
                        execucao = execucao.com_tom(tom);
                    }
                }
            }
        }
        agenda.push_execucao(&library, execucao).map_err(|erro| {
            format!(
                "execução {} (obra {}): {erro} ({})",
                indice + 1,
                entrada.song_id,
                erro.message_key()
            )
        })?;
    }

    gravar_agenda(path, &id, &agenda)?;
    evento(&agenda, &library)
}

/// Repete um evento em outra data: duplica o evento `origem_id` com os tons
/// atuais da biblioteca.
///
/// Quem repete diz **qual** evento e **para quando** (E-016 F0.4). Antes a cópia
/// saía do último pelo nome do arquivo, e podia nascer sem data.
///
/// Obra por obra, o que a cópia leva:
///
/// * a **obra**, na mesma ordem;
/// * o **tom atual da biblioteca** (o `{key: ...}` da cifra), quando ela declara
///   um — é o que "com versões novas" significa do lado do que a biblioteca sabe:
///   a obra que entra na agenda nova é a de agora, não a do culto passado;
/// * o **tom do evento anterior** quando a cifra não declara tom nenhum: não se
///   apaga um tom declarado só porque a biblioteca ficou muda;
/// * a **versão declarada no evento anterior**, e nada além dela — a biblioteca
///   **não guarda versão** (o bundle do núcleo não tem esse campo), então a ponte
///   não inventa uma: quem repete confere e ajusta o que mudou;
/// * tudo o mais que o evento declarou para ela: capotraste, BPM, compasso,
///   medley, nota de transição e **quem faz o quê** naquela música.
///
/// O evento novo nasce com o `id`, o `nome` e a `data` do chamador e, do evento de
/// origem, o **tipo**, o horário, os links e a escala. O âncora e os substitutos
/// não vêm: são de cada evento. O evento de origem **não é tocado**.
///
/// # Errors
///
/// Recusa quando `data` não é um dia que existe (`AAAA-MM-DD`), quando não há
/// evento com o `origem_id`, quando já existe evento com o `novo_id` (repetir
/// **não** sobrescreve: use outro id), quando o `id` não serve de nome de arquivo,
/// quando o nome é vazio e quando a biblioteca ou alguma agenda não pode ser lida.
pub fn repetir_evento(
    base_dir: String,
    origem_id: String,
    novo_id: String,
    nome: String,
    data: String,
) -> Result<EventoAgenda, String> {
    let path: &std::path::Path = base_dir.as_ref();
    let novo_id = id_de_arquivo(&novo_id)?;
    let Some((ano, mes, dia)) = crate::agenda_ics::partes_da_data(&data) else {
        return Err(format!(
            "repetir pede uma data que exista, no formato AAAA-MM-DD: {data:?}"
        ));
    };
    let library = biblioteca_atual(path)?;
    let agendas = ler_agendas(path, &library)?;
    let anterior = agendas
        .iter()
        .find(|agenda| agenda.id().as_str() == origem_id)
        .ok_or_else(|| format!("evento não encontrado: {origem_id}"))?;

    // A checagem é dupla de propósito: o nome do arquivo é convenção nossa, e um
    // arquivo escrito à mão pode declarar um id que não é o do próprio nome.
    let arquivo = path
        .join(notation_bundle::bundle_store::SETLISTS_DIR)
        .join(format!("{novo_id}.json"));
    if arquivo.exists() || agendas.iter().any(|agenda| agenda.id().as_str() == novo_id) {
        return Err(format!(
            "já existe um evento com o id {novo_id}: repetir não sobrescreve"
        ));
    }

    let mut nova = Setlist::new(
        SetlistId::new(&novo_id).map_err(|erro| format!("id inválido: {erro}"))?,
        nome,
    )
    .map_err(|erro| format!("agenda inválida: {erro} ({})", erro.message_key()))?;
    if let Some(tipo) = anterior.tipo() {
        nova = nova.com_tipo(tipo);
    }
    nova = nova
        .com_data(format!("{ano:04}-{mes:02}-{dia:02}"))
        .com_horario(anterior.hora_inicio(), anterior.hora_fim())
        .map_err(|erro| format!("horário inválido: {erro} ({})", erro.message_key()))?;
    nova = nova
        .com_extras(anterior.links_reuniao(), None, None)
        .map_err(|erro| format!("link inválido: {erro} ({})", erro.message_key()))?;
    // A escala do evento anterior vem junto: é o mesmo grupo, no mesmo tipo de
    // evento. O líder ajusta o que mudou no editor.
    nova = nova.com_participantes(anterior.participantes().to_vec());

    for execucao in anterior.entries() {
        // A cópia parte da execução inteira: um campo novo no modelo — e o
        // título/tom guardados de uma obra removida — já vêm junto.
        let mut nova_execucao = execucao.clone();
        if let Some(tom) = library.get(execucao.song()).and_then(|obra| obra.key()) {
            nova_execucao = nova_execucao.com_tom(tom);
        }
        nova.push_execucao(&library, nova_execucao)
            .map_err(|erro| format!("obra {}: {erro} ({})", execucao.song(), erro.message_key()))?;
    }

    gravar_agenda(path, &novo_id, &nova)?;
    evento(&nova, &library)
}

/// Remove um evento da agenda: apaga exatamente `<base_dir>/setlists/<id>.json`.
///
/// O `id` passa pelo mesmo guard de nome de arquivo usado para salvar
/// (`id_de_arquivo`), então a remoção fica contida em `setlists/`. As obras da
/// biblioteca e os outros eventos não são tocados: as cifras continuam lá para
/// o mesmo evento ou outro.
///
/// # Errors
///
/// Devolve erro quando o `id` não serve de nome de arquivo, quando o diretório
/// da biblioteca não existe, quando não há evento com esse `id` ou quando o
/// arquivo não pode ser removido.
pub fn remover_evento_agenda(base_dir: String, id: String) -> Result<(), String> {
    let path: &std::path::Path = base_dir.as_ref();
    let id = id_de_arquivo(&id)?;
    SetlistId::new(&id).map_err(|erro| format!("id inválido: {erro}"))?;
    if !path.is_dir() {
        return Err(format!(
            "diretório da biblioteca não existe: {base_dir} — nada para remover"
        ));
    }
    let arquivo = path
        .join(notation_bundle::bundle_store::SETLISTS_DIR)
        .join(format!("{id}.json"));
    if !arquivo.is_file() {
        return Err(format!("evento não encontrado: {id}"));
    }
    std::fs::remove_file(&arquivo)
        .map_err(|erro| format!("erro ao remover {}: {erro}", arquivo.display()))
}

/// Valida um `id` que vira **nome de arquivo/diretório** no disco.
///
/// Guard único da ponte — usado pela agenda (`setlists/<id>.json`) **e** pela
/// biblioteca (`base_dir/<id>`). Não é preciosismo: um id com `/`, `\`, `:` ou
/// `..` escreveria — ou apagaria — fora do diretório-base, e tanto `SongId`
/// quanto `SetlistId` só recusam id vazio (achado 1 da auditoria de 2026-12-01).
pub(crate) fn id_de_arquivo(id: &str) -> Result<String, String> {
    let id = id.trim();
    if id.is_empty() {
        return Err("id do evento vazio".to_owned());
    }
    if id == "."
        || id == ".."
        || id.contains('/')
        || id.contains('\\')
        || id.contains(':')
        || e_a_pasta_das_removidas(id)
    {
        return Err(format!("id do evento não serve de nome de arquivo: {id:?}"));
    }
    Ok(id.to_owned())
}

/// Constrói a execução do núcleo a partir do que a tela declarou.
fn execucao_da_entrada(entrada: &EntradaAgenda) -> Result<Execucao, String> {
    let song = SongId::new(&entrada.song_id).map_err(|erro| {
        format!(
            "obra {:?}: {erro} ({})",
            entrada.song_id,
            erro.message_key()
        )
    })?;
    let mut execucao = Execucao::new(song);
    if let Some(versao) = &entrada.versao {
        execucao = execucao.com_versao(versao);
    }
    if let Some(tom) = &entrada.tom {
        execucao = execucao.com_tom(tom);
    }
    if let Some(capo) = entrada.capo {
        if capo > 12 {
            return Err(format!("capo inválido: {capo} (aceito 0–12)"));
        }
        execucao = execucao.com_capo(capo);
    }
    if let Some(bpm) = entrada.bpm {
        if !(20..=400).contains(&bpm) {
            return Err(format!("bpm inválido: {bpm} (aceito 20–400)"));
        }
        execucao = execucao.com_bpm(bpm);
    }
    if let Some(compasso) = &entrada.compasso {
        let compasso = compasso.trim();
        if !compasso.is_empty() && !notation_bundle::bundle::compasso_valido(compasso) {
            return Err(format!(
                "compasso inválido: {compasso:?} (use N/D, ex.: 4/4)"
            ));
        }
        if !compasso.is_empty() {
            execucao = execucao.com_compasso(compasso);
        }
    }
    if entrada.medley == Some(true) {
        execucao = execucao.com_medley();
    }
    if let Some(nota) = &entrada.nota_transicao {
        execucao = execucao.com_nota_transicao(nota);
    }
    for atribuicao in &entrada.atribuicoes {
        let mut nova = notation_bundle::bundle::Atribuicao::nova(&atribuicao.papel)
            .map_err(|erro| format!("atribuição {:?}: {erro}", atribuicao.papel))?;
        for nome in &atribuicao.nomes {
            nova = nova.com_nome(nome);
        }
        execucao = execucao.com_atribuicao(nova);
    }
    Ok(execucao)
}

/// Grava a agenda em `setlists/<id>.json`, criando a pasta quando ela ainda não
/// existe (o primeiro evento de uma biblioteca nova).
fn gravar_agenda(dir: &std::path::Path, id: &str, agenda: &Setlist) -> Result<(), String> {
    let agenda_dir = dir.join(notation_bundle::bundle_store::SETLISTS_DIR);
    std::fs::create_dir_all(&agenda_dir)
        .map_err(|erro| format!("erro ao criar {}: {erro}", agenda_dir.display()))?;
    let arquivo = agenda_dir.join(format!("{id}.json"));
    notation_bundle::bundle_store::save_setlist(&arquivo, agenda).map_err(|erro| {
        format!(
            "erro ao salvar {}: {erro} ({})",
            arquivo.display(),
            erro.message_key()
        )
    })
}

// ── O relatório de uso na tela ─────────────────────────────────────────────

/// Uma versão usada no período e quantas vezes.
#[derive(Debug, Clone)]
pub struct VersaoDaObra {
    /// Texto da versão declarada, ou o rótulo de "não declarada" do núcleo.
    pub versao: String,
    /// Quantas execuções usaram essa versão.
    pub vezes: u32,
}

/// Uma obra do repertório no relatório: o uso medido e o veredito da ficha.
#[derive(Debug, Clone)]
pub struct ObraDoRelatorio {
    /// Identificador da obra na biblioteca.
    pub id: String,
    /// Título da obra, como está na biblioteca.
    pub titulo: String,
    /// Total de execuções da obra no período.
    pub execucoes: u32,
    /// As versões em que ela foi tocada, na ordem da primeira aparição.
    pub versoes: Vec<VersaoDaObra>,
    /// O dia (`AAAA-MM-DD`) de cada execução, do mais antigo ao mais novo. A de
    /// evento sem data só conta em `execucoes`. Inclui evento que ainda não
    /// aconteceu: o núcleo não tem relógio, e quem mostra compara com hoje.
    pub datas: Vec<String>,
    /// Veredito da ficha (ADR-0012), já em texto. **`None` = sem ficha**: o motor
    /// não afirma domínio público nem protegido — e isso é resposta, não falha.
    pub veredito: Option<String>,
    /// A ficha resolve domínio público.
    pub publica: bool,
    /// A ficha foi preenchida pelo usuário no aparelho (editável em “O que a
    /// banda tocou”).
    pub ficha_do_usuario: bool,
    /// A música ainda está na biblioteca; `false` = só permanece no histórico de
    /// evento passado.
    pub na_biblioteca: bool,
}

/// O relatório de uso classificado: o que a equipe cantou e o que falta fichar.
#[derive(Debug, Clone)]
pub struct RelatorioDeUso {
    /// Eventos considerados.
    pub eventos: u32,
    /// Execuções somadas.
    pub execucoes: u32,
    /// Obras distintas cantadas.
    pub obras_distintas: u32,
    /// Obras de domínio público por ficha.
    pub publicas: u32,
    /// Obras **sem ficha** — a lista de trabalho.
    pub sem_ficha: u32,
    /// As obras, ordenadas por uso (mais cantada primeiro) e depois por título:
    /// a mesma ordem do `--relatorio-uso` do motor.
    pub obras: Vec<ObraDoRelatorio>,
    /// Qual núcleo respondeu, no formato `kentron_ffi <versão>`.
    pub core: String,
}

/// Monta o relatório de uso a partir das agendas da biblioteca.
///
/// É o `--relatorio-uso` do motor (`mir_engine::uso`) exposto à tela: a
/// classificação por ficha (ADR-0012) fica no motor — a ponte não copia a regra
/// nem decide licença. `ano_corrente` vem de quem chama porque o núcleo não tem
/// relógio: o prazo de domínio público (vida + 70) é contado a partir dele.
///
/// # Errors
///
/// Falha — em vez de devolver relatório vazio — quando o diretório não tem
/// biblioteca (índice ausente ou ilegível), quando uma agenda não pode ser lida
/// ou aponta para obra fora da biblioteca. **Relatório sem obra significa, e só
/// significa, agenda sem execução.**
pub fn relatorio_de_uso(base_dir: String, ano_corrente: u16) -> Result<RelatorioDeUso, String> {
    let relatorio = mir_engine::uso::do_diretorio(base_dir.as_ref(), ano_corrente)?;

    let mut obras: Vec<ObraDoRelatorio> = relatorio
        .obras
        .iter()
        .map(|obra| ObraDoRelatorio {
            id: obra.id.clone(),
            titulo: obra.titulo.clone(),
            execucoes: u32::try_from(obra.execucoes).unwrap_or(u32::MAX),
            versoes: obra
                .versoes
                .iter()
                .map(|(versao, vezes)| VersaoDaObra {
                    versao: versao.clone(),
                    vezes: u32::try_from(*vezes).unwrap_or(u32::MAX),
                })
                .collect(),
            datas: obra.datas.clone(),
            veredito: obra
                .veredito
                .as_ref()
                .map(mir_engine::lyrics::Veredito::resumo),
            publica: obra.eh_publica(),
            ficha_do_usuario: obra.ficha_do_usuario,
            na_biblioteca: obra.na_biblioteca,
        })
        .collect();
    obras.sort_by(|a, b| {
        b.execucoes
            .cmp(&a.execucoes)
            .then_with(|| a.titulo.cmp(&b.titulo))
    });

    Ok(RelatorioDeUso {
        eventos: u32::try_from(relatorio.uso.eventos).unwrap_or(u32::MAX),
        execucoes: u32::try_from(relatorio.uso.execucoes).unwrap_or(u32::MAX),
        obras_distintas: u32::try_from(relatorio.uso.obras_distintas()).unwrap_or(u32::MAX),
        publicas: u32::try_from(relatorio.publicas()).unwrap_or(u32::MAX),
        sem_ficha: u32::try_from(relatorio.sem_ficha()).unwrap_or(u32::MAX),
        obras,
        core: format!("{} {}", env!("CARGO_PKG_NAME"), env!("CARGO_PKG_VERSION")),
    })
}

fn summary(song: &Song) -> SongSummary {
    summary_da_obra("", song)
}

/// Resumo de uma obra **da biblioteca**: igual a [`summary`], com o id que a
/// agenda usa para gravar a execução.
fn summary_da_obra(id: &str, song: &Song) -> SongSummary {
    let mut chords: Vec<String> = Vec::new();
    for section in &song.sections {
        for line in &section.lines {
            for placement in &line.chords {
                if !chords.contains(&placement.chord) {
                    chords.push(placement.chord.clone());
                }
            }
        }
    }

    SongSummary {
        id: id.to_owned(),
        title: titulo_de_exibicao(song),
        key: song.metadata.get("key").cloned(),
        artist: song.metadata.get("artist").cloned(),
        time: song.metadata.get("time").cloned(),
        sections: song.sections.len() as u32,
        chords,
        // Um resumo vindo do texto não conhece a versão: nada é inventado.
        obra: None,
        interprete: None,
        tem_gravacao: false,
        titulo: song.metadata.get("title").cloned().unwrap_or_default(),
        album: song.metadata.get("album").cloned(),
        faixa: song
            .metadata
            .get("track")
            .and_then(|t| t.trim().parse::<u16>().ok()),
        ano: song
            .metadata
            .get("date")
            .and_then(|data| data.trim().get(..4))
            .and_then(|ano| ano.parse::<u16>().ok()),
        bpm: song
            .metadata
            .get("tempo")
            .and_then(|t| t.trim().parse::<f32>().ok()),
        tom_preferido: song.metadata.get("preferred_key").cloned(),
        cifra_estado: song.metadata.get("cifra_estado").cloned(),
        language: song
            .metadata
            .get("language")
            .or_else(|| song.metadata.get("lang"))
            .cloned(),
        core: format!("{} {}", env!("CARGO_PKG_NAME"), env!("CARGO_PKG_VERSION")),
    }
}

/// Resumo de uma obra **da biblioteca**, com os campos da versão (ADR-0025).
pub(crate) fn summary_do_bundle(bundle: &notation_bundle::bundle::SongBundle) -> SongSummary {
    let mut resumo = summary_da_obra(bundle.id().as_str(), bundle.song());
    let versao = bundle.versao();
    resumo.obra = versao.obra().map(str::to_owned);
    resumo.interprete = versao.interprete().map(str::to_owned);
    resumo.tem_gravacao = versao.gravacao().is_some();
    resumo
}

/// Anexa uma **gravação** a uma versão (bundle) e salva — ADR-0025.
///
/// Calcula o `sha256` do áudio e grava o vínculo no manifesto da versão. É o ato
/// que cria o vínculo áudio↔notação. No computador o áudio é **referenciado** onde
/// está; no celular o seletor entrega uma cópia no cache, que o sistema apaga
/// quando quer, e por isso a gravação é guardada em `<base>/audio/<versão>/`
/// (ADR-0025, emenda de 2026-12-29).
///
/// # Errors
///
/// Devolve erro quando o `versao_id` não serve de nome de arquivo, o áudio não
/// pode ser lido/hasheado, a versão não existe ou o bundle não pode ser salvo.
pub fn anexar_gravacao(
    base_dir: String,
    versao_id: String,
    caminho: String,
    rotulo: Option<String>,
) -> Result<(), String> {
    let versao_id = id_de_arquivo(&versao_id)?;
    let hash = hash_do_arquivo(&caminho)?;
    let dir = std::path::Path::new(&base_dir).join(&versao_id);
    let bundle = notation_bundle::bundle_store::load_bundle(&dir)
        .map_err(|erro| format!("erro ao carregar a versão {versao_id}: {erro}"))?;
    let caminho = caminho_da_gravacao(&base_dir, &versao_id, caminho, &hash)?;

    let mut gravacao = notation_bundle::bundle::Gravacao::nova(hash, caminho);
    if let Some(rotulo) = rotulo {
        gravacao = gravacao.com_rotulo(rotulo);
    }
    let versao = bundle.versao().clone().com_gravacao(gravacao);
    let bundle = bundle.com_versao(versao);

    notation_bundle::bundle_store::save_bundle(&dir, &bundle, None)
        .map_err(|erro| format!("erro ao salvar a versão {versao_id}: {erro}"))?;
    Ok(())
}

#[cfg(test)]
thread_local!(static COMO_NO_CELULAR: std::cell::Cell<bool> = const { std::cell::Cell::new(false) });

/// No celular o seletor entrega o arquivo no cache do app, que o sistema apaga.
fn guarda_a_gravacao() -> bool {
    #[cfg(test)]
    if COMO_NO_CELULAR.get() {
        return true;
    }
    cfg!(any(target_os = "android", target_os = "ios"))
}

/// O caminho que vai para o manifesto: o da cópia na biblioteca, no celular.
fn caminho_da_gravacao(
    base_dir: &str,
    id: &str,
    caminho: String,
    hash: &str,
) -> Result<String, String> {
    if !guarda_a_gravacao() {
        return Ok(caminho);
    }
    guardar_na_biblioteca(std::path::Path::new(base_dir), id, &caminho, hash)
}

/// Copia a gravação para dentro da biblioteca e devolve o caminho novo. Quem já
/// está dentro fica onde está. A cópia entra por um nome provisório: uma queda no
/// meio não deixa um arquivo cortado com o nome da gravação.
fn guardar_na_biblioteca(
    base: &std::path::Path,
    id: &str,
    caminho: &str,
    hash: &str,
) -> Result<String, String> {
    let origem = std::path::Path::new(caminho);
    if origem.starts_with(base) {
        return Ok(caminho.to_owned());
    }
    let nome = origem
        .file_name()
        .ok_or_else(|| "gravação sem nome de arquivo".to_owned())?;
    let pasta = base.join("audio").join(id);
    std::fs::create_dir_all(&pasta)
        .map_err(|erro| format!("erro ao guardar a gravação: {erro}"))?;
    let parcial = pasta.join(".parcial");
    let destino = pasta.join(nome);
    let copia = std::fs::copy(origem, &parcial).and_then(|_| std::fs::rename(&parcial, &destino));
    if let Err(erro) = copia {
        let _ = std::fs::remove_file(&parcial);
        return Err(format!("erro ao guardar a gravação: {erro}"));
    }
    let destino = destino.to_string_lossy().into_owned();
    if hash_do_arquivo(&destino)? != hash {
        return Err("a cópia da gravação saiu diferente do original".to_owned());
    }
    Ok(destino)
}

/// Traz para dentro da biblioteca as gravações anexadas antes, que ficaram no
/// cache do celular. Só no celular; devolve quantas foram guardadas.
///
/// # Errors
///
/// Devolve erro quando o índice da biblioteca não pode ser lido. Uma música que
/// falha não impede as outras: ela fica como estava.
pub fn guardar_gravacoes(base_dir: String) -> Result<u32, String> {
    if !guarda_a_gravacao() {
        return Ok(0);
    }
    let base = std::path::Path::new(&base_dir);
    let ids: Vec<String> = indice_atual(base)?
        .iter()
        .map(|obra| obra.id().as_str().to_owned())
        .collect();
    let mut guardadas = 0;
    for id in ids {
        let Ok(Some(gravacao)) = gravacao_da_versao(base_dir.clone(), id.clone()) else {
            continue;
        };
        // Só entra o arquivo que ainda é o mesmo: o cache reaproveita nomes.
        if std::path::Path::new(&gravacao.caminho).starts_with(base)
            || hash_do_arquivo(&gravacao.caminho).ok().as_deref() != Some(gravacao.hash.as_str())
        {
            continue;
        }
        if anexar_gravacao(base_dir.clone(), id, gravacao.caminho, gravacao.rotulo).is_ok() {
            guardadas += 1;
        }
    }
    Ok(guardadas)
}

/// A gravação de mesmo conteúdo que alguma música guarda, se o arquivo existe.
fn gravacao_de_mesmo_conteudo(base_dir: &str, hash: &str) -> Option<String> {
    indice_atual(std::path::Path::new(base_dir))
        .ok()?
        .iter()
        .find_map(|obra| {
            gravacao_da_versao(base_dir.to_owned(), obra.id().as_str().to_owned())
                .ok()
                .flatten()
                .filter(|g| g.hash == hash && g.existe)
                .map(|g| g.caminho)
        })
}

/// Apaga o áudio guardado de uma música que saiu de vez.
fn apagar_audio_sem_obra(base: &std::path::Path, id: &str) -> Result<(), String> {
    if base.join(id).exists() {
        return Ok(());
    }
    apagar_pasta(&base.join("audio").join(id))
}

fn detail(song: &Song) -> SongDetail {
    SongDetail {
        title: song.metadata.get("title").cloned().unwrap_or_default(),
        key: song.metadata.get("key").cloned(),
        artist: song.metadata.get("artist").cloned(),
        time: song.metadata.get("time").cloned(),
        language: song
            .metadata
            .get("language")
            .or_else(|| song.metadata.get("lang"))
            .cloned(),
        sections: song
            .sections
            .iter()
            .map(|section| SongSection {
                name: section.name.clone(),
                lines: section
                    .lines
                    .iter()
                    .map(|line| SongLine {
                        text: line.text.clone(),
                        chords: line
                            .chords
                            .iter()
                            .map(|placement| ChordMark {
                                position: u32::try_from(placement.position).unwrap_or(u32::MAX),
                                chord: placement.chord.clone(),
                                articulacao: placement.articulacao.map(|a| {
                                    match a {
                                        notation_bundle::chordpro::Articulacao::Push => "push",
                                        notation_bundle::chordpro::Articulacao::Acento => "acento",
                                        notation_bundle::chordpro::Articulacao::LetRing => {
                                            "let_ring"
                                        }
                                    }
                                    .to_owned()
                                }),
                            })
                            .collect(),
                    })
                    .collect(),
            })
            .collect(),
        core: format!("{} {}", env!("CARGO_PKG_NAME"), env!("CARGO_PKG_VERSION")),
    }
}

fn song_key(song: &Song) -> Result<Note, String> {
    let key = song
        .metadata
        .get("key")
        .ok_or_else(|| "cifra sem tom: {key} ausente, não há intervalo a aplicar".to_owned())?;
    key_note(key)
}

fn key_note(key: &str) -> Result<Note, String> {
    key.trim()
        .parse::<Chord>()
        .map(|chord| chord.root)
        .map_err(|_| format!("tom inválido: {key}"))
}

// ── Backup e restauração (ADR-0034) ────────────────────────────────────────
//
// A tela não lê disco: ela pede o catálogo, o total do recorte, a prévia de
// restauração e o relatório. Nome de produto: **Backup** e **Restaurar** —
// nunca "compartilhar" ou "exportar acervo" (ADR-0034, decisão 1).

/// Uma linha do catálogo do backup, como a tela vê.
#[derive(Debug, Clone)]
pub struct ItemDeBackupVisto {
    /// `texto` · `agenda` · `pessoas` · `stem` · `audio`.
    pub categoria: String,
    pub nome: String,
    /// Caminho relativo à biblioteca — é o que se marca.
    pub caminho: String,
    pub bytes: u64,
}

/// Um conflito: existe localmente e difere do backup.
#[derive(Debug, Clone)]
pub struct ConflitoVisto {
    pub caminho: String,
    pub sha256_local: String,
    pub sha256_recebido: String,
}

/// Um item restaurável do backup (obra, evento, stem, áudio), como a tela de
/// restauração parcial mostra e marca.
#[derive(Debug, Clone)]
pub struct ItemDaRestauracaoVisto {
    /// `texto` · `agenda` · `pessoas` · `stem` · `audio` · `outro`.
    pub categoria: String,
    /// Chave estável da seleção (`obra:<id>`, `agenda:<id>`, `stem:<hash>`, `audio:<id>`).
    pub chave: String,
    pub nome: String,
    /// Todos os caminhos do manifesto que pertencem ao item.
    pub caminhos: Vec<String>,
    pub bytes: u64,
}

/// A prévia da restauração — o que a tela mostra **antes** de aplicar.
#[derive(Debug, Clone)]
pub struct PreviaDaRestauracaoVista {
    pub total: u32,
    /// Itens restauráveis do backup (para a restauração parcial escolher o recorte).
    pub itens: Vec<ItemDaRestauracaoVisto>,
    pub novos: Vec<String>,
    pub iguais: Vec<String>,
    pub conflitos: Vec<ConflitoVisto>,
    pub corrompidos: Vec<String>,
    /// Obras que o app não abriria se o backup fosse aplicado: a restauração não as
    /// escreve (ADR-0040, N-22). A tela avisa **antes** de aplicar.
    pub obras_recusadas: Vec<ObraRecusadaVista>,
    /// `false` quando o backup está danificado: a tela não deixa aplicar.
    pub pode_aplicar: bool,
}

/// Uma obra do backup que o app não abriria, e o que o núcleo disse ao tentar.
#[derive(Debug, Clone)]
pub struct ObraRecusadaVista {
    pub obra: String,
    pub motivo: String,
}

impl From<crate::backup::ObraRecusada> for ObraRecusadaVista {
    fn from(o: crate::backup::ObraRecusada) -> Self {
        Self {
            obra: o.obra,
            motivo: o.motivo,
        }
    }
}

/// O que a restauração fez.
#[derive(Debug, Clone)]
pub struct ResultadoDaRestauracaoVisto {
    pub escritos: Vec<String>,
    pub mantidos: Vec<String>,
    pub iguais: u32,
    /// Obras religadas ao áudio restaurado (pelo hash da gravação).
    pub religados: Vec<String>,
    /// Obras com áudio restaurado que ficaram sem religar.
    pub nao_religados: Vec<String>,
    /// Obras do backup que **não foram restauradas** porque o app não as abriria
    /// (ADR-0040, N-22). O resto do backup foi.
    pub recusadas: Vec<ObraRecusadaVista>,
    /// Obras que entraram no `library.json` agora (ADR-0040, N-23): o backup não leva o
    /// índice, e a restauração o recria.
    pub indexadas: Vec<String>,
    /// Obras restauradas que não abriram depois de escritas e ficaram fora do índice.
    pub fora_do_indice: Vec<ObraRecusadaVista>,
}

/// O recorte gerado: quantos arquivos, quanto pesa, quando foi criado.
#[derive(Debug, Clone)]
pub struct ResumoDoBackupVisto {
    pub arquivos: u32,
    pub bytes: u64,
    pub criado_em: String,
}

/// Lista o que dá para incluir no backup, **com o tamanho de cada item**.
///
/// # Errors
///
/// Diretório da biblioteca ausente.
pub fn backup_selecionar(base_dir: String) -> Result<Vec<ItemDeBackupVisto>, String> {
    let itens = crate::backup::selecionar(std::path::Path::new(&base_dir))?;
    Ok(itens
        .into_iter()
        .map(|i| ItemDeBackupVisto {
            categoria: i.categoria,
            nome: i.nome,
            caminho: i.caminho_relativo,
            bytes: i.bytes,
        })
        .collect())
}

/// Gera o backup do recorte em `destino` (`.zip`).
///
/// # Errors
///
/// Recorte vazio, item ausente ou falha de escrita.
pub fn backup_criar(
    base_dir: String,
    destino: String,
    marcados: Vec<String>,
) -> Result<ResumoDoBackupVisto, String> {
    let manifesto = crate::backup::criar(
        std::path::Path::new(&base_dir),
        std::path::Path::new(&destino),
        &marcados,
    )?;
    Ok(ResumoDoBackupVisto {
        arquivos: u32::try_from(manifesto.itens.len()).unwrap_or(u32::MAX),
        bytes: manifesto.itens.iter().map(|i| i.bytes).sum(),
        criado_em: manifesto.criado_em,
    })
}

/// Confere o backup contra a biblioteca **sem escrever nada**.
///
/// # Errors
///
/// ZIP ilegível, sem manifesto, esquema novo demais ou caminho suspeito.
pub fn backup_conferir(
    base_dir: String,
    arquivo: String,
) -> Result<PreviaDaRestauracaoVista, String> {
    let previa = crate::backup::conferir(
        std::path::Path::new(&base_dir),
        std::path::Path::new(&arquivo),
    )?;
    let pode_aplicar = previa.pode_aplicar();
    Ok(PreviaDaRestauracaoVista {
        total: u32::try_from(previa.total).unwrap_or(u32::MAX),
        itens: previa
            .itens
            .into_iter()
            .map(|i| ItemDaRestauracaoVisto {
                categoria: i.categoria,
                chave: i.chave,
                nome: i.nome,
                caminhos: i.caminhos,
                bytes: i.bytes,
            })
            .collect(),
        novos: previa.novos,
        iguais: previa.iguais,
        conflitos: previa
            .conflitos
            .into_iter()
            .map(|c| ConflitoVisto {
                caminho: c.caminho,
                sha256_local: c.sha256_local,
                sha256_recebido: c.sha256_recebido,
            })
            .collect(),
        corrompidos: previa.corrompidos,
        obras_recusadas: previa.obras_recusadas.into_iter().map(Into::into).collect(),
        pode_aplicar,
    })
}

/// Aplica o backup; `selecionar` são as chaves dos itens escolhidos (`None` =
/// todos) e `substituir` são os conflitos que o usuário decidiu trocar.
///
/// # Errors
///
/// Backup corrompido (nada é escrito), seleção vazia/desconhecida, caminho
/// suspeito ou falha de disco.
pub fn backup_aplicar(
    base_dir: String,
    arquivo: String,
    selecionar: Option<Vec<String>>,
    substituir: Vec<String>,
) -> Result<ResultadoDaRestauracaoVisto, String> {
    let r = crate::backup::aplicar_selecao(
        std::path::Path::new(&base_dir),
        std::path::Path::new(&arquivo),
        selecionar.as_deref(),
        &substituir,
    )?;
    Ok(ResultadoDaRestauracaoVisto {
        escritos: r.escritos,
        mantidos: r.mantidos,
        iguais: u32::try_from(r.iguais).unwrap_or(u32::MAX),
        religados: r.religados,
        nao_religados: r.nao_religados,
        recusadas: r.recusadas.into_iter().map(Into::into).collect(),
        indexadas: r.indexadas,
        fora_do_indice: r.fora_do_indice.into_iter().map(Into::into).collect(),
    })
}

// ── Compartilhar agenda: pacote do evento e tabela (E-012 B2) ─────────────
//
// Distinto do backup: o pacote leva **um evento** (ordem, tons do culto, escala,
// cifras e links de áudio) para a banda; a importação adiciona o evento e as
// obras faltantes, e conflito pergunta. O manifesto é `agenda.json` — um backup
// não é aceito aqui e uma agenda não é aceita como backup.

/// O que o pacote de agenda gerado contém.
#[derive(Debug, Clone)]
pub struct ResumoDoPacoteAgenda {
    pub evento_id: String,
    pub evento_nome: String,
    /// Quantas obras (cifras) viajaram.
    pub obras: u32,
    /// Arquivos de obra no ZIP (meta, `song.cho`, partituras, revisões), sem contar
    /// o manifesto `agenda.json`.
    pub arquivos: u32,
    /// Soma dos bytes desses arquivos.
    pub bytes: u64,
    pub criado_em: String,
}

/// O estado do evento recebido em relação ao que já existe no aparelho.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum EstadoDoEventoAgenda {
    /// Não existe evento com esse id: entra sem perguntar.
    Novo,
    /// Existe e é o mesmo evento: nada muda.
    Igual,
    /// Existe e difere: a tela pergunta (manter local × receber).
    Conflito,
}

/// Uma música do evento recebido, pelo nome, com o que ela muda aqui.
#[derive(Debug, Clone)]
pub struct MusicaDoPacoteVista {
    pub id: String,
    pub titulo: String,
    /// O tom deste evento ou, sem ele, o da cifra.
    pub tom: Option<String>,
    pub estado: EstadoDoEventoAgenda,
}

impl From<crate::agenda_pacote::EstadoDoEvento> for EstadoDoEventoAgenda {
    fn from(estado: crate::agenda_pacote::EstadoDoEvento) -> Self {
        match estado {
            crate::agenda_pacote::EstadoDoEvento::Novo => Self::Novo,
            crate::agenda_pacote::EstadoDoEvento::Igual => Self::Igual,
            crate::agenda_pacote::EstadoDoEvento::Conflito => Self::Conflito,
        }
    }
}

/// O que a conferência do pacote de agenda encontrou, antes de importar.
#[derive(Debug, Clone)]
pub struct PreviaDoPacoteAgenda {
    pub evento_id: String,
    pub evento_nome: String,
    pub evento_data: Option<String>,
    pub evento_tipo: Option<String>,
    pub evento_hora_inicio: Option<String>,
    pub evento_hora_fim: Option<String>,
    pub evento_links_reuniao: Option<String>,
    pub evento_ancora: Option<String>,
    pub evento_substitutos: Option<String>,
    pub evento_estado: EstadoDoEventoAgenda,
    pub obras_novas: Vec<String>,
    pub obras_iguais: Vec<String>,
    pub obras_conflito: Vec<String>,
    /// As músicas do evento, na ordem dele. As recusadas e as faltantes ficam nas
    /// listas delas.
    pub musicas: Vec<MusicaDoPacoteVista>,
    /// Obras do pacote que o app não abriria: nada delas é escrito.
    pub obras_recusadas: Vec<ObraRecusadaVista>,
    /// Execuções cuja obra não veio no pacote nem existe na biblioteca local.
    pub obras_faltantes: Vec<String>,
    /// Entradas do ZIP cujo conteúdo não confere com o manifesto.
    pub corrompidos: Vec<String>,
    pub total_arquivos: u32,
    /// `false` quando o pacote não pode ser importado (corrompido, obra recusada
    /// ou faltante): a tela não deixa aplicar.
    pub pode_aplicar: bool,
}

/// O que a importação do pacote de agenda fez.
#[derive(Debug, Clone)]
pub struct ResultadoDaImportacaoDaAgenda {
    pub evento_gravado: bool,
    pub evento_mantido: bool,
    pub evento_igual: bool,
    pub obras_escritas: Vec<String>,
    pub obras_mantidas: Vec<String>,
    pub obras_iguais: Vec<String>,
    /// Obras que entraram no `library.json` agora.
    pub indexadas: Vec<String>,
}

/// Gera o pacote `.zip` de **um evento** da agenda em `destino`.
///
/// Leva o evento (ordem, versões, tons do culto, escala e participantes), as
/// cifras das músicas (texto completo, sem a gravação) e os links de áudio que
/// vivem no metadado da cifra. Não leva stems, áudio pesado nem o acervo inteiro.
///
/// # Errors
///
/// Biblioteca/agenda ilegível, evento inexistente, obra fora da biblioteca ou
/// falha de escrita.
pub fn agenda_pacote_criar(
    base_dir: String,
    evento_id: String,
    destino: String,
) -> Result<ResumoDoPacoteAgenda, String> {
    let manifesto = crate::agenda_pacote::criar(
        std::path::Path::new(&base_dir),
        &evento_id,
        std::path::Path::new(&destino),
    )?;
    let arquivos: usize = manifesto.obras.iter().map(|obra| obra.arquivos.len()).sum();
    let bytes: u64 = manifesto
        .obras
        .iter()
        .flat_map(|obra| obra.arquivos.iter())
        .map(|arquivo| arquivo.bytes)
        .sum();
    Ok(ResumoDoPacoteAgenda {
        evento_id: manifesto.evento.id,
        evento_nome: manifesto.evento.nome,
        obras: u32::try_from(manifesto.obras.len()).unwrap_or(u32::MAX),
        arquivos: u32::try_from(arquivos).unwrap_or(u32::MAX),
        bytes,
        criado_em: manifesto.criado_em,
    })
}

/// Confere um pacote de agenda contra a biblioteca **sem escrever nada**.
///
/// # Errors
///
/// ZIP ilegível, sem `agenda.json`, manifesto inválido ou de esquema mais novo,
/// biblioteca/agenda local ilegível ou evento recebido inválido.
pub fn agenda_pacote_conferir(
    base_dir: String,
    arquivo: String,
) -> Result<PreviaDoPacoteAgenda, String> {
    let previa = crate::agenda_pacote::conferir(
        std::path::Path::new(&base_dir),
        std::path::Path::new(&arquivo),
    )?;
    let pode_aplicar = previa.pode_aplicar();
    Ok(PreviaDoPacoteAgenda {
        evento_id: previa.evento_id,
        evento_nome: previa.evento_nome,
        evento_data: previa.evento_data,
        evento_tipo: previa.evento_tipo,
        evento_hora_inicio: previa.evento_hora_inicio,
        evento_hora_fim: previa.evento_hora_fim,
        evento_links_reuniao: previa.evento_links_reuniao,
        evento_ancora: previa.evento_ancora,
        evento_substitutos: previa.evento_substitutos,
        evento_estado: previa.evento_estado.into(),
        obras_novas: previa.obras_novas,
        obras_iguais: previa.obras_iguais,
        obras_conflito: previa.obras_conflito,
        musicas: previa
            .musicas
            .into_iter()
            .map(|musica| MusicaDoPacoteVista {
                id: musica.id,
                titulo: musica.titulo,
                tom: musica.tom,
                estado: musica.estado.into(),
            })
            .collect(),
        obras_recusadas: previa.obras_recusadas.into_iter().map(Into::into).collect(),
        obras_faltantes: previa.obras_faltantes,
        corrompidos: previa.corrompidos,
        total_arquivos: u32::try_from(previa.total_arquivos).unwrap_or(u32::MAX),
        pode_aplicar,
    })
}

/// Importa um pacote de agenda: adiciona o evento e as obras faltantes; conflitos
/// em `substituir` (`"evento:<id>"`, `"obra:<id>"`) são trocados, os demais ficam
/// com a versão local.
///
/// # Errors
///
/// Pacote corrompido, com obra recusada/faltante (nada é escrito), caminho
/// suspeito, evento que não abriria na biblioteca resultante ou falha de disco.
pub fn agenda_pacote_importar(
    base_dir: String,
    arquivo: String,
    substituir: Vec<String>,
) -> Result<ResultadoDaImportacaoDaAgenda, String> {
    let r = crate::agenda_pacote::aplicar(
        std::path::Path::new(&base_dir),
        std::path::Path::new(&arquivo),
        &substituir,
    )?;
    Ok(ResultadoDaImportacaoDaAgenda {
        evento_gravado: r.evento_gravado,
        evento_mantido: r.evento_mantido,
        evento_igual: r.evento_igual,
        obras_escritas: r.obras_escritas,
        obras_mantidas: r.obras_mantidas,
        obras_iguais: r.obras_iguais,
        indexadas: r.indexadas,
    })
}

/// Uma linha da tabela agenda × cifra × playlist.
#[derive(Debug, Clone)]
pub struct LinhaDaTabelaAgenda {
    /// Posição na ordem do evento, começando em 1.
    pub indice: u32,
    pub song_id: String,
    pub titulo: String,
    pub artista: Option<String>,
    pub versao: Option<String>,
    /// Tom declarado no evento.
    pub tom: Option<String>,
    /// Tom original da cifra (`{key}`).
    pub tom_original: Option<String>,
    pub tem_cifra: bool,
    /// Gravação do acervo presente (o arquivo referenciado existe).
    pub tem_gravacao: bool,
    pub links: LinksDaObra,
}

/// A tabela "o que será executado" de um evento.
#[derive(Debug, Clone)]
pub struct TabelaDaAgenda {
    pub evento_id: String,
    pub evento_nome: String,
    pub data: Option<String>,
    pub tipo: Option<String>,
    pub linhas: Vec<LinhaDaTabelaAgenda>,
    pub core: String,
}

/// Monta a tabela do evento: uma linha por execução, com o tom do evento, se a
/// cifra está presente, se há gravação do acervo e os links de áudio da obra.
///
/// # Errors
///
/// `evento_id` que não serve de nome de arquivo, biblioteca/agenda ilegível ou
/// evento inexistente.
pub fn tabela_da_agenda(base_dir: String, evento_id: String) -> Result<TabelaDaAgenda, String> {
    let tabela = crate::agenda_pacote::tabela(std::path::Path::new(&base_dir), &evento_id)?;
    Ok(TabelaDaAgenda {
        evento_id: tabela.evento_id,
        evento_nome: tabela.evento_nome,
        data: tabela.data,
        tipo: tabela.tipo,
        linhas: tabela
            .linhas
            .into_iter()
            .map(|linha| LinhaDaTabelaAgenda {
                indice: u32::try_from(linha.indice).unwrap_or(u32::MAX),
                song_id: linha.song_id,
                titulo: linha.titulo,
                artista: linha.artista,
                versao: linha.versao,
                tom: linha.tom,
                tom_original: linha.tom_original,
                tem_cifra: linha.tem_cifra,
                tem_gravacao: linha.tem_gravacao,
                links: LinksDaObra {
                    youtube: linha.youtube,
                    deezer: linha.deezer,
                    spotify: linha.spotify,
                    gravacao: linha.gravacao,
                },
            })
            .collect(),
        core: format!("{} {}", env!("CARGO_PKG_NAME"), env!("CARGO_PKG_VERSION")),
    })
}

// ── Agenda no calendário e links de áudio da obra (2026-12-11) ─────────────

/// Gera o **iCalendar** (`.ics`) de toda a agenda local.
///
/// O arquivo é o que o calendário do aparelho importa; a tela grava o texto no
/// destino que o usuário escolher. Evento sem data fica de fora (decisão do
/// gerador), não vira compromisso no dia errado.
///
/// # Errors
///
/// Diretório da biblioteca ausente ou agenda ilegível.
pub fn agenda_ics(base_dir: String) -> Result<String, String> {
    agenda_ics_com_opcoes(base_dir, false)
}

/// Resultado da importação de um `.ics` Kentron.
#[derive(Debug, Clone)]
pub struct ResultadoImportacaoIcs {
    pub eventos_importados: Vec<String>,
    pub contatos_importados: u32,
}

/// Gera o `.ics` da agenda com opção de incluir os contatos locais (opt-in;
/// nunca chaves de aparelho ou credenciais) e o footprint sha256 das músicas.
///
/// # Errors
///
/// Diretório/biblioteca/agenda/comunidade ilegível ou falha ao calcular hash.
pub fn agenda_ics_com_opcoes(base_dir: String, incluir_contatos: bool) -> Result<String, String> {
    let path: &std::path::Path = base_dir.as_ref();
    let eventos = listar_agenda(base_dir.clone())?;
    let library = biblioteca_atual(path)?;
    let contatos: Vec<crate::agenda_ics::ContatoNoFootprint> = if incluir_contatos {
        crate::comunidade::listar_comunidade(base_dir.clone())?
            .pessoas
            .into_iter()
            .map(|pessoa| crate::agenda_ics::ContatoNoFootprint {
                nome: pessoa.nome,
                telefones: pessoa.telefones,
                emails: pessoa.emails,
            })
            .collect()
    } else {
        Vec::new()
    };
    let mut metas: std::collections::BTreeMap<String, crate::agenda_ics::MetaDoEvento> =
        std::collections::BTreeMap::new();
    for evento in &eventos {
        let mut musicas = Vec::new();
        for execucao in &evento.execucoes {
            let song_id = SongId::new(&execucao.song_id)
                .map_err(|erro| format!("obra inválida {}: {erro}", execucao.song_id))?;
            let bundle = library
                .get(&song_id)
                .ok_or_else(|| format!("obra ausente na biblioteca: {}", execucao.song_id))?;
            let caminho = path
                .join(&execucao.song_id)
                .join(notation_bundle::bundle_store::SONG_FILE);
            let cifra_sha256 = std::fs::read_to_string(&caminho)
                .ok()
                .map(|texto| notation_bundle::revisao::hash_do_texto(&texto));
            let audio_sha256 = bundle
                .versao()
                .gravacao()
                .map(|gravacao| gravacao.hash().to_owned());
            musicas.push(crate::agenda_ics::MusicaNoFootprint {
                id: execucao.song_id.clone(),
                titulo: execucao.titulo.clone(),
                cifra_sha256,
                audio_sha256,
                tom: execucao.tom.clone(),
            });
        }
        metas.insert(
            evento.id.clone(),
            crate::agenda_ics::MetaDoEvento {
                musicas,
                contatos: contatos.clone(),
            },
        );
    }
    Ok(crate::agenda_ics::gerar_com_meta(&eventos, &metas))
}

/// Importa um `.ics` Kentron (com marcador próprio). Cria os eventos e, se
/// vierem no bloco de metadados, cadastra contatos novos na comunidade local;
/// conflito de evento/obra/cifra é recusado sem sobrescrever.
///
/// # Errors
///
/// `.ics` sem marcador/versão ou malformado, evento já existente, obra ausente
/// ou cifra com hash divergente, hora inválida ou falha de disco.
pub fn agenda_ics_importar(
    base_dir: String,
    texto: String,
) -> Result<ResultadoImportacaoIcs, String> {
    let path: &std::path::Path = base_dir.as_ref();
    let (eventos, contatos) = crate::agenda_ics::ler(&texto)?;
    let library = biblioteca_atual(path)?;
    let existentes = ler_agendas(path, &library)?;
    let mut importados = Vec::new();
    for evento in &eventos {
        let id = id_de_arquivo(&evento.id)?;
        let arquivo = path
            .join(notation_bundle::bundle_store::SETLISTS_DIR)
            .join(format!("{id}.json"));
        if arquivo.exists() || existentes.iter().any(|a| a.id().as_str() == id) {
            return Err(format!(
                "já existe um evento com o id {id}: importar não sobrescreve"
            ));
        }
        let mut setlist = Setlist::new(
            SetlistId::new(&id).map_err(|erro| format!("id inválido: {erro}"))?,
            evento.nome.clone(),
        )
        .map_err(|erro| format!("evento inválido: {erro} ({})", erro.message_key()))?;
        if let Some(data) = &evento.data {
            setlist = setlist.com_data(data);
        }
        if let Some(tipo) = &evento.tipo {
            setlist = setlist.com_tipo(tipo);
        }
        setlist = setlist
            .com_horario(evento.hora_inicio.as_deref(), evento.hora_fim.as_deref())
            .map_err(|erro| format!("horário inválido: {erro} ({})", erro.message_key()))?;
        if !evento.links.is_empty() {
            let links = evento.links.join("\n");
            setlist = setlist
                .com_extras(Some(&links), None, None)
                .map_err(|erro| format!("link inválido: {erro} ({})", erro.message_key()))?;
        }
        for musica in &evento.meta.musicas {
            let song_id = SongId::new(&musica.id)
                .map_err(|erro| format!("obra inválida {:?}: {erro}", musica.id))?;
            if library.get(&song_id).is_none() {
                return Err(format!("obra ausente na biblioteca: {}", musica.id));
            }
            let caminho = path
                .join(&musica.id)
                .join(notation_bundle::bundle_store::SONG_FILE);
            let texto_cifra = std::fs::read_to_string(&caminho)
                .map_err(|erro| format!("cifra de {} ilegível: {erro}", musica.id))?;
            if let Some(esperado) = &musica.cifra_sha256 {
                let atual = notation_bundle::revisao::hash_do_texto(&texto_cifra);
                if &atual != esperado {
                    return Err(format!(
                        "cifra divergente para {}: o hash do arquivo não confere",
                        musica.id
                    ));
                }
            }
            let mut execucao = Execucao::new(song_id);
            if let Some(tom) = &musica.tom {
                execucao = execucao.com_tom(tom);
            }
            setlist
                .push_execucao(&library, execucao)
                .map_err(|erro| format!("execução inválida: {erro} ({})", erro.message_key()))?;
        }
        gravar_agenda(path, &id, &setlist)?;
        importados.push(id);
    }
    let mut contatos_importados = 0u32;
    for contato in contatos {
        let vista = crate::comunidade::listar_comunidade(base_dir.clone())?;
        let ja = vista.pessoas.iter().any(|pessoa| {
            pessoa.nome.eq_ignore_ascii_case(&contato.nome)
                || contato.emails.iter().any(|email| {
                    pessoa
                        .emails
                        .iter()
                        .any(|existente| existente.eq_ignore_ascii_case(email))
                })
                || contato
                    .telefones
                    .iter()
                    .any(|telefone| pessoa.telefones.contains(telefone))
        });
        if ja {
            continue;
        }
        crate::comunidade::salvar_pessoa(
            base_dir.clone(),
            None,
            contato.nome,
            contato.telefones,
            contato.emails,
            Vec::new(),
            None,
            false,
            false,
        )?;
        contatos_importados += 1;
    }
    Ok(ResultadoImportacaoIcs {
        eventos_importados: importados,
        contatos_importados,
    })
}

/// Os links de áudio declarados na obra (`{audio_*}`).
///
/// São **metadado da cifra** — viajam no `song.cho` e no backup. O botão
/// "Ouvir" usa o link exato quando existe e cai na busca por título+artista
/// quando não (a busca é da tela, não do núcleo).
#[derive(Debug, Clone, Default)]
pub struct LinksDaObra {
    /// `{audio_youtube}` — normalmente só link, sem API (decisão do dono).
    pub youtube: Option<String>,
    /// `{audio_deezer}`.
    pub deezer: Option<String>,
    /// `{audio_spotify}`.
    pub spotify: Option<String>,
    /// `{audio_gravacao}` — a gravação **do acervo**, não o equivalente público.
    pub gravacao: Option<String>,
}

/// Lê os links de áudio de uma obra da biblioteca.
///
/// # Errors
///
/// `id` que não serve de nome de arquivo ou bundle ilegível.
pub fn links_da_obra(base_dir: String, id: String) -> Result<LinksDaObra, String> {
    let id = id_de_arquivo(&id)?;
    let dir = std::path::Path::new(&base_dir).join(&id);
    let bundle = notation_bundle::bundle_store::load_bundle(&dir)
        .map_err(|erro| format!("erro ao carregar a obra {id}: {erro}"))?;
    let metadados = &bundle.song().metadata;
    let pegar = |chave: &str| {
        metadados
            .get(chave)
            .map(|valor| valor.trim().to_owned())
            .filter(|valor| !valor.is_empty())
    };
    Ok(LinksDaObra {
        youtube: pegar("audio_youtube"),
        deezer: pegar("audio_deezer"),
        spotify: pegar("audio_spotify"),
        gravacao: pegar("audio_gravacao"),
    })
}

/// Grava os links de áudio da obra (`{audio_youtube}`, `{audio_deezer}`,
/// `{audio_spotify}`) no metadado — a **edição no leitor**.
///
/// `None` ou texto vazio **remove** a chave. O `audio_gravacao` não é tocado:
/// ele aponta para a gravação do acervo, não para o equivalente público. O
/// round-trip carrega o bundle, troca só a `Song` e salva — assim a MusicXML, a
/// tablatura, as tags e a versão continuam onde estavam.
///
/// # Errors
///
/// `id` que não serve de nome de arquivo, bundle ilegível ou falha ao salvar.
pub fn definir_links_da_obra(
    base_dir: String,
    id: String,
    youtube: Option<String>,
    deezer: Option<String>,
    spotify: Option<String>,
) -> Result<LinksDaObra, String> {
    let id = id_de_arquivo(&id)?;
    let dir = std::path::Path::new(&base_dir).join(&id);
    let bundle = notation_bundle::bundle_store::load_bundle(&dir)
        .map_err(|erro| format!("erro ao carregar a obra {id}: {erro}"))?;
    let mut song = bundle.song().clone();
    let mut aplicar = |chave: &str, valor: Option<String>| {
        let limpo = valor
            .map(|texto| texto.trim().to_owned())
            .filter(|texto| !texto.is_empty());
        match limpo {
            Some(link) => {
                song.metadata.insert(chave.to_owned(), link);
            }
            None => {
                song.metadata.remove(chave);
            }
        }
    };
    aplicar("audio_youtube", youtube);
    aplicar("audio_deezer", deezer);
    aplicar("audio_spotify", spotify);
    let bundle = bundle
        .com_song(song)
        .map_err(|erro| format!("obra inválida: {erro}"))?;
    notation_bundle::bundle_store::save_bundle(&dir, &bundle, None)
        .map_err(|erro| format!("erro ao salvar os links: {erro}"))?;
    links_da_obra(base_dir, id)
}

/// Lê os links oficiais do **arquivo de áudio** (ID3v2 `WOAS`/`WOAF`).
///
/// O host decide a plataforma; arquivo sem tag devolve os campos vazios. O
/// Kentron **só lê** o arquivo do usuário — escrever tag é ação explícita e não
/// está aqui.
///
/// # Errors
///
/// Arquivo ilegível no disco.
pub fn links_do_audio(caminho: String) -> Result<LinksDaObra, String> {
    crate::id3::ler_links(std::path::Path::new(&caminho))
}

/// Grava os links oficiais no ID3v2 do **arquivo de áudio** (`WOAS`/`WOAF`).
///
/// É ação explícita: preserva as demais tags e os quadros de host desconhecido,
/// substitui/remove só os links de plataforma conhecida (YouTube → `WOAF`;
/// Deezer/Spotify → `WOAS`). `None`/vazio remove o link. Escreve num temporário
/// da mesma pasta e só troca o arquivo no fim; arquivo original intacto em erro.
///
/// # Errors
///
/// Arquivo ilegível/escrita negada, ID3v2.2/unsynchronisation/truncado ou link
/// fora do host da plataforma.
pub fn escrever_links_do_audio(
    caminho: String,
    youtube: Option<String>,
    deezer: Option<String>,
    spotify: Option<String>,
) -> Result<LinksDaObra, String> {
    let links = LinksDaObra {
        youtube,
        deezer,
        spotify,
        gravacao: None,
    };
    crate::id3::escrever_links(std::path::Path::new(&caminho), &links)
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::ficha_direitos::{
        DadosDaFichaDeDireitos, ler_ficha_de_direitos, salvar_ficha_de_direitos,
    };

    #[test]
    fn cohere_aceita_pt_en_es_auto_e_erra_alto_fora_deles() {
        assert_eq!(
            idioma_cohere("pt").expect("pt"),
            mir_engine::cohere::Idioma::Pt
        );
        assert_eq!(
            idioma_cohere("EN").expect("en"),
            mir_engine::cohere::Idioma::En
        );
        assert_eq!(
            idioma_cohere(" es ").expect("es"),
            mir_engine::cohere::Idioma::Es
        );
        assert_eq!(
            idioma_cohere("auto").expect("auto"),
            mir_engine::cohere::Idioma::Auto
        );
        let erro = idioma_cohere("fr").expect_err("francês não é oferecido no app");
        assert!(erro.contains("fr"), "o erro nomeia o idioma: {erro}");
    }

    #[test]
    fn cohere_catalogo_pinado_e_remocao_so_na_pasta_do_modelo() {
        let raiz =
            std::env::temp_dir().join(format!("kentron-cohere-catalogo-{}", std::process::id()));
        let _ = std::fs::remove_dir_all(&raiz);
        let pasta = raiz.join("cohere").join("nano");
        std::fs::create_dir_all(&pasta).expect("criar pasta");
        let falso_arquivo = pasta.join("encoder_model_int8.onnx");
        let falso_parcial = pasta.join("alignment_head.onnx.part");
        let sentinela = raiz.join("fora.txt");
        std::fs::write(&falso_arquivo, b"falso").expect("gravar arquivo");
        std::fs::write(&falso_parcial, b"parcial").expect("gravar parcial");
        std::fs::write(&sentinela, b"fora").expect("gravar sentinela");

        let raiz_txt = raiz.to_string_lossy().into_owned();
        let catalogo = arquivos_cohere_nano(raiz_txt.clone());
        assert_eq!(catalogo.len(), mir_engine::cohere::ARQUIVOS.len());
        for a in &catalogo {
            assert!(
                a.url.starts_with(
                    "https://huggingface.co/jefersonlop3s/kentron-cohere-transcribe-2.0-nano-onnx/resolve/1a81453dff35b4caac3d609d4dfaccada5b70dd9/"
                ),
                "URL fora da revisão pinada: {}",
                a.url
            );
            assert!(!a.instalado, "{} não devia estar instalado", a.nome);
        }
        assert!(catalogo.iter().all(|a| a.sha256.len() == 64));
        assert!(catalogo.iter().all(|a| a.bytes > 0));

        remover_modelo_cohere_nano(raiz_txt).expect("remover");
        assert!(!falso_arquivo.exists());
        assert!(!falso_parcial.exists());
        assert!(sentinela.exists(), "nada fora da pasta do modelo é apagado");
        let _ = std::fs::remove_dir_all(&raiz);
    }

    #[test]
    fn cohere_instalar_recusa_nome_desconhecido_e_hash_errado() {
        let raiz =
            std::env::temp_dir().join(format!("kentron-cohere-instalar-{}", std::process::id()));
        let _ = std::fs::remove_dir_all(&raiz);
        std::fs::create_dir_all(&raiz).expect("criar raiz");
        let origem = raiz.join("baixado.parcial");
        std::fs::write(&origem, b"conteudo errado").expect("gravar origem");
        let raiz_txt = raiz.to_string_lossy().into_owned();
        let origem_txt = origem.to_string_lossy().into_owned();

        let erro = instalar_arquivo_cohere_nano(
            raiz_txt.clone(),
            origem_txt.clone(),
            "desconhecido.onnx".to_owned(),
        )
        .expect_err("nome fora do catálogo");
        assert!(erro.contains("desconhecido"), "{erro}");

        let erro =
            instalar_arquivo_cohere_nano(raiz_txt, origem_txt, "alignment_head.onnx".to_owned())
                .expect_err("sha256 diverge");
        assert!(erro.contains("sha256"), "{erro}");
        assert!(
            !raiz
                .join("cohere")
                .join("nano")
                .join("alignment_head.onnx")
                .exists(),
            "nada incerto é promovido para o caminho canônico"
        );
        assert!(
            origem.exists(),
            "o arquivo recusado não é apagado pela ponte"
        );
        let _ = std::fs::remove_dir_all(&raiz);
    }

    #[test]
    fn cohere_2b_catalogo_pinado_e_completo() {
        let raiz =
            std::env::temp_dir().join(format!("kentron-cohere-2b-catalogo-{}", std::process::id()));
        let raiz_txt = raiz.to_string_lossy().into_owned();
        let catalogo = arquivos_cohere_2b(raiz_txt.clone());
        assert_eq!(catalogo.len(), mir_engine::cohere::ARQUIVOS_2B.len());
        assert_eq!(catalogo.iter().map(|a| a.bytes).sum::<u64>(), 3_000_033_268);
        for a in &catalogo {
            assert!(
                a.url.starts_with(
                    "https://huggingface.co/jefersonlop3s/kentron-cohere-transcribe-2.0-onnx/resolve/983209444f55a4858eb7e6fd99b48a92219ba639/"
                ),
                "URL fora da revisão pinada: {}",
                a.url
            );
            assert!(!a.instalado);
            assert_eq!(a.sha256.len(), 64);
        }
        assert!(!cohere_2b_pronto(raiz_txt));
    }

    #[test]
    fn cohere_lista_todos_os_arquivos_quando_a_pasta_esta_vazia() {
        let raiz =
            std::env::temp_dir().join(format!("kentron-cohere-ausente-{}", std::process::id()));
        let raiz_txt = raiz.to_string_lossy().into_owned();
        let faltando = cohere_nano_faltando(raiz_txt.clone());
        assert_eq!(faltando.len(), mir_engine::cohere::ARQUIVOS.len());
        assert!(!cohere_nano_pronto(raiz_txt.clone()));
        let erro = transcrever_cohere(
            raiz_txt,
            raiz.join("nao.wav").to_string_lossy().into_owned(),
            "pt".to_owned(),
        )
        .expect_err("áudio inexistente");
        assert!(erro.contains("áudio não encontrado"), "{erro}");
    }

    #[test]
    fn blocks_publication_of_private_scope_lyrics() {
        // Escopo `grupo` é a letra extraída pelo usuário: privada por desenho.
        let privada = "{title: X}\n{lyrics_scope: grupo}\n[C]texto\n";
        let erro = pode_publicar(privada.to_owned()).expect_err("escopo privado deve bloquear");
        assert!(erro.contains("privado"), "o motivo nomeia o escopo: {erro}");
    }

    #[test]
    fn allows_publication_of_public_scope_lyrics() {
        let publica = "{title: X}\n{lyrics_scope: público}\n[C]texto\n";
        assert!(pode_publicar(publica.to_owned()).is_ok());
    }

    #[test]
    fn summarizes_a_chordpro_song() {
        let summary = parse_song(
            "{title: Santo}\n{key: C}\n{artist: Autor}\n\n[Verse]\n[C]Santo, [G]santo\n[Am]santo\n"
                .to_owned(),
        )
        .expect("fixture should parse");

        assert_eq!(
            summary.title, "Autor, Santo",
            "o título de exibição compõe com o artista"
        );
        assert_eq!(summary.key.as_deref(), Some("C"));
        assert_eq!(summary.artist.as_deref(), Some("Autor"));
        assert_eq!(summary.sections, 1);
        assert_eq!(summary.chords, ["C", "G", "Am"]);
        assert!(summary.core.starts_with("kentron_ffi "), "{}", summary.core);
    }

    #[test]
    fn reports_absence_of_metadata_without_inventing_it() {
        let summary = parse_song("[C]so letra\n".to_owned()).expect("fixture should parse");

        assert_eq!(summary.title, "");
        assert_eq!(summary.key, None);
        assert_eq!(summary.artist, None);
    }

    #[test]
    fn empty_input_is_refused_instead_of_returning_an_empty_summary() {
        // O parser, hoje, não falha para texto não-vazio — o `Result` da ponte
        // é um seam, e a única recusa viva é a cifra vazia. Prove no negativo.
        let error = parse_song("   \n".to_owned()).expect_err("empty input must fail");
        assert!(error.contains("vazia"), "{error}");

        // E texto que não é cifra passa como letra sem acorde, sem inventar erro.
        let summary = parse_song("apenas uma linha\n".to_owned()).expect("text should parse");
        assert_eq!(summary.title, "");
        assert!(summary.chords.is_empty());
    }

    #[test]
    fn reads_the_structure_line_by_line() {
        let detail = read_song(
            "{title: Santo}\n{key: C}\n\n[Verse]\n[C]Santo, [G]santo\n[Am]santo\n".to_owned(),
        )
        .expect("fixture should parse");

        assert_eq!(detail.title, "Santo");
        assert_eq!(detail.key.as_deref(), Some("C"));
        assert_eq!(detail.sections.len(), 1);

        let verse = &detail.sections[0];
        assert_eq!(verse.name.as_deref(), Some("Verse"));
        assert_eq!(verse.lines.len(), 2);

        let first = &verse.lines[0];
        assert_eq!(first.text, "Santo, santo");
        let positions: Vec<(u32, &str)> = first
            .chords
            .iter()
            .map(|mark| (mark.position, mark.chord.as_str()))
            .collect();
        assert_eq!(positions, [(0, "C"), (7, "G")]);

        // A segunda linha começa com acorde na coluna zero.
        assert_eq!(verse.lines[1].text, "santo");
        assert_eq!(verse.lines[1].chords[0].position, 0);
        assert_eq!(verse.lines[1].chords[0].chord, "Am");
    }

    #[test]
    fn read_song_expoe_a_articulacao_e_a_transposicao_preserva() {
        let cifra = "{title: Santo}\n{key: C}\n\n[Verse]\n[^C]Santo [>G]santo [Am<>]\n".to_owned();
        let detail = read_song(cifra.clone()).expect("fixture should parse");
        let chords = &detail.sections[0].lines[0].chords;
        assert_eq!(chords[0].articulacao.as_deref(), Some("push"));
        assert_eq!(chords[1].articulacao.as_deref(), Some("acento"));
        assert_eq!(chords[2].articulacao.as_deref(), Some("let_ring"));
        // Sem marca é `None` — nada inventado.
        let sem_marca = read_song("{title: Santo}\n[Verse]\n[C]santo\n".to_owned())
            .expect("fixture should parse");
        assert_eq!(sem_marca.sections[0].lines[0].chords[0].articulacao, None);

        let transposta = transpose_song(cifra, "D".to_owned()).expect("transpose should work");
        let chords = &transposta.sections[0].lines[0].chords;
        assert_eq!(chords[0].chord, "D");
        assert_eq!(chords[0].articulacao.as_deref(), Some("push"));
        assert_eq!(chords[1].chord, "A");
        assert_eq!(chords[1].articulacao.as_deref(), Some("acento"));
        assert_eq!(chords[2].chord, "Bm");
        assert_eq!(chords[2].articulacao.as_deref(), Some("let_ring"));
    }

    #[test]
    fn transposes_the_song_and_updates_the_key() {
        let detail = transpose_song(
            "{title: Santo}\n{key: C}\n\n[Verse]\n[C]Santo [G]santo\n".to_owned(),
            "D".to_owned(),
        )
        .expect("transpose should work");

        assert_eq!(detail.key.as_deref(), Some("D"));
        let chords: Vec<&str> = detail.sections[0].lines[0]
            .chords
            .iter()
            .map(|mark| mark.chord.as_str())
            .collect();
        assert_eq!(chords, ["D", "A"]);
    }

    #[test]
    fn refuses_to_transpose_without_a_key_instead_of_guessing() {
        let error = transpose_song("[C]sem tom\n".to_owned(), "D".to_owned())
            .expect_err("sem tom não há intervalo");
        assert!(error.contains("sem tom"), "{error}");
    }

    #[test]
    fn refuses_an_unknown_target_key() {
        let error = transpose_song("{key: C}\n[C]texto\n".to_owned(), "H".to_owned())
            .expect_err("H não é tom");
        assert!(error.contains("tom inválido"), "{error}");
    }

    #[test]
    fn offers_twelve_keys_with_flats_on_the_black_ones() {
        let keys = key_choices();
        assert_eq!(keys.len(), 12);
        assert_eq!(keys[0], "C");
        assert!(keys.contains(&"Bb".to_owned()));
        assert!(!keys.contains(&"A#".to_owned()), "a tela escreve bemóis");
    }

    // ── Agenda: a leitura passa pelo armazenamento de verdade ──────────────
    //
    // Cada teste monta uma biblioteca real num diretório único do temp do
    // sistema (índice + bundles + arquivos de agenda), chama a função da ponte e
    // confere o que voltou. Não há dublê de armazenamento: o que se prova é o
    // caminho `bridge → notation_bundle → disco`.

    use notation_bundle::bundle::{Execucao, SetlistId, SongBundle, SongId};
    use std::path::{Path, PathBuf};
    use std::sync::atomic::{AtomicU32, Ordering};

    static COUNTER: AtomicU32 = AtomicU32::new(0);

    /// Diretório único sob o temp do sistema, removido ao cair.
    /// Fixtures do bundle: partitura e tablatura que a edição de link **não**
    /// pode descartar.
    const MUSICXML_SANTO: &str = r#"<?xml version="1.0" encoding="UTF-8"?>
<score-partwise version="4.0">
  <work><work-title>Santo</work-title></work>
  <part-list><score-part id="P1"><part-name>Melodia</part-name></score-part></part-list>
  <part id="P1"><measure number="1">
    <attributes><divisions>1</divisions><key><fifths>0</fifths></key>
      <time><beats>4</beats><beat-type>4</beat-type></time></attributes>
    <harmony><root><root-step>C</root-step></root><kind>major</kind></harmony>
    <note><pitch><step>C</step><octave>4</octave></pitch><duration>4</duration></note>
  </measure></part>
</score-partwise>"#;

    const ATEX_SOLO: &str = r#"<GPIF>
<Score><Title>Santo</Title></Score>
<Track><Name>solo</Name></Track>
</GPIF>"#;

    struct Scratch(PathBuf);

    impl Scratch {
        fn new(name: &str) -> Self {
            let unique = COUNTER.fetch_add(1, Ordering::Relaxed);
            let path = std::env::temp_dir().join(format!(
                "kentron-ffi-{}-{unique}-{name}",
                std::process::id()
            ));
            std::fs::create_dir_all(&path).unwrap_or_else(|erro| panic!("scratch: {erro}"));
            Self(path)
        }

        fn path(&self) -> &Path {
            &self.0
        }

        fn base_dir(&self) -> String {
            self.0.to_string_lossy().into_owned()
        }
    }

    impl Drop for Scratch {
        fn drop(&mut self) {
            let _ = std::fs::remove_dir_all(&self.0);
        }
    }

    /// Escreve uma biblioteca de verdade: os bundles e o índice `library.json`.
    fn biblioteca(dir: &Path) {
        let obras = [
            ("santo", "Santo"),
            ("hino-3", "Hino 3"),
            ("arranjo-coral", "Santo (arranjo do coral)"),
        ];
        let mut library = Library::new();
        for (id, titulo) in obras {
            let fonte = format!("{{title: {titulo}}}\n{{key: C}}\n\n[Verse]\n[C]texto\n");
            let song = ChordProParser::parse(&fonte).expect("fixture deve parsear");
            let bundle = SongBundle::new(SongId::new(id).expect("id válido"), song)
                .expect("fixture tem título");
            notation_bundle::bundle_store::save_bundle(&dir.join(id), &bundle, None)
                .expect("salvar bundle");
            library.add(bundle).expect("biblioteca sem duplicata");
        }
        notation_bundle::bundle_store::save_library(dir, &library).expect("salvar índice");
    }

    /// Escreve uma agenda de verdade (`<dir>/setlists/<arquivo>`).
    fn agenda(dir: &Path, arquivo: &str, setlist: &Setlist) {
        let agenda_dir = dir.join("setlists");
        std::fs::create_dir_all(&agenda_dir).expect("criar setlists/");
        notation_bundle::bundle_store::save_setlist(&agenda_dir.join(arquivo), setlist)
            .expect("salvar agenda");
    }

    fn nova_agenda(id: &str, nome: &str) -> Setlist {
        Setlist::new(SetlistId::new(id).expect("id da agenda"), nome).expect("nome da agenda")
    }

    #[test]
    fn lists_every_event_with_titles_in_event_order() {
        let scratch = Scratch::new("agenda-cheia");
        biblioteca(scratch.path());
        let library =
            notation_bundle::bundle_store::load_library(scratch.path()).expect("biblioteca");

        let mut culto = nova_agenda("culto-1", "Culto da manhã")
            .com_data("2026-11-22")
            .com_tipo("culto");
        culto
            .push(&library, SongId::new("santo").expect("id"))
            .expect("primeira execução");
        culto
            .push_execucao(
                &library,
                Execucao::new(SongId::new("arranjo-coral").expect("id"))
                    .com_versao("versão do coral")
                    .com_tom("D"),
            )
            .expect("segunda execução");
        agenda(scratch.path(), "culto-1.json", &culto);

        let mut ensaio = nova_agenda("ensaio-0", "Ensaio de quinta").com_tipo("ensaio");
        ensaio
            .push(&library, SongId::new("hino-3").expect("id"))
            .expect("execução");
        agenda(scratch.path(), "ensaio-0.json", &ensaio);

        let eventos = listar_agenda(scratch.base_dir()).expect("listar agenda");

        assert_eq!(eventos.len(), 2, "duas agendas no disco");
        // Ordem do núcleo: nome do arquivo — `culto-1.json` antes de `ensaio-0.json`.
        assert_eq!(eventos[0].id, "culto-1");
        assert_eq!(eventos[0].nome, "Culto da manhã");
        assert_eq!(eventos[0].data.as_deref(), Some("2026-11-22"));
        assert_eq!(eventos[0].tipo.as_deref(), Some("culto"));
        assert_eq!(eventos[0].execucoes.len(), 2);

        let santo = &eventos[0].execucoes[0];
        assert_eq!(santo.song_id, "santo");
        assert_eq!(santo.titulo, "Santo");
        assert_eq!(santo.versao, None, "versão não declarada não é inventada");
        assert_eq!(santo.tom, None);

        let coral = &eventos[0].execucoes[1];
        assert_eq!(coral.song_id, "arranjo-coral");
        assert_eq!(coral.titulo, "Santo (arranjo do coral)");
        assert_eq!(coral.versao.as_deref(), Some("versão do coral"));
        assert_eq!(coral.tom.as_deref(), Some("D"));

        assert!(
            eventos[0].core.starts_with("kentron_ffi "),
            "{}",
            eventos[0].core
        );

        assert_eq!(eventos[1].id, "ensaio-0");
        assert_eq!(eventos[1].data, None, "ensaio sem data declarada");
        assert_eq!(eventos[1].execucoes[0].song_id, "hino-3");
        assert_eq!(eventos[1].execucoes[0].titulo, "Hino 3");
    }

    #[test]
    fn a_library_without_agenda_is_zero_events_and_not_an_error() {
        let scratch = Scratch::new("agenda-ausente");
        biblioteca(scratch.path());

        let eventos = listar_agenda(scratch.base_dir()).expect("sem agenda não é erro");
        assert!(eventos.is_empty(), "nenhum evento, e nenhum erro");
    }

    // ── A gravação mantém o índice ─────────────────────────────────────────
    //
    // Medido antes da correção: `salvar_na_biblioteca` deixava só
    // `<base>/<id>/meta.json` e `<base>/<id>/song.cho`, e a leitura seguinte
    // respondia "missing file: .../library.json". Sem índice, o app não lista o
    // que ele mesmo salvou — nem a biblioteca, nem a agenda.

    #[test]
    fn saving_keeps_the_index_the_readers_use() {
        let scratch = Scratch::new("indice-apos-salvar");
        let base = scratch.base_dir();

        salvar_na_biblioteca(
            base.clone(),
            "santo".to_owned(),
            "{title: Santo}\n{key: C}\n\n[Verse]\n[C]texto\n".to_owned(),
            None,
        )
        .expect("salvar a primeira obra");
        salvar_na_biblioteca(
            base.clone(),
            "hino-3".to_owned(),
            "{title: Hino 3}\n{key: G}\n\n[Verse]\n[G]texto\n".to_owned(),
            None,
        )
        .expect("salvar a segunda obra");

        assert!(
            scratch.path().join("library.json").is_file(),
            "o índice existe depois de salvar"
        );
        let titulos: Vec<String> = listar_biblioteca(base.clone())
            .expect("listar o que foi salvo")
            .into_iter()
            .map(|musica| musica.title)
            .collect();
        assert_eq!(titulos, ["Hino 3", "Santo"], "ordem por id");

        // E a agenda do mesmo diretório já é legível (sem evento ainda).
        assert!(listar_agenda(base).expect("agenda vazia").is_empty());
    }

    /// Escreve um "áudio" de mentira: o hash só precisa do conteúdo.
    fn audio_de_mentira(scratch: &Scratch, nome: &str, bytes: &[u8]) -> String {
        let caminho = scratch.path().join(nome);
        std::fs::write(&caminho, bytes).expect("escrever o áudio de mentira");
        caminho.to_string_lossy().into_owned()
    }

    #[test]
    fn gravacao_importada_vira_versao_na_biblioteca_sem_stems() {
        let scratch = Scratch::new("gravacao-avulsa");
        let base = scratch.base_dir();
        let audio = audio_de_mentira(&scratch, "Espelhos Mágicos.mp3", b"primeira gravacao");

        let resumo = salvar_gravacao_na_biblioteca(
            base.clone(),
            audio.clone(),
            "Espelhos Mágicos".to_owned(),
            Some("D".to_owned()),
            None,
        )
        .expect("salvar a gravação");

        assert_eq!(resumo.title, "Espelhos Mágicos");
        assert_eq!(resumo.key.as_deref(), Some("D"));
        assert!(resumo.tem_gravacao, "a versão carrega a gravação");
        assert!(
            resumo.id.starts_with("espelhos-magicos-"),
            "o id é o slug do título + hash: {}",
            resumo.id
        );
        assert_eq!(resumo.id.len(), "espelhos-magicos-".len() + 8);

        // O que o dono viu: fechar o app e perder tudo. A lista tem de trazer.
        let lista = listar_biblioteca(base.clone()).expect("listar a biblioteca");
        assert_eq!(lista.len(), 1);
        assert_eq!(lista[0].id, resumo.id);
        assert!(lista[0].tem_gravacao);
        assert!(lista[0].sections == 0, "sem notação ainda");

        // A gravação é **referenciada**, não copiada (ADR-0013/0025).
        assert!(std::path::Path::new(&audio).is_file());
        let copias: Vec<_> = std::fs::read_dir(scratch.path())
            .expect("ler o diretório")
            .filter_map(Result::ok)
            .map(|entrada| entrada.file_name().to_string_lossy().into_owned())
            .filter(|nome| nome.ends_with(".mp3"))
            .collect();
        assert_eq!(copias, ["Espelhos Mágicos.mp3"], "o áudio fica onde está");
    }

    #[test]
    fn reimportar_o_mesmo_audio_atualiza_a_versao_e_nao_duplica() {
        let scratch = Scratch::new("gravacao-idempotente");
        let base = scratch.base_dir();
        let audio = audio_de_mentira(&scratch, "santo.wav", b"mesmo conteudo");

        let primeiro = salvar_gravacao_na_biblioteca(
            base.clone(),
            audio.clone(),
            "Santo".to_owned(),
            None,
            None,
        )
        .expect("primeira importação");
        let segundo =
            salvar_gravacao_na_biblioteca(base.clone(), audio, "Santo".to_owned(), None, None)
                .expect("segunda importação");

        assert_eq!(primeiro.id, segundo.id, "o id é estável por conteúdo");
        assert_eq!(listar_biblioteca(base).expect("listar").len(), 1);
    }

    #[test]
    fn a_mesma_gravacao_com_outro_nome_nao_vira_outra_musica() {
        let scratch = Scratch::new("gravacao-outro-nome");
        let base = scratch.base_dir();
        let audio = audio_de_mentira(&scratch, "galileu.mp3", b"mesmo conteudo");

        let primeiro = salvar_gravacao_na_biblioteca(
            base.clone(),
            audio.clone(),
            "Lyric Video".to_owned(),
            None,
            None,
        )
        .expect("primeira importação");
        let segundo =
            salvar_gravacao_na_biblioteca(base.clone(), audio, "Galileu".to_owned(), None, None)
                .expect("segunda importação");

        assert_eq!(primeiro.id, segundo.id);
        assert_eq!(listar_biblioteca(base).expect("listar").len(), 1);
    }

    #[test]
    fn dois_audios_com_o_mesmo_titulo_sao_duas_versoes() {
        let scratch = Scratch::new("gravacao-titulo-repetido");
        let base = scratch.base_dir();
        let um = audio_de_mentira(&scratch, "ao-vivo.wav", b"versao ao vivo");
        let dois = audio_de_mentira(&scratch, "estudio.wav", b"versao de estudio");

        let a = salvar_gravacao_na_biblioteca(
            base.clone(),
            um,
            "Santo".to_owned(),
            None,
            Some("ao vivo".to_owned()),
        )
        .expect("versão ao vivo");
        let b = salvar_gravacao_na_biblioteca(
            base.clone(),
            dois,
            "Santo".to_owned(),
            None,
            Some("estúdio".to_owned()),
        )
        .expect("versão de estúdio");

        assert_ne!(a.id, b.id, "conteúdo diferente, versão diferente");
        assert_eq!(listar_biblioteca(base).expect("listar").len(), 2);
    }

    #[test]
    fn a_gravacao_nao_apaga_a_cifra_que_ja_estava_na_biblioteca() {
        let scratch = Scratch::new("gravacao-com-cifra");
        let base = scratch.base_dir();
        salvar_na_biblioteca(
            base.clone(),
            "santo".to_owned(),
            "{title: Santo}\n{key: C}\n\n[Verse]\n[C]texto\n".to_owned(),
            None,
        )
        .expect("salvar a cifra");
        let audio = audio_de_mentira(&scratch, "santo.wav", b"gravacao da cifra");

        salvar_gravacao_na_biblioteca(
            base.clone(),
            audio,
            "Santo (gravação)".to_owned(),
            None,
            None,
        )
        .expect("salvar a gravação");

        let titulos: Vec<String> = listar_biblioteca(base)
            .expect("listar")
            .into_iter()
            .map(|musica| musica.title)
            .collect();
        assert_eq!(titulos.len(), 2);
        assert!(titulos.iter().any(|t| t == "Santo"));
        assert!(titulos.iter().any(|t| t == "Santo (Gravação)"));
    }

    #[test]
    fn a_gravacao_vinculada_e_legivel_pela_versao() {
        let scratch = Scratch::new("gravacao-leitura");
        let base = scratch.base_dir();
        let audio = audio_de_mentira(&scratch, "santo.wav", b"conteudo da versao");
        let salvo = salvar_gravacao_na_biblioteca(
            base.clone(),
            audio.clone(),
            "Santo".to_owned(),
            Some("C".to_owned()),
            Some("ao vivo".to_owned()),
        )
        .expect("salvar a gravação");

        let gravacao = gravacao_da_versao(base.clone(), salvo.id.clone())
            .expect("ler a gravação")
            .expect("a versão tem gravação");
        assert_eq!(gravacao.caminho, audio);
        assert_eq!(
            gravacao.hash,
            hash_do_arquivo(&audio).expect("hash do mesmo arquivo")
        );
        assert!(
            salvo.id.ends_with(&gravacao.hash[..8]),
            "o id carrega os 8 primeiros do sha256"
        );
        assert_eq!(gravacao.rotulo.as_deref(), Some("ao vivo"));
        assert!(gravacao.existe);

        // Cifra pura não tem gravação: `None`, não erro.
        salvar_na_biblioteca(
            base.clone(),
            "cifra-pura".to_owned(),
            "{title: Cifra pura}\n{key: G}\n\n[Verse]\n[G]texto\n".to_owned(),
            None,
        )
        .expect("salvar cifra");
        assert!(
            gravacao_da_versao(base, "cifra-pura".to_owned())
                .expect("ler")
                .is_none()
        );
    }

    #[test]
    fn arquivo_fora_do_lugar_e_dito_como_tal_e_relocaliza_so_com_o_mesmo_conteudo() {
        let scratch = Scratch::new("gravacao-relocalizar");
        let base = scratch.base_dir();
        let audio = audio_de_mentira(&scratch, "original.wav", b"o mesmo conteudo");
        let salvo = salvar_gravacao_na_biblioteca(
            base.clone(),
            audio.clone(),
            "Santo".to_owned(),
            None,
            None,
        )
        .expect("salvar");

        // O usuário moveu o arquivo.
        let movido = scratch.path().join("outra pasta");
        std::fs::create_dir_all(&movido).expect("criar pasta");
        let novo = movido.join("renomeado.wav");
        std::fs::rename(&audio, &novo).expect("mover");
        let movido_txt = novo.to_string_lossy().into_owned();
        assert!(
            !gravacao_da_versao(base.clone(), salvo.id.clone())
                .expect("ler")
                .expect("tem gravação")
                .existe,
            "o vínculo aponta para o caminho antigo"
        );

        // Arquivo DIFERENTE é recusado: o vínculo é caminho + sha256.
        let outro = audio_de_mentira(&scratch, "outro.wav", b"outro conteudo");
        let erro = relocalizar_gravacao(base.clone(), salvo.id.clone(), outro)
            .expect_err("não é a mesma gravação");
        assert!(erro.contains("sha256"), "a recusa explica o hash: {erro}");

        // O arquivo certo, no lugar novo, é aceito.
        let relocalizada = relocalizar_gravacao(base.clone(), salvo.id.clone(), movido_txt.clone())
            .expect("relocalizar");
        assert_eq!(relocalizada.caminho, movido_txt);
        assert!(relocalizada.existe);
        let depois = gravacao_da_versao(base, salvo.id)
            .expect("ler")
            .expect("tem");
        assert_eq!(depois.caminho, movido_txt);
    }

    #[test]
    fn renomear_muda_o_titulo_e_preserva_id_gravacao_e_agenda() {
        let scratch = Scratch::new("renomear");
        let base = scratch.base_dir();
        let audio = audio_de_mentira(&scratch, "sem nome.wav", b"conteudo");
        let salvo =
            salvar_gravacao_na_biblioteca(base.clone(), audio, "Sem nome".to_owned(), None, None)
                .expect("salvar");

        let renomeado = renomear_obra(
            base.clone(),
            salvo.id.clone(),
            "  Santo de verdade  ".to_owned(),
        )
        .expect("renomear");
        assert_eq!(
            renomeado.title, "Santo de Verdade",
            "título sem espaços nas pontas (e caixa de título)"
        );
        assert_eq!(renomeado.id, salvo.id, "o id é a identidade: não muda");
        assert!(renomeado.tem_gravacao, "a gravação continua vinculada");

        let lista = listar_biblioteca(base.clone()).expect("listar");
        assert_eq!(lista.len(), 1);
        assert_eq!(lista[0].title, "Santo de Verdade");

        let erro = renomear_obra(base, salvo.id, "   ".to_owned()).expect_err("vazio recusa");
        assert!(erro.contains("vazio"), "a recusa diz o motivo: {erro}");
    }

    #[test]
    fn as_operacoes_da_gravacao_recusam_id_que_escapa_do_diretorio() {
        let scratch = Scratch::new("gravacao-guard");
        let base = scratch.base_dir();
        assert!(gravacao_da_versao(base.clone(), "../fora".to_owned()).is_err());
        assert!(
            relocalizar_gravacao(base.clone(), "../fora".to_owned(), "/tmp/x".to_owned()).is_err()
        );
        assert!(renomear_obra(base, "../fora".to_owned(), "X".to_owned()).is_err());
    }

    #[test]
    fn o_mixdown_soma_os_canais_ativos_e_reaproveita_o_cache() {
        let scratch = Scratch::new("mixdown");
        let base = scratch.base_dir();
        let audio = audio_de_mentira(&scratch, "gravacao.wav", b"audio da gravacao");
        let audio_do_teste = audio.clone();
        // Dois "stems" de verdade: WAVs PCM 16-bit com uma amostra só.
        let voz = scratch.path().join("voz.wav");
        let bateria = scratch.path().join("bateria.wav");
        mir_engine::wav::escrever(
            &mir_engine::wav::Audio {
                taxa: 44_100,
                canais: 1,
                amostras: vec![0.5, 0.5],
                metadados: std::collections::HashMap::new(),
            },
            &voz,
        )
        .expect("escrever voz");
        mir_engine::wav::escrever(
            &mir_engine::wav::Audio {
                taxa: 44_100,
                canais: 1,
                amostras: vec![0.25, 0.25],
                metadados: std::collections::HashMap::new(),
            },
            &bateria,
        )
        .expect("escrever bateria");

        let caminho = mixar_stems(
            base.clone(),
            audio,
            vec![
                CanalDeMix {
                    caminho: voz.to_string_lossy().into_owned(),
                    ganho: 1.0,
                },
                CanalDeMix {
                    caminho: bateria.to_string_lossy().into_owned(),
                    ganho: 1.0,
                },
            ],
        )
        .expect("mixar");
        assert!(std::path::Path::new(&caminho).is_file());
        let hash = mir_engine::hash::hash_arquivo(std::path::Path::new(&audio_do_teste))
            .expect("hash do áudio");
        assert!(
            std::path::Path::new(&caminho)
                .parent()
                .is_some_and(|p| p.ends_with(std::path::Path::new("mixdown").join(&hash))),
            "o mixdown mora em mixdown/<hash da gravação>/: {caminho}"
        );
        let lido = mir_engine::wav::ler_arquivo(std::path::Path::new(&caminho)).expect("ler");
        for amostra in &lido.amostras {
            assert!(
                (amostra - 0.75).abs() < 1.0 / 16_000.0,
                "soma com ganho 1: {amostra}"
            );
        }

        // Cache: mesma seleção devolve o mesmo arquivo (e não há `.part`).
        let de_novo = mixar_stems(
            base.clone(),
            scratch
                .path()
                .join("gravacao.wav")
                .to_string_lossy()
                .into_owned(),
            vec![
                CanalDeMix {
                    caminho: voz.to_string_lossy().into_owned(),
                    ganho: 1.0,
                },
                CanalDeMix {
                    caminho: bateria.to_string_lossy().into_owned(),
                    ganho: 1.0,
                },
            ],
        )
        .expect("mixar de novo");
        assert_eq!(de_novo, caminho, "a chave é determinística");
        assert!(
            !std::path::Path::new(&caminho)
                .with_extension("wav.part")
                .exists()
        );

        // Solo/mute muda a chave e o conteúdo: só a voz.
        let so_voz = mixar_stems(
            base,
            scratch
                .path()
                .join("gravacao.wav")
                .to_string_lossy()
                .into_owned(),
            vec![
                CanalDeMix {
                    caminho: voz.to_string_lossy().into_owned(),
                    ganho: 1.0,
                },
                CanalDeMix {
                    caminho: bateria.to_string_lossy().into_owned(),
                    ganho: 0.0,
                },
            ],
        )
        .expect("solo");
        assert_ne!(so_voz, caminho, "outra seleção, outro arquivo");
        let lido = mir_engine::wav::ler_arquivo(std::path::Path::new(&so_voz)).expect("ler");
        for amostra in &lido.amostras {
            assert!(
                (amostra - 0.5).abs() < 1.0 / 16_000.0,
                "só a voz: {amostra}"
            );
        }
    }

    /// Um resumo de análise mínimo, com seções e acordes, para os testes da cifra.
    #[test]
    fn a_cifra_revista_segue_o_baixo_e_guarda_o_grau() {
        use mir_engine::cifra_harmonica::{Nota, Notas};
        let resumo = resumo_com_acordes();
        let nota = |midi| Nota {
            inicio_s: 0.0,
            fim_s: 1.57,
            midi,
            forca: 1.0,
        };
        // Sol no baixo e a tríade de Sol soando, onde o detector ouviu Ré.
        let notas = Notas {
            soltas: vec![nota(55), nota(59), nota(62)],
            baixo: vec![nota(31)],
            voz: Vec::new(),
        };
        let revisto = rever_resumo(&resumo, &notas).expect("há grade e notas");
        assert_eq!(revisto.acordes[0].acorde, "G");
        assert_eq!(revisto.acordes[0].origem_terca, "notas");
        let mut sem_grade = resumo_com_acordes();
        sem_grade.compasso.compasso_s = 0.0;
        assert!(rever_resumo(&sem_grade, &notas).is_none());
    }

    #[test]
    fn a_partitura_da_banda_diz_o_que_falta() {
        let scratch = Scratch::new("partitura_da_banda");
        let musica = std::path::Path::new(&scratch.base_dir()).join("musica.wav");
        std::fs::write(&musica, b"nao importa").expect("grava");
        let caminho = musica.to_string_lossy().into_owned();
        let pronta = partitura_da_banda(
            scratch.base_dir(),
            caminho.clone(),
            String::new(),
            String::new(),
        )
        .expect("sem o leitor não é erro");
        assert!(pronta.falta_o_leitor && pronta.musicxml.is_empty());
        assert!(
            partitura_da_banda(
                scratch.base_dir(),
                caminho,
                "cinco".to_owned(),
                String::new()
            )
            .is_err()
        );
    }

    #[test]
    fn sem_o_leitor_de_notas_vale_a_cifra_do_detector() {
        let scratch = Scratch::new("sem-leitor");
        let audio = scratch.path().join("a.wav");
        std::fs::write(&audio, b"x").expect("gravar");
        assert!(notas_para_a_cifra(&scratch.base_dir(), &audio, None, Vec::new).is_none());
    }

    #[test]
    fn o_andamento_na_metade_muda_a_barra_e_fica_gravado() {
        let scratch = Scratch::new("oitava-do-andamento");
        let mut resumo = resumo_com_acordes();
        resumo.bpm = 134.0;
        resumo.compasso.compasso_s = 1.8;
        resumo.compasso.tempos_s = Some(vec![0.0, 0.45, 0.9, 1.35]);
        let metade = andamento_na_oitava(resumo, false);
        assert!((metade.bpm - 67.0).abs() < 1.0e-4);
        assert!((metade.compasso.compasso_s - 3.6).abs() < 1.0e-4);
        assert_eq!(metade.compasso.tempos_s, Some(vec![0.0, 0.9]));

        let hash = metade.hash_entrada.clone();
        salvar_analise(scratch.base_dir(), "a.wav".to_owned(), metade).expect("salvar");
        assert_eq!(andamento_escolhido(&scratch.base_dir(), &hash), Some(67.0));
    }

    #[test]
    fn a_contagem_do_musico_muda_a_grade_do_relatorio() {
        let audio = mir_engine::wav::Audio {
            metadados: std::collections::HashMap::new(),
            amostras: vec![0.0; 44_100],
            taxa: 44_100,
            canais: 1,
        };
        let mut relatorio = mir_engine::analyze(&audio, &mir_engine::Opts::default());
        relatorio.tempo.bpm = 134.0;
        relatorio.compasso.compasso_s = 1.8;
        assert!(
            !relatorio.escolher_andamento(90.0),
            "não é dobro nem metade"
        );
        assert!(relatorio.escolher_andamento(67.0));
        assert!((relatorio.tempo.bpm - 67.0).abs() < 1.0e-4);
        assert!((relatorio.compasso.compasso_s - 3.6).abs() < 1.0e-4);
    }

    fn resumo_com_acordes() -> ResumoAnalise {
        ResumoAnalise {
            duracao_s: 120.0,
            taxa: 44_100,
            afinacao_cents: 0.0,
            bpm: 76.0,
            andamento_escolhido: None,
            compasso: CompassoResumo {
                batidas: 4,
                tempo_um_ouvido: None,
                tempos_s: None,
                nome_sugerido: Some("4/4".to_owned()),
                compasso_s: 1.57,
                inicio_s: 0.0,
                confiavel: true,
                aviso_de_nivel: None,
                nivel_ambiguo_batidas: None,
                alternativas: Vec::new(),
                margem: 0.0,
                confianca: 0.0,
                margem_dobra: 0.0,
            },
            tonalidade: TonalidadeResumo {
                nome: "D".to_owned(),
                segunda_nome: None,
                correlacao: 0.9,
                margem: 0.3,
                fragil: false,
            },
            ciclo: None,
            cadencia: None,
            fundida: None,
            consenso: false,
            terca_cobertura: 0.0,
            confronto: None,
            grade_ritmica: None,
            abstencoes: Vec::new(),
            acordes: vec![
                TrechoAcorde {
                    inicio_s: 0.0,
                    fim_s: 2.0,
                    acorde: "D".to_owned(),
                    confianca: 0.9,
                    origem_terca: "croma".to_owned(),
                    grau: None,
                    diatonico: None,
                    acorde_avancado: "D".to_owned(),
                    extensoes: Vec::new(),
                    micro: false,
                    posicao_compasso: None,
                    deslocamento_tatum: None,
                },
                TrechoAcorde {
                    inicio_s: 2.0,
                    fim_s: 4.0,
                    acorde: "A".to_owned(),
                    confianca: 0.8,
                    origem_terca: "croma".to_owned(),
                    grau: None,
                    diatonico: None,
                    acorde_avancado: "A".to_owned(),
                    extensoes: Vec::new(),
                    micro: false,
                    posicao_compasso: None,
                    deslocamento_tatum: None,
                },
                TrechoAcorde {
                    inicio_s: 4.0,
                    fim_s: 6.0,
                    acorde: "Bm".to_owned(),
                    confianca: 0.7,
                    origem_terca: "croma".to_owned(),
                    grau: None,
                    diatonico: None,
                    acorde_avancado: "Bm".to_owned(),
                    extensoes: Vec::new(),
                    micro: false,
                    posicao_compasso: None,
                    deslocamento_tatum: None,
                },
            ],
            secoes: vec![SecaoAnalise {
                inicio_s: 0.0,
                fim_s: 60.0,
                rotulo: "A".to_owned(),
                papel: "verso".to_owned(),
                energia_relativa: 1.0,
            }],
            dynamics: DynamicsResumo {
                lufs: -14.0,
                lra_lu: 6.0,
                pico_dbfs: -1.0,
                pico_verdadeiro_dbfs: Some(-0.8),
            },
            baixo: Vec::new(),
            linha_baixo: Vec::new(),
            textura: Vec::new(),
            motor: "mir_engine teste".to_owned(),
            hash_entrada: "a".repeat(64),
            metadados: std::collections::HashMap::new(),
        }
    }

    #[test]
    fn a_gravacao_importada_ganha_cifra_sem_perder_a_versao() {
        // O dono: "cadê a cifra? não renderiza, não mostra, não tenho acesso"
        // (2026-12-02). A obra do import nasce sem notação; aqui ela recebe a
        // cifra que o motor já leu — e a gravação continua vinculada.
        let scratch = Scratch::new("cifra-da-analise");
        let base = scratch.base_dir();
        let audio = audio_de_mentira(&scratch, "lugar.wav", b"gravacao");
        let salvo = salvar_gravacao_na_biblioteca(
            base.clone(),
            audio,
            "Um Lugar para 2".to_owned(),
            Some("D".to_owned()),
            None,
        )
        .expect("salvar a gravação");
        assert_eq!(salvo.sections, 0, "sem cifra ainda");

        let com_cifra =
            salvar_cifra_da_analise(base.clone(), salvo.id.clone(), resumo_com_acordes())
                .expect("salvar a cifra")
                .resumo;
        assert_eq!(com_cifra.title, "Um Lugar para 2");
        assert_eq!(com_cifra.sections, 1, "a seção do motor entrou");
        assert_eq!(com_cifra.key.as_deref(), Some("D"));
        assert!(com_cifra.tem_gravacao, "a versão continua com a gravação");
        assert!(!com_cifra.chords.is_empty(), "os acordes aparecem na lista");

        let chordpro = carregar_da_biblioteca(base.clone(), salvo.id.clone()).expect("ler");
        assert!(chordpro.contains("{title: Um Lugar para 2}"), "{chordpro}");
        assert!(
            chordpro.contains("[D] [A] [Bm]"),
            "acordes em sequência: {chordpro}"
        );
        assert!(chordpro.contains("[A]"), "a seção: {chordpro}");

        // A lista é a única fonte da biblioteca: o que ela diz tem de bater.
        let lista = listar_biblioteca(base).expect("listar");
        assert_eq!(lista.len(), 1);
        assert_eq!(lista[0].sections, 1);
    }

    #[test]
    fn a_cifra_da_analise_nao_perde_a_partitura_nem_a_tablatura() {
        // A mesma classe do defeito de `salvar_cifra_texto`: reconstruir o bundle
        // deixava a partitura órfã no disco e a biblioteca inteira ilegível.
        let scratch = Scratch::new("cifra-da-analise-preserva");
        biblioteca(scratch.path());
        let tab =
            notation_bundle::bundle::Tablatura::nova("solo", ATEX_SOLO).expect("tab de fixture");
        let dir = scratch.path().join("santo");
        let bundle = notation_bundle::bundle_store::load_bundle(&dir).expect("bundle");
        let bundle = bundle
            .com_musicxml(MUSICXML_SANTO)
            .com_tablatura(tab)
            .expect("tab válida");
        notation_bundle::bundle_store::save_bundle(&dir, &bundle, None).expect("salvar");

        salvar_cifra_da_analise(scratch.base_dir(), "santo".to_owned(), resumo_com_acordes())
            .expect("trocar pela cifra da análise");

        let recarregado = notation_bundle::bundle_store::load_bundle(&dir)
            .expect("a obra continua legível depois da troca");
        assert!(recarregado.musicxml().is_some(), "a partitura continua");
        assert_eq!(recarregado.tabs().len(), 1, "a tablatura continua");
        assert_eq!(
            listar_biblioteca(scratch.base_dir())
                .expect("a biblioteca inteira continua legível")
                .len(),
            3
        );
    }

    #[test]
    fn o_tom_preferido_transpoe_a_cifra_pelo_grau() {
        // O músico corrige o tom (editor de tom, ADR-0030): a cifra é
        // **transposta pela estrutura em graus**, não reanalisada. A análise é
        // em D (D = i, A = V, Bm = vi); em C, os mesmos graus dão C · G · Am.
        let scratch = Scratch::new("cifra-transposta");
        let base = scratch.base_dir();
        let audio = audio_de_mentira(&scratch, "lugar.wav", b"gravacao");
        let salvo = salvar_gravacao_na_biblioteca(
            base.clone(),
            audio,
            "Um Lugar para 2".to_owned(),
            Some("D".to_owned()),
            None,
        )
        .expect("salvar a gravação");
        editar_obra(
            base.clone(),
            salvo.id.clone(),
            "Um Lugar para 2".to_owned(),
            None,
            None,
            None,
            None,
            Some("C".to_owned()),
        )
        .expect("corrigir o tom");

        let mut resumo = resumo_com_acordes();
        resumo.fundida = Some(EstimativaResumo {
            tonica: 2, // D
            menor: true,
            nome: "Dm".to_owned(),
            forca: 0.9,
            margem: 0.2,
            mediante: Some(true),
        });
        for (trecho, grau) in resumo.acordes.iter_mut().zip([0_u8, 7, 9]) {
            trecho.grau = Some(grau);
        }
        let com_cifra = salvar_cifra_da_analise(base.clone(), salvo.id.clone(), resumo)
            .expect("cifra")
            .resumo;
        assert_eq!(com_cifra.key.as_deref(), Some("C"), "o tom da obra manda");

        let chordpro = carregar_da_biblioteca(base.clone(), salvo.id.clone()).expect("ler");
        assert!(
            chordpro.contains("[C] [G] [Am]"),
            "os mesmos graus no tom novo: {chordpro}"
        );
        assert!(
            !chordpro.contains("[D]"),
            "nada ficou no tom antigo: {chordpro}"
        );
    }

    #[test]
    fn editar_o_tom_regera_a_cifra_pela_analise_e_preserva_a_ficha() {
        // O **editor de tom**: o músico muda o tom preferido e a cifra é
        // regerada pela análise salva, transposta pelos graus (ADR-0030). A
        // edição é atômica — e a ficha (artista, álbum) atravessa a regeração.
        let scratch = Scratch::new("cifra-regenerada");
        let base = scratch.base_dir();
        let audio = audio_de_mentira(&scratch, "lugar.wav", b"gravacao");
        let hash = hash_do_arquivo(&audio).expect("hash");
        let salvo = salvar_gravacao_na_biblioteca(
            base.clone(),
            audio.clone(),
            "Um Lugar para 2".to_owned(),
            Some("D".to_owned()),
            None,
        )
        .expect("salvar a gravação");

        let mut resumo = resumo_com_acordes();
        resumo.hash_entrada = hash;
        resumo.fundida = Some(EstimativaResumo {
            tonica: 2, // D
            menor: true,
            nome: "Dm".to_owned(),
            forca: 0.9,
            margem: 0.2,
            mediante: Some(true),
        });
        for (trecho, grau) in resumo.acordes.iter_mut().zip([0_u8, 7, 9]) {
            trecho.grau = Some(grau);
        }
        salvar_analise(base.clone(), audio, resumo).expect("salvar a análise");

        let editado = editar_obra(
            base.clone(),
            salvo.id.clone(),
            "Um Lugar para 2".to_owned(),
            Some("Fernandinho".to_owned()),
            Some("Uma Nova História".to_owned()),
            Some(2015),
            Some(2),
            Some("C".to_owned()),
        )
        .expect("corrigir o tom");

        let chordpro = carregar_da_biblioteca(base.clone(), salvo.id.clone()).expect("ler");
        assert!(
            chordpro.contains("[C] [G] [Am]"),
            "os mesmos graus no tom novo: {chordpro}"
        );
        assert_eq!(editado.tom_preferido.as_deref(), Some("C"));
        // A cifra regerada é a primeira da obra: uma revisão de origem `gerada`.
        let historico =
            listar_revisoes_da_cifra(base.clone(), salvo.id.clone()).expect("histórico");
        assert_eq!(historico.revisoes.len(), 1);
        assert_eq!(historico.revisoes[0].origem, OrigemDaCifra::Gerada);
        assert!(historico.revisoes[0].em_uso);
        let dados = dados_da_obra(base, salvo.id).expect("ficha");
        assert_eq!(dados.artista.as_deref(), Some("Fernandinho"));
        assert_eq!(dados.album.as_deref(), Some("Uma Nova História"));
        assert_eq!(dados.tom_preferido.as_deref(), Some("C"));
    }

    /// A distância (em semitons) de cada acorde até o tom declarado.
    ///
    /// É o **invariante** da transposição: mudar o tom e não mexer nos acordes
    /// (o defeito real de 2026-12-03) desloca todas as distâncias.
    fn distancias_ao_tom(chordpro: &str) -> Vec<usize> {
        let song = ChordProParser::parse(chordpro).expect("cifra");
        let tom = song.metadata.get("key").expect("tom declarado");
        let classe_tom =
            mir_engine::chords::classe_do_nome(tom.trim().trim_end_matches('m')).expect("tom");
        let mut saida = Vec::new();
        for secao in &song.sections {
            for linha in &secao.lines {
                for marca in &linha.chords {
                    let nome = &marca.chord;
                    let raiz_len = if nome
                        .as_bytes()
                        .get(1)
                        .is_some_and(|b| *b == b'#' || *b == b'b')
                    {
                        2
                    } else {
                        1
                    };
                    let classe =
                        mir_engine::chords::classe_do_nome(&nome[..raiz_len]).expect("raiz");
                    saida.push((classe + 12 - classe_tom) % 12);
                }
            }
        }
        saida.sort_unstable();
        saida
    }

    #[test]
    fn editar_o_tom_de_analise_antiga_transpoe_pelo_intervalo() {
        // Análises de antes da estrutura em graus não têm `grau`: transpor só o
        // `{key}` faria a cifra **mentir** (tom C com acordes em A). O intervalo
        // é a saída honesta.
        let scratch = Scratch::new("tom-analise-antiga");
        let base = scratch.base_dir();
        let audio = audio_de_mentira(&scratch, "antiga.wav", b"gravacao");
        let hash = hash_do_arquivo(&audio).expect("hash");
        let salvo = salvar_gravacao_na_biblioteca(
            base.clone(),
            audio.clone(),
            "Antiga".to_owned(),
            Some("A".to_owned()),
            None,
        )
        .expect("salvar");
        salvar_na_biblioteca(
            base.clone(),
            salvo.id.clone(),
            "{title: Antiga}\n{key: A}\n[Verse]\n[A]texto [D]aqui [E]fim\n".to_owned(),
            None,
        )
        .expect("salvar a cifra");
        let mut resumo = resumo_com_acordes();
        resumo.hash_entrada = hash;
        resumo.tonalidade.nome = "A".to_owned();
        resumo.fundida = None;
        for trecho in &mut resumo.acordes {
            trecho.grau = None;
        }
        salvar_analise(base.clone(), audio, resumo).expect("análise antiga");
        let antes = carregar_da_biblioteca(base.clone(), salvo.id.clone()).expect("ler antes");

        editar_obra(
            base.clone(),
            salvo.id.clone(),
            "Antiga".to_owned(),
            None,
            None,
            None,
            None,
            Some("C".to_owned()),
        )
        .expect("corrigir o tom");

        let chordpro = carregar_da_biblioteca(base, salvo.id).expect("ler");
        assert!(chordpro.contains("{key: C}"), "{chordpro}");
        assert!(
            chordpro.contains("[C]texto [F]aqui [G]fim"),
            "de A para C são +3 semitons: {chordpro}"
        );
        assert_eq!(
            distancias_ao_tom(&antes),
            distancias_ao_tom(&chordpro),
            "o tom mudou e os acordes mudaram junto — a distância é invariante"
        );
    }

    #[test]
    fn editar_o_tom_de_obra_sem_analise_nao_e_erro() {
        // Sem análise não há cifra para regerar — e mudar a ficha continua
        // valendo (obra só de cifra é o caso normal).
        let scratch = Scratch::new("tom-sem-analise");
        let base = scratch.base_dir();
        let audio = audio_de_mentira(&scratch, "so-cifra.wav", b"gravacao");
        let salvo = salvar_gravacao_na_biblioteca(
            base.clone(),
            audio,
            "Sem análise".to_owned(),
            Some("D".to_owned()),
            None,
        )
        .expect("salvar");
        let dados = editar_obra(
            base.clone(),
            salvo.id.clone(),
            "Sem análise".to_owned(),
            None,
            None,
            None,
            None,
            Some("C".to_owned()),
        )
        .expect("editar sem análise");
        assert_eq!(dados.tom_preferido.as_deref(), Some("C"));
    }

    #[test]
    fn a_analise_salva_antes_da_separacao_e_ouvida_de_novo_sem_a_bateria() {
        const TAXA: u32 = 44_100;
        let scratch = Scratch::new("sem-bateria");
        let som = |parciais: &[(f32, f32)]| -> Vec<f32> {
            (0..TAXA * 24)
                .map(|i| {
                    let t = i as f32 / TAXA as f32;
                    parciais
                        .iter()
                        .map(|(hz, a)| a * (std::f32::consts::TAU * hz * t).sin())
                        .sum()
                })
                .collect()
        };
        let gravar = |caminho: &std::path::Path, amostras: Vec<f32>| {
            let audio = mir_engine::wav::Audio {
                taxa: TAXA,
                canais: 1,
                amostras,
                metadados: Default::default(),
            };
            mir_engine::wav::escrever(&audio, caminho).unwrap();
        };
        // Um teclado em si sem a terça e um tambor afinado em ré.
        let teclado = som(&[(246.94, 0.08), (369.99, 0.08), (493.88, 0.06)]);
        let tambor = som(&[(73.42, 0.3), (146.83, 0.3)]);
        let base = std::path::PathBuf::from(scratch.base_dir());
        std::fs::create_dir_all(&base).unwrap();
        let musica = base.join("musica.wav");
        gravar(
            &musica,
            teclado.iter().zip(&tambor).map(|(a, b)| a + b).collect(),
        );
        let hash = hash_do_arquivo(musica.to_str().unwrap()).unwrap();
        let salva = resumo_de_analise(
            &mir_engine::analyze(
                &mir_engine::decode::abrir(&musica).unwrap(),
                &mir_engine::Opts::default(),
            ),
            hash.clone(),
            Default::default(),
        );
        assert!(salva.acordes.iter().any(|c| c.acorde.starts_with("Bm")));
        assert!(
            ouvir_sem_bateria(&scratch.base_dir(), &musica, &salva).is_none(),
            "sem stems não há o que ouvir de novo"
        );

        let pasta = base.join("stems").join(hash);
        std::fs::create_dir_all(&pasta).unwrap();
        let silencio = vec![0.0; teclado.len()];
        for (nome, amostras) in [
            ("drums", &tambor),
            ("other", &teclado),
            ("bass", &silencio),
            ("vocals", &silencio),
            ("guitar", &silencio),
            ("piano", &silencio),
        ] {
            gravar(&pasta.join(format!("{nome}.wav")), amostras.clone());
        }
        std::fs::write(pasta.join("manifest.json"), "{}").unwrap();

        let nova = ouvir_sem_bateria(&scratch.base_dir(), &musica, &salva).unwrap();
        assert!(!nova.acordes.is_empty());
        assert!(
            nova.acordes.iter().all(|c| !c.acorde.starts_with("Bm")),
            "{:?}",
            nova.acordes.iter().map(|c| &c.acorde).collect::<Vec<_>>()
        );
        assert_eq!(nova.bpm, salva.bpm);
    }

    #[test]
    fn salvar_cifra_recusa_id_que_escapa_do_diretorio() {
        let scratch = Scratch::new("cifra-guard");
        assert!(
            salvar_cifra_da_analise(
                scratch.base_dir(),
                "../fora".to_owned(),
                resumo_com_acordes()
            )
            .is_err()
        );
    }

    #[test]
    fn o_titulo_de_exibicao_composto_segue_a_regra_do_dono() {
        // "Artista, Música (Álbum, Ano)" + caixa de título (2026-12-02).
        assert_eq!(
            compor_titulo(
                Some("FERNANDINHO"),
                "faz chover",
                Some("uma nova história"),
                Some("2015")
            ),
            "Fernandinho, Faz Chover (Uma Nova História, 2015)"
        );
        assert_eq!(
            compor_titulo(None, "uM lugar PARA 2", None, None),
            "Um Lugar para 2"
        );
        assert_eq!(
            compor_titulo(Some("Oficina G3"), "espelhos mágicos", None, Some("1996")),
            "Oficina G3, Espelhos Mágicos (1996)"
        );
        // Padrão brasileiro: conectores em minúscula no meio do título.
        assert_eq!(
            compor_titulo(
                Some("ALINE BARROS"),
                "rendido estou",
                Some("extraordinário amor de deus"),
                None
            ),
            "Aline Barros, Rendido Estou (Extraordinário Amor de Deus)"
        );
        assert_eq!(
            caixa_de_titulo("DEUS É AMOR"),
            "Deus É Amor",
            "o verbo É não é conector"
        );
        assert_eq!(caixa_de_titulo("a casa de davi"), "A Casa de Davi");
        // Símbolo inicial preservado: "(cd" vira "(Cd".
        assert_eq!(
            caixa_de_titulo("(cd uma nova história)"),
            "(Cd Uma Nova História)"
        );
    }

    #[test]
    fn campos_da_versao_guardam_idioma_adaptador_e_obra_original() {
        let scratch = Scratch::new("campos-da-versao");
        biblioteca(scratch.path());
        let base = scratch.base_dir();
        let salvo = salvar_na_biblioteca(
            base.clone(),
            "santo-pt".to_owned(),
            "{title: Santo}\n{language: pt-BR}\n\n[Verse]\n[C]Santo\n".to_owned(),
            None,
        )
        .expect("salvar")
        .resumo;
        assert_eq!(salvo.language.as_deref(), Some("pt-BR"));

        let editado = definir_campos_da_obra(
            base.clone(),
            salvo.id.clone(),
            Some("en\n{title: Hack}".to_owned()),
            Some("Fulano".to_owned()),
            Some("santo-pt".to_owned()),
        )
        .expect("definir campos");
        assert_eq!(editado.language.as_deref(), Some("en {title: Hack}"));

        let dados = dados_da_obra(base.clone(), salvo.id.clone()).expect("dados");
        assert_eq!(dados.idioma.as_deref(), Some("en {title: Hack}"));
        assert_eq!(dados.adaptador.as_deref(), Some("Fulano"));
        assert_eq!(dados.obra_original.as_deref(), Some("santo-pt"));

        let lido = carregar_da_biblioteca(base.clone(), salvo.id.clone()).expect("ler");
        assert!(lido.contains("{language: en {title: Hack}}"), "{lido}");
        assert_eq!(lido.lines().filter(|l| l.starts_with("{title:")).count(), 1);
        assert!(lido.contains("{adaptador: Fulano}"), "{lido}");
        assert!(lido.contains("{obra_original: santo-pt}"), "{lido}");

        let limpo =
            definir_campos_da_obra(base.clone(), salvo.id, None, None, None).expect("limpar");
        assert_eq!(limpo.language, None);
        let lido = carregar_da_biblioteca(base, "santo-pt".to_owned()).expect("reler");
        assert!(!lido.contains("{language:"), "{lido}");
        assert!(!lido.contains("{adaptador:"), "{lido}");
    }

    #[test]
    fn editar_os_dados_da_obra_muda_o_titulo_exibido_e_preserva_a_versao() {
        let scratch = Scratch::new("editar-dados");
        let base = scratch.base_dir();
        let audio = audio_de_mentira(&scratch, "bruto.wav", b"gravacao");
        let salvo = salvar_gravacao_na_biblioteca(
            base.clone(),
            audio,
            "faz chover".to_owned(),
            Some("A".to_owned()),
            None,
        )
        .expect("salvar");
        let id = salvo.id.clone();

        let editado = editar_obra(
            base.clone(),
            id.clone(),
            "faz chover".to_owned(),
            Some("Fernandinho".to_owned()),
            Some("Uma Nova História".to_owned()),
            Some(2015),
            Some(2),
            Some("E".to_owned()),
        )
        .expect("editar");

        assert_eq!(
            editado.title,
            "Fernandinho, Faz Chover (Uma Nova História, 2015)"
        );
        assert_eq!(editado.id, id, "o id não muda");
        assert!(editado.tem_gravacao, "a gravação continua vinculada");
        assert_eq!(editado.artist.as_deref(), Some("Fernandinho"));
        assert_eq!(editado.interprete.as_deref(), Some("Fernandinho"));
        assert_eq!(editado.album.as_deref(), Some("Uma Nova História"));
        assert_eq!(editado.ano, Some(2015));
        assert_eq!(editado.faixa, Some(2));
        assert_eq!(editado.tom_preferido.as_deref(), Some("E"));
        assert_eq!(editado.titulo, "faz chover", "o título cru fica separado");

        // O que o editor lê de volta é o **cru**, não o composto.
        let dados = dados_da_obra(base.clone(), id.clone()).expect("dados");
        assert_eq!(dados.titulo, "faz chover");
        assert_eq!(dados.artista.as_deref(), Some("Fernandinho"));
        assert_eq!(dados.album.as_deref(), Some("Uma Nova História"));
        assert_eq!(dados.ano, Some(2015));
        assert_eq!(dados.faixa, Some(2));
        assert_eq!(dados.tom_preferido.as_deref(), Some("E"));

        // Só o título: os outros campos ficam.
        let so_titulo =
            renomear_obra(base.clone(), id.clone(), "outro nome".to_owned()).expect("renomear");
        assert_eq!(
            so_titulo.title,
            "Fernandinho, Outro Nome (Uma Nova História, 2015)"
        );
        let dados = dados_da_obra(base, id).expect("dados");
        assert_eq!(dados.album.as_deref(), Some("Uma Nova História"));
    }

    #[test]
    fn editar_os_dados_recusa_titulo_vazio_e_id_que_escapa() {
        let scratch = Scratch::new("editar-guard");
        let base = scratch.base_dir();
        let audio = audio_de_mentira(&scratch, "x.wav", b"x");
        let salvo = salvar_gravacao_na_biblioteca(base.clone(), audio, "x".to_owned(), None, None)
            .expect("salvar");
        assert!(
            editar_obra(
                base.clone(),
                salvo.id,
                "   ".to_owned(),
                None,
                None,
                None,
                None,
                None
            )
            .is_err()
        );
        assert!(
            editar_obra(
                base,
                "../fora".to_owned(),
                "X".to_owned(),
                None,
                None,
                None,
                None,
                None
            )
            .is_err()
        );
    }

    #[test]
    fn saving_the_same_id_updates_the_song_instead_of_duplicating_it() {
        let scratch = Scratch::new("indice-atualizacao");
        let base = scratch.base_dir();

        salvar_na_biblioteca(
            base.clone(),
            "santo".to_owned(),
            "{title: Santo}\n{key: C}\n\n[Verse]\n[C]texto\n".to_owned(),
            None,
        )
        .expect("salvar");
        salvar_na_biblioteca(
            base.clone(),
            "santo".to_owned(),
            "{title: Santo}\n{key: D}\n\n[Verse]\n[D]texto novo\n".to_owned(),
            None,
        )
        .expect("salvar de novo o mesmo id");

        let musicas = listar_biblioteca(base.clone()).expect("listar");
        assert_eq!(musicas.len(), 1, "o mesmo id não vira duas obras");
        assert_eq!(
            musicas[0].key.as_deref(),
            Some("D"),
            "a cifra foi atualizada"
        );
    }

    #[test]
    fn saving_refuses_a_corrupted_index_instead_of_recreating_it() {
        let scratch = Scratch::new("indice-corrompido");
        std::fs::write(scratch.path().join("library.json"), "{ não é JSON")
            .expect("gravar índice torto");

        let erro = salvar_na_biblioteca(
            scratch.base_dir(),
            "santo".to_owned(),
            "{title: Santo}\n{key: C}\n\n[Verse]\n[C]texto\n".to_owned(),
            None,
        )
        .expect_err("índice ilegível não pode ser recriado por cima");
        assert!(erro.contains("biblioteca"), "{erro}");
        assert!(erro.contains("store.json"), "o erro traz a chave: {erro}");
    }

    #[test]
    fn removing_a_song_drops_it_from_the_index() {
        let scratch = Scratch::new("indice-remocao");
        let base = scratch.base_dir();
        for (id, titulo) in [("santo", "Santo"), ("hino-3", "Hino 3")] {
            salvar_na_biblioteca(
                base.clone(),
                id.to_owned(),
                format!("{{title: {titulo}}}\n{{key: C}}\n\n[Verse]\n[C]texto\n"),
                None,
            )
            .expect("salvar");
        }

        remover_da_biblioteca(base.clone(), "hino-3".to_owned(), None).expect("remover");

        let titulos: Vec<String> = listar_biblioteca(base)
            .expect("o índice continua legível")
            .into_iter()
            .map(|musica| musica.title)
            .collect();
        assert_eq!(titulos, ["Santo"]);
    }

    #[test]
    fn removing_a_song_used_by_an_event_is_refused() {
        let scratch = Scratch::new("indice-remocao-bloqueada");
        let base = scratch.base_dir();
        salvar_na_biblioteca(
            base.clone(),
            "santo".to_owned(),
            "{title: Santo}\n{key: C}\n\n[Verse]\n[C]texto\n".to_owned(),
            None,
        )
        .expect("salvar");

        let library = notation_bundle::bundle_store::load_library(scratch.path())
            .expect("biblioteca com índice");
        let mut culto = nova_agenda("culto-1", "Culto da manhã");
        culto
            .push(&library, SongId::new("santo").expect("id"))
            .expect("execução");
        agenda(scratch.path(), "culto-1.json", &culto);

        let erro = remover_da_biblioteca(base.clone(), "santo".to_owned(), None)
            .expect_err("obra em uso não sai da biblioteca");
        assert!(
            erro.contains("Culto da manhã"),
            "o erro nomeia o evento: {erro}"
        );
        assert!(
            listar_agenda(base).expect("a agenda segue legível").len() == 1,
            "a obra continua na biblioteca e o evento continua lendo"
        );
    }

    #[test]
    fn removing_a_song_only_in_past_events_keeps_them_readable() {
        let scratch = Scratch::new("remocao-evento-passado");
        let base = scratch.base_dir();
        biblioteca(scratch.path());
        let library = notation_bundle::bundle_store::load_library(scratch.path())
            .expect("biblioteca com índice");

        let mut primeiro = nova_agenda("culto-1", "Culto passado um").com_data("2026-11-22");
        primeiro
            .push(&library, SongId::new("hino-3").expect("id"))
            .expect("execução sem tom do evento");
        agenda(scratch.path(), "culto-1.json", &primeiro);

        let mut segundo = nova_agenda("culto-2", "Culto passado dois").com_data("2026-11-23");
        segundo
            .push_execucao(
                &library,
                Execucao::new(SongId::new("hino-3").expect("id")).com_tom("D"),
            )
            .expect("execução com tom do evento");
        agenda(scratch.path(), "culto-2.json", &segundo);

        remover_da_biblioteca(
            base.clone(),
            "hino-3".to_owned(),
            Some("2026-12-29".to_owned()),
        )
        .expect("evento passado não bloqueia a remoção");

        let titulos: Vec<String> = listar_biblioteca(base.clone())
            .expect("índice legível")
            .into_iter()
            .map(|musica| musica.title)
            .collect();
        assert!(!titulos.contains(&"Hino 3".to_owned()));
        assert!(
            scratch.path().join(".removidas/hino-3").is_dir(),
            "a obra removida continua guardada para Desfazer"
        );

        let eventos = listar_agenda(base.clone()).expect("agendas seguem legíveis sem o bundle");
        assert_eq!(eventos.len(), 2);
        assert_eq!(eventos[0].execucoes[0].titulo, "Hino 3");
        assert_eq!(
            eventos[0].execucoes[0].tom.as_deref(),
            Some("C"),
            "sem tom no evento, guarda o tom original da cifra"
        );
        assert_eq!(eventos[1].execucoes[0].titulo, "Hino 3");
        assert_eq!(eventos[1].execucoes[0].tom.as_deref(), Some("D"));

        let tabela = crate::agenda_pacote::tabela(scratch.path(), "culto-1")
            .expect("tabela do evento funciona com a música removida");
        assert_eq!(tabela.linhas.len(), 1);
        assert_eq!(tabela.linhas[0].titulo, "Hino 3");
        assert_eq!(tabela.linhas[0].tom.as_deref(), Some("C"));
        assert!(!tabela.linhas[0].tem_cifra);

        let relatorio = relatorio_de_uso(base, 2026).expect("relatório conta o histórico");
        let hino = relatorio
            .obras
            .iter()
            .find(|obra| obra.id == "hino-3")
            .expect("música removida segue no histórico");
        assert_eq!(hino.titulo, "Hino 3");
        assert_eq!(hino.execucoes, 2);
        assert!(!hino.na_biblioteca);
    }

    #[test]
    fn removing_a_song_in_a_future_or_undated_event_is_refused() {
        for (nome, data) in [
            ("futuro", Some("2027-01-01")),
            ("hoje", Some("2026-12-29")),
            ("sem-data", None),
        ] {
            let scratch = Scratch::new(&format!("remocao-bloqueada-{nome}"));
            let base = scratch.base_dir();
            biblioteca(scratch.path());
            let library = notation_bundle::bundle_store::load_library(scratch.path())
                .expect("biblioteca com índice");
            let mut evento = nova_agenda("culto", "Culto que ainda vem");
            if let Some(data) = data {
                evento = evento.com_data(data);
            }
            evento
                .push(&library, SongId::new("hino-3").expect("id"))
                .expect("execução");
            agenda(scratch.path(), "culto.json", &evento);

            let erro = remover_da_biblioteca(
                base.clone(),
                "hino-3".to_owned(),
                Some("2026-12-29".to_owned()),
            )
            .expect_err("evento que não passou bloqueia");
            assert!(erro.contains("Culto que ainda vem"), "{nome}: {erro}");
            assert!(
                !scratch.path().join(".removidas/hino-3").exists(),
                "{nome}: a obra não sai"
            );
        }
    }

    #[test]
    fn removing_a_song_in_past_event_without_explicit_date_is_refused() {
        let scratch = Scratch::new("remocao-sem-hoje");
        let base = scratch.base_dir();
        biblioteca(scratch.path());
        let library = notation_bundle::bundle_store::load_library(scratch.path())
            .expect("biblioteca com índice");
        let mut evento = nova_agenda("culto", "Culto passado").com_data("2026-11-22");
        evento
            .push(&library, SongId::new("hino-3").expect("id"))
            .expect("execução");
        agenda(scratch.path(), "culto.json", &evento);
        let erro = remover_da_biblioteca(base, "hino-3".to_owned(), None)
            .expect_err("sem data de hoje o núcleo não presume passado");
        assert!(erro.contains("Culto passado"), "{erro}");
    }

    #[test]
    fn ficha_de_direitos_preenche_relatorio_e_respeita_parcial() {
        let scratch = Scratch::new("ficha-direitos-relatorio");
        let base = scratch.base_dir();
        biblioteca(scratch.path());
        salvar_evento_agenda(
            base.clone(),
            "culto-1".to_owned(),
            "Culto".to_owned(),
            Some("2026-11-22".to_owned()),
            Some("culto".to_owned()),
            None,
            None,
            None,
            None,
            None,
            vec![entrada("hino-3", None, None)],
            vec![],
        )
        .expect("evento");

        let inicial = ler_ficha_de_direitos(base.clone(), "hino-3".to_owned(), 2026)
            .expect("sem ficha devolve vazio");
        assert_eq!(inicial.veredito, None);
        assert!(!inicial.publica);

        let salva = salvar_ficha_de_direitos(
            base.clone(),
            "hino-3".to_owned(),
            DadosDaFichaDeDireitos {
                autor: Some("John Newton".to_owned()),
                ano_obra: Some(1779),
                autor_morte: Some(1807),
                base: Some("hinário".to_owned()),
                ..DadosDaFichaDeDireitos::default()
            },
            2026,
        )
        .expect("grava ficha");
        assert!(salva.publica, "{:?}", salva.veredito);
        assert!(
            salva
                .veredito
                .as_deref()
                .is_some_and(|v| v.contains("domínio público")),
            "{:?}",
            salva.veredito
        );

        let relatorio = relatorio_de_uso(base.clone(), 2026).expect("relatório");
        let obra = relatorio
            .obras
            .iter()
            .find(|obra| obra.id == "hino-3")
            .expect("obra do relatório");
        assert!(obra.publica, "{:?}", obra.veredito);
        assert!(obra.ficha_do_usuario);
        assert_eq!(relatorio.sem_ficha, 0);

        // Sem o ano de falecimento, a ficha parcial fica indeterminada — não
        // volta a ser "sem ficha" nem vira pública.
        let parcial = salvar_ficha_de_direitos(
            base.clone(),
            "hino-3".to_owned(),
            DadosDaFichaDeDireitos {
                autor: Some("Fulano".to_owned()),
                ano_obra: Some(2001),
                base: Some("edição".to_owned()),
                ..DadosDaFichaDeDireitos::default()
            },
            2026,
        )
        .expect("grava ficha parcial");
        assert!(!parcial.publica);
        assert!(
            parcial
                .veredito
                .as_deref()
                .is_some_and(|v| v.starts_with("indeterminado")),
            "{:?}",
            parcial.veredito
        );

        // Campos vazios apagam a ficha: volta a ser sem ficha.
        let apagada = salvar_ficha_de_direitos(
            base.clone(),
            "hino-3".to_owned(),
            DadosDaFichaDeDireitos::default(),
            2026,
        )
        .expect("apaga ficha");
        assert_eq!(apagada.veredito, None);
        let relatorio = relatorio_de_uso(base, 2026).expect("relatório");
        assert_eq!(relatorio.sem_ficha, 1);
        assert!(!relatorio.obras[0].ficha_do_usuario);
    }

    #[test]
    fn removing_a_song_with_snapshot_survives_editing_another_event() {
        let scratch = Scratch::new("remocao-editar-evento");
        let base = scratch.base_dir();
        biblioteca(scratch.path());
        salvar_evento_agenda(
            base.clone(),
            "culto-1".to_owned(),
            "Culto passado".to_owned(),
            Some("2026-11-22".to_owned()),
            Some("culto".to_owned()),
            None,
            None,
            None,
            None,
            None,
            vec![entrada("hino-3", None, None)],
            vec![],
        )
        .expect("evento");
        remover_da_biblioteca(
            base.clone(),
            "hino-3".to_owned(),
            Some("2026-12-29".to_owned()),
        )
        .expect("remove do passado");

        let salvo = salvar_evento_agenda(
            base.clone(),
            "culto-1".to_owned(),
            "Culto passado renomeado".to_owned(),
            Some("2026-11-22".to_owned()),
            Some("culto".to_owned()),
            None,
            None,
            None,
            None,
            None,
            vec![entrada("hino-3", None, None)],
            vec![],
        )
        .expect("editar evento passado preserva a referência guardada");
        assert_eq!(salvo.execucoes[0].titulo, "Hino 3");
        assert_eq!(salvo.execucoes[0].tom.as_deref(), Some("C"));
    }

    #[test]
    fn classificar_material_acessa_os_pesos_empacotados() {
        // Os dois ONNX viajam no app como assets; o teste prova que eles
        // carregam em memória e que a ponte devolve uma classe pública válida.
        // O áudio sintético NÃO prova acurácia (isso é o LOOCV do model card).
        let piano = include_bytes!(concat!(
            env!("CARGO_MANIFEST_DIR"),
            "/../../apps/kentron_app/assets/models/modelo_piano_preproc.onnx"
        ));
        let quatro = include_bytes!(concat!(
            env!("CARGO_MANIFEST_DIR"),
            "/../../apps/kentron_app/assets/models/modelo_material_preproc.onnx"
        ));
        let scratch = Scratch::new("material");
        let caminho = scratch.path().join("c5.wav");
        let taxa = 22_050u32;
        let mut amostras = Vec::new();
        for _ in 0..3 {
            for i in 0..(0.6 * taxa as f32) as usize {
                let t = i as f32 / taxa as f32;
                amostras.push(0.3 * (std::f32::consts::TAU * 523.25 * t).sin());
            }
            amostras.extend(std::iter::repeat_n(0.0, (0.3 * taxa as f32) as usize));
        }
        std::fs::write(&caminho, wav_pcm(&amostras, taxa)).expect("wav");
        let resumo = classificar_material(
            caminho.to_string_lossy().into_owned(),
            piano.to_vec(),
            quatro.to_vec(),
        )
        .expect("classificar material");
        assert!(resumo.notas >= 1);
        assert!((0.0..=1.0).contains(&resumo.piano));
        assert!(matches!(
            resumo.publico,
            MaterialPublico::Piano
                | MaterialPublico::Violao
                | MaterialPublico::Guitarra
                | MaterialPublico::Indefinido
        ));
    }

    #[test]
    fn o_gate_de_mix_separa_banda_de_fonte() {
        // Mix instrumental: bateria 22% (medido nos 4 mixes) -> mix.
        assert_eq!(veredito_de_mix(0.02, 0.22, 0.10, 0.10).0, "mix");
        // Canção: voz 17% -> mix.
        assert_eq!(veredito_de_mix(0.17, 0.01, 0.05, 0.05).0, "mix");
        // Duo instrumental: piano 44% e guitarra 46% -> mix.
        assert_eq!(veredito_de_mix(0.01, 0.01, 0.44, 0.46).0, "mix");
        // Fonte solo: bateria 1% e voz 2% -> aceita.
        assert_eq!(veredito_de_mix(0.02, 0.01, 0.20, 0.30).0, "aceita");
        // Voz entre 4% e 8% -> suspeita.
        assert_eq!(veredito_de_mix(0.05, 0.01, 0.10, 0.10).0, "suspeita");
    }

    #[test]
    fn a_calibracao_publica_soma_um_e_acompanha_a_classe() {
        let piano = calibrar_publico(0.9, 0.05, 0.05);
        assert!((piano.iter().sum::<f32>() - 1.0).abs() < 1e-4);
        assert!(piano[0] > 0.8, "piano={piano:?}");
        let violao = calibrar_publico(0.1, 0.85, 0.05);
        assert!(violao[1] > 0.8, "violao={violao:?}");
        let guitarra = calibrar_publico(0.05, 0.05, 0.9);
        assert!(guitarra[2] > 0.8, "guitarra={guitarra:?}");
    }

    #[test]
    fn material_publico_mapeia_os_limiares() {
        let piano = material_publico(0.67, [0.0; 4], 10);
        assert_eq!(piano.publico, MaterialPublico::Piano);
        assert_eq!(piano.detalhe, None);
        assert!((piano.confianca - 0.67).abs() < 1e-6);

        // Violão: aço + nylon passam de 0,45; o detalhe exige 0,45 na subclasse.
        let violao = material_publico(0.30, [0.05, 0.10, 0.45, 0.10], 10);
        assert_eq!(violao.publico, MaterialPublico::Violao);
        assert_eq!(violao.detalhe, Some(MaterialDetalhe::Nylon));
        assert!((violao.violao - 0.50).abs() < 1e-6);
        let sem_detalhe = material_publico(0.30, [0.20, 0.10, 0.30, 0.10], 10);
        assert_eq!(sem_detalhe.publico, MaterialPublico::Violao);
        assert_eq!(sem_detalhe.detalhe, None);
        let aco = material_publico(0.30, [0.45, 0.10, 0.05, 0.10], 10);
        assert_eq!(aco.detalhe, Some(MaterialDetalhe::Aco));

        // Guitarra elétrica.
        let guitarra = material_publico(0.30, [0.05, 0.50, 0.05, 0.10], 10);
        assert_eq!(guitarra.publico, MaterialPublico::Guitarra);

        // Abstenção: nem piano (0,50) nem violão/guitarra (0,45).
        let indefinido = material_publico(0.49, [0.20, 0.10, 0.20, 0.10], 10);
        assert_eq!(indefinido.publico, MaterialPublico::Indefinido);
        assert!((indefinido.confianca - 0.49).abs() < 1e-6);
        let empate = material_publico(0.30, [0.20, 0.20, 0.20, 0.10], 10);
        assert_eq!(empate.publico, MaterialPublico::Indefinido);
    }

    #[test]
    fn teclado_so_e_incerto_quando_a_familia_e_corda() {
        use mir_engine::identidade::Familia;
        assert!(aviso_de_teclado(Some(Familia::Corda)).is_some());
        // Indefinido é teclado ambíguo (o órgão real mediu assim), não ausência.
        assert!(aviso_de_teclado(Some(Familia::Indefinido)).is_none());
        assert!(aviso_de_teclado(Some(Familia::Teclado)).is_none());
        assert!(aviso_de_teclado(Some(Familia::TecladoSustentado)).is_none());
        assert!(aviso_de_teclado(None).is_none());
    }

    #[test]
    fn ganhos_de_escuta_nivelam_com_portao_e_teto() {
        // Níveis: bateria −10 (o mais forte), baixo −30, voz −60 (silêncio),
        // teclado −20, cordas −15.
        let g = ganhos_de_escuta([-10.0, -30.0, -60.0, -20.0, -15.0]);
        assert_eq!(g.drums, 0.0);
        assert_eq!(g.baixo, 12.0); // −20 dB de diferença, limitado ao teto
        assert_eq!(g.voz, 0.0); // abaixo do piso de silêncio: não amplifica
        assert_eq!(g.teclado, 10.0);
        assert_eq!(g.cordas, 5.0);

        // Tudo em silêncio: nenhum ganho (o portão manda).
        let z = ganhos_de_escuta([-120.0; 5]);
        assert_eq!(
            (z.drums, z.baixo, z.voz, z.teclado, z.cordas),
            (0.0, 0.0, 0.0, 0.0, 0.0)
        );
    }

    #[test]
    fn aviso_de_cordas_so_quando_a_familia_e_teclado() {
        use mir_engine::identidade::Familia;
        assert!(aviso_por_familia(Familia::Teclado).is_some());
        assert!(aviso_por_familia(Familia::TecladoSustentado).is_some());
        assert!(aviso_por_familia(Familia::Corda).is_none());
        assert!(aviso_por_familia(Familia::Indefinido).is_none());
    }

    #[test]
    fn agrupamento_entrega_cinco_stems_e_soma_piano_com_other() {
        let scratch = Scratch::new("grupos");
        let dir = scratch.path().join("stems");
        std::fs::create_dir_all(&dir).expect("criar stems");
        let escrever = |nome: &str, amplitude: f32| {
            let caminho = dir.join(format!("{nome}.wav"));
            mir_engine::wav::escrever(
                &mir_engine::wav::Audio {
                    taxa: 44_100,
                    canais: 1,
                    amostras: vec![amplitude; 4410],
                    metadados: std::collections::HashMap::new(),
                },
                &caminho,
            )
            .expect("escrever stem");
            caminho.to_string_lossy().into_owned()
        };
        let piano = escrever("piano", 0.2);
        let outros = escrever("other", 0.3);
        let guitarra = escrever("guitar", 0.5);
        let stems = Stems {
            diretorio: dir.to_string_lossy().into_owned(),
            voz: escrever("vocals", 0.1),
            bateria: escrever("drums", 0.1),
            baixo: escrever("bass", 0.1),
            outros,
            guitarra,
            piano,
            hash_entrada: "entrada".to_owned(),
            hash_modelo: "modelo".to_owned(),
            separador: SEPARADOR.to_owned(),
            cacheado: true,
        };
        let grupos = agrupar_em(&dir, &stems).expect("agrupar");
        let teclado = mir_engine::wav::ler_arquivo(std::path::Path::new(&grupos.teclado))
            .expect("ler teclado");
        // piano 0,2 + other 0,3 = 0,5 por amostra — a soma, não só um dos dois.
        assert!((teclado.amostras[0] - 0.5).abs() < 0.01);
        assert!(std::path::Path::new(&grupos.cordas).is_file());
        assert_eq!(grupos.drums, stems.bateria);
        assert_eq!(grupos.baixo, stems.baixo);
        assert_eq!(grupos.voz, stems.voz);
    }

    #[test]
    fn refuses_an_absent_base_directory_instead_of_returning_an_empty_list() {
        let scratch = Scratch::new("agenda-sem-base");
        let ausente = scratch.path().join("nao-existe");

        let erro = listar_agenda(ausente.to_string_lossy().into_owned())
            .expect_err("pasta inexistente deve falhar");
        assert!(erro.contains("não existe"), "{erro}");
        assert!(
            erro.contains("nao-existe"),
            "o erro nomeia o caminho: {erro}"
        );
    }

    #[test]
    fn refuses_a_library_without_index_instead_of_listing_nothing() {
        let scratch = Scratch::new("agenda-sem-indice");

        // O diretório existe, mas não tem `library.json`: lista vazia seria mentira.
        let erro = listar_agenda(scratch.base_dir()).expect_err("índice ausente deve falhar");
        assert!(erro.contains("biblioteca"), "{erro}");
        assert!(
            erro.contains("library.json"),
            "o erro nomeia o arquivo: {erro}"
        );
    }

    #[test]
    fn refuses_a_corrupted_agenda_file_instead_of_swallowing_it() {
        let scratch = Scratch::new("agenda-corrompida");
        biblioteca(scratch.path());
        let agenda_dir = scratch.path().join("setlists");
        std::fs::create_dir_all(&agenda_dir).expect("criar setlists/");
        std::fs::write(agenda_dir.join("culto-1.json"), "{ isto não é JSON")
            .expect("gravar arquivo torto");

        let erro = listar_agenda(scratch.base_dir()).expect_err("JSON torto deve falhar");
        assert!(erro.contains("agenda"), "{erro}");
        assert!(
            erro.contains("culto-1.json"),
            "o erro nomeia o arquivo: {erro}"
        );
        assert!(erro.contains("store.json"), "o erro traz a chave: {erro}");
    }

    #[test]
    fn refuses_an_agenda_pointing_at_a_song_outside_the_library() {
        let scratch = Scratch::new("agenda-pendurada");
        biblioteca(scratch.path());
        let agenda_dir = scratch.path().join("setlists");
        std::fs::create_dir_all(&agenda_dir).expect("criar setlists/");
        std::fs::write(
            agenda_dir.join("culto-1.json"),
            r#"{"schema_version":2,"id":"culto-1","name":"Culto","data":"2026-11-22",
                "tipo":"culto","entries":[{"song":"fantasma","versao":null,"tom":null}]}"#,
        )
        .expect("gravar agenda com obra fora da biblioteca");

        // A entrada pendurada não pode virar uma agenda mais curta e silenciosa.
        // O erro do núcleo nomeia a obra e a chave estável; a ponte acrescenta
        // onde procurou. O arquivo da agenda não entra na mensagem — o
        // `StoreError` de uma execução pendurada não carrega caminho.
        let erro = listar_agenda(scratch.base_dir()).expect_err("obra ausente deve falhar");
        assert!(erro.contains("fantasma"), "o erro nomeia a obra: {erro}");
        assert!(
            erro.contains("setlist.song.missing"),
            "o erro traz a chave estável: {erro}"
        );
        assert!(
            erro.contains("setlists"),
            "o erro diz onde a agenda foi procurada: {erro}"
        );
    }

    // ── Escrever a agenda: a gravação passa pelo armazenamento de verdade ──
    //
    // Nada de dublê: cada teste grava num diretório único do temp e lê de volta
    // com a função de leitura — o caminho `bridge → notation_bundle → disco`.

    fn entrada(song_id: &str, versao: Option<&str>, tom: Option<&str>) -> EntradaAgenda {
        EntradaAgenda {
            song_id: song_id.to_owned(),
            versao: versao.map(str::to_owned),
            tom: tom.map(str::to_owned),
            capo: None,
            bpm: None,
            compasso: None,
            medley: None,
            nota_transicao: None,
            atribuicoes: Vec::new(),
        }
    }

    #[test]
    fn saving_an_event_writes_exactly_what_the_reader_reads_back() {
        let scratch = Scratch::new("agenda-gravada");
        biblioteca(scratch.path());

        let gravado = salvar_evento_agenda(
            scratch.base_dir(),
            "culto-2".to_owned(),
            "Culto da noite".to_owned(),
            Some("2026-11-29".to_owned()),
            Some("culto".to_owned()),
            None,
            None,
            None,
            None,
            None,
            vec![
                entrada("santo", None, None),
                entrada("arranjo-coral", Some("versão do coral"), Some("D")),
            ],
            vec![],
        )
        .expect("gravar o evento");

        assert_eq!(gravado.id, "culto-2");
        assert_eq!(gravado.nome, "Culto da noite");
        assert_eq!(gravado.data.as_deref(), Some("2026-11-29"));
        assert_eq!(gravado.tipo.as_deref(), Some("culto"));
        assert_eq!(gravado.execucoes.len(), 2);

        // O arquivo está onde o núcleo procura, e a leitura devolve o mesmo evento.
        assert!(
            scratch
                .path()
                .join("setlists")
                .join("culto-2.json")
                .is_file(),
            "o arquivo da agenda existe"
        );
        let eventos = listar_agenda(scratch.base_dir()).expect("ler de volta");
        assert_eq!(eventos.len(), 1, "um evento, não dois");
        let lido = &eventos[0];
        assert_eq!(lido.nome, "Culto da noite");
        assert_eq!(lido.data.as_deref(), Some("2026-11-29"));
        assert_eq!(lido.execucoes.len(), 2);
        assert_eq!(lido.execucoes[0].song_id, "santo");
        assert_eq!(lido.execucoes[0].titulo, "Santo", "o título vem do bundle");
        assert_eq!(
            lido.execucoes[1].song_id, "arranjo-coral",
            "a ordem é a gravada"
        );
        assert_eq!(lido.execucoes[1].versao.as_deref(), Some("versão do coral"));
        assert_eq!(lido.execucoes[1].tom.as_deref(), Some("D"));
    }

    #[test]
    fn saving_an_event_keeps_capo_bpm_compasso_medley_and_transition_note() {
        let scratch = Scratch::new("agenda-f11");
        biblioteca(scratch.path());
        let mut exec = entrada("santo", None, Some("D"));
        exec.capo = Some(2);
        exec.bpm = Some(72);
        exec.compasso = Some("6/8".to_owned());
        exec.medley = Some(true);
        exec.nota_transicao = Some("Ponte direta em Em".to_owned());

        let gravado = salvar_evento_agenda(
            scratch.base_dir(),
            "culto-f11".to_owned(),
            "Culto F1.1".to_owned(),
            Some("2026-12-21".to_owned()),
            Some("culto".to_owned()),
            None,
            None,
            None,
            None,
            None,
            vec![exec, entrada("arranjo-coral", None, None)],
            vec![],
        )
        .expect("gravar o evento");
        assert_eq!(gravado.execucoes[0].capo, Some(2));
        assert_eq!(gravado.execucoes[0].bpm, Some(72));
        assert_eq!(gravado.execucoes[0].compasso.as_deref(), Some("6/8"));
        assert_eq!(gravado.execucoes[0].medley, Some(true));
        assert_eq!(
            gravado.execucoes[0].nota_transicao.as_deref(),
            Some("Ponte direta em Em")
        );
        assert_eq!(
            gravado.execucoes[1].capo, None,
            "sem declaração não inventa"
        );
        assert_eq!(gravado.execucoes[1].medley, None);

        let lido = listar_agenda(scratch.base_dir()).expect("ler de volta");
        assert_eq!(lido[0].execucoes[0].capo, Some(2));
        assert_eq!(lido[0].execucoes[0].bpm, Some(72));
        assert_eq!(lido[0].execucoes[0].compasso.as_deref(), Some("6/8"));
        assert_eq!(lido[0].execucoes[0].medley, Some(true));
        assert_eq!(
            lido[0].execucoes[0].nota_transicao.as_deref(),
            Some("Ponte direta em Em")
        );

        // Repetir o evento leva a configuração da execução junto.
        let repetido = repetir_evento(
            scratch.base_dir(),
            "culto-f11".to_owned(),
            "culto-f11-repetido".to_owned(),
            "Culto F1.1 repetido".to_owned(),
            "2026-12-28".to_owned(),
        )
        .expect("repetir");
        assert_eq!(repetido.execucoes[0].capo, Some(2));
        assert_eq!(repetido.execucoes[0].bpm, Some(72));
        assert_eq!(repetido.execucoes[0].compasso.as_deref(), Some("6/8"));
        assert_eq!(repetido.execucoes[0].medley, Some(true));
        assert_eq!(
            repetido.execucoes[0].nota_transicao.as_deref(),
            Some("Ponte direta em Em")
        );
    }

    #[test]
    fn saving_an_event_rejects_invalid_capo_bpm_or_compasso() {
        let scratch = Scratch::new("agenda-f11-invalida");
        biblioteca(scratch.path());

        let mut capo = entrada("santo", None, None);
        capo.capo = Some(13);
        let erro = salvar_evento_agenda(
            scratch.base_dir(),
            "a".to_owned(),
            "A".to_owned(),
            None,
            None,
            None,
            None,
            None,
            None,
            None,
            vec![capo],
            vec![],
        )
        .expect_err("capo fora de 0–12");
        assert!(erro.contains("capo inválido"), "{erro}");

        let mut bpm = entrada("santo", None, None);
        bpm.bpm = Some(10);
        let erro = salvar_evento_agenda(
            scratch.base_dir(),
            "b".to_owned(),
            "B".to_owned(),
            None,
            None,
            None,
            None,
            None,
            None,
            None,
            vec![bpm],
            vec![],
        )
        .expect_err("bpm fora de 20–400");
        assert!(erro.contains("bpm inválido"), "{erro}");

        let mut compasso = entrada("santo", None, None);
        compasso.compasso = Some("4/5".to_owned());
        let erro = salvar_evento_agenda(
            scratch.base_dir(),
            "c".to_owned(),
            "C".to_owned(),
            None,
            None,
            None,
            None,
            None,
            None,
            None,
            vec![compasso],
            vec![],
        )
        .expect_err("compasso inválido");
        assert!(erro.contains("compasso inválido"), "{erro}");
    }

    #[test]
    fn saving_the_same_event_id_updates_it_instead_of_creating_a_second_one() {
        let scratch = Scratch::new("agenda-atualizada");
        biblioteca(scratch.path());
        let base = scratch.base_dir();

        salvar_evento_agenda(
            base.clone(),
            "culto-2".to_owned(),
            "Culto da noite".to_owned(),
            Some("2026-11-29".to_owned()),
            Some("culto".to_owned()),
            None,
            None,
            None,
            None,
            None,
            vec![entrada("santo", None, None)],
            vec![],
        )
        .expect("primeira gravação");
        salvar_evento_agenda(
            base.clone(),
            "culto-2".to_owned(),
            "Culto da noite".to_owned(),
            Some("2026-11-30".to_owned()),
            Some("culto".to_owned()),
            None,
            None,
            None,
            None,
            None,
            vec![entrada("santo", None, None), entrada("hino-3", None, None)],
            vec![],
        )
        .expect("atualizar o mesmo id");

        let eventos = listar_agenda(base).expect("ler de volta");
        assert_eq!(eventos.len(), 1, "o mesmo id não vira dois eventos");
        assert_eq!(eventos[0].data.as_deref(), Some("2026-11-30"));
        assert_eq!(eventos[0].execucoes.len(), 2);
    }

    #[test]
    fn edita_os_links_de_audio_sem_perder_o_resto_do_bundle() {
        let scratch = Scratch::new("links-edicao");
        biblioteca(scratch.path());
        // A obra guarda partitura e tablatura: editar o link não pode perdê-las.
        let tab =
            notation_bundle::bundle::Tablatura::nova("solo", ATEX_SOLO).expect("tab de fixture");
        let dir = scratch.path().join("santo");
        let bundle = notation_bundle::bundle_store::load_bundle(&dir).expect("bundle");
        let bundle = bundle
            .com_musicxml(MUSICXML_SANTO)
            .com_tablatura(tab)
            .expect("tab válida");
        notation_bundle::bundle_store::save_bundle(&dir, &bundle, None).expect("salvar");

        let links = definir_links_da_obra(
            scratch.base_dir(),
            "santo".to_owned(),
            Some("https://youtu.be/x".to_owned()),
            None,
            Some("  https://open.spotify.com/track/y  ".to_owned()),
        )
        .expect("gravar links");
        assert_eq!(links.youtube.as_deref(), Some("https://youtu.be/x"));
        assert_eq!(
            links.spotify.as_deref(),
            Some("https://open.spotify.com/track/y"),
            "o espaço em volta não entra"
        );
        assert_eq!(links.deezer, None);

        let recarregado = notation_bundle::bundle_store::load_bundle(&dir).expect("reler");
        assert!(
            recarregado.musicxml().is_some(),
            "a partitura continua no bundle"
        );
        assert_eq!(
            recarregado.tabs().len(),
            1,
            "a tablatura continua no bundle"
        );
        assert!(
            recarregado.song().metadata.contains_key("key"),
            "os outros metadados continuam"
        );

        // Vazio remove a chave: o botão que apaga o link precisa apagar.
        let links = definir_links_da_obra(
            scratch.base_dir(),
            "santo".to_owned(),
            Some("   ".to_owned()),
            None,
            None,
        )
        .expect("apagar links");
        assert_eq!(links.youtube, None, "vazio remove");
        assert_eq!(links.spotify, None, "None remove");
    }

    #[test]
    fn trocar_a_cifra_de_uma_obra_nao_perde_a_partitura_nem_a_tablatura() {
        // O defeito (2026-12-15): `salvar_cifra_texto` reconstruía o bundle só com a
        // música e a versão. O `save_bundle` reescrevia o manifesto sem a partitura
        // e a tablatura, mas os arquivos ficavam no disco, e o núcleo passava a
        // **recusar ler a biblioteca inteira** (`store.manifest.undeclared_file`).
        let scratch = Scratch::new("cifra-texto-preserva");
        biblioteca(scratch.path());
        let tab =
            notation_bundle::bundle::Tablatura::nova("solo", ATEX_SOLO).expect("tab de fixture");
        let dir = scratch.path().join("santo");
        let bundle = notation_bundle::bundle_store::load_bundle(&dir).expect("bundle");
        let bundle = bundle
            .com_musicxml(MUSICXML_SANTO)
            .com_tablatura(tab)
            .expect("tab válida");
        notation_bundle::bundle_store::save_bundle(&dir, &bundle, None).expect("salvar");

        let resumo = salvar_cifra_texto(
            scratch.base_dir(),
            "santo".to_owned(),
            "{title: Santo}\n{key: D}\n\n[Verse]\n[D]texto novo\n".to_owned(),
            None,
        )
        .expect("trocar a cifra")
        .resumo;
        assert_eq!(resumo.key.as_deref(), Some("D"), "a cifra nova entrou");

        let recarregado = notation_bundle::bundle_store::load_bundle(&dir)
            .expect("a obra continua legível depois da troca");
        assert!(
            recarregado.musicxml().is_some(),
            "a partitura continua no bundle"
        );
        assert_eq!(
            recarregado.tabs().len(),
            1,
            "a tablatura continua no bundle"
        );
        assert_eq!(
            listar_biblioteca(scratch.base_dir())
                .expect("a biblioteca inteira continua legível")
                .len(),
            3,
            "nenhuma obra some da lista"
        );
    }

    /// Uma obra de verdade: partitura, tablatura e a gravação vinculada.
    fn obra_com_partitura_tablatura_e_gravacao(scratch: &Scratch) -> PathBuf {
        biblioteca(scratch.path());
        let tab =
            notation_bundle::bundle::Tablatura::nova("solo", ATEX_SOLO).expect("tab de fixture");
        let dir = scratch.path().join("santo");
        let bundle = notation_bundle::bundle_store::load_bundle(&dir).expect("bundle");
        let versao = notation_bundle::bundle::Versao::nova()
            .com_interprete("Coral")
            .com_gravacao(notation_bundle::bundle::Gravacao::nova(
                "abc123".to_owned(),
                "santo.wav".to_owned(),
            ));
        let bundle = bundle
            .com_musicxml(MUSICXML_SANTO)
            .com_tablatura(tab)
            .expect("tab válida")
            .com_versao(versao);
        notation_bundle::bundle_store::save_bundle(&dir, &bundle, None).expect("salvar");
        dir
    }

    /// A obra segue inteira: a biblioteca abre, e a partitura, a tablatura e a
    /// gravação continuam onde estavam.
    fn confere_que_a_obra_segue_inteira(scratch: &Scratch, dir: &Path) {
        let recarregado = notation_bundle::bundle_store::load_bundle(dir)
            .expect("a obra continua legível depois da gravação");
        assert!(recarregado.musicxml().is_some(), "a partitura continua");
        assert_eq!(recarregado.tabs().len(), 1, "a tablatura continua");
        assert!(
            recarregado.versao().gravacao().is_some(),
            "a gravação vinculada continua"
        );
        assert_eq!(
            listar_biblioteca(scratch.base_dir())
                .expect("a biblioteca inteira continua legível")
                .len(),
            3,
            "nenhuma obra some da lista"
        );
    }

    #[test]
    fn colar_uma_cifra_sobre_uma_obra_existente_nao_perde_o_resto_da_obra() {
        // O caso do dono (2026-12-15): "cifra colada com título que já existe".
        let scratch = Scratch::new("colar-sobre-existente");
        let dir = obra_com_partitura_tablatura_e_gravacao(&scratch);
        salvar_na_biblioteca(
            scratch.base_dir(),
            "santo".to_owned(),
            "{title: Santo}\n{key: D}\n\n[Verse]\n[D]texto colado\n".to_owned(),
            None,
        )
        .expect("colar sobre o mesmo id");
        confere_que_a_obra_segue_inteira(&scratch, &dir);
        let cifra = carregar_da_biblioteca(scratch.base_dir(), "santo".to_owned()).expect("ler");
        assert!(
            cifra.contains("texto colado"),
            "a cifra nova entrou: {cifra}"
        );
    }

    #[test]
    fn importar_musicxml_sobre_uma_obra_existente_nao_perde_a_tablatura_nem_a_gravacao() {
        let scratch = Scratch::new("musicxml-sobre-existente");
        let dir = obra_com_partitura_tablatura_e_gravacao(&scratch);
        salvar_musicxml_na_biblioteca(
            scratch.base_dir(),
            "santo".to_owned(),
            MUSICXML_SANTO.to_owned(),
        )
        .expect("importar sobre o mesmo id");
        confere_que_a_obra_segue_inteira(&scratch, &dir);
    }

    #[test]
    fn importar_a_mesma_gravacao_de_novo_nao_perde_a_partitura_nem_a_tablatura() {
        let scratch = Scratch::new("gravacao-sobre-existente");
        let base = scratch.base_dir();
        let audio = audio_de_mentira(&scratch, "lugar.wav", b"gravacao");
        let salvo = salvar_gravacao_na_biblioteca(
            base.clone(),
            audio.clone(),
            "Santo".to_owned(),
            None,
            None,
        )
        .expect("primeira vez");
        let dir = scratch.path().join(&salvo.id);
        let tab =
            notation_bundle::bundle::Tablatura::nova("solo", ATEX_SOLO).expect("tab de fixture");
        let bundle = notation_bundle::bundle_store::load_bundle(&dir).expect("bundle");
        let bundle = bundle
            .com_musicxml(MUSICXML_SANTO)
            .com_tablatura(tab)
            .expect("tab válida");
        notation_bundle::bundle_store::save_bundle(&dir, &bundle, None).expect("salvar");

        salvar_gravacao_na_biblioteca(base, audio, "Santo".to_owned(), None, None)
            .expect("segunda vez, mesmo áudio e título");
        let recarregado = notation_bundle::bundle_store::load_bundle(&dir)
            .expect("a obra continua legível depois da segunda importação");
        assert!(recarregado.musicxml().is_some(), "a partitura continua");
        assert_eq!(recarregado.tabs().len(), 1, "a tablatura continua");
        assert!(
            recarregado.versao().gravacao().is_some(),
            "a gravação segue"
        );
    }

    #[test]
    fn editar_os_dados_da_obra_nao_perde_a_partitura_nem_a_tablatura() {
        let scratch = Scratch::new("editar-obra-preserva");
        let dir = obra_com_partitura_tablatura_e_gravacao(&scratch);
        editar_obra(
            scratch.base_dir(),
            "santo".to_owned(),
            "Santo".to_owned(),
            Some("Coral".to_owned()),
            None,
            Some(2020),
            None,
            None,
        )
        .expect("editar os dados");
        confere_que_a_obra_segue_inteira(&scratch, &dir);
    }

    #[test]
    fn uma_obra_que_ja_existe_e_nao_pode_ser_lida_nao_e_sobrescrita_em_silencio() {
        let scratch = Scratch::new("existente-ilegivel");
        biblioteca(scratch.path());
        let dir = scratch.path().join("santo");
        std::fs::write(dir.join("meta.json"), "{ isto não é json").expect("estragar o manifesto");
        let erro = salvar_na_biblioteca(
            scratch.base_dir(),
            "santo".to_owned(),
            "{title: Santo}\n[Verse]\n[C]novo\n".to_owned(),
            None,
        )
        .expect_err("não sobrescreve o que não consegue ler");
        assert!(erro.contains("não foi sobrescrita"), "{erro}");
        assert!(
            std::fs::read_to_string(dir.join("meta.json"))
                .expect("ler")
                .contains("isto não é json"),
            "o arquivo ilegível ficou como estava"
        );
    }

    #[test]
    fn le_os_links_do_id3_do_arquivo_de_audio() {
        let scratch = Scratch::new("links-id3");
        let mut corpo = Vec::new();
        for (id, url) in [
            ("WOAS", "https://www.youtube.com/watch?v=abc"),
            ("WOAF", "https://www.deezer.com/track/1"),
        ] {
            corpo.extend_from_slice(id.as_bytes());
            corpo.extend_from_slice(&(url.len() as u32).to_be_bytes());
            corpo.extend_from_slice(&[0, 0]);
            corpo.extend_from_slice(url.as_bytes());
        }
        let mut mp3 = b"ID3\x03\x00\x00".to_vec();
        let mut tamanho = corpo.len();
        let mut sync = [0u8; 4];
        for slot in sync.iter_mut().rev() {
            *slot = (tamanho & 0x7F) as u8;
            tamanho >>= 7;
        }
        mp3.extend_from_slice(&sync);
        mp3.extend_from_slice(&corpo);
        let caminho = scratch.path().join("audio.mp3");
        std::fs::write(&caminho, mp3).expect("gravar mp3 de fixture");

        let links = links_do_audio(caminho.to_string_lossy().into_owned()).expect("ler id3");
        assert_eq!(
            links.youtube.as_deref(),
            Some("https://www.youtube.com/watch?v=abc")
        );
        assert_eq!(
            links.deezer.as_deref(),
            Some("https://www.deezer.com/track/1")
        );
        assert!(
            links_do_audio(
                scratch
                    .path()
                    .join("nao-existe.mp3")
                    .to_string_lossy()
                    .into_owned()
            )
            .is_err(),
            "arquivo ausente é erro, não silêncio"
        );
    }

    #[test]
    fn escreve_os_links_no_id3_do_arquivo_de_audio() {
        let scratch = Scratch::new("links-id3-escreve");
        let caminho = scratch.path().join("audio.mp3");
        std::fs::write(&caminho, b"RIFF....WAVE-audio-puro").expect("gravar fixture");
        let gravado = escrever_links_do_audio(
            caminho.to_string_lossy().into_owned(),
            Some("https://youtu.be/xyz".to_owned()),
            None,
            Some("https://open.spotify.com/track/1".to_owned()),
        )
        .expect("gravar id3");
        assert_eq!(gravado.youtube.as_deref(), Some("https://youtu.be/xyz"));
        assert_eq!(gravado.deezer, None);
        assert_eq!(
            gravado.spotify.as_deref(),
            Some("https://open.spotify.com/track/1")
        );
        let lido = links_do_audio(caminho.to_string_lossy().into_owned()).expect("ler de volta");
        assert_eq!(lido.youtube.as_deref(), Some("https://youtu.be/xyz"));
        assert_eq!(
            lido.spotify.as_deref(),
            Some("https://open.spotify.com/track/1")
        );
        assert!(
            std::fs::read(&caminho)
                .expect("ler bytes")
                .ends_with(b"RIFF....WAVE-audio-puro"),
            "o áudio não mudou"
        );
    }

    #[test]
    fn importa_musicxml_para_a_biblioteca() {
        let scratch = Scratch::new("musicxml-import");
        biblioteca(scratch.path());
        let fonte = r#"<?xml version="1.0" encoding="UTF-8"?>
<score-partwise version="4.0">
  <work><work-title>Santo</work-title></work>
  <part-list>
    <score-part id="P1"><part-name>Santo</part-name></score-part>
  </part-list>
  <part id="P1">
    <measure number="1">
      <attributes><divisions>1</divisions><key><fifths>0</fifths></key>
        <time><beats>4</beats><beat-type>4</beat-type></time></attributes>
      <harmony><root><root-step>C</root-step></root><kind>major</kind></harmony>
      <note><pitch><step>C</step><octave>4</octave></pitch><duration>4</duration></note>
    </measure>
  </part>
</score-partwise>
"#;
        salvar_musicxml_na_biblioteca(scratch.base_dir(), "partitura".to_owned(), fonte.to_owned())
            .expect("importar MusicXML");

        let lista = listar_biblioteca(scratch.base_dir()).expect("listar");
        assert!(
            lista.iter().any(|obra| obra.id == "partitura"),
            "a obra importada entra no índice: {lista:?}"
        );
        assert!(
            scratch
                .path()
                .join("partitura")
                .join("score.musicxml")
                .is_file(),
            "a fonte MusicXML é guardada verbatim"
        );
        let chordpro =
            carregar_da_biblioteca(scratch.base_dir(), "partitura".to_owned()).expect("ler");
        assert!(chordpro.contains("Santo"), "{chordpro}");
    }

    #[test]
    fn a_agenda_guarda_os_participantes_pela_ponte() {
        let scratch = Scratch::new("agenda-participantes");
        biblioteca(scratch.path());

        let evento = salvar_evento_agenda(
            scratch.base_dir(),
            "culto".to_owned(),
            "Culto".to_owned(),
            Some("2026-12-13".to_owned()),
            Some("culto".to_owned()),
            None,
            None,
            None,
            None,
            None,
            vec![entrada("santo", None, None)],
            vec![ParticipanteAgenda {
                nome: "Jeferson".to_owned(),
                papeis: vec!["teclado".to_owned(), "violão".to_owned()],
            }],
        )
        .expect("salvar evento");
        assert_eq!(evento.participantes.len(), 1);

        let lista = listar_agenda(scratch.base_dir()).expect("listar");
        assert_eq!(lista.len(), 1);
        assert_eq!(lista[0].participantes[0].nome, "Jeferson");
        assert_eq!(
            lista[0].participantes[0].papeis,
            ["teclado", "violão"],
            "papéis na ordem declarada"
        );
    }

    #[test]
    fn a_agenda_guarda_a_escala_de_cada_musica_e_recusa_nome_fora_dela() {
        let scratch = Scratch::new("agenda-atribuicoes");
        biblioteca(scratch.path());

        let mut com_escala = entrada("santo", None, None);
        com_escala.atribuicoes = vec![AtribuicaoAgenda {
            papel: "voz".to_owned(),
            nomes: vec!["Ana".to_owned(), "Bia".to_owned()],
        }];
        let evento = salvar_evento_agenda(
            scratch.base_dir(),
            "culto".to_owned(),
            "Culto".to_owned(),
            None,
            Some("culto".to_owned()),
            None,
            None,
            None,
            None,
            None,
            vec![com_escala],
            vec![
                ParticipanteAgenda {
                    nome: "Ana".to_owned(),
                    papeis: vec!["voz".to_owned()],
                },
                ParticipanteAgenda {
                    nome: "Bia".to_owned(),
                    papeis: vec!["voz".to_owned()],
                },
            ],
        )
        .expect("salvar evento com escala por música");
        assert_eq!(evento.execucoes[0].atribuicoes.len(), 1);

        let lista = listar_agenda(scratch.base_dir()).expect("listar");
        let atribuicao = &lista[0].execucoes[0].atribuicoes[0];
        assert_eq!(atribuicao.papel, "voz");
        assert_eq!(atribuicao.nomes, ["Ana", "Bia"]);

        // Nome que não está na escala do evento é erro de digitação: recusa.
        let mut fora = entrada("hino-3", None, None);
        fora.atribuicoes = vec![AtribuicaoAgenda {
            papel: "voz".to_owned(),
            nomes: vec!["Ninguém".to_owned()],
        }];
        let erro = salvar_evento_agenda(
            scratch.base_dir(),
            "culto-2".to_owned(),
            "Culto 2".to_owned(),
            None,
            None,
            None,
            None,
            None,
            None,
            None,
            vec![fora],
            vec![ParticipanteAgenda {
                nome: "Ana".to_owned(),
                papeis: vec!["voz".to_owned()],
            }],
        )
        .expect_err("nome fora da escala não grava");
        assert!(erro.contains("Ninguém"), "o erro nomeia quem: {erro}");
    }

    #[test]
    fn saving_refuses_a_song_outside_the_library_and_writes_nothing() {
        let scratch = Scratch::new("agenda-pendurada-gravando");
        biblioteca(scratch.path());

        let erro = salvar_evento_agenda(
            scratch.base_dir(),
            "culto-2".to_owned(),
            "Culto da noite".to_owned(),
            None,
            None,
            None,
            None,
            None,
            None,
            None,
            vec![entrada("fantasma", None, None)],
            vec![],
        )
        .expect_err("obra fora da biblioteca não pode ser gravada");
        assert!(erro.contains("fantasma"), "o erro nomeia a obra: {erro}");
        assert!(
            erro.contains("setlist.song.missing"),
            "o erro traz a chave estável: {erro}"
        );
        assert!(
            !scratch
                .path()
                .join("setlists")
                .join("culto-2.json")
                .exists(),
            "nada foi gravado: a agenda ficaria ilegível para a leitura seguinte"
        );
    }

    #[test]
    fn saving_refuses_the_same_song_twice_in_one_event() {
        let scratch = Scratch::new("agenda-repetida");
        biblioteca(scratch.path());

        let erro = salvar_evento_agenda(
            scratch.base_dir(),
            "culto-2".to_owned(),
            "Culto da noite".to_owned(),
            None,
            None,
            None,
            None,
            None,
            None,
            None,
            vec![entrada("santo", None, None), entrada("santo", None, None)],
            vec![],
        )
        .expect_err("obra repetida no mesmo evento deve reprovar");
        assert!(erro.contains("setlist.entry.duplicate"), "{erro}");
        assert!(erro.contains("execução 2"), "o erro diz qual: {erro}");
    }

    #[test]
    fn saving_refuses_an_empty_event_name() {
        let scratch = Scratch::new("agenda-sem-nome");
        biblioteca(scratch.path());

        let erro = salvar_evento_agenda(
            scratch.base_dir(),
            "culto-2".to_owned(),
            "   ".to_owned(),
            None,
            None,
            None,
            None,
            None,
            None,
            None,
            Vec::new(),
            vec![],
        )
        .expect_err("evento sem nome deve reprovar");
        assert!(erro.contains("setlist.name.empty"), "{erro}");
    }

    #[test]
    fn saving_refuses_an_id_that_is_not_a_file_name() {
        let scratch = Scratch::new("agenda-id-torto");
        biblioteca(scratch.path());

        for id in ["../fuga", "culto/2", "culto:2", "   "] {
            let erro = salvar_evento_agenda(
                scratch.base_dir(),
                id.to_owned(),
                "Culto da noite".to_owned(),
                None,
                None,
                None,
                None,
                None,
                None,
                None,
                Vec::new(),
                vec![],
            )
            .expect_err("id que não é nome de arquivo deve reprovar");
            assert!(
                erro.contains("id do evento"),
                "o erro diz que o problema é o id: {erro}"
            );
        }
        // E nada escapou da pasta da agenda.
        assert!(
            !scratch.path().join("fuga.json").exists()
                && !scratch.path().parent().unwrap().join("fuga.json").exists(),
            "nada foi escrito fora de setlists/"
        );
    }

    #[test]
    fn saving_requires_the_library_index() {
        let scratch = Scratch::new("agenda-gravando-sem-indice");

        let erro = salvar_evento_agenda(
            scratch.base_dir(),
            "culto-2".to_owned(),
            "Culto da noite".to_owned(),
            None,
            None,
            None,
            None,
            None,
            None,
            None,
            Vec::new(),
            vec![],
        )
        .expect_err("sem índice não há biblioteca onde pendurar a agenda");
        assert!(erro.contains("biblioteca"), "{erro}");
        assert!(
            erro.contains("library.json"),
            "o erro nomeia o arquivo: {erro}"
        );
    }

    #[test]
    fn listing_the_library_carries_the_id_the_agenda_writes() {
        let scratch = Scratch::new("biblioteca-com-id");
        biblioteca(scratch.path());

        let musicas = listar_biblioteca(scratch.base_dir()).expect("listar");
        let ids: Vec<&str> = musicas.iter().map(|musica| musica.id.as_str()).collect();
        assert_eq!(
            ids,
            ["arranjo-coral", "hino-3", "santo"],
            "a ordem é por id, como no núcleo"
        );
        // O título NÃO é o id: `hino-3` tem título `Hino 3`, e uma agenda gravada
        // pelo slug do título apontaria para obra que não existe.
        let hino = musicas
            .iter()
            .find(|musica| musica.id == "hino-3")
            .expect("hino-3 está na lista");
        assert_eq!(hino.title, "Hino 3");
    }

    // ── Repetir um evento ────────────────────────────────────────────────────

    /// Grava uma obra com o tom que o teste quiser, pelo caminho do app.
    fn obra_com_tom(dir: &Path, id: &str, titulo: &str, tom: Option<&str>) {
        let tom = tom.map_or_else(String::new, |tom| format!("{{key: {tom}}}\n"));
        salvar_na_biblioteca(
            dir.to_string_lossy().into_owned(),
            id.to_owned(),
            format!("{{title: {titulo}}}\n{tom}\n[Verse]\n[C]texto\n"),
            None,
        )
        .expect("salvar a obra");
    }

    #[test]
    fn repeating_the_previous_event_brings_the_current_key_from_the_library() {
        let scratch = Scratch::new("repetir-agenda");
        let base = scratch.base_dir();
        obra_com_tom(scratch.path(), "santo", "Santo", Some("E"));
        obra_com_tom(scratch.path(), "sem-tom", "Sem Tom", None);

        // O evento anterior declara tons que a biblioteca não confirma: `D` para a
        // obra que hoje está em `E`, e `G` para a obra que não declara tom nenhum.
        salvar_evento_agenda(
            base.clone(),
            "culto-1".to_owned(),
            "Culto da manhã".to_owned(),
            Some("2026-11-22".to_owned()),
            Some("culto".to_owned()),
            None,
            None,
            None,
            None,
            None,
            vec![
                entrada("santo", Some("versão do coral"), Some("D")),
                entrada("sem-tom", None, Some("G")),
            ],
            vec![],
        )
        .expect("evento anterior");
        let antes = std::fs::read_to_string(scratch.path().join("setlists/culto-1.json"))
            .expect("o evento de origem está no disco");

        let novo = repetir_evento(
            base.clone(),
            "culto-1".to_owned(),
            "culto-2".to_owned(),
            "Culto da noite".to_owned(),
            "2026-11-29".to_owned(),
        )
        .expect("repetir");

        assert_eq!(novo.id, "culto-2");
        assert_eq!(novo.nome, "Culto da noite");
        assert_eq!(novo.data.as_deref(), Some("2026-11-29"));
        assert_eq!(
            novo.tipo.as_deref(),
            Some("culto"),
            "o tipo vem do anterior"
        );
        assert_eq!(novo.execucoes.len(), 2, "a lista vem inteira e na ordem");
        assert_eq!(novo.execucoes[0].song_id, "santo");
        assert_eq!(
            novo.execucoes[0].tom.as_deref(),
            Some("E"),
            "o tom é o de agora, não o do culto passado"
        );
        assert_eq!(
            novo.execucoes[0].versao.as_deref(),
            Some("versão do coral"),
            "a versão declarada é preservada"
        );
        assert_eq!(novo.execucoes[1].song_id, "sem-tom");
        assert_eq!(
            novo.execucoes[1].tom.as_deref(),
            Some("G"),
            "cifra sem tom não apaga o tom declarado no evento"
        );

        // Os dois eventos estão no disco e o de origem ficou **byte a byte** como
        // estava: repetir não reescreve o evento anterior.
        let eventos = listar_agenda(base).expect("os dois eventos");
        assert_eq!(eventos.len(), 2);
        assert_eq!(eventos[0].id, "culto-1");
        assert_eq!(eventos[0].execucoes[0].tom.as_deref(), Some("D"));
        assert_eq!(eventos[1].id, "culto-2");
        assert_eq!(
            std::fs::read_to_string(scratch.path().join("setlists/culto-1.json"))
                .expect("reler o evento de origem"),
            antes
        );
    }

    #[test]
    fn repeating_copies_the_event_that_was_asked_for_and_who_does_what_in_each_song() {
        let scratch = Scratch::new("repetir-o-pedido");
        biblioteca(scratch.path());
        let pessoa = |nome: &str| ParticipanteAgenda {
            nome: nome.to_owned(),
            papeis: vec!["voz".to_owned()],
        };
        let mut solo = entrada("santo", None, None);
        solo.atribuicoes = vec![AtribuicaoAgenda {
            papel: "voz".to_owned(),
            nomes: vec!["Ana".to_owned()],
        }];
        salvar_evento_agenda(
            scratch.base_dir(),
            "culto".to_owned(),
            "Culto".to_owned(),
            Some("2026-12-20".to_owned()),
            Some("culto".to_owned()),
            Some("09:00".to_owned()),
            None,
            None,
            None,
            None,
            vec![solo],
            vec![pessoa("Ana"), pessoa("Bruno")],
        )
        .expect("o culto");
        // O último pelo nome do arquivo, que era o que a cópia usava.
        salvar_evento_agenda(
            scratch.base_dir(),
            "zz-casamento".to_owned(),
            "Casamento".to_owned(),
            Some("2027-02-20".to_owned()),
            Some("evento".to_owned()),
            None,
            None,
            None,
            None,
            None,
            vec![entrada("arranjo-coral", None, None)],
            vec![],
        )
        .expect("o casamento");

        let novo = repetir_evento(
            scratch.base_dir(),
            "culto".to_owned(),
            "culto-3-jan".to_owned(),
            "Culto".to_owned(),
            "2027-01-03".to_owned(),
        )
        .expect("repetir o culto");
        assert_eq!(novo.data.as_deref(), Some("2027-01-03"));
        assert_eq!(novo.hora_inicio.as_deref(), Some("09:00"));
        assert_eq!(novo.execucoes.len(), 1);
        assert_eq!(novo.execucoes[0].song_id, "santo", "a música é a do culto");
        assert_eq!(novo.participantes.len(), 2);
        assert_eq!(
            novo.execucoes[0].atribuicoes[0].nomes,
            vec!["Ana".to_owned()],
            "quem canta esta música vem junto"
        );
    }

    #[test]
    fn repeating_never_creates_an_event_without_a_day() {
        let scratch = Scratch::new("repetir-sem-data");
        biblioteca(scratch.path());
        salvar_evento_agenda(
            scratch.base_dir(),
            "culto".to_owned(),
            "Culto".to_owned(),
            Some("2026-12-20".to_owned()),
            None,
            None,
            None,
            None,
            None,
            None,
            vec![entrada("santo", None, None)],
            vec![],
        )
        .expect("o culto");
        for data in ["", "  ", "2027-02-30", "03/01/2027", "amanhã"] {
            let erro = repetir_evento(
                scratch.base_dir(),
                "culto".to_owned(),
                "copia".to_owned(),
                "Culto".to_owned(),
                data.to_owned(),
            )
            .expect_err("sem um dia que exista não há evento novo");
            assert!(erro.contains("AAAA-MM-DD"), "{data:?}: {erro}");
        }
        assert_eq!(
            listar_agenda(scratch.base_dir()).expect("ler").len(),
            1,
            "nada foi criado"
        );
    }

    #[test]
    fn repeating_an_event_that_does_not_exist_fails_instead_of_creating_an_empty_one() {
        let scratch = Scratch::new("repetir-sem-anterior");
        biblioteca(scratch.path());

        let erro = repetir_evento(
            scratch.base_dir(),
            "culto-1".to_owned(),
            "culto-2".to_owned(),
            "Culto da noite".to_owned(),
            "2026-11-29".to_owned(),
        )
        .expect_err("sem o evento não há o que repetir");
        assert!(erro.contains("evento não encontrado: culto-1"), "{erro}");
        assert!(
            !scratch
                .path()
                .join("setlists")
                .join("culto-2.json")
                .exists(),
            "nada foi criado: repetir o vazio seria inventar agenda"
        );
    }

    #[test]
    fn repeating_refuses_an_id_that_is_already_taken() {
        let scratch = Scratch::new("repetir-id-tomado");
        biblioteca(scratch.path());
        let base = scratch.base_dir();
        salvar_evento_agenda(
            base.clone(),
            "culto-1".to_owned(),
            "Culto da manhã".to_owned(),
            Some("2026-11-22".to_owned()),
            Some("culto".to_owned()),
            None,
            None,
            None,
            None,
            None,
            vec![entrada("santo", None, None)],
            vec![],
        )
        .expect("evento anterior");

        let erro = repetir_evento(
            base.clone(),
            "culto-1".to_owned(),
            "culto-1".to_owned(),
            "Cópia".to_owned(),
            "2026-11-29".to_owned(),
        )
        .expect_err("repetir não sobrescreve um evento existente");
        assert!(
            erro.contains("já existe um evento com o id culto-1"),
            "{erro}"
        );

        // O evento original segue como estava: nada de cópia por cima dele.
        let eventos = listar_agenda(base).expect("ler");
        assert_eq!(eventos.len(), 1);
        assert_eq!(eventos[0].nome, "Culto da manhã");
        assert_eq!(eventos[0].data.as_deref(), Some("2026-11-22"));
    }

    // ── Remover evento da agenda ───────────────────────────────────────────

    #[test]
    fn removing_an_event_deletes_only_that_file_and_keeps_the_rest() {
        let scratch = Scratch::new("agenda-remover");
        biblioteca(scratch.path());
        agenda(
            scratch.path(),
            "culto-1.json",
            &nova_agenda("culto-1", "Culto da manhã"),
        );
        agenda(
            scratch.path(),
            "ensaio-0.json",
            &nova_agenda("ensaio-0", "Ensaio"),
        );

        remover_evento_agenda(scratch.base_dir(), "culto-1".to_owned())
            .expect("remover o evento escolhido");

        assert!(
            !scratch.path().join("setlists/culto-1.json").exists(),
            "o arquivo do evento foi apagado"
        );
        assert!(
            scratch.path().join("setlists/ensaio-0.json").is_file(),
            "o outro evento continua no disco"
        );
        assert!(
            scratch.path().join("santo").is_dir() && scratch.path().join("library.json").is_file(),
            "a biblioteca e as obras não são tocadas"
        );
        let restantes = listar_agenda(scratch.base_dir()).expect("listar depois de remover");
        assert_eq!(restantes.len(), 1);
        assert_eq!(restantes[0].id, "ensaio-0");

        // Remover de novo falha alto: não finge sucesso com arquivo ausente.
        let erro = remover_evento_agenda(scratch.base_dir(), "culto-1".to_owned())
            .expect_err("evento já removido");
        assert!(erro.contains("não encontrado"), "{erro}");
    }

    #[test]
    fn removing_an_event_refuses_ids_that_escape_setlists() {
        let scratch = Scratch::new("agenda-remover-id");
        biblioteca(scratch.path());
        let agenda_dir = scratch.path().join("setlists");
        std::fs::create_dir_all(&agenda_dir).expect("criar setlists/");
        std::fs::write(agenda_dir.join("culto-1.json"), "não apagar").expect("gravar agenda");
        std::fs::write(scratch.path().join("fora.json"), "não apagar")
            .expect("gravar arquivo fora");

        for ruim in ["", "..", ".", "../fora", "a/b", "a\\b", "a:b"] {
            let erro = remover_evento_agenda(scratch.base_dir(), ruim.to_owned())
                .expect_err("id inválido deve ser recusado");
            assert!(
                erro.contains("não serve de nome de arquivo") || erro.contains("vazio"),
                "id {ruim:?}: {erro}"
            );
        }

        assert!(
            agenda_dir.join("culto-1.json").is_file(),
            "nenhum id inválido apagou o evento existente"
        );
        assert!(
            scratch.path().join("fora.json").is_file(),
            "nada fora de setlists/ foi apagado"
        );
        // A pasta ausente também é erro explícito, não sucesso silencioso.
        let ausente = scratch.path().join("nao-existe");
        let erro =
            remover_evento_agenda(ausente.to_string_lossy().into_owned(), "culto-1".to_owned())
                .expect_err("pasta ausente deve falhar");
        assert!(erro.contains("não existe"), "{erro}");
    }

    // ── O relatório de uso na tela ───────────────────────────────────────────

    #[test]
    fn the_report_counts_what_was_sung_and_flags_the_works_without_a_record() {
        let scratch = Scratch::new("relatorio-uso");
        let base = scratch.base_dir();
        biblioteca(scratch.path());
        // Uma terceira obra, sem ficha: com 1 pública e 1 sem ficha os dois
        // números coincidiriam e o teste não separaria um do outro.
        obra_com_tom(scratch.path(), "sem-ficha", "Obra Sem Ficha", Some("G"));

        salvar_evento_agenda(
            base.clone(),
            "culto-1".to_owned(),
            "Culto da manhã".to_owned(),
            Some("2026-11-22".to_owned()),
            Some("culto".to_owned()),
            None,
            None,
            None,
            None,
            None,
            vec![entrada("santo", None, None), entrada("hino-3", None, None)],
            vec![],
        )
        .expect("primeiro evento");
        salvar_evento_agenda(
            base.clone(),
            "culto-2".to_owned(),
            "Culto da noite".to_owned(),
            Some("2026-11-29".to_owned()),
            Some("culto".to_owned()),
            None,
            None,
            None,
            None,
            None,
            vec![
                entrada("santo", Some("versão do coral"), None),
                entrada("sem-ficha", None, None),
            ],
            vec![],
        )
        .expect("segundo evento");

        let relatorio = relatorio_de_uso(base, 2026).expect("relatório");

        assert_eq!(relatorio.eventos, 2);
        assert_eq!(relatorio.execucoes, 4);
        assert_eq!(relatorio.obras_distintas, 3);
        assert!(
            relatorio.core.starts_with("kentron_ffi "),
            "{}",
            relatorio.core
        );

        // Ordem por uso: mais cantada primeiro, depois por título.
        assert_eq!(relatorio.obras[0].titulo, "Santo");
        assert_eq!(relatorio.obras[0].execucoes, 2);
        assert_eq!(relatorio.obras[1].titulo, "Hino 3");
        assert_eq!(relatorio.obras[2].titulo, "Obra Sem Ficha");

        // `Santo` tem ficha (Cantor Cristão 09, tradução em domínio público desde
        // 2018): o veredito existe e a obra conta como pública. As outras duas
        // não têm ficha nenhuma: veredito `None` — que é resposta, não falha.
        assert!(
            relatorio.obras[0].publica,
            "{:?}",
            relatorio.obras[0].veredito
        );
        assert!(
            relatorio.obras[0]
                .veredito
                .as_deref()
                .is_some_and(|veredito| veredito.contains("domínio público")),
            "{:?}",
            relatorio.obras[0].veredito
        );
        for sem_ficha in &relatorio.obras[1..] {
            assert_eq!(sem_ficha.veredito, None, "sem ficha é sem ficha");
            assert!(!sem_ficha.publica);
        }
        assert_eq!(relatorio.publicas, 1);
        assert_eq!(relatorio.sem_ficha, 2);

        // As versões vêm com a contagem, e a não declarada é **dita**, não inventada.
        let versoes: Vec<(String, u32)> = relatorio.obras[0]
            .versoes
            .iter()
            .map(|versao| (versao.versao.clone(), versao.vezes))
            .collect();
        assert_eq!(
            versoes,
            [
                ("(versão não declarada)".to_owned(), 1),
                ("versão do coral".to_owned(), 1)
            ]
        );
    }

    #[test]
    fn a_library_with_an_empty_event_gives_an_empty_report_and_not_an_error() {
        let scratch = Scratch::new("relatorio-vazio");
        let base = scratch.base_dir();
        biblioteca(scratch.path());
        salvar_evento_agenda(
            base.clone(),
            "culto-1".to_owned(),
            "Culto sem música".to_owned(),
            Some("2026-11-22".to_owned()),
            Some("culto".to_owned()),
            None,
            None,
            None,
            None,
            None,
            Vec::new(),
            vec![],
        )
        .expect("evento sem execução");

        let relatorio = relatorio_de_uso(base, 2026).expect("relatório");
        assert_eq!(relatorio.eventos, 1);
        assert_eq!(relatorio.execucoes, 0);
        assert_eq!(relatorio.obras_distintas, 0);
        assert!(relatorio.obras.is_empty(), "vazio é agenda sem execução");
    }

    #[test]
    fn the_report_fails_loudly_without_a_library_instead_of_being_empty() {
        let scratch = Scratch::new("relatorio-sem-biblioteca");

        // Sem índice não existe "nenhuma obra cantada": existe erro. Tratar os
        // dois como o mesmo estado esconderia a biblioteca que não abriu.
        let erro =
            relatorio_de_uso(scratch.base_dir(), 2026).expect_err("biblioteca ausente deve falhar");
        assert!(
            erro.contains("library.json"),
            "o erro nomeia o arquivo: {erro}"
        );
    }

    // ── Áudio: a análise chega pela ponte (E-005, F1) ──────────────────────
    //
    // A fixture é **gerada aqui** (senoide em WAV PCM): áudio de terceiro não
    // entra no repositório. O caminho provado é `bridge → mir_engine → arquivo`.

    /// WAV PCM 16 bits mono das amostras dadas — a fixture é gerada aqui.
    fn wav_pcm(amostras: &[f32], taxa: u32) -> Vec<u8> {
        let dados: Vec<u8> = amostras
            .iter()
            .flat_map(|valor| {
                let limitado = valor.clamp(-1.0, 1.0);
                ((limitado * 32_767.0).round() as i16).to_le_bytes()
            })
            .collect();
        let mut bytes = Vec::new();
        bytes.extend_from_slice(b"RIFF");
        bytes.extend_from_slice(&(36 + dados.len() as u32).to_le_bytes());
        bytes.extend_from_slice(b"WAVEfmt ");
        bytes.extend_from_slice(&16u32.to_le_bytes());
        bytes.extend_from_slice(&1u16.to_le_bytes()); // PCM
        bytes.extend_from_slice(&1u16.to_le_bytes()); // mono
        bytes.extend_from_slice(&taxa.to_le_bytes());
        bytes.extend_from_slice(&(taxa * 2).to_le_bytes());
        bytes.extend_from_slice(&2u16.to_le_bytes());
        bytes.extend_from_slice(&16u16.to_le_bytes());
        bytes.extend_from_slice(b"data");
        bytes.extend_from_slice(&(dados.len() as u32).to_le_bytes());
        bytes.extend_from_slice(&dados);
        bytes
    }

    /// Uma bateria sintética de 2 s: bumbo (60 Hz) em 0,0/0,5/1,0/1,5 s e caixa
    /// (ruído de banda larga) em 0,25/0,75/1,25 s, com decaimento.
    fn wav_de_bateria(taxa: u32) -> Vec<u8> {
        let total = taxa as usize * 2;
        let mut amostras = vec![0.0_f32; total];
        let passo = 2.0 * std::f32::consts::PI * 60.0 / taxa as f32;
        for &inicio in &[0.0_f32, 0.5, 1.0, 1.5] {
            let marco = (inicio * taxa as f32) as usize;
            // O bumbo não é um tom parado: o ataque começa alto (~200 Hz) e cai
            // para ~50 Hz em poucos milissegundos — é o que separa bumbo de tom.
            let mut fase = 0.0_f32;
            for i in 0..(taxa as usize / 8) {
                let t = i as f32 / taxa as f32;
                let frequencia = 50.0 + 200.0 * (-t * 40.0).exp();
                fase += 2.0 * std::f32::consts::PI * frequencia / taxa as f32;
                let env = (-t * 25.0).exp();
                amostras[marco + i] += 0.9 * env * fase.sin();
            }
            let _ = passo;
        }
        let mut semente = 0x2545_F491_4F6C_DD1D_u64;
        for &inicio in &[0.25_f32, 0.75, 1.25] {
            let marco = (inicio * taxa as f32) as usize;
            for i in 0..(taxa as usize / 12) {
                let t = i as f32 / taxa as f32;
                semente ^= semente << 13;
                semente ^= semente >> 7;
                semente ^= semente << 17;
                let branco = ((semente >> 11) as f32 / (1_u64 << 53) as f32) * 2.0 - 1.0;
                let env = (-t * 60.0).exp();
                amostras[marco + i] += 0.6 * env * branco;
            }
        }
        wav_pcm(&amostras, taxa)
    }

    /// WAV PCM 16 bits mono de uma senoide de 440 Hz — fixture gerada.
    fn wav_de_senoide(amostras: usize, taxa: u32) -> Vec<u8> {
        let amostras: Vec<f32> = (0..amostras)
            .map(|i| {
                let t = i as f32 / taxa as f32;
                0.5 * (2.0 * std::f32::consts::PI * 440.0 * t).sin()
            })
            .collect();
        wav_pcm(&amostras, taxa)
    }

    #[test]
    fn analisa_um_wav_e_devolve_o_resumo_do_motor() {
        let scratch = Scratch::new("analise-wav");
        let caminho = scratch.path().join("senoide.wav");
        std::fs::write(&caminho, wav_de_senoide(44_100, 44_100)).expect("gravar o WAV");

        let resumo = analisar_audio(caminho.to_string_lossy().into_owned())
            .expect("a análise de um WAV válido deve passar");

        assert!(
            (resumo.duracao_s - 1.0).abs() < 0.05,
            "duração medida: {}",
            resumo.duracao_s
        );
        assert_eq!(resumo.taxa, 44_100);
        assert!(
            resumo.dynamics.pico_verdadeiro_dbfs.is_some(),
            "a análise nova traz o pico verdadeiro (dBTP)"
        );
        assert!(
            resumo.dynamics.pico_verdadeiro_dbfs.unwrap() >= resumo.dynamics.pico_dbfs - 0.05,
            "o pico verdadeiro não pode ficar abaixo do pico de amostra"
        );
        assert!(
            resumo.motor.starts_with("mir_engine "),
            "o resumo declara o motor: {}",
            resumo.motor
        );
        // A **abstenção** é um valor legítimo: sem batidas não há nome nem grade.
        if resumo.compasso.batidas == 0 {
            assert!(
                resumo.compasso.nome_sugerido.is_none(),
                "sem leitura não pode haver nome"
            );
            assert!(
                !resumo.compasso.confiavel,
                "sem batidas a grade não pode ser confiável"
            );
        }
    }

    #[test]
    fn arquivo_inexistente_e_recusado_com_o_caminho() {
        let erro = analisar_audio("/nao/existe/audio.wav".to_owned())
            .expect_err("arquivo ausente deve falhar");
        assert!(erro.contains("não encontrado"), "{erro}");
        assert!(
            erro.contains("audio.wav"),
            "o erro nomeia o caminho: {erro}"
        );
    }

    #[test]
    fn lixo_nao_e_audio_e_falha_alto() {
        let scratch = Scratch::new("analise-lixo");
        let caminho = scratch.path().join("lixo.bin");
        std::fs::write(&caminho, vec![0u8; 4_096]).expect("gravar o lixo");

        let erro =
            analisar_audio(caminho.to_string_lossy().into_owned()).expect_err("lixo não é áudio");
        assert!(erro.contains("formato não reconhecido"), "{erro}");
    }

    // ── Contenção do `id`: ele vira caminho (achado 1 da auditoria) ─────────────
    //
    // As funções de biblioteca juntavam o `id` ao diretório-base **sem** o guard que
    // a agenda já usava. Estes testes provam o negativo: id com `..`/`/` é RECUSADO
    // e nada fora do diretório-base é tocado.

    #[test]
    fn salvar_recusa_id_que_escapa_o_diretorio() {
        let scratch = Scratch::new("traversal-salvar");
        let erro = salvar_na_biblioteca(
            scratch.base_dir(),
            "../escapa".to_owned(),
            "{title: X}\n{key: C}\n\n[Verse]\n[C]x\n".to_owned(),
            None,
        )
        .expect_err("id com `..` deve ser recusado");
        assert!(erro.contains("nome de arquivo"), "{erro}");
        assert!(
            !scratch.path().parent().unwrap().join("escapa").exists(),
            "nada pode existir fora do diretório-base"
        );
    }

    #[test]
    fn carregar_recusa_id_que_escapa_o_diretorio() {
        let scratch = Scratch::new("traversal-carregar");
        let erro = carregar_da_biblioteca(scratch.base_dir(), "../../etc/passwd".to_owned())
            .expect_err("id com `/` deve ser recusado");
        assert!(erro.contains("nome de arquivo"), "{erro}");
    }

    #[test]
    fn remover_recusa_id_que_escapa_o_diretorio_e_nao_apaga_nada() {
        let scratch = Scratch::new("traversal-remover");
        let base = scratch.path().join("base");
        std::fs::create_dir_all(&base).expect("criar o base");
        // Sentinela FORA do base: sem o guard, `base/../sentinela` seria apagada.
        let sentinela = scratch.path().join("sentinela");
        std::fs::create_dir_all(&sentinela).expect("criar a sentinela");
        std::fs::write(sentinela.join("importante.txt"), b"nao apague").expect("gravar");

        let erro = remover_da_biblioteca(
            base.to_string_lossy().into_owned(),
            "../sentinela".to_owned(),
            None,
        )
        .expect_err("id com `..` deve ser recusado");
        assert!(erro.contains("nome de arquivo"), "{erro}");
        assert!(
            sentinela.join("importante.txt").exists(),
            "o diretório fora do base sobreviveu"
        );
    }

    // ── Análise persistida (E-005 F1.3) ───────────────────────────────────────

    fn wav_em(caminho: &std::path::Path, amostras: usize) {
        std::fs::write(caminho, wav_de_senoide(amostras, 44_100)).expect("gravar wav");
    }

    #[test]
    fn salva_e_le_a_analise_com_o_hash_da_entrada() {
        let scratch = Scratch::new("analise-salva");
        let audio = scratch.path().join("musica.wav");
        wav_em(&audio, 44_100);
        let resumo = analisar_audio(audio.to_string_lossy().into_owned()).expect("analisar");
        assert_eq!(resumo.hash_entrada.len(), 64, "sha256 em hex");

        salvar_analise(
            scratch.base_dir(),
            audio.to_string_lossy().into_owned(),
            resumo.clone(),
        )
        .expect("salvar");

        let lida = ler_analise(scratch.base_dir(), resumo.hash_entrada.clone())
            .expect("ler")
            .expect("há análise salva");
        assert!(lida.valida, "o áudio não mudou: a análise vale");
        assert_eq!(lida.hash_entrada, resumo.hash_entrada);
        assert_eq!(lida.resumo.bpm, resumo.bpm);
        assert!(
            scratch
                .path()
                .join("analises")
                .join(format!("{}.json", resumo.hash_entrada))
                .is_file(),
            "o analise.json fica em analises/<sha256>.json (content-addressed)"
        );
    }

    #[test]
    fn as_alternativas_do_compasso_chegam_no_resumo_como_o_motor_as_deu() {
        let scratch = Scratch::new("compasso-alternativas");
        let audio = scratch.path().join("musica.wav");
        wav_em(&audio, 44_100);
        let decodificado = mir_engine::decode::abrir(&audio).expect("abrir");
        let mut relatorio = mir_engine::analyze(&decodificado, &mir_engine::Opts::default());
        relatorio.compasso.leitura.alternativas = vec!["3/4".to_owned(), "6/8".to_owned()];
        relatorio.compasso.margem = 0.031;
        relatorio.compasso.confianca = 0.42;
        relatorio.compasso.margem_dobra = 0.017;
        let resumo = resumo_de_analise(&relatorio, "h".repeat(64), decodificado.metadados);
        assert_eq!(resumo.compasso.alternativas, ["3/4", "6/8"]);
        // Os números que o `confiavel` esconde, como o motor os mediu.
        assert!((resumo.compasso.margem - 0.031).abs() < 1e-6);
        assert!((resumo.compasso.confianca - 0.42).abs() < 1e-6);
        assert!((resumo.compasso.margem_dobra - 0.017).abs() < 1e-6);

        relatorio.compasso.leitura.alternativas = Vec::new();
        let sem = resumo_de_analise(&relatorio, "h".repeat(64), std::collections::HashMap::new());
        assert!(
            sem.compasso.alternativas.is_empty(),
            "sem alternativa do motor, a lista vai vazia: a tela não inventa escolha"
        );
    }

    #[test]
    fn a_analise_salva_antes_das_alternativas_continua_abrindo() {
        let scratch = Scratch::new("analise-sem-alternativas");
        let audio = scratch.path().join("musica.wav");
        wav_em(&audio, 44_100);
        let mut resumo = analisar_audio(audio.to_string_lossy().into_owned()).expect("analisar");
        resumo.compasso.alternativas = vec!["3/4".to_owned(), "6/8".to_owned()];
        salvar_analise(
            scratch.base_dir(),
            audio.to_string_lossy().into_owned(),
            resumo.clone(),
        )
        .expect("salvar");

        let arquivo = scratch
            .path()
            .join("analises")
            .join(format!("{}.json", resumo.hash_entrada));
        let texto = std::fs::read_to_string(&arquivo).expect("ler o json salvo");
        let mut json: serde_json::Value = serde_json::from_str(&texto).expect("json");
        let compasso = json
            .pointer_mut("/resumo/compasso")
            .and_then(serde_json::Value::as_object_mut)
            .expect("o resumo guarda o compasso");
        for campo in ["alternativas", "margem", "confianca", "margem_dobra"] {
            assert!(
                compasso.remove(campo).is_some(),
                "o campo `{campo}` é gravado quando existe"
            );
        }
        std::fs::write(&arquivo, json.to_string()).expect("regravar sem o campo");

        let lida = ler_analise(scratch.base_dir(), resumo.hash_entrada)
            .expect("uma análise de antes do campo tem de abrir")
            .expect("há análise salva");
        assert!(lida.resumo.compasso.alternativas.is_empty());
        assert!(lida.resumo.compasso.margem.abs() < f32::EPSILON);
        assert!(lida.resumo.compasso.confianca.abs() < f32::EPSILON);
        assert!(lida.resumo.compasso.margem_dobra.abs() < f32::EPSILON);
    }

    #[test]
    fn sem_analise_salva_a_leitura_e_none_nao_erro() {
        let scratch = Scratch::new("analise-ausente");
        assert!(
            ler_analise(scratch.base_dir(), "nada".to_owned())
                .expect("sem análise não é erro")
                .is_none()
        );
    }

    #[test]
    fn a_analise_fica_invalida_quando_o_audio_muda() {
        let scratch = Scratch::new("analise-invalida");
        let audio = scratch.path().join("musica.wav");
        wav_em(&audio, 44_100);
        let resumo = analisar_audio(audio.to_string_lossy().into_owned()).expect("analisar");
        let hash = resumo.hash_entrada.clone();
        salvar_analise(
            scratch.base_dir(),
            audio.to_string_lossy().into_owned(),
            resumo,
        )
        .expect("salvar");

        // Troca o conteúdo: outra senoide, outro hash.
        wav_em(&audio, 22_050);
        let lida = ler_analise(scratch.base_dir(), hash)
            .expect("ler")
            .expect("existe");
        assert!(!lida.valida, "o hash mudou: a análise está desatualizada");
    }

    #[test]
    fn salvar_analise_recusa_hash_que_escapa_o_diretorio() {
        let scratch = Scratch::new("analise-traversal");
        let audio = scratch.path().join("m.wav");
        wav_em(&audio, 8_000);
        let mut resumo = analisar_audio(audio.to_string_lossy().into_owned()).expect("analisar");
        // A chave é o `hash_entrada`; um hash forjado com `..` não pode escapar.
        resumo.hash_entrada = "../escapa".to_owned();
        let erro = salvar_analise(
            scratch.base_dir(),
            audio.to_string_lossy().into_owned(),
            resumo,
        )
        .expect_err("hash com `..` deve ser recusado");
        assert!(erro.contains("nome de arquivo"), "{erro}");
    }

    /// Biblioteca numa pasta e o arquivo escolhido em outra, como no celular.
    fn biblioteca_e_cache(scratch: &Scratch) -> (std::path::PathBuf, String, std::path::PathBuf) {
        let base = scratch.path().join("library");
        std::fs::create_dir_all(&base).expect("base");
        biblioteca(&base);
        let cache = scratch.path().join("cache");
        std::fs::create_dir_all(&cache).expect("cache");
        let escolhido = cache.join("santo.wav");
        wav_em(&escolhido, 20_000);
        let base_dir = base.to_string_lossy().into_owned();
        (base, base_dir, escolhido)
    }

    fn guardada_de(base: &std::path::Path, id: &str) -> GravacaoDaVersao {
        let dir = base.to_string_lossy().into_owned();
        let gravacao = gravacao_da_versao(dir, id.to_owned())
            .expect("ler")
            .expect("tem gravação");
        assert!(gravacao.existe, "{}", gravacao.caminho);
        assert!(std::path::Path::new(&gravacao.caminho).starts_with(base));
        gravacao
    }

    #[test]
    fn no_celular_os_tres_caminhos_guardam_a_gravacao() {
        COMO_NO_CELULAR.set(true);
        let scratch = Scratch::new("guardar-gravacao");
        let (base, base_dir, escolhido) = biblioteca_e_cache(&scratch);
        let caminho = escolhido.to_string_lossy().into_owned();

        anexar_gravacao(base_dir.clone(), "santo".to_owned(), caminho.clone(), None)
            .expect("anexar");
        let nova = salvar_gravacao_na_biblioteca(
            base_dir.clone(),
            caminho.clone(),
            "Outra".to_owned(),
            None,
            None,
        )
        .expect("salvar");
        let guardada = guardada_de(&base, "santo");
        std::fs::remove_file(&guardada.caminho).expect("a cópia sumiu");
        relocalizar_gravacao(base_dir, "santo".to_owned(), caminho).expect("religar");
        std::fs::remove_file(&escolhido).expect("o sistema limpa o cache");

        guardada_de(&base, "santo");
        guardada_de(&base, &nova.id);
    }

    #[test]
    fn traz_as_gravacoes_do_cache_uma_vez_e_some_com_a_musica() {
        let scratch = Scratch::new("migrar-gravacao");
        let (base, base_dir, escolhido) = biblioteca_e_cache(&scratch);
        let caminho = escolhido.to_string_lossy().into_owned();
        anexar_gravacao(
            base_dir.clone(),
            "santo".to_owned(),
            caminho,
            Some("estúdio".to_owned()),
        )
        .expect("anexar como antes");

        COMO_NO_CELULAR.set(true);
        assert_eq!(guardar_gravacoes(base_dir.clone()).expect("migrar"), 1);
        assert_eq!(guardar_gravacoes(base_dir.clone()).expect("de novo"), 0);
        std::fs::remove_file(&escolhido).expect("o sistema limpa o cache");
        let guardada = guardada_de(&base, "santo");
        assert_eq!(guardada.rotulo.as_deref(), Some("estúdio"));
        assert_eq!(
            gravacao_de_mesmo_conteudo(&base_dir, &guardada.hash),
            Some(guardada.caminho)
        );

        remover_da_biblioteca(base_dir.clone(), "santo".to_owned(), None).expect("remover");
        assert!(
            base.join("audio/santo/santo.wav").is_file(),
            "dá para desfazer"
        );
        apagar_removida(base_dir, "santo".to_owned()).expect("apagar de vez");
        assert!(!base.join("audio/santo").exists());
    }

    #[test]
    fn anexa_gravacao_a_versao_e_o_resumo_mostra() {
        let scratch = Scratch::new("anexar-gravacao");
        biblioteca(scratch.path()); // cria as versões "santo", "hino-3", "arranjo-coral"
        let audio = scratch.path().join("santo.mp3");
        wav_em(&audio, 20_000);

        anexar_gravacao(
            scratch.base_dir(),
            "santo".to_owned(),
            audio.to_string_lossy().into_owned(),
            Some("estúdio".to_owned()),
        )
        .expect("anexar");

        // A leitura da biblioteca mostra o badge (tem gravação).
        let resumos = listar_biblioteca(scratch.base_dir()).expect("listar");
        let santo = resumos.iter().find(|s| s.id == "santo").expect("santo");
        assert!(santo.tem_gravacao, "o badge tem de acender");

        // E a gravação persistiu no manifesto, com o hash do conteúdo.
        let bundle = notation_bundle::bundle_store::load_bundle(&scratch.path().join("santo"))
            .expect("carregar");
        let g = bundle.versao().gravacao().expect("gravação");
        assert_eq!(g.caminho(), audio.to_string_lossy());
        assert_eq!(g.rotulo(), Some("estúdio"));
        assert_eq!(g.hash().len(), 64, "sha256 em hex");
    }

    // ── Stems com cache por hash (E-005 F2.1) ───────────────────────────────────

    /// Separador dublê: seis stems minúsculos, sem tocar o modelo ONNX.
    /// O separador de mentira dos testes: escreve stems pequenos no destino e
    /// devolve os nomes — o mesmo contrato do motor de verdade (que grava em vez
    /// de devolver `Audio`, para não acumular a faixa inteira em memória).
    fn separar_falso(destino: &std::path::Path) -> Result<Vec<String>, String> {
        std::fs::create_dir_all(destino)
            .map_err(|erro| format!("criar {}: {erro}", destino.display()))?;
        let nomes: Vec<String> = ["drums", "bass", "other", "vocals", "guitar", "piano"]
            .iter()
            .map(|nome| (*nome).to_owned())
            .collect();
        for nome in &nomes {
            let audio = mir_engine::wav::Audio {
                metadados: std::collections::HashMap::new(),
                amostras: vec![0.0f32; 100],
                taxa: 44_100,
                canais: 1,
            };
            mir_engine::wav::escrever(&audio, &destino.join(format!("{nome}.wav")))?;
        }
        Ok(nomes)
    }

    #[test]
    fn separacao_com_progresso_encaminha_fracoes_dos_chunks() {
        use mir_engine::stems_onnx::EventoProgresso;
        let scratch = Scratch::new("stems-progresso");
        let audio = scratch.path().join("musica.wav");
        wav_em(&audio, 44_100);
        let caminho = audio.to_string_lossy().into_owned();
        let mut eventos: Vec<EventoProgresso> = Vec::new();
        let stems = separar_com_separador_com_progresso(
            &scratch.base_dir(),
            &caminho,
            |_, destino, progresso| {
                progresso(EventoProgresso::Reamostrando);
                progresso(EventoProgresso::CarregandoModelo);
                progresso(EventoProgresso::Chunk { atual: 0, total: 3 });
                progresso(EventoProgresso::Chunk { atual: 1, total: 3 });
                progresso(EventoProgresso::Chunk { atual: 2, total: 3 });
                progresso(EventoProgresso::Chunk { atual: 3, total: 3 });
                separar_falso(destino)
            },
            &mut |evento| eventos.push(evento),
        )
        .expect("separar");
        assert!(!stems.cacheado);
        assert_eq!(
            eventos,
            vec![
                EventoProgresso::Reamostrando,
                EventoProgresso::CarregandoModelo,
                EventoProgresso::Chunk { atual: 0, total: 3 },
                EventoProgresso::Chunk { atual: 1, total: 3 },
                EventoProgresso::Chunk { atual: 2, total: 3 },
                EventoProgresso::Chunk { atual: 3, total: 3 },
            ]
        );
    }

    #[test]
    fn separacao_cria_marcador_e_remove_ao_terminar_ou_falhar() {
        use mir_engine::stems_onnx::EventoProgresso;
        let scratch = Scratch::new("stems-marcador");
        let base = scratch.base_dir();
        let marcador = std::path::Path::new(&base).join(".separacao_em_andamento");
        let audio = scratch.path().join("ok.wav");
        wav_em(&audio, 44_100);
        let caminho = audio.to_string_lossy().into_owned();
        let mut visto = false;
        separar_com_separador_com_progresso(
            &base,
            &caminho,
            |_, destino, _| {
                visto = marcador.is_file();
                separar_falso(destino)
            },
            &mut |_: EventoProgresso| {},
        )
        .expect("separar");
        assert!(visto, "marcador deve existir durante a separação");
        assert!(!marcador.exists(), "marcador removido no sucesso");

        let falha = scratch.path().join("falha.wav");
        wav_em(&falha, 48_000);
        let caminho_falha = falha.to_string_lossy().into_owned();
        let erro = separar_com_separador_com_progresso(
            &base,
            &caminho_falha,
            |_, _, _| Err("falha simulada".to_owned()),
            &mut |_: EventoProgresso| {},
        )
        .expect_err("deve falhar");
        assert!(erro.contains("falha simulada"));
        assert!(!marcador.exists(), "marcador removido na falha capturada");
    }

    #[test]
    fn separa_e_cacheia_por_hash_da_entrada() {
        let scratch = Scratch::new("stems-cache");
        let audio = scratch.path().join("musica.wav");
        wav_em(&audio, 44_100);
        let caminho = audio.to_string_lossy().into_owned();

        let primeiro = separar_com_separador(&scratch.base_dir(), &caminho, |_, destino| {
            separar_falso(destino)
        })
        .expect("separar");
        assert!(!primeiro.cacheado, "a primeira vez separa");
        assert_eq!(primeiro.separador, "htdemucs_6s");
        assert_eq!(primeiro.hash_modelo.len(), 64, "sha256 do modelo");
        for arquivo in [
            &primeiro.voz,
            &primeiro.bateria,
            &primeiro.baixo,
            &primeiro.outros,
            &primeiro.guitarra,
            &primeiro.piano,
        ] {
            assert!(
                std::path::Path::new(arquivo).is_file(),
                "stem ausente: {arquivo}"
            );
        }

        // Segunda vez: cache HIT — o separador NÃO pode ser chamado de novo.
        let segundo = separar_com_separador(&scratch.base_dir(), &caminho, |_, _| {
            panic!("não devia separar de novo: o cache devia servir")
        })
        .expect("cache");
        assert!(segundo.cacheado, "a segunda vez vem do cache");
        assert_eq!(segundo.diretorio, primeiro.diretorio);
    }

    #[test]
    fn cache_de_revisao_antiga_nao_e_servido_e_refaz() {
        let scratch = Scratch::new("stems-cache-antigo");
        let audio = scratch.path().join("musica.wav");
        wav_em(&audio, 44_100);
        let caminho = audio.to_string_lossy().into_owned();
        let hash = mir_engine::hash::hash_arquivo(&audio).expect("hash");
        let dir = std::path::Path::new(&scratch.base_dir())
            .join("stems")
            .join(&hash);
        std::fs::create_dir_all(&dir).expect("dir cache");
        let antigo = serde_json::json!({
            "schema_version": 1,
            "revisao": 2,
            "hash_entrada": hash,
            "hash_modelo": HASH_MODELO_HTDEMUCS_6S,
            "separador": SEPARADOR,
        });
        std::fs::write(dir.join("manifest.json"), antigo.to_string()).expect("manifesto antigo");
        for nome in mir_engine::stems_onnx::STEMS {
            std::fs::write(dir.join(format!("{nome}.wav")), b"antigo").expect("wav antigo");
        }
        let mut separou = false;
        let novo = separar_com_separador(&scratch.base_dir(), &caminho, |_, destino| {
            separou = true;
            separar_falso(destino)
        })
        .expect("refazer");
        assert!(
            separou,
            "manifesto sem revisão atual não pode ser cache hit"
        );
        assert!(!novo.cacheado);
        let lido: serde_json::Value = serde_json::from_str(
            &std::fs::read_to_string(dir.join("manifest.json")).expect("ler manifesto"),
        )
        .expect("json");
        assert_eq!(
            lido["revisao"].as_u64(),
            Some(u64::from(mir_engine::stems_onnx::REVISAO_PIPELINE))
        );
    }

    #[test]
    fn excluir_stems_remove_o_cache_e_permite_separar_de_novo() {
        let scratch = Scratch::new("excluir-stems");
        let audio = scratch.path().join("musica.wav");
        wav_em(&audio, 44_100);
        let caminho = audio.to_string_lossy().into_owned();
        let base = scratch.base_dir();
        let hash = mir_engine::hash::hash_arquivo(&audio).expect("hash");
        let dir = std::path::Path::new(&base).join("stems").join(&hash);

        let primeiro = separar_com_separador(&base, &caminho, |_, destino| separar_falso(destino))
            .expect("separar");
        assert!(!primeiro.cacheado);
        // Derivados do agrupamento no mesmo diretório.
        std::fs::write(dir.join("teclado.wav"), b"derivado velho").expect("teclado");
        std::fs::write(dir.join("cordas.wav"), b"derivado velho").expect("cordas");

        assert!(
            excluir_stems(base.clone(), caminho.clone()).expect("excluir"),
            "havia cache para excluir"
        );
        assert!(!dir.exists(), "o cache de stems foi apagado");
        assert!(
            !excluir_stems(base.clone(), caminho.clone()).expect("excluir sem cache"),
            "segunda exclusão não encontra nada"
        );

        // Sem cache, a próxima separação chama o separador de novo, e os
        // derivados antigos não sobrevivem à limpeza do diretório.
        let mut separou = false;
        let novo = separar_com_separador(&base, &caminho, |_, destino| {
            assert!(
                !destino.join("teclado.wav").exists(),
                "derivado antigo não pode sobreviver ao refazer"
            );
            separou = true;
            separar_falso(destino)
        })
        .expect("separar de novo");
        assert!(separou, "sem cache a separação refaz");
        assert!(!novo.cacheado);
        assert!(!dir.join("teclado.wav").exists());
    }

    #[test]
    fn excluir_stems_so_apaga_o_cache_da_propria_gravacao() {
        let scratch = Scratch::new("excluir-stems-contencao");
        let audio = scratch.path().join("musica.wav");
        wav_em(&audio, 44_100);
        let base = scratch.base_dir();
        let hash = mir_engine::hash::hash_arquivo(&audio).expect("hash");
        let proprio = std::path::Path::new(&base).join("stems").join(&hash);
        let vizinho = std::path::Path::new(&base)
            .join("stems")
            .join("outra-coisa");
        std::fs::create_dir_all(&proprio).expect("dir proprio");
        std::fs::create_dir_all(&vizinho).expect("dir vizinho");
        std::fs::write(proprio.join("drums.wav"), b"x").expect("arquivo");
        std::fs::write(vizinho.join("guardar.wav"), b"y").expect("vizinho");

        assert!(
            excluir_stems(base.clone(), audio.to_string_lossy().into_owned()).expect("excluir")
        );
        assert!(!proprio.exists(), "o cache da gravação sai");
        assert!(vizinho.join("guardar.wav").is_file(), "não toca vizinho");
        assert!(excluir_stems(base, "../fora-inexistente".to_owned()).is_err());
        assert!(vizinho.join("guardar.wav").is_file(), "erro não apaga nada");
    }

    #[test]
    fn excluir_stems_apaga_os_mixdowns_da_gravacao_e_os_soltos_do_layout_antigo() {
        let scratch = Scratch::new("excluir-mixdowns");
        let audio = scratch.path().join("musica.wav");
        let outro = scratch.path().join("outra.wav");
        wav_em(&audio, 44_100);
        wav_em(&outro, 22_050);
        let caminho = audio.to_string_lossy().into_owned();
        let base = scratch.base_dir();
        let hash = mir_engine::hash::hash_arquivo(&audio).expect("hash");
        let hash_outro = mir_engine::hash::hash_arquivo(&outro).expect("hash outro");
        let mixdown = std::path::Path::new(&base).join("mixdown");
        let proprio = mixdown.join(&hash);
        let vizinho = mixdown.join(&hash_outro);
        std::fs::create_dir_all(&proprio).expect("dir próprio");
        std::fs::create_dir_all(&vizinho).expect("dir vizinho");
        std::fs::write(proprio.join("a.wav"), b"x").expect("a");
        std::fs::write(proprio.join("b.wav"), b"x").expect("b");
        std::fs::write(vizinho.join("guardar.wav"), b"x").expect("vizinho");
        // Layout antigo: arquivos soltos, de dono desconhecido.
        std::fs::write(mixdown.join("antigo.wav"), b"x").expect("antigo");
        std::fs::write(mixdown.join("meio.wav.part"), b"x").expect("part");
        std::fs::write(mixdown.join("nota.txt"), b"x").expect("nota");

        // Sem cache de stems (já excluído): ainda limpa o que sobrou de mixdown.
        assert!(!excluir_stems(base.clone(), caminho).expect("excluir"));
        assert!(!proprio.exists(), "mixdowns da gravação saem");
        assert!(!mixdown.join("antigo.wav").exists(), "solto antigo sai");
        assert!(
            !mixdown.join("meio.wav.part").exists(),
            "parcial antigo sai"
        );
        assert!(vizinho.join("guardar.wav").is_file(), "outra gravação fica");
        assert!(mixdown.join("nota.txt").is_file(), "só .wav/.wav.part saem");
    }

    #[test]
    fn excluir_stem_apaga_so_o_hash_indicado_e_limpa_mixdowns() {
        let scratch = Scratch::new("excluir-stem-hash");
        let base = scratch.base_dir();
        let proprio = std::path::Path::new(&base).join("stems").join("h1");
        let vizinho = std::path::Path::new(&base).join("stems").join("h2");
        let mixdown = std::path::Path::new(&base).join("mixdown");
        let mix_proprio = mixdown.join("h1");
        let mix_vizinho = mixdown.join("h2");
        for d in [&proprio, &vizinho, &mix_proprio, &mix_vizinho] {
            std::fs::create_dir_all(d).expect("dir");
        }
        std::fs::write(proprio.join("drums.wav"), b"x").expect("arquivo");
        std::fs::write(vizinho.join("guardar.wav"), b"y").expect("vizinho");
        std::fs::write(mix_proprio.join("a.wav"), b"x").expect("mix");
        std::fs::write(mix_vizinho.join("guardar.wav"), b"x").expect("mix vizinho");

        assert!(excluir_stem(base.clone(), "stems/h1".to_owned()).expect("excluir"));
        assert!(!proprio.exists(), "stems/h1 saiu");
        assert!(!mix_proprio.exists(), "mixdown/h1 saiu");
        assert!(vizinho.join("guardar.wav").is_file(), "stems/h2 fica");
        assert!(mix_vizinho.join("guardar.wav").is_file(), "mixdown/h2 fica");
        assert!(!excluir_stem(base.clone(), "stems/h1".to_owned()).expect("sem cache"));
        for invalido in [
            "../fora",
            "/absoluto/stems/h1",
            "stems/h1/extra",
            "audio/h1",
            "stems",
        ] {
            assert!(
                excluir_stem(base.clone(), invalido.to_owned()).is_err(),
                "deve recusar {invalido}"
            );
        }
        assert!(vizinho.join("guardar.wav").is_file(), "erro não apaga nada");
    }

    #[test]
    fn entradas_diferentes_ocupam_caches_diferentes() {
        let scratch = Scratch::new("stems-hash");
        let a = scratch.path().join("a.wav");
        let b = scratch.path().join("b.wav");
        wav_em(&a, 44_100);
        wav_em(&b, 22_050); // conteúdo diferente → hash diferente
        let ca = a.to_string_lossy().into_owned();
        let cb = b.to_string_lossy().into_owned();

        let sa = separar_com_separador(&scratch.base_dir(), &ca, |_, destino| {
            separar_falso(destino)
        })
        .expect("separar a");
        let sb = separar_com_separador(&scratch.base_dir(), &cb, |_, destino| {
            separar_falso(destino)
        })
        .expect("separar b");
        assert_ne!(sa.hash_entrada, sb.hash_entrada);
        assert_ne!(sa.diretorio, sb.diretorio, "cada entrada tem seu cache");
    }

    #[test]
    fn mede_a_aderencia_da_letra_do_usuario() {
        let a = medir_aderencia(
            "Santo, santo, santo\nÉ o Senhor".to_owned(),
            "Santo santo santo é o Senhor".to_owned(),
            "voz".to_owned(),
        )
        .expect("medir");
        assert!(a.cobertura > 0.9, "cobertura {}", a.cobertura);
        assert_eq!(a.fonte, "voz");
        assert!(a.palavras_letra > 0);
    }

    #[test]
    fn transcricao_vazia_recusa() {
        assert!(medir_aderencia("Santo".to_owned(), "   ".to_owned(), "voz".to_owned()).is_err());
    }

    #[test]
    fn o_conteudo_fora_da_letra_aparece() {
        // A gravação canta um improviso que a letra fornecida não lista.
        let a = medir_aderencia(
            "Santo".to_owned(),
            "Santo oh oh oh oh oh aleluia glória".to_owned(),
            "voz".to_owned(),
        )
        .expect("medir");
        assert!(a.fora_da_letra > 0);
    }

    #[test]
    fn garante_a_biblioteca_na_primeira_execucao() {
        let scratch = Scratch::new("biblioteca-nova");
        let base = scratch.base_dir();
        // Antes: a leitura reprova (é o achado da prova em dispositivo).
        assert!(listar_biblioteca(base.clone()).is_err());
        // Depois de garantir, a leitura devolve vazio (não erro).
        garantir_biblioteca(base.clone()).expect("garantir");
        assert!(listar_biblioteca(base.clone()).expect("listar").is_empty());
        // Idempotente: rodar de novo não apaga nada.
        garantir_biblioteca(base).expect("garantir de novo");
    }

    #[test]
    fn mede_a_afinacao_por_corda_pela_ponte() {
        let scratch = Scratch::new("afinacao");
        let audio = scratch.path().join("la.wav");
        wav_em(&audio, 44_100 * 2); // o helper gera um lá 440 Hz
        let r = medir_afinacao(audio.to_string_lossy().into_owned(), vec![440.0, 110.0])
            .expect("medir a afinação");
        // Alvo 440: mede dentro de ±5 cents.
        let la = r.cordas[0].cents.expect("deveria medir o lá");
        assert!(la.abs() <= 5.0, "440 Hz deu {la:+.2} cents");
        // Alvo A2 (110): não há energia na banda do lá 440 ⇒ abstenção.
        assert!(
            r.cordas[1].medido_hz.is_none(),
            "A2 não deveria medir um lá 440"
        );
    }

    #[test]
    fn o_envelope_do_audio_chega_pela_ponte() {
        let scratch = Scratch::new("onda");
        let audio = scratch.path().join("senoide.wav");
        wav_em(&audio, 44_100 * 2);
        let picos =
            picos_do_audio(audio.to_string_lossy().into_owned(), 64).expect("envelope da onda");
        assert_eq!(picos.len(), 64);
        // O helper gera uma senoide de 0,5 de amplitude: o pico acompanha.
        for pico in &picos {
            assert!((*pico - 0.5).abs() < 0.03, "pico fora do esperado: {pico}");
        }
        // Arquivo inexistente é erro legível — não um envelope zerado.
        let ausente = scratch.path().join("nao-existe.wav");
        let erro = picos_do_audio(ausente.to_string_lossy().into_owned(), 8)
            .expect_err("arquivo ausente devia falhar");
        assert!(erro.contains("não encontrado"), "{erro}");
    }

    #[test]
    fn mapeia_os_golpes_de_bateria_pela_ponte() {
        let scratch = Scratch::new("pecas");
        let audio = scratch.path().join("bateria.wav");
        std::fs::write(&audio, wav_de_bateria(44_100)).expect("gravar a bateria");
        let golpes = mapear_pecas(audio.to_string_lossy().into_owned()).expect("golpes");
        assert!(
            !golpes.is_empty(),
            "a bateria sintética devia render golpes"
        );
        // Cronológico, com energia viva, e toda peça é uma das que a grade
        // conhece — a ponte não inventa rótulo.
        let mut anterior = -1.0_f32;
        for golpe in &golpes {
            assert!(
                golpe.tempo_s >= anterior,
                "fora de ordem cronológica: {golpe:?}"
            );
            anterior = golpe.tempo_s;
            assert!(golpe.energia.is_finite() && golpe.energia > 0.0);
            assert!(
                ["kick", "snare", "hihat", "floor_tom", "rack_tom", "crash"]
                    .contains(&golpe.peca.as_str()),
                "peça desconhecida: {}",
                golpe.peca
            );
        }
        // Cada rajada de ruído (a "caixa" da fixture) vira um golpe perto do
        // próprio instante — nenhuma se perde no caminho da ponte.
        for rajada in [0.25_f32, 0.75, 1.25] {
            assert!(
                golpes.iter().any(|g| (g.tempo_s - rajada).abs() <= 0.15),
                "sem golpe perto de {rajada} s: {golpes:?}"
            );
        }
        // Os golpes graves: a fixture é um tom de bumbo, e a regra de bandas do
        // motor escolhe o membro da família — o teste fixa a **família**, não o
        // rótulo exato (a classificação tem o próprio conjunto rotulado).
        let graves = golpes
            .iter()
            .filter(|g| matches!(g.peca.as_str(), "kick" | "floor_tom" | "rack_tom"))
            .count();
        assert!(graves >= 3, "esperava os tons graves, achei {graves}");
        // Arquivo ausente: erro legível.
        let ausente = scratch.path().join("nao.wav");
        let erro = mapear_pecas(ausente.to_string_lossy().into_owned())
            .expect_err("arquivo ausente devia falhar");
        assert!(erro.contains("não encontrado"), "{erro}");
    }

    #[test]
    fn a_analise_salva_leva_e_traz_o_baixo() {
        let scratch = Scratch::new("baixo-salvo");
        let audio = scratch.path().join("musica.wav");
        wav_em(&audio, 44_100);
        let caminho = audio.to_string_lossy().into_owned();
        let mut resumo = analisar_audio(caminho.clone()).expect("analisar");
        // O que se prova aqui é o caminho de disco: o campo do baixo (novo em
        // F3.4) vai e volta inteiro, inclusive a cifra com barra.
        resumo.baixo = vec![BaixoTrecho {
            inicio_s: 0.0,
            fim_s: 1.0,
            midi: 40,
            nota: "E2".to_owned(),
            confianca: 0.9,
            cifra: Some("C/E".to_owned()),
        }];
        let hash = resumo.hash_entrada.clone();
        salvar_analise(scratch.base_dir(), caminho, resumo).expect("salvar");
        let lida = ler_analise(scratch.base_dir(), hash)
            .expect("ler")
            .expect("a análise devia existir");
        assert_eq!(lida.resumo.baixo.len(), 1);
        let trecho = &lida.resumo.baixo[0];
        assert_eq!(trecho.nota, "E2");
        assert_eq!(trecho.midi, 40);
        assert_eq!(trecho.cifra.as_deref(), Some("C/E"));
    }

    #[test]
    fn analise_antiga_sem_baixo_continua_legivel() {
        // Análises gravadas antes de F3.4 não têm o campo: `serde(default)` as
        // mantém válidas em vez de obrigar a reanalisar o acervo.
        let scratch = Scratch::new("baixo-antigo");
        let audio = scratch.path().join("musica.wav");
        wav_em(&audio, 44_100);
        let resumo = analisar_audio(audio.to_string_lossy().into_owned()).expect("analisar");
        let mut json = serde_json::to_value(&resumo).expect("serializar");
        json.as_object_mut()
            .expect("objeto")
            .remove("baixo")
            .expect("o campo baixo devia estar lá");
        let antigo: ResumoAnalise = serde_json::from_value(json).expect("análise antiga devia ler");
        assert!(antigo.baixo.is_empty());
    }

    #[test]
    fn desenha_o_dicionario_de_acordes_pela_ponte() {
        let abertura = vec![
            82.406_89, 110.0, 146.832_38, 195.997_72, 246.941_65, 329.627_56,
        ];
        let dicionario = dicionario_de_acordes(
            vec!["C".to_owned(), "Am".to_owned(), "C13#11".to_owned()],
            abertura.clone(),
        );
        assert_eq!(dicionario.len(), 3);
        // Dó maior: o desenho canônico, sem pestana e com 3 dedos.
        let c = &dicionario[0];
        assert_eq!(c.acorde, "C");
        assert_eq!(c.posicoes[0].casas, vec![-1, 3, 2, 0, 1, 0]);
        assert!(c.posicoes[0].pestana.is_none());
        assert_eq!(c.posicoes[0].dedos, 3);
        assert_eq!(c.posicoes[0].notas[0], "", "corda abafada não tem nota");
        // O grau acompanha a nota, na grafia do motor.
        let graus: Vec<&str> = c.notas.iter().map(|n| n.grau.as_str()).collect();
        assert_eq!(graus, vec!["1", "3", "5"]);
        // Sufixo fora da tabela: abstenção com motivo, sem posição inventada.
        assert!(dicionario[2].posicoes.is_empty());
        assert!(dicionario[2].motivo.is_some());
        // A afinação é a mesma do afinador: em Drop D o Ré muda de desenho.
        let mut drop_d = abertura;
        drop_d[0] = 73.416_19;
        let d = dicionario_de_acordes(vec!["D".to_owned()], drop_d);
        assert_eq!(d[0].posicoes[0].casas, vec![0, 0, 0, 2, 3, 2]);
    }

    #[test]
    fn gera_a_cifra_com_barras_a_partir_do_audio_e_da_letra() {
        let scratch = Scratch::new("cifra-grade");
        let audio = scratch.path().join("musica.wav");
        wav_em(&audio, 44_100 * 4); // ~4 s
        let cifra = cifra_com_grade(
            scratch.base_dir(),
            audio.to_string_lossy().into_owned(),
            "Santo santo\nSanto santo".to_owned(),
            "Teste".to_owned(),
            None,
            "bemois".to_owned(),
            Vec::new(),
        )
        .expect("gerar a cifra com grade");
        assert!(cifra.contains("{title: Teste}"), "{cifra}");
        assert!(cifra.contains("Santo santo"));
    }

    #[test]
    fn sem_letra_a_cifra_sai_por_compasso_com_os_acordes() {
        let scratch = Scratch::new("cifra-sem-letra");
        let audio = scratch.path().join("musica.wav");
        wav_em(&audio, 44_100 * 4);
        let cifra = cifra_com_grade(
            scratch.base_dir(),
            audio.to_string_lossy().into_owned(),
            String::new(),
            "Teste".to_owned(),
            Some("4/4".to_owned()),
            "bemois".to_owned(),
            Vec::new(),
        )
        .expect("gerar a cifra sem letra");
        let lida = ChordProParser::parse(&cifra).expect("reabre");
        assert!(
            lida.sections
                .iter()
                .flat_map(|secao| &secao.lines)
                .any(|linha| !linha.chords.is_empty()),
            "sem acorde nenhum: {cifra}"
        );
        assert_eq!(cifra.matches("{time: 4/4}").count(), 1, "{cifra}");
    }

    #[test]
    fn todo_compasso_do_seletor_vira_cifra_com_a_grade_e_o_time_certos() {
        // O seletor do app oferece estes seis; o motor só lê 3/4, 4/4 e 6/8 sozinho,
        // mas a escolha do músico passa por `forcar_compasso` para qualquer um.
        // Um click a 120 bpm dá ao motor andamento para montar a grade.
        let scratch = Scratch::new("compassos-do-seletor");
        let click = gerar_click(scratch.base_dir(), "base".to_owned(), 2.0, 4, 24.0)
            .expect("gerar o click");
        for nome in ["2/4", "3/4", "4/4", "5/4", "6/8", "12/8"] {
            let cifra = cifra_com_grade(
                scratch.base_dir(),
                click.clone(),
                "Santo santo\nSanto santo".to_owned(),
                "Teste".to_owned(),
                Some(nome.to_owned()),
                "bemois".to_owned(),
                Vec::new(),
            )
            .unwrap_or_else(|erro| panic!("{nome}: {erro}"));
            assert!(
                cifra.contains(&format!("{{time: {nome}}}")),
                "{nome} não chegou à cifra: {cifra}"
            );
            // O que sai tem de reabrir: a notação aceita o compasso que a tela ofereceu.
            ChordProParser::parse(&cifra)
                .unwrap_or_else(|erro| panic!("{nome} não reabre: {erro}"));
        }
    }

    fn energia_entre(amostras: &[f32], taxa: u32, de_s: f32, ate_s: f32) -> f32 {
        let ini = (de_s * taxa as f32) as usize;
        let fim = ((ate_s * taxa as f32) as usize).min(amostras.len());
        amostras[ini..fim].iter().map(|x| x * x).sum()
    }

    #[test]
    fn a_previa_do_compasso_traz_o_click_da_grade_que_a_cifra_teria() {
        // Música em silêncio: tudo o que soa na prévia é o click. A 120 bpm a barra de
        // 3/4 tem 1,5 s (tique a cada 0,5 s) e a de 6/8 tem 1,5 s (tique a cada 0,25 s).
        let scratch = Scratch::new("previa-compasso");
        let silencio = scratch.path().join("silencio.wav");
        let muda = mir_engine::wav::Audio {
            metadados: std::collections::HashMap::new(),
            amostras: vec![0.0; 44_100 * 8],
            taxa: 44_100,
            canais: 1,
        };
        mir_engine::wav::escrever(&muda, &silencio).expect("gravar o silêncio");
        let previa = |compasso: &str| -> Vec<f32> {
            let caminho = previa_de_compasso(
                scratch.base_dir(),
                format!("p-{}", compasso.replace('/', "-")),
                silencio.to_string_lossy().into_owned(),
                compasso.to_owned(),
                120.0,
                0.0,
                6.0,
            )
            .unwrap_or_else(|erro| panic!("{compasso}: {erro}"));
            let bytes = std::fs::read(&caminho).expect("ler a prévia");
            mir_engine::wav::ler_estereo(&bytes)
                .expect("decodificar")
                .0
                .amostras
        };
        let tres_quartos = previa("3/4");
        let seis_oitavos = previa("6/8");
        assert_eq!(tres_quartos.len(), seis_oitavos.len());
        assert!((tres_quartos.len() as f32 - 6.0 * 44_100.0).abs() < 2.0);
        // 0,25 s: cai um tique em 6/8 e nenhum em 3/4.
        let em_6_8 = energia_entre(&seis_oitavos, 44_100, 0.25, 0.30);
        let em_3_4 = energia_entre(&tres_quartos, 44_100, 0.25, 0.30);
        assert!(em_6_8 > 0.01, "6/8 devia ter tique em 0,25 s: {em_6_8}");
        assert!(em_3_4 < 1e-6, "3/4 não tem tique em 0,25 s: {em_3_4}");
        // 0,5 s: 3/4 tem o segundo tempo.
        assert!(energia_entre(&tres_quartos, 44_100, 0.5, 0.55) > 0.01);
        // 12/8 também: a mesma conta da grade forçada (12 tiques na barra de 3 s).
        let doze_oitavos = previa("12/8");
        assert!(energia_entre(&doze_oitavos, 44_100, 0.25, 0.30) > 0.01);
    }

    #[test]
    fn a_previa_comeca_no_tempo_1_e_recusa_o_que_nao_serve() {
        let scratch = Scratch::new("previa-limites");
        // Silêncio com uma rajada em 2,0 s: com `inicio_s = 2,0` ela abre a prévia.
        let mut amostras = vec![0.0f32; 44_100 * 5];
        for a in amostras.iter_mut().skip(44_100 * 2).take(2_000) {
            *a = 0.9;
        }
        let audio = mir_engine::wav::Audio {
            metadados: std::collections::HashMap::new(),
            amostras,
            taxa: 44_100,
            canais: 1,
        };
        let arquivo = scratch.path().join("rajada.wav");
        mir_engine::wav::escrever(&audio, &arquivo).expect("gravar");
        let caminho = arquivo.to_string_lossy().into_owned();
        let tocar = |id: &str, compasso: &str, inicio: f32| {
            previa_de_compasso(
                scratch.base_dir(),
                id.to_owned(),
                caminho.clone(),
                compasso.to_owned(),
                120.0,
                inicio,
                2.0,
            )
        };
        let lida = |p: String| {
            mir_engine::wav::ler_estereo(&std::fs::read(p).expect("ler"))
                .expect("decodificar")
                .0
                .amostras
        };
        let do_inicio = lida(tocar("a", "4/4", 2.0).expect("prévia"));
        let do_zero = lida(tocar("b", "4/4", 0.0).expect("prévia"));
        // Com início em 2,0 a rajada (≈0,63 de ganho) está nos primeiros milissegundos;
        // com início em 0 não está (só o tique).
        let rajada = |x: &[f32]| {
            x[1_000..1_500]
                .iter()
                .map(|v| v.abs())
                .fold(0.0f32, f32::max)
        };
        assert!(rajada(&do_inicio) > 0.5, "{}", rajada(&do_inicio));
        assert!(rajada(&do_zero) < 0.5, "{}", rajada(&do_zero));

        assert!(tocar("../fora", "4/4", 0.0).is_err(), "id fora da pasta");
        assert!(tocar("c", "quatro", 0.0).is_err(), "compasso inválido");
        assert!(tocar("c", "0/4", 0.0).is_err(), "numerador zero");
        assert!(tocar("c", "4/4", 99.0).is_err(), "início depois do fim");
        let sem_bpm = previa_de_compasso(
            scratch.base_dir(),
            "d".to_owned(),
            caminho,
            "4/4".to_owned(),
            0.0,
            0.0,
            2.0,
        );
        assert!(sem_bpm.is_err(), "sem andamento");
        let ausente = previa_de_compasso(
            scratch.base_dir(),
            "e".to_owned(),
            "/nao/existe.wav".to_owned(),
            "4/4".to_owned(),
            120.0,
            0.0,
            2.0,
        );
        assert!(ausente.is_err(), "arquivo ausente");
    }

    #[test]
    fn gera_a_trilha_de_click_no_compasso() {
        let scratch = Scratch::new("click");
        let caminho = gerar_click(scratch.base_dir(), "espelhos".to_owned(), 2.0, 4, 4.0)
            .expect("gerar o click");
        assert!(std::path::Path::new(&caminho).is_file());
        let bytes = std::fs::read(&caminho).expect("ler o click");
        assert!(bytes.len() > 44, "o WAV tem cabeçalho e amostras");
    }

    #[test]
    fn separar_stems_sem_os_pesos_falha_alto() {
        // Sem o ONNX no lugar, a separação REAL reprova — nunca devolve stems vazios.
        let scratch = Scratch::new("stems-sem-pesos");
        let audio = scratch.path().join("m.wav");
        wav_em(&audio, 44_100);
        let erro = separar_stems(scratch.base_dir(), audio.to_string_lossy().into_owned())
            .expect_err("sem pesos deve falhar");
        // O erro **diz onde** o arquivo devia estar: antes ele vinha do caminho
        // relativo ao diretório de trabalho, que no aparelho não existe.
        let esperado = scratch.path().join("modelos").join("htdemucs_6s.onnx");
        assert!(
            erro.contains(&esperado.to_string_lossy().into_owned()),
            "o erro deve citar {esperado:?}: {erro}"
        );
        assert!(erro.contains(HASH_MODELO_HTDEMUCS_6S), "{erro}");
    }

    #[test]
    fn separar_stems_com_pesos_de_outro_arquivo_falha_antes_de_separar() {
        // "O arquivo existe" não é "o arquivo é o modelo": um download truncado
        // passa pela existência e explodiria no meio da inferência. O sha256
        // reprova antes, e o erro nomeia os dois hashes.
        let scratch = Scratch::new("stems-pesos-errados");
        let audio = scratch.path().join("m.wav");
        wav_em(&audio, 44_100);
        let modelos = scratch.path().join("modelos");
        std::fs::create_dir_all(&modelos).expect("criar modelos");
        std::fs::write(modelos.join("htdemucs_6s.onnx"), b"nao e o modelo").expect("gravar");

        let erro = separar_stems(scratch.base_dir(), audio.to_string_lossy().into_owned())
            .expect_err("pesos errados devem falhar");
        assert!(erro.contains("não são os aprovados"), "{erro}");
        assert!(erro.contains(HASH_MODELO_HTDEMUCS_6S), "{erro}");
        // E nada de cache escrito pela metade.
        assert!(
            !scratch.path().join("stems").is_dir(),
            "não deve gravar cache quando os pesos são recusados"
        );
    }

    #[test]
    fn hash_do_arquivo_confere_o_valor_conhecido() {
        // O hash em blocos tem de dar o mesmo resultado do conteúdo inteiro.
        let scratch = Scratch::new("hash");
        let caminho = scratch.path().join("abc.bin");
        std::fs::write(&caminho, b"abc").expect("gravar");
        let hash = hash_do_arquivo(&caminho.to_string_lossy()).expect("hash");
        assert_eq!(
            hash,
            "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"
        );
    }

    #[test]
    fn pesos_do_manifest_concordam_com_as_constantes() {
        // O MANIFEST é o registro canônico; as constantes são o que o app usa.
        // Se um mudar sem o outro, isto reprova — é o teste de deriva da ADR-0027.
        let manifesto =
            std::path::Path::new(env!("CARGO_MANIFEST_DIR")).join("../../models/MANIFEST.toml");
        let texto = std::fs::read_to_string(&manifesto)
            .unwrap_or_else(|erro| panic!("ler {}: {erro}", manifesto.display()));
        assert!(
            texto.contains(mir_engine::stems_onnx::PESOS_SHA256),
            "o MANIFEST não tem o sha256 das constantes"
        );
        assert!(
            texto.contains(mir_engine::stems_onnx::PESOS_URL),
            "o MANIFEST não tem a URL das constantes"
        );
        assert!(
            texto.contains(&format!(
                "bytes           = {}",
                mir_engine::stems_onnx::PESOS_BYTES
            )),
            "o MANIFEST não tem o `bytes` das constantes"
        );
    }

    #[test]
    fn instalar_pesos_sem_arquivo_falha_alto() {
        let scratch = Scratch::new("instalar-sem-arquivo");
        let erro = instalar_pesos(scratch.base_dir(), "/nao/existe.onnx".to_owned())
            .expect_err("arquivo ausente deve falhar");
        assert!(erro.contains("não existe"), "{erro}");
    }

    #[test]
    fn instalar_pesos_com_hash_errado_nao_promove_nada() {
        // O caminho do download truncado: o arquivo existe, mas não é o modelo.
        // Nada é promovido e a origem fica onde estava (quem baixou decide).
        let scratch = Scratch::new("instalar-hash-errado");
        let origem = scratch.path().join("htdemucs.onnx.part");
        std::fs::write(&origem, b"download truncado").expect("gravar");
        let erro = instalar_pesos(scratch.base_dir(), origem.to_string_lossy().into_owned())
            .expect_err("hash errado deve falhar");
        assert!(erro.contains("não são os aprovados"), "{erro}");
        assert!(
            origem.is_file(),
            "a origem não é apagada quando o hash reprova"
        );
        assert!(
            !scratch
                .path()
                .join("modelos")
                .join("htdemucs_6s.onnx")
                .exists(),
            "nada pode ser promovido para o caminho canônico"
        );
    }

    #[test]
    fn promover_pesos_move_para_o_destino_e_apaga_a_origem() {
        // O mecanismo da promoção, provado com um arquivo pequeno: o gate de
        // hash já é provado acima; aqui o que se prova é copy + rename + limpeza.
        let scratch = Scratch::new("promover-pesos");
        let origem = scratch.path().join("baixado.part");
        std::fs::write(&origem, b"conteudo").expect("gravar");
        let destino = scratch.path().join("modelos").join("htdemucs_6s.onnx");
        promover_pesos(&origem, &destino).expect("promover");
        assert_eq!(std::fs::read(&destino).expect("ler"), b"conteudo");
        assert!(!origem.exists(), "a origem some depois de promovida");
        assert!(
            !destino.with_file_name("htdemucs_6s.onnx.novo").exists(),
            "o temporário não fica para trás"
        );
    }

    #[test]
    #[ignore = "usa os 136 MB de models/weights do disco; rode com --ignored quando o peso existir"]
    fn instala_o_peso_real_do_repositorio() {
        let peso = std::path::Path::new(env!("CARGO_MANIFEST_DIR"))
            .join("../../models/weights/htdemucs_6s/htdemucs_6s.onnx");
        if !peso.is_file() {
            eprintln!("sem o peso local em {} — nada a provar", peso.display());
            return;
        }
        let scratch = Scratch::new("peso-real");
        // A promoção **apaga a origem** (é o `.part` do download). Por isso a
        // origem é uma CÓPIA: um teste nunca pode consumir o insumo do
        // repositório — a primeira versão deste teste apagou os 136 MB locais.
        let origem = scratch.path().join("peso-do-repositorio.onnx");
        std::fs::copy(&peso, &origem).expect("copiar o peso para o scratch");
        let info = instalar_pesos(scratch.base_dir(), origem.to_string_lossy().into_owned())
            .expect("instalar o peso real");
        assert!(info.instalado, "depois de instalar, o estado é instalado");
        assert_eq!(info.bytes, mir_engine::stems_onnx::PESOS_BYTES);
        assert!(std::path::Path::new(&info.caminho).is_file());
        assert!(peso.is_file(), "o peso do repositório continua onde estava");
    }

    /// Monta um pacote de stems como o `mir` escreve: seis WAV + manifesto.
    /// Usa o hash real do áudio de teste, como o host faz.
    fn pacote_de_stems(scratch: &Scratch, audio: &std::path::Path) -> Vec<String> {
        let dir = scratch.path().join("pacote");
        std::fs::create_dir_all(&dir).expect("pacote");
        let mut arquivos = Vec::new();
        for nome in mir_engine::stems_onnx::STEMS {
            let caminho = dir.join(format!("{nome}.wav"));
            let a = mir_engine::wav::Audio {
                metadados: std::collections::HashMap::new(),
                amostras: vec![0.1f32; 64],
                taxa: 44_100,
                canais: 1,
            };
            mir_engine::wav::escrever(&a, &caminho).expect("stem");
            arquivos.push(caminho.to_string_lossy().into_owned());
        }
        let hash_audio = mir_engine::hash::hash_arquivo(audio).expect("hash do áudio de teste");
        let manifesto = serde_json::json!({
            "schema_version": 1,
            "revisao": mir_engine::stems_onnx::REVISAO_PIPELINE,
            "hash_entrada": hash_audio,
            "hash_modelo": HASH_MODELO_HTDEMUCS_6S,
            "separador": SEPARADOR,
        });
        let caminho = dir.join("manifest.json");
        std::fs::write(&caminho, manifesto.to_string()).expect("manifesto");
        arquivos.push(caminho.to_string_lossy().into_owned());
        arquivos
    }

    /// O render da presença é o caminho que vale nos três alvos (o `just_audio`
    /// não tem EQ no iOS), então ele é provado **pelo arquivo**: estéreo
    /// preservado, banda de presença para cima e grave intacto.
    #[test]
    fn presenca_grava_arquivo_ao_lado_com_a_banda_para_cima() {
        let scratch = Scratch::new("presenca");
        let entrada = scratch.path().join("teclado.wav");
        let taxa = 44_100u32;
        let n = taxa as usize / 2;
        let mut intercalado = Vec::with_capacity(n * 2);
        for i in 0..n {
            let t = i as f32 / taxa as f32;
            intercalado.push(0.3 * (2.0 * std::f32::consts::PI * 3_000.0 * t).sin());
            intercalado.push(0.3 * (2.0 * std::f32::consts::PI * 200.0 * t).sin());
        }
        let audio = mir_engine::wav::Audio {
            metadados: std::collections::HashMap::new(),
            amostras: intercalado,
            taxa,
            canais: 2,
        };
        mir_engine::wav::escrever(&audio, &entrada).expect("stem");

        let saida = scratch.path().join("teclado_presenca.wav");
        aplicar_presenca(
            entrada.to_string_lossy().into_owned(),
            saida.to_string_lossy().into_owned(),
            f64::from(mir_engine::presenca::PRESENCA_DB),
        )
        .expect("presença");

        assert!(saida.is_file(), "o arquivo de presença devia existir");
        let (_, estereo) = mir_engine::decode::abrir_estereo(&saida).expect("ler a presença");
        let intercalado = estereo.expect("o estéreo tem de sobreviver ao render");
        let rms = |canal: usize| -> f32 {
            let corpo: Vec<f32> = intercalado
                .iter()
                .skip(canal)
                .step_by(2)
                .skip(2_205)
                .copied()
                .collect();
            (corpo.iter().map(|v| v * v).sum::<f32>() / corpo.len() as f32).sqrt()
        };
        let referencia = 0.3 / std::f32::consts::SQRT_2;
        assert!(
            rms(0) > referencia * 1.3,
            "o esquerdo (3 kHz) devia subir: {:.3} × {referencia:.3}",
            rms(0)
        );
        assert!(
            (rms(1) - referencia).abs() < referencia * 0.15,
            "o direito (200 Hz) devia ficar: {:.3} × {referencia:.3}",
            rms(1)
        );
    }

    #[test]
    fn importa_um_pacote_de_stems_do_host() {
        let scratch = Scratch::new("importar-stems");
        let audio = scratch.path().join("m.wav");
        wav_em(&audio, 44_100);
        let pacote = pacote_de_stems(&scratch, &audio);

        let stems = importar_stems(
            scratch.base_dir(),
            audio.to_string_lossy().into_owned(),
            pacote,
        )
        .expect("importar");

        assert!(!stems.cacheado, "pacote importado não é cache próprio");
        assert_eq!(stems.hash_modelo, HASH_MODELO_HTDEMUCS_6S);
        for caminho in [
            &stems.voz,
            &stems.bateria,
            &stems.baixo,
            &stems.outros,
            &stems.guitarra,
            &stems.piano,
        ] {
            assert!(
                std::path::Path::new(caminho).is_file(),
                "stem ausente: {caminho}"
            );
        }
        // O cache passa a servir a separação local sem modelo.
        let servido =
            separar_com_separador(&scratch.base_dir(), &audio.to_string_lossy(), |_, _| {
                panic!("não devia separar: o pacote importado devia servir do cache")
            })
            .expect("cache do pacote");
        assert!(servido.cacheado);
    }

    #[test]
    fn importar_recusa_stems_de_outra_gravacao() {
        let scratch = Scratch::new("importar-outra");
        let audio = scratch.path().join("m.wav");
        wav_em(&audio, 44_100);
        let outro = scratch.path().join("outro.wav");
        // Taxa diferente => conteúdo diferente (mesma taxa geraria o mesmo WAV).
        wav_em(&outro, 48_000);
        // O pacote é feito a partir de OUTRO áudio: os hashes não batem.
        let pacote = pacote_de_stems(&scratch, &outro);

        let erro = importar_stems(
            scratch.base_dir(),
            audio.to_string_lossy().into_owned(),
            pacote,
        )
        .expect_err("stem de outra gravação deve ser recusado");
        assert!(erro.contains("outra gravação"), "{erro}");
    }

    #[test]
    fn importar_recusa_pacote_de_revisao_antiga() {
        let scratch = Scratch::new("importar-antigo");
        let audio = scratch.path().join("m.wav");
        wav_em(&audio, 44_100);
        let pacote = pacote_de_stems(&scratch, &audio);
        let manifest = pacote
            .iter()
            .find(|a| a.ends_with("manifest.json"))
            .expect("manifesto")
            .clone();
        let mut valor: serde_json::Value =
            serde_json::from_str(&std::fs::read_to_string(&manifest).expect("ler")).expect("json");
        valor
            .as_object_mut()
            .expect("obj")
            .insert("revisao".to_owned(), serde_json::json!(2));
        std::fs::write(&manifest, valor.to_string()).expect("gravar");
        let erro = importar_stems(
            scratch.base_dir(),
            audio.to_string_lossy().into_owned(),
            pacote,
        )
        .expect_err("pacote sem revisão atual deve ser recusado");
        assert!(erro.contains("revisão antiga"), "{erro}");
    }

    #[test]
    fn importar_recusa_pacote_incompleto() {
        let scratch = Scratch::new("importar-incompleto");
        let audio = scratch.path().join("m.wav");
        wav_em(&audio, 44_100);
        let mut pacote = pacote_de_stems(&scratch, &audio);
        pacote.retain(|a| !a.ends_with("piano.wav"));

        let erro = importar_stems(
            scratch.base_dir(),
            audio.to_string_lossy().into_owned(),
            pacote,
        )
        .expect_err("pacote sem um stem deve ser recusado");
        assert!(erro.contains("piano.wav"), "{erro}");
    }

    #[test]
    fn links_da_obra_le_os_audio_do_metadado() {
        let scratch = Scratch::new("links-da-obra");
        biblioteca(scratch.path());
        let fonte = "{title: Santo}\n{audio_youtube: https://youtu.be/x}\n{audio_spotify: https://open.spotify.com/track/y}\n{audio_gravacao: /tmp/a.wav}\n[C]texto\n";
        let song = ChordProParser::parse(fonte).expect("fixture");
        let bundle = SongBundle::new(SongId::new("santo").expect("id"), song).expect("bundle");
        notation_bundle::bundle_store::save_bundle(&scratch.path().join("santo"), &bundle, None)
            .expect("salvar");

        let links = links_da_obra(scratch.base_dir(), "santo".to_owned()).expect("links");
        assert_eq!(links.youtube.as_deref(), Some("https://youtu.be/x"));
        assert_eq!(
            links.spotify.as_deref(),
            Some("https://open.spotify.com/track/y")
        );
        assert_eq!(links.gravacao.as_deref(), Some("/tmp/a.wav"));
        assert_eq!(links.deezer, None, "ausente não vira string vazia");

        assert!(links_da_obra(scratch.base_dir(), "../fora".to_owned()).is_err());
    }

    #[test]
    fn agenda_ics_exporta_o_vcalendar_do_nucleo() {
        let scratch = Scratch::new("agenda-ics-ponte");
        biblioteca(scratch.path());
        let ics = agenda_ics(scratch.base_dir()).expect("ics");
        assert!(ics.contains("BEGIN:VCALENDAR"), "{ics}");
        assert!(ics.contains("END:VCALENDAR"), "{ics}");
        assert!(ics.contains("PRODID:-//Kentron"), "{ics}");
    }

    // ── ADR-0040, fatia 2: toda cifra gravada é uma revisão ─────────────────
    //
    // O que se prova é o caminho `escritor da ponte → núcleo → disco`: o texto que
    // o músico tinha **não some** ao gravar outro, a origem fica registrada, a
    // gerada não troca o trabalho dele e os `id`s não escapam da biblioteca.

    use crate::revisoes::{
        EfeitoDaGravacao, HistoricoDaCifra, RevisaoDaCifra, apagar_revisao_da_cifra,
        fixar_revisao_da_cifra, ler_revisao_da_cifra, listar_revisoes_da_cifra,
        usar_revisao_da_cifra,
    };

    const CIFRA_A: &str = "{title: Santo}\n{key: C}\n\n[Verse]\n[C]Santo, [G]santo\n";
    const CIFRA_B: &str = "{title: Santo}\n{key: C}\n\n[Verse]\n[C]Santo, [F]santo\n";
    const CIFRA_C: &str = "{title: Santo}\n{key: C}\n\n[Verse]\n[Am]Santo, [G]santo\n";
    const CIFRA_D: &str = "{title: Santo}\n{key: D}\n\n[Verse]\n[D]Santo, [A]santo\n";

    fn canonica(cifra: &str) -> String {
        notation_bundle::chordpro::write(&ChordProParser::parse(cifra).expect("cifra de fixture"))
    }

    fn rev_de(cifra: &str) -> String {
        notation_bundle::revisao::hash_do_texto(&canonica(cifra))
    }

    fn historico_de(base: &str, id: &str) -> HistoricoDaCifra {
        listar_revisoes_da_cifra(base.to_owned(), id.to_owned()).expect("listar as revisões")
    }

    fn revisao<'a>(historico: &'a HistoricoDaCifra, cifra: &str) -> &'a RevisaoDaCifra {
        let rev = rev_de(cifra);
        historico
            .revisoes
            .iter()
            .find(|r| r.rev == rev)
            .unwrap_or_else(|| panic!("a revisão {rev} não está no histórico"))
    }

    fn grava(base: &str, id: &str, cifra: &str, origem: Option<OrigemDaCifra>) -> ResultadoDaCifra {
        salvar_na_biblioteca(base.to_owned(), id.to_owned(), cifra.to_owned(), origem)
            .expect("salvar a cifra")
    }

    fn texto_da_obra(base: &str, id: &str) -> String {
        carregar_da_biblioteca(base.to_owned(), id.to_owned()).expect("carregar a cifra")
    }

    #[test]
    fn a_primeira_cifra_de_uma_obra_nova_abre_o_historico_com_a_origem_certa() {
        let scratch = Scratch::new("rev-primeira");
        let base = scratch.base_dir();

        let r = grava(&base, "santo", CIFRA_A, Some(OrigemDaCifra::Arquivo));

        assert_eq!(r.efeito, EfeitoDaGravacao::Criada);
        assert!(r.em_uso, "a primeira cifra é a em uso");
        assert!(!r.tinha_cifra);
        assert_eq!(r.rev_anterior, None, "não há o que desfazer");
        let historico = historico_de(&base, "santo");
        assert_eq!(historico.revisoes.len(), 1, "sem uma anterior inventada");
        let primeira = revisao(&historico, CIFRA_A);
        assert_eq!(primeira.origem, OrigemDaCifra::Arquivo);
        assert_eq!(primeira.pai, None);
        assert!(primeira.em_uso);
        assert!(primeira.em.is_some(), "a hora da gravação fica registrada");
        assert_eq!(texto_da_obra(&base, "santo"), canonica(CIFRA_A));
    }

    #[test]
    fn sem_dizer_a_origem_a_cifra_colada_e_registrada_como_colada() {
        let scratch = Scratch::new("rev-colada");
        let base = scratch.base_dir();

        grava(&base, "santo", CIFRA_A, None);

        let historico = historico_de(&base, "santo");
        assert_eq!(revisao(&historico, CIFRA_A).origem, OrigemDaCifra::Colada);
    }

    #[test]
    fn gravar_outra_cifra_guarda_a_que_estava_e_oferece_o_desfazer() {
        let scratch = Scratch::new("rev-desfazer");
        let base = scratch.base_dir();
        grava(&base, "santo", CIFRA_A, None);

        let r = grava(&base, "santo", CIFRA_B, None);

        assert_eq!(r.efeito, EfeitoDaGravacao::Criada);
        assert!(r.em_uso && r.tinha_cifra);
        assert_eq!(
            r.rev_anterior,
            Some(rev_de(CIFRA_A)),
            "o destino do desfazer"
        );
        assert_eq!(texto_da_obra(&base, "santo"), canonica(CIFRA_B));
        let historico = historico_de(&base, "santo");
        assert_eq!(
            historico.revisoes.len(),
            2,
            "a que estava em uso não se perdeu"
        );
        assert_eq!(revisao(&historico, CIFRA_B).pai, Some(rev_de(CIFRA_A)));

        // O desfazer é mover o ponteiro: nada se apaga.
        let depois = usar_revisao_da_cifra(base.clone(), "santo".to_owned(), rev_de(CIFRA_A))
            .expect("voltar");
        assert_eq!(depois.em_uso, Some(rev_de(CIFRA_A)));
        assert_eq!(depois.revisoes.len(), 2);
        assert_eq!(texto_da_obra(&base, "santo"), canonica(CIFRA_A));
    }

    #[test]
    fn gravar_o_mesmo_texto_de_novo_nao_cria_revisao_nem_pede_desfazer() {
        let scratch = Scratch::new("rev-repetida");
        let base = scratch.base_dir();
        grava(&base, "santo", CIFRA_A, None);
        grava(&base, "santo", CIFRA_B, None);

        let r = grava(&base, "santo", CIFRA_B, None);

        assert_eq!(r.efeito, EfeitoDaGravacao::Repetida);
        assert!(r.em_uso);
        assert_eq!(r.rev_anterior, None, "a em uso não mudou");
        assert_eq!(historico_de(&base, "santo").revisoes.len(), 2);
    }

    #[test]
    fn colar_uma_cifra_antiga_que_ja_estava_no_historico_so_volta_a_ela() {
        let scratch = Scratch::new("rev-volta-colando");
        let base = scratch.base_dir();
        grava(&base, "santo", CIFRA_A, None);
        grava(&base, "santo", CIFRA_B, None);

        let r = grava(&base, "santo", CIFRA_A, None);

        assert_eq!(
            r.efeito,
            EfeitoDaGravacao::Repetida,
            "o texto já era uma revisão"
        );
        assert!(r.em_uso, "e voltou a ser a em uso");
        assert_eq!(r.rev_anterior, Some(rev_de(CIFRA_B)));
        assert_eq!(historico_de(&base, "santo").revisoes.len(), 2);
        assert_eq!(texto_da_obra(&base, "santo"), canonica(CIFRA_A));
    }

    #[test]
    fn obra_que_ja_existia_sem_historico_guarda_a_cifra_antiga_como_anterior() {
        let scratch = Scratch::new("rev-obra-antiga");
        let base = scratch.base_dir();
        let song = ChordProParser::parse(CIFRA_A).expect("cifra");
        let antiga = SongBundle::new(SongId::new("santo").expect("id"), song).expect("obra");
        notation_bundle::bundle_store::save_bundle(&scratch.path().join("santo"), &antiga, None)
            .expect("gravar a obra de antes do histórico");

        let r = grava(&base, "santo", CIFRA_B, Some(OrigemDaCifra::Colada));

        assert!(r.tinha_cifra);
        assert_eq!(
            r.rev_anterior,
            Some(rev_de(CIFRA_A)),
            "o desfazer volta à cifra de antes"
        );
        let historico = historico_de(&base, "santo");
        assert_eq!(historico.revisoes.len(), 2);
        assert_eq!(revisao(&historico, CIFRA_A).origem, OrigemDaCifra::Anterior);
        assert_eq!(revisao(&historico, CIFRA_B).origem, OrigemDaCifra::Colada);
    }

    #[test]
    fn a_origem_anterior_nao_se_declara_e_nada_e_gravado() {
        let scratch = Scratch::new("rev-origem-anterior");
        let base = scratch.base_dir();

        let erro = salvar_na_biblioteca(
            base.clone(),
            "santo".to_owned(),
            CIFRA_A.to_owned(),
            Some(OrigemDaCifra::Anterior),
        )
        .expect_err("a origem `anterior` é só do núcleo");

        assert!(erro.contains("anterior"), "{erro}");
        assert!(
            !scratch.path().join("santo").exists(),
            "a recusa não deixa obra para trás"
        );
    }

    #[test]
    fn cifra_invalida_nao_cria_obra_nem_revisao() {
        let scratch = Scratch::new("rev-invalida");
        let base = scratch.base_dir();

        let erro = salvar_na_biblioteca(
            base.clone(),
            "santo".to_owned(),
            "{sem titulo}\n[C]x\n".to_owned(),
            None,
        )
        .expect_err("sem título não é obra");

        assert!(!erro.is_empty());
        assert!(!scratch.path().join("santo").exists());
    }

    #[test]
    fn a_cifra_gerada_so_assume_onde_nao_ha_trabalho_do_musico() {
        let scratch = Scratch::new("rev-gerada");
        let base = scratch.base_dir();
        let audio = audio_de_mentira(&scratch, "lugar.wav", b"gravacao");
        let salvo =
            salvar_gravacao_na_biblioteca(base.clone(), audio, "Santo".to_owned(), None, None)
                .expect("importar a gravação");
        let id = salvo.id.clone();

        // Obra sem cifra: a gerada é a primeira revisão e a em uso.
        let r = salvar_cifra_da_analise(base.clone(), id.clone(), resumo_com_acordes())
            .expect("gerar a cifra");
        assert_eq!(r.efeito, EfeitoDaGravacao::Criada);
        assert!(r.em_uso && !r.tinha_cifra);
        let historico = historico_de(&base, &id);
        assert_eq!(historico.revisoes.len(), 1);
        assert_eq!(historico.revisoes[0].origem, OrigemDaCifra::Gerada);
        let da_analise = historico.revisoes[0].rev.clone();

        // Regerar com outro ajuste troca a gerada (ainda não há trabalho humano).
        let regerada = salvar_cifra_texto(
            base.clone(),
            id.clone(),
            CIFRA_B.replace("Santo", &salvo.title),
            Some(OrigemDaCifra::Gerada),
        )
        .expect("regerar com a letra");
        assert!(regerada.em_uso, "gerada sobre gerada vira a em uso");
        assert_eq!(regerada.rev_anterior, Some(da_analise));

        // O músico corrige: a cifra dele passa a ser a em uso.
        let dele = salvar_cifra_texto(
            base.clone(),
            id.clone(),
            CIFRA_C.replace("Santo", &salvo.title),
            None,
        )
        .expect("o músico digita");
        assert!(dele.em_uso);
        let em_uso_dele = dele.rev.clone().expect("a revisão do músico");

        // A gerada de novo **não troca** o trabalho dele: fica ao lado.
        let de_novo = salvar_cifra_da_analise(base.clone(), id.clone(), resumo_com_acordes())
            .expect("gerar de novo");
        assert!(de_novo.tinha_cifra);
        assert!(!de_novo.em_uso, "a gerada ficou guardada ao lado");
        assert_eq!(de_novo.rev_anterior, None, "o que estava em uso não mudou");
        let historico = historico_de(&base, &id);
        assert_eq!(historico.em_uso, Some(em_uso_dele.clone()));
        let guardada = historico
            .revisoes
            .iter()
            .find(|r| Some(&r.rev) == de_novo.rev.as_ref())
            .expect("a gerada está no histórico");
        assert_eq!(guardada.origem, OrigemDaCifra::Gerada);
        assert!(!guardada.em_uso);
        assert_eq!(
            texto_da_obra(&base, &id),
            canonica(&CIFRA_C.replace("Santo", &salvo.title)),
            "a cifra da obra segue sendo a do músico"
        );
    }

    #[test]
    fn o_musicxml_entra_como_revisao_de_origem_musicxml_e_a_partitura_fica() {
        let scratch = Scratch::new("rev-musicxml");
        let base = scratch.base_dir();

        let r = salvar_musicxml_na_biblioteca(
            base.clone(),
            "santo".to_owned(),
            MUSICXML_SANTO.to_owned(),
        )
        .expect("importar o MusicXML");

        assert_eq!(r.efeito, EfeitoDaGravacao::Criada);
        let historico = historico_de(&base, "santo");
        assert_eq!(historico.revisoes.len(), 1);
        assert_eq!(historico.revisoes[0].origem, OrigemDaCifra::Musicxml);
        assert!(scratch.path().join("santo/score.musicxml").is_file());

        // Colar uma cifra depois não leva a partitura nem o que o MusicXML trouxe.
        let colada = grava(&base, "santo", CIFRA_A, None);
        assert!(colada.tinha_cifra);
        assert_eq!(historico_de(&base, "santo").revisoes.len(), 2);
        assert!(scratch.path().join("santo/score.musicxml").is_file());
    }

    #[test]
    fn voltar_a_uma_revisao_atualiza_tambem_o_indice_da_biblioteca() {
        let scratch = Scratch::new("rev-indice");
        let base = scratch.base_dir();
        grava(&base, "santo", CIFRA_A, None);
        grava(&base, "santo", CIFRA_D, None);
        assert_eq!(
            listar_biblioteca(base.clone()).expect("listar")[0]
                .key
                .as_deref(),
            Some("D")
        );

        usar_revisao_da_cifra(base.clone(), "santo".to_owned(), rev_de(CIFRA_A)).expect("voltar");

        let obras = listar_biblioteca(base.clone()).expect("listar");
        assert_eq!(obras.len(), 1);
        assert_eq!(
            obras[0].key.as_deref(),
            Some("C"),
            "o índice acompanhou a volta"
        );
    }

    #[test]
    fn fixar_apagar_e_ler_uma_revisao_respeitam_a_em_uso_e_a_fixa() {
        let scratch = Scratch::new("rev-manutencao");
        let base = scratch.base_dir();
        for cifra in [CIFRA_A, CIFRA_B, CIFRA_C] {
            grava(&base, "santo", cifra, None);
        }
        let id = || "santo".to_owned();
        let arquivo = |cifra: &str| {
            scratch
                .path()
                .join("santo/revisoes")
                .join(format!("{}.cho", rev_de(cifra)))
        };

        // Ler devolve o texto canônico de qualquer revisão.
        assert_eq!(
            ler_revisao_da_cifra(base.clone(), id(), rev_de(CIFRA_B)).expect("ler"),
            canonica(CIFRA_B)
        );

        // A fixa não sai; solta, sai — junto com o arquivo dela.
        let fixada =
            fixar_revisao_da_cifra(base.clone(), id(), rev_de(CIFRA_A), true).expect("fixar");
        assert!(revisao(&fixada, CIFRA_A).fixa);
        let erro = apagar_revisao_da_cifra(base.clone(), id(), rev_de(CIFRA_A))
            .expect_err("a fixa não se apaga");
        assert!(erro.contains("revision"), "{erro}");
        assert!(arquivo(CIFRA_A).is_file());
        fixar_revisao_da_cifra(base.clone(), id(), rev_de(CIFRA_A), false).expect("soltar");
        let depois = apagar_revisao_da_cifra(base.clone(), id(), rev_de(CIFRA_A)).expect("apagar");
        assert_eq!(depois.revisoes.len(), 2);
        assert!(
            !arquivo(CIFRA_A).exists(),
            "o arquivo da revisão saiu do disco"
        );
        ler_revisao_da_cifra(base.clone(), id(), rev_de(CIFRA_A)).expect_err("já não existe");

        // A em uso não sai: a obra nunca fica sem a cifra que usa.
        apagar_revisao_da_cifra(base.clone(), id(), rev_de(CIFRA_C)).expect_err("a em uso fica");
        assert!(arquivo(CIFRA_C).is_file());
        assert_eq!(texto_da_obra(&base, "santo"), canonica(CIFRA_C));
    }

    #[test]
    fn remover_a_obra_leva_o_historico_junto() {
        let scratch = Scratch::new("rev-remover");
        let base = scratch.base_dir();
        grava(&base, "santo", CIFRA_A, None);
        grava(&base, "santo", CIFRA_B, None);
        assert!(scratch.path().join("santo/revisoes").is_dir());

        remover_da_biblioteca(base.clone(), "santo".to_owned(), None).expect("remover");
        apagar_removida(base.clone(), "santo".to_owned()).expect("apagar");

        assert_eq!(
            arquivos_em(scratch.path()),
            ["library.json"],
            "nenhum texto de revisão fica para trás"
        );
        assert!(listar_biblioteca(base).expect("listar").is_empty());
    }

    // ── Remover com volta (E-016 F0.7) ───────────────────────────────────────

    /// `.removidas` é apagada na abertura do app. Uma obra com esse id sumiria do disco
    /// e ficaria no índice, e a biblioteca inteira deixaria de abrir.
    #[test]
    fn nenhuma_obra_pode_ter_o_nome_da_pasta_das_removidas() {
        let scratch = Scratch::new("id-das-removidas");
        let base = scratch.base_dir();
        garantir_biblioteca(base.clone()).expect("abrir");
        for id in [".removidas", ".Removidas", " .removidas ", ".removidas."] {
            salvar_na_biblioteca(
                base.clone(),
                id.to_owned(),
                "{title: X}\n[C]Oi".to_owned(),
                None,
            )
            .expect_err(id);
        }
        garantir_biblioteca(base.clone()).expect("abrir de novo");
        assert!(listar_biblioteca(base).expect("listar").is_empty());
    }

    /// Os arquivos de uma pasta, em qualquer nível, pelo caminho relativo a ela.
    fn arquivos_em(raiz: &Path) -> Vec<String> {
        fn andar(raiz: &Path, dir: &Path, saida: &mut Vec<String>) {
            for entrada in std::fs::read_dir(dir).expect("ler o diretório") {
                let caminho = entrada.expect("entrada").path();
                if caminho.is_dir() {
                    andar(raiz, &caminho, saida);
                } else {
                    let relativo = caminho.strip_prefix(raiz).expect("dentro da raiz");
                    saida.push(relativo.to_string_lossy().replace('\\', "/"));
                }
            }
        }
        let mut saida = Vec::new();
        andar(raiz, raiz, &mut saida);
        saida.sort();
        saida
    }

    /// Tudo o que há na biblioteca, byte a byte.
    fn retrato(raiz: &Path) -> Vec<(String, Vec<u8>)> {
        arquivos_em(raiz)
            .into_iter()
            .map(|nome| {
                let bytes = std::fs::read(raiz.join(&nome)).expect("ler o arquivo");
                (nome, bytes)
            })
            .collect()
    }

    /// Uma obra com cifra, histórico, anotação e gravação, e outra ao lado.
    fn biblioteca_com_obra_completa(scratch: &Scratch) -> String {
        let base = scratch.base_dir();
        let audio = scratch.path().join("santo.wav");
        wav_em(&audio, 4_410);
        grava(&base, "outra", CIFRA_D, None);
        grava(&base, "santo", CIFRA_A, None);
        grava(&base, "santo", CIFRA_B, None);
        crate::anotacao::salvar_anotacao_da_obra(
            base.clone(),
            "santo".to_owned(),
            "entrar só no refrão".to_owned(),
        )
        .expect("anotar");
        anexar_gravacao(
            base.clone(),
            "santo".to_owned(),
            audio.to_string_lossy().into_owned(),
            Some("ensaio".to_owned()),
        )
        .expect("anexar");
        base
    }

    #[test]
    fn undoing_a_removal_brings_back_every_byte_of_the_song() {
        let scratch = Scratch::new("remover-desfazer");
        let base = biblioteca_com_obra_completa(&scratch);
        let antes = retrato(scratch.path());
        let ids = |base: &str| -> Vec<String> {
            listar_biblioteca(base.to_owned())
                .expect("a biblioteca abre")
                .into_iter()
                .map(|obra| obra.id)
                .collect()
        };

        remover_da_biblioteca(base.clone(), "santo".to_owned(), None).expect("remover");
        assert_eq!(ids(&base), ["outra"], "sai da lista na hora");
        assert!(!scratch.path().join("santo").exists());
        assert!(
            crate::backup::selecionar(scratch.path())
                .expect("catálogo")
                .iter()
                .all(|item| !item.caminho_relativo.contains("santo")),
            "a obra removida não entra no backup"
        );

        desfazer_remocao(base.clone(), "santo".to_owned()).expect("desfazer");
        assert_eq!(ids(&base), ["outra", "santo"]);
        assert_eq!(
            retrato(scratch.path()),
            antes,
            "cifra, histórico, anotação e gravação voltam iguais"
        );
        // Apagar depois de desfazer não leva a obra que voltou.
        apagar_removida(base.clone(), "santo".to_owned()).expect("nada a apagar");
        assert_eq!(ids(&base), ["outra", "santo"]);
    }

    #[test]
    fn a_removed_song_is_only_erased_when_the_undo_ends() {
        let scratch = Scratch::new("remover-apagar");
        let base = biblioteca_com_obra_completa(&scratch);
        let da_obra = |scratch: &Scratch| {
            arquivos_em(scratch.path())
                .iter()
                .any(|nome| nome.contains("santo/"))
        };

        remover_da_biblioteca(base.clone(), "santo".to_owned(), None).expect("remover");
        assert!(da_obra(&scratch), "a pasta espera o fim do aviso");
        apagar_removida(base.clone(), "santo".to_owned()).expect("apagar");
        assert!(!da_obra(&scratch), "não fica nada da obra");
        desfazer_remocao(base.clone(), "santo".to_owned()).expect_err("já não há volta");

        // O app fechou com o aviso na tela: a sobra sai na abertura seguinte.
        remover_da_biblioteca(base.clone(), "outra".to_owned(), None).expect("remover");
        garantir_biblioteca(base.clone()).expect("abrir o app");
        assert_eq!(arquivos_em(scratch.path()), ["library.json", "santo.wav"]);
        assert!(listar_biblioteca(base).expect("listar").is_empty());
    }

    #[test]
    fn undo_never_overwrites_a_song_that_took_the_place() {
        let scratch = Scratch::new("remover-ocupada");
        let base = scratch.base_dir();
        grava(&base, "santo", CIFRA_A, None);
        remover_da_biblioteca(base.clone(), "santo".to_owned(), None).expect("remover");
        grava(&base, "santo", CIFRA_C, None);

        let erro = desfazer_remocao(base.clone(), "santo".to_owned()).expect_err("ocupado");
        assert!(erro.contains("já existe outra obra"), "{erro}");
        assert_eq!(texto_da_obra(&base, "santo"), canonica(CIFRA_C));
        assert!(scratch.path().join(".removidas/santo/song.cho").is_file());
    }

    #[test]
    fn only_a_song_can_be_removed_and_a_refusal_changes_nothing() {
        let scratch = Scratch::new("remover-recusas");
        let base = biblioteca_com_obra_completa(&scratch);
        std::fs::create_dir_all(scratch.path().join("setlists")).expect("criar");
        std::fs::write(scratch.path().join("setlists/nota.txt"), "fica").expect("gravar");
        let antes = retrato(scratch.path());

        // Nome de pasta da biblioteca não é obra.
        let erro = remover_da_biblioteca(base.clone(), "setlists".to_owned(), None)
            .expect_err("não é obra");
        assert!(erro.contains("obra não encontrada"), "{erro}");
        for id in ["../fora", "..", "a/b", ""] {
            remover_da_biblioteca(base.clone(), id.to_owned(), None).expect_err(id);
            desfazer_remocao(base.clone(), id.to_owned()).expect_err(id);
            apagar_removida(base.clone(), id.to_owned()).expect_err(id);
        }
        assert_eq!(retrato(scratch.path()), antes);

        // Um arquivo no lugar da pasta das removidas: a obra não sai pela metade.
        std::fs::write(scratch.path().join(".removidas"), "ocupado").expect("gravar");
        remover_da_biblioteca(base.clone(), "santo".to_owned(), None)
            .expect_err("sem para onde ir");
        std::fs::remove_file(scratch.path().join(".removidas")).expect("limpar");
        assert_eq!(retrato(scratch.path()), antes);
    }

    /// Por que o índice é gravado antes de a pasta sair: o corte no meio de cada
    /// ordem, montado à mão.
    #[test]
    fn an_index_that_names_a_missing_song_does_not_open() {
        let scratch = Scratch::new("remover-corte");
        let base = biblioteca_com_obra_completa(&scratch);
        let indice = |ids: &[&str]| {
            notation_bundle::bundle_store::write_library_ids(
                scratch.path(),
                ids.iter().map(|id| SongId::new(*id).expect("id")),
            )
            .expect("gravar o índice");
        };
        // Índice gravado, pasta ainda no lugar: a biblioteca abre.
        indice(&["outra"]);
        assert_eq!(listar_biblioteca(base.clone()).expect("abre").len(), 1);
        // Pasta fora, índice ainda com a obra: nenhuma música aparece.
        indice(&["outra", "santo"]);
        std::fs::rename(scratch.path().join("santo"), scratch.path().join("fora")).expect("mover");
        listar_biblioteca(base).expect_err("o índice cita obra ausente");
    }

    #[cfg(unix)]
    #[test]
    fn an_index_that_cannot_be_written_keeps_the_song_in_place() {
        use std::os::unix::fs::PermissionsExt;
        let scratch = Scratch::new("remover-indice-travado");
        let base = biblioteca_com_obra_completa(&scratch);
        let antes = retrato(scratch.path());
        let indice = scratch.path().join("library.json");
        let com = |modo| std::fs::Permissions::from_mode(modo);
        std::fs::set_permissions(&indice, com(0o444)).expect("travar");
        // Quem roda como root ignora a permissão, e não há o que provar.
        if std::fs::OpenOptions::new()
            .append(true)
            .open(&indice)
            .is_ok()
        {
            return;
        }

        remover_da_biblioteca(base.clone(), "santo".to_owned(), None).expect_err("índice travado");
        std::fs::set_permissions(&indice, com(0o644)).expect("destravar");
        assert_eq!(retrato(scratch.path()), antes);
        assert_eq!(listar_biblioteca(base).expect("a biblioteca abre").len(), 2);
    }

    #[cfg(unix)]
    #[test]
    fn a_song_that_cannot_leave_stays_in_the_library() {
        use std::os::unix::fs::PermissionsExt;
        let scratch = Scratch::new("remover-sem-permissao");
        let base = biblioteca_com_obra_completa(&scratch);
        let antes = retrato(scratch.path());
        let removidas = scratch.path().join(".removidas");
        std::fs::create_dir_all(&removidas).expect("criar");
        let com = |modo| std::fs::Permissions::from_mode(modo);
        std::fs::set_permissions(&removidas, com(0o555)).expect("travar");
        // Quem roda como root ignora a permissão, e não há o que provar.
        if std::fs::write(removidas.join("sonda"), "").is_ok() {
            return;
        }

        remover_da_biblioteca(base.clone(), "santo".to_owned(), None).expect_err("a pasta não sai");
        std::fs::set_permissions(&removidas, com(0o755)).expect("destravar");
        assert_eq!(retrato(scratch.path()), antes);
        listar_biblioteca(base).expect("a biblioteca abre");
    }

    #[test]
    fn revisao_desconhecida_ou_obra_inexistente_sao_erros_e_nao_mudam_nada() {
        let scratch = Scratch::new("rev-desconhecida");
        let base = scratch.base_dir();
        grava(&base, "santo", CIFRA_A, None);
        let zeros = "0".repeat(64);
        let id = || "santo".to_owned();

        usar_revisao_da_cifra(base.clone(), id(), zeros.clone()).expect_err("desconhecida");
        fixar_revisao_da_cifra(base.clone(), id(), zeros.clone(), true).expect_err("desconhecida");
        apagar_revisao_da_cifra(base.clone(), id(), zeros.clone()).expect_err("desconhecida");
        ler_revisao_da_cifra(base.clone(), id(), zeros).expect_err("desconhecida");
        ler_revisao_da_cifra(base.clone(), id(), "não é hash".to_owned()).expect_err("não é hash");
        // O `rev` nunca vira caminho: só se acha uma revisão que o histórico já tem. O que parece
        // caminho é recusado em todas as quatro funções, e a obra segue como estava.
        let antes = foto_de(&scratch.path().join("santo"));
        for rev in ["../../fora", "a/b", "..", "revisoes/x", ""] {
            let rev = || rev.to_owned();
            ler_revisao_da_cifra(base.clone(), id(), rev()).expect_err("rev com cara de caminho");
            usar_revisao_da_cifra(base.clone(), id(), rev()).expect_err("rev com cara de caminho");
            fixar_revisao_da_cifra(base.clone(), id(), rev(), true)
                .expect_err("rev com cara de caminho");
            apagar_revisao_da_cifra(base.clone(), id(), rev())
                .expect_err("rev com cara de caminho");
        }
        assert_eq!(foto_de(&scratch.path().join("santo")), antes);
        let erro = listar_revisoes_da_cifra(base.clone(), "nada".to_owned())
            .expect_err("a obra não existe");
        assert!(erro.contains("não existe"), "{erro}");
        assert!(
            !scratch.path().join("nada").exists(),
            "olhar uma obra que não existe não a cria"
        );
        assert_eq!(historico_de(&base, "santo").revisoes.len(), 1);
    }

    /// Todo arquivo sob `dir`, com o conteúdo: a foto que prova "ficou intacto".
    fn foto_de(dir: &Path) -> Vec<(PathBuf, Vec<u8>)> {
        let mut saida = Vec::new();
        let mut pendentes = vec![dir.to_path_buf()];
        while let Some(atual) = pendentes.pop() {
            for entrada in std::fs::read_dir(&atual).expect("ler o diretório") {
                let caminho = entrada.expect("entrada").path();
                if caminho.is_dir() {
                    pendentes.push(caminho);
                } else {
                    let bytes = std::fs::read(&caminho).expect("ler o arquivo");
                    saida.push((caminho, bytes));
                }
            }
        }
        saida.sort();
        saida
    }

    #[test]
    fn nenhum_escritor_nem_funcao_do_historico_escapa_da_biblioteca() {
        let scratch = Scratch::new("rev-contencao");
        let biblioteca = scratch.path().join("lib");
        std::fs::create_dir_all(&biblioteca).expect("biblioteca");
        let base = biblioteca.to_string_lossy().into_owned();
        // Uma obra de verdade FORA da biblioteca, com histórico: sem o guard do `id`,
        // `../fora` a alcançaria, e cada chamada abaixo a leria ou a mudaria.
        let fora = scratch.path().join("fora");
        let song = ChordProParser::parse(CIFRA_A).expect("cifra");
        let mut obra = SongBundle::new(SongId::new("fora").expect("id"), song).expect("obra");
        obra.gravar_revisao(CIFRA_B, NovaRevisao::nova(Origem::Digitada, Destino::Atual))
            .expect("segunda revisão");
        notation_bundle::bundle_store::save_bundle(&fora, &obra, None).expect("gravar a de fora");
        let em_uso = rev_de(CIFRA_B);
        let antes = foto_de(&fora);

        for id in ["../fora", "a/b", "..", "a\\b", "c:x", ""] {
            let id = || id.to_owned();
            assert!(salvar_na_biblioteca(base.clone(), id(), CIFRA_C.to_owned(), None).is_err());
            assert!(salvar_cifra_texto(base.clone(), id(), CIFRA_C.to_owned(), None).is_err());
            assert!(
                salvar_musicxml_na_biblioteca(base.clone(), id(), MUSICXML_SANTO.to_owned())
                    .is_err()
            );
            assert!(salvar_cifra_da_analise(base.clone(), id(), resumo_com_acordes()).is_err());
            assert!(listar_revisoes_da_cifra(base.clone(), id()).is_err());
            assert!(ler_revisao_da_cifra(base.clone(), id(), em_uso.clone()).is_err());
            assert!(usar_revisao_da_cifra(base.clone(), id(), rev_de(CIFRA_A)).is_err());
            assert!(fixar_revisao_da_cifra(base.clone(), id(), em_uso.clone(), true).is_err());
            assert!(apagar_revisao_da_cifra(base.clone(), id(), rev_de(CIFRA_A)).is_err());
        }

        assert_eq!(foto_de(&fora), antes, "a obra de fora ficou intacta");
        assert!(
            std::fs::read_dir(&biblioteca)
                .expect("ler")
                .next()
                .is_none(),
            "e a biblioteca segue vazia"
        );
    }

    #[test]
    fn toda_origem_declarada_volta_igual_e_o_padrao_do_editor_e_digitada() {
        let scratch = Scratch::new("rev-origens");
        let base = scratch.base_dir();
        grava(&base, "santo", CIFRA_A, None);

        let todas = [
            OrigemDaCifra::Digitada,
            OrigemDaCifra::Colada,
            OrigemDaCifra::Arquivo,
            OrigemDaCifra::Gerada,
            OrigemDaCifra::Musicxml,
        ];
        for (i, origem) in todas.into_iter().enumerate() {
            let cifra = format!("{{title: Santo}}\n\n[Verse]\n[C]variante {i}\n");
            let r = salvar_cifra_texto(base.clone(), "santo".to_owned(), cifra, Some(origem))
                .expect("gravar com a origem declarada");
            let rev = r.rev.expect("a revisão");
            let historico = historico_de(&base, "santo");
            let gravada = historico
                .revisoes
                .iter()
                .find(|r| r.rev == rev)
                .expect("está no histórico");
            assert_eq!(gravada.origem, origem, "a origem volta como foi declarada");
        }

        // O padrão do escritor do editor é `digitada`.
        let padrao = salvar_cifra_texto(
            base.clone(),
            "santo".to_owned(),
            "{title: Santo}\n\n[Verse]\n[C]sem origem\n".to_owned(),
            None,
        )
        .expect("gravar sem origem");
        let historico = historico_de(&base, "santo");
        let gravada = historico
            .revisoes
            .iter()
            .find(|r| Some(&r.rev) == padrao.rev.as_ref())
            .expect("está no histórico");
        assert_eq!(gravada.origem, OrigemDaCifra::Digitada);
        assert_eq!(historico.limite, 20, "o limite da ADR-0040");
    }

    #[test]
    fn texto_sem_cifra_numa_obra_sem_cifra_so_muda_os_dados_e_nao_cria_revisao() {
        let scratch = Scratch::new("rev-sem-cifra");
        let base = scratch.base_dir();
        let audio = audio_de_mentira(&scratch, "lugar.wav", b"gravacao");
        let salvo =
            salvar_gravacao_na_biblioteca(base.clone(), audio, "Santo".to_owned(), None, None)
                .expect("importar a gravação");

        let r = salvar_cifra_texto(
            base.clone(),
            salvo.id.clone(),
            "{title: Santo}\n{key: D}\n".to_owned(),
            None,
        )
        .expect("gravar só os dados");

        assert_eq!(r.efeito, EfeitoDaGravacao::SemCifra);
        assert_eq!(r.rev, None);
        assert!(!r.em_uso && !r.tinha_cifra);
        assert_eq!(r.rev_anterior, None);
        assert_eq!(r.resumo.key.as_deref(), Some("D"), "os dados entraram");
        let historico = historico_de(&base, &salvo.id);
        assert!(historico.revisoes.is_empty());
        assert_eq!(historico.em_uso, None);
    }

    #[test]
    fn mudar_o_tom_de_uma_obra_sem_historico_nao_perde_a_cifra_de_antes() {
        let scratch = Scratch::new("rev-tom-antiga");
        let base = scratch.base_dir();
        let song = ChordProParser::parse(CIFRA_A).expect("cifra");
        let antiga = SongBundle::new(SongId::new("santo").expect("id"), song).expect("obra");
        notation_bundle::bundle_store::save_bundle(&scratch.path().join("santo"), &antiga, None)
            .expect("gravar a obra de antes do histórico");

        editar_obra(
            base.clone(),
            "santo".to_owned(),
            "Santo".to_owned(),
            None,
            None,
            None,
            None,
            Some("D".to_owned()),
        )
        .expect("mudar o tom");

        let historico = historico_de(&base, "santo");
        assert_eq!(historico.revisoes.len(), 2, "a de antes + a transposta");
        assert_eq!(revisao(&historico, CIFRA_A).origem, OrigemDaCifra::Anterior);
        assert_eq!(
            ler_revisao_da_cifra(base, "santo".to_owned(), rev_de(CIFRA_A)).expect("ler"),
            canonica(CIFRA_A)
        );
    }

    #[test]
    fn mudar_so_os_dados_da_obra_nao_empilha_revisao_a_cada_ajuste() {
        let scratch = Scratch::new("rev-dados");
        let base = scratch.base_dir();
        grava(&base, "santo", CIFRA_A, None);
        grava(&base, "santo", CIFRA_B, None);
        let antes = historico_de(&base, "santo");
        assert_eq!(antes.revisoes.len(), 2);

        for artista in ["Coral", "Coral do Povo", "Coral da Vila"] {
            editar_obra(
                base.clone(),
                "santo".to_owned(),
                "Santo".to_owned(),
                Some(artista.to_owned()),
                None,
                None,
                None,
                None,
            )
            .expect("editar os dados");
        }

        let depois = historico_de(&base, "santo");
        assert_eq!(
            depois.revisoes.len(),
            2,
            "três ajustes de dados não somam três revisões"
        );
        assert!(texto_da_obra(&base, "santo").contains("{artist: Coral da Vila}"));
        assert_eq!(depois.em_uso.as_ref().map(String::len), Some(64));
        // A cifra de antes continua lá, intacta.
        assert_eq!(
            ler_revisao_da_cifra(base, "santo".to_owned(), rev_de(CIFRA_A)).expect("ler"),
            canonica(CIFRA_A)
        );
    }

    #[test]
    fn mudar_o_tom_guarda_a_cifra_que_o_musico_tinha() {
        let scratch = Scratch::new("rev-tom");
        let base = scratch.base_dir();
        grava(&base, "santo", CIFRA_A, None);

        editar_obra(
            base.clone(),
            "santo".to_owned(),
            "Santo".to_owned(),
            None,
            None,
            None,
            None,
            Some("D".to_owned()),
        )
        .expect("mudar o tom");

        let historico = historico_de(&base, "santo");
        assert_eq!(historico.revisoes.len(), 2, "a de antes ficou no histórico");
        let em_uso = historico
            .revisoes
            .iter()
            .find(|r| r.em_uso)
            .expect("há uma em uso");
        assert_eq!(
            em_uso.origem,
            OrigemDaCifra::Digitada,
            "foi o músico quem pediu"
        );
        assert_eq!(em_uso.pai, Some(rev_de(CIFRA_A)));
        assert_eq!(
            ler_revisao_da_cifra(base, "santo".to_owned(), rev_de(CIFRA_A)).expect("ler"),
            canonica(CIFRA_A),
            "a cifra no tom antigo está intacta"
        );
    }

    #[test]
    fn peso_polifonico_informa_recusa_hash_errado_e_abstem_sem_o_peso() {
        let scratch = Scratch::new("peso-polifonico");
        let base = scratch.base_dir();

        let info = informacoes_peso_polifonico(base.clone());
        assert_eq!(info.sha256, mir_engine::pitch_polifonico::PESOS_SHA256);
        assert_eq!(info.bytes, mir_engine::pitch_polifonico::PESOS_BYTES);
        assert!(!info.instalado);
        assert!(info.caminho.contains("basic_pitch"));
        assert!(info.caminho.ends_with("nmp.onnx"));

        let errado = scratch.path().join("errado.onnx");
        std::fs::write(&errado, b"nao e o modelo").expect("gravar");
        let erro = instalar_peso_polifonico(base.clone(), errado.to_string_lossy().into_owned())
            .expect_err("hash errado deve falhar");
        assert!(erro.contains("sha256"), "{erro}");
        assert!(!informacoes_peso_polifonico(base.clone()).instalado);

        // Sem o peso, a transcrição falha alto e diz onde o modelo deveria estar.
        let audio_falso = scratch.path().join("nao-e-audio.wav");
        std::fs::write(&audio_falso, b"x").expect("gravar");
        let erro = notacao_polifonica_da_analise(
            base,
            audio_falso.to_string_lossy().into_owned(),
            "Teste".to_owned(),
        )
        .expect_err("sem peso deve abster");
        assert!(erro.contains("transcrição polifônica"), "{erro}");
        assert!(erro.contains("nmp.onnx"), "{erro}");
    }

    #[test]
    fn peso_polifonico_real_instala_e_informa_quando_presente() {
        let peso = std::path::Path::new(env!("CARGO_MANIFEST_DIR"))
            .join("../../models/weights/basic_pitch/nmp.onnx");
        if !peso.is_file() {
            eprintln!(
                "peso Basic Pitch ausente em {} — teste pulado",
                peso.display()
            );
            return;
        }
        let scratch = Scratch::new("peso-polifonico-real");
        let base = scratch.base_dir();
        let copia = scratch.path().join("nmp-baixado.onnx");
        std::fs::copy(&peso, &copia).expect("copiar peso");
        let info = instalar_peso_polifonico(base.clone(), copia.to_string_lossy().into_owned())
            .expect("instalar peso real");
        assert!(info.instalado, "o sha256 do peso real confere");
        assert!(std::path::Path::new(&info.caminho).is_file());
        assert!(!copia.exists(), "a promoção remove o arquivo de origem");
    }

    #[test]
    fn notacao_polifonica_transcreve_audio_real_quando_pedido() {
        // Prova ponta a ponta opcional: só roda quando o chamador aponta um
        // áudio local (`KENTRON_POLIFONICO_AUDIO=...`); no CI sem o material
        // retorna sem falhar, como o teste do modelo no crate do motor.
        let Ok(audio) = std::env::var("KENTRON_POLIFONICO_AUDIO") else {
            return;
        };
        let peso = std::path::Path::new(env!("CARGO_MANIFEST_DIR"))
            .join("../../models/weights/basic_pitch/nmp.onnx");
        if !peso.is_file() {
            eprintln!(
                "peso Basic Pitch ausente em {} — prova real pulada",
                peso.display()
            );
            return;
        }
        if !std::path::Path::new(&audio).is_file() {
            panic!("KENTRON_POLIFONICO_AUDIO não existe: {audio}");
        }
        let scratch = Scratch::new("polifonico-real");
        let base = scratch.base_dir();
        let copia = scratch.path().join("nmp-baixado.onnx");
        std::fs::copy(&peso, &copia).expect("copiar peso");
        instalar_peso_polifonico(base.clone(), copia.to_string_lossy().into_owned())
            .expect("instalar peso");
        let resumo = notacao_polifonica_da_analise(base, audio.clone(), "Take Five".to_owned())
            .expect("transcrição polifônica pela ponte");
        assert!(resumo.polifonica);
        assert_eq!(resumo.instrumento, "Piano");
        assert!(!resumo.compassos.is_empty(), "partitura sem compassos");
        let notas: u32 = resumo
            .compassos
            .iter()
            .flat_map(|c| &c.eventos)
            .map(|e| e.notas.len() as u32)
            .sum();
        assert!(notas > 0, "partitura sem notas");
        assert_eq!(resumo.notas_fora_da_afinacao, 0);
        eprintln!(
            "polifônica real: {audio} · {} compasso(s) · {notas} nota(s) · {} baixa confiança",
            resumo.compassos.len(),
            resumo.notas_baixa_confianca
        );
    }

    #[test]
    fn saving_an_event_accepts_and_roundtrips_optional_times() {
        let scratch = Scratch::new("agenda-hora");
        biblioteca(scratch.path());
        let gravado = salvar_evento_agenda(
            scratch.base_dir(),
            "culto-hora".to_owned(),
            "Culto com hora".to_owned(),
            Some("2026-12-27".to_owned()),
            Some("culto".to_owned()),
            Some("17:00".to_owned()),
            Some("18:30".to_owned()),
            None,
            None,
            None,
            vec![entrada("santo", None, None)],
            vec![],
        )
        .expect("gravar com hora");
        assert_eq!(gravado.hora_inicio.as_deref(), Some("17:00"));
        assert_eq!(gravado.hora_fim.as_deref(), Some("18:30"));
        let lido = listar_agenda(scratch.base_dir()).expect("ler");
        assert_eq!(lido[0].hora_inicio.as_deref(), Some("17:00"));
        assert_eq!(lido[0].hora_fim.as_deref(), Some("18:30"));
    }

    #[test]
    fn saving_an_event_rejects_invalid_times_without_writing() {
        let scratch = Scratch::new("agenda-hora-invalida");
        biblioteca(scratch.path());
        let casos = [
            (Some("2026-12-27"), Some("7:00"), None),
            (Some("2026-12-27"), Some("24:00"), None),
            (Some("2026-12-27"), Some("17:60"), None),
            (Some("2026-12-27"), None, Some("18:00")),
            (Some("2026-12-27"), Some("18:00"), Some("18:00")),
            (Some("2026-12-27"), Some("18:00"), Some("17:00")),
            (None, Some("18:00"), None),
        ];
        for (indice, (data, inicio, fim)) in casos.into_iter().enumerate() {
            let id = format!("invalido-{indice}");
            let erro = salvar_evento_agenda(
                scratch.base_dir(),
                id.clone(),
                "Invalido".to_owned(),
                data.map(str::to_owned),
                Some("culto".to_owned()),
                inicio.map(str::to_owned),
                fim.map(str::to_owned),
                None,
                None,
                None,
                vec![entrada("santo", None, None)],
                vec![],
            )
            .expect_err("horário inválido não grava");
            assert!(erro.contains("horário inválido"), "{erro}");
            assert!(
                !scratch
                    .path()
                    .join("setlists")
                    .join(format!("{id}.json"))
                    .exists(),
                "nada gravado para {id}"
            );
        }
    }

    #[test]
    fn repeating_an_event_copies_its_times() {
        let scratch = Scratch::new("agenda-hora-repetir");
        biblioteca(scratch.path());
        salvar_evento_agenda(
            scratch.base_dir(),
            "culto-origem".to_owned(),
            "Culto origem".to_owned(),
            Some("2026-12-27".to_owned()),
            Some("culto".to_owned()),
            Some("17:00".to_owned()),
            None,
            None,
            None,
            None,
            vec![entrada("santo", None, None)],
            vec![],
        )
        .expect("origem");
        let com_data = repetir_evento(
            scratch.base_dir(),
            "culto-origem".to_owned(),
            "culto-repetido-data".to_owned(),
            "Culto repetido".to_owned(),
            "2026-12-28".to_owned(),
        )
        .expect("repetir com data");
        assert_eq!(com_data.hora_inicio.as_deref(), Some("17:00"));
        assert_eq!(com_data.hora_fim, None);
    }

    #[test]
    fn agenda_ics_exporta_hora_e_corte_pela_ponte() {
        let scratch = Scratch::new("agenda-ics-hora");
        biblioteca(scratch.path());
        for (id, nome, tipo, inicio) in [
            ("ensaio-h", "Ensaio", "ensaio", "17:00"),
            ("culto-h", "Culto", "culto", "18:00"),
        ] {
            salvar_evento_agenda(
                scratch.base_dir(),
                id.to_owned(),
                nome.to_owned(),
                Some("2026-12-27".to_owned()),
                Some(tipo.to_owned()),
                Some(inicio.to_owned()),
                None,
                None,
                None,
                None,
                vec![entrada("santo", None, None)],
                vec![],
            )
            .expect("agenda com hora");
        }
        let ics = agenda_ics(scratch.base_dir()).expect("ics");
        assert!(ics.contains("DTSTART:20261227T170000"), "{ics}");
        assert!(ics.contains("DTEND:20261227T180000"), "{ics}");
        assert!(ics.contains("DTSTART:20261227T180000"), "{ics}");
        assert!(ics.contains("DTEND:20261227T220000"), "{ics}");
    }
}
