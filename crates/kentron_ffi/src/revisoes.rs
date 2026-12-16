//! O **histórico de revisões da cifra** na ponte (ADR-0040, fatia 2).
//!
//! O núcleo (`notation_bundle::revisao`) guarda e decide; a ponte só traduz para o
//! que a tela vê e leva o resultado ao disco **pelo caminho único**: todo escritor
//! de cifra passa por [`gravar_a_cifra`], que é quem chama `gravar_revisao`. Nenhum
//! escritor troca a música de uma obra por conta própria.
//!
//! Toda função pública que recebe `base_dir`/`id` começa por `id_de_arquivo`: o
//! `id` vira nome de diretório, e sem o guard um `..` escreveria fora da biblioteca
//! (skill `auditoria-de-seguranca`, categoria 3). O `rev` nunca vira caminho: é só
//! chave de busca no histórico já carregado (o núcleo o valida como hash).

use crate::bridge::{SongSummary, bundle_gravado, id_de_arquivo, indice_atual, summary_do_bundle};
use notation_bundle::bundle::{SongBundle, SongId};
use notation_bundle::revisao::{
    Destino, Historico, LIMITE_DE_REVISOES, NovaRevisao, Origem, ResultadoDaRevisao,
};

/// De onde veio uma revisão da cifra.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum OrigemDaCifra {
    /// O texto que a obra já tinha quando o histórico começou.
    Anterior,
    /// Digitada ou editada no app.
    Digitada,
    /// Colada.
    Colada,
    /// Importada de um arquivo de cifra.
    Arquivo,
    /// Gerada da análise de áudio.
    Gerada,
    /// Recebida da banda.
    Banda,
    /// Importada de um MusicXML.
    Musicxml,
}

impl OrigemDaCifra {
    fn para_origem(self) -> Origem {
        match self {
            Self::Anterior => Origem::Anterior,
            Self::Digitada => Origem::Digitada,
            Self::Colada => Origem::Colada,
            Self::Arquivo => Origem::Arquivo,
            Self::Gerada => Origem::Gerada,
            Self::Banda => Origem::Banda,
            Self::Musicxml => Origem::Musicxml,
        }
    }

    fn de_origem(origem: Origem) -> Self {
        match origem {
            Origem::Anterior => Self::Anterior,
            Origem::Digitada => Self::Digitada,
            Origem::Colada => Self::Colada,
            Origem::Arquivo => Self::Arquivo,
            Origem::Gerada => Self::Gerada,
            Origem::Banda => Self::Banda,
            Origem::Musicxml => Self::Musicxml,
        }
    }
}

/// O que a gravação de uma cifra fez.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum EfeitoDaGravacao {
    /// O texto é novo: virou uma revisão.
    Criada,
    /// O texto já era uma revisão da obra: nada novo foi criado.
    Repetida,
    /// A obra não tinha cifra e o texto também não tem: só os dados da obra mudaram.
    SemCifra,
}

/// O que a gravação de uma cifra devolve: o resumo da obra e o que a tela precisa
/// para **avisar** o que aconteceu e oferecer o **desfazer** de um toque.
#[derive(Debug, Clone)]
pub struct ResultadoDaCifra {
    /// O resumo da obra depois da gravação.
    pub resumo: SongSummary,
    /// O que a gravação fez.
    pub efeito: EfeitoDaGravacao,
    /// A revisão gravada (ou que já existia). Vazio só em [`EfeitoDaGravacao::SemCifra`].
    pub rev: Option<String>,
    /// `true` quando a revisão gravada passou a ser a em uso. `false` é a cifra que
    /// ficou **guardada ao lado** (a gerada que não trocou o trabalho do músico).
    pub em_uso: bool,
    /// `true` quando a obra já tinha cifra antes desta gravação.
    pub tinha_cifra: bool,
    /// A revisão que estava em uso antes — o destino do "desfazer". Vazio quando a
    /// em uso não mudou ou não havia nenhuma.
    pub rev_anterior: Option<String>,
}

/// Uma revisão, como a tela a lista. O texto não vem aqui (é caro): peça com
/// [`ler_revisao_da_cifra`].
#[derive(Debug, Clone)]
pub struct RevisaoDaCifra {
    /// A identidade: sha256 do texto canônico.
    pub rev: String,
    /// A revisão de que esta partiu (pode já não estar no histórico).
    pub pai: Option<String>,
    /// De onde veio.
    pub origem: OrigemDaCifra,
    /// Quem fez, quando declarado (vazio = este aparelho).
    pub autor: Option<String>,
    /// Quando foi feita (UTC), quando declarado.
    pub em: Option<String>,
    /// O rótulo do músico.
    pub rotulo: Option<String>,
    /// `true` quando o músico fixou a revisão (a poda não a leva).
    pub fixa: bool,
    /// `true` enquanto o músico não decidiu o que fazer com uma revisão da banda.
    pub pendente: bool,
    /// `true` para a revisão que a obra usa agora.
    pub em_uso: bool,
}

/// O histórico de revisões de uma obra.
#[derive(Debug, Clone)]
pub struct HistoricoDaCifra {
    /// As revisões, da mais antiga para a mais nova.
    pub revisoes: Vec<RevisaoDaCifra>,
    /// A revisão em uso. Vazio enquanto a obra não teve a primeira gravação
    /// depois do histórico: o texto dela é então a revisão implícita.
    pub em_uso: Option<String>,
    /// Quantas revisões o histórico guarda antes de a poda tirar a mais antiga.
    pub limite: u32,
}

fn historico_da_ponte(historico: &Historico) -> HistoricoDaCifra {
    let em_uso = historico.atual_rev().map(str::to_owned);
    HistoricoDaCifra {
        revisoes: historico
            .revisoes()
            .iter()
            .map(|r| RevisaoDaCifra {
                rev: r.rev().to_owned(),
                pai: r.pai().map(str::to_owned),
                origem: OrigemDaCifra::de_origem(r.origem()),
                autor: r.autor().map(str::to_owned),
                em: r.em().map(str::to_owned),
                rotulo: r.rotulo().map(str::to_owned),
                fixa: r.fixa(),
                pendente: r.e_pendente(),
                em_uso: em_uso.as_deref() == Some(r.rev()),
            })
            .collect(),
        em_uso,
        limite: u32::try_from(LIMITE_DE_REVISOES).unwrap_or(u32::MAX),
    }
}

/// A origem que o escritor grava: a que a tela declarou, ou a do próprio escritor.
///
/// `Anterior` não se declara: é só o que o núcleo escreve sozinho quando o histórico
/// nasce, e uma tela que a pedisse estaria mentindo sobre de onde a cifra veio.
pub(crate) fn origem_do_pedido(
    pedida: Option<OrigemDaCifra>,
    padrao: Origem,
) -> Result<Origem, String> {
    match pedida {
        None => Ok(padrao),
        Some(OrigemDaCifra::Anterior) => Err(
            "a origem \"anterior\" é só do que a obra já tinha; escolha como a cifra chegou"
                .to_owned(),
        ),
        Some(outra) => Ok(outra.para_origem()),
    }
}

/// Uma obra **nova** só com o título: a primeira cifra gravada sobre ela vira a
/// primeira revisão, com a origem verdadeira (e não uma "anterior" inventada).
pub(crate) fn obra_nova_so_com_titulo(id: &SongId, titulo: &str) -> Result<SongBundle, String> {
    let song = notation_bundle::chordpro::Song {
        metadata: std::collections::HashMap::from([("title".to_owned(), titulo.to_owned())]),
        sections: Vec::new(),
    };
    SongBundle::new(id.clone(), song).map_err(|e| format!("bundle inválido: {e}"))
}

/// O destino de uma cifra que chega: **a cifra gerada nunca troca trabalho humano**
/// (ADR-0040, ponto 4). Todo o resto é uma ação do músico e passa a ser a em uso.
fn destino_de(bundle: &SongBundle, origem: Origem) -> Destino {
    if origem == Origem::Gerada {
        bundle.destino_da_gerada()
    } else {
        Destino::Atual
    }
}

/// Grava o bundle e o índice. É o único passo de disco que os escritores têm.
pub(crate) fn persistir(
    path: &std::path::Path,
    id: &str,
    bundle: &SongBundle,
    contexto: &str,
) -> Result<(), String> {
    notation_bundle::bundle_store::save_bundle(&path.join(id), bundle, None)
        .map_err(|e| format!("{contexto}: {e}"))?;
    let song_id = SongId::new(id).map_err(|e| format!("id inválido: {e}"))?;
    // Sem este passo o app salva a obra e a lista continua dizendo que não há
    // índice (`listarBiblioteca` responde "missing file: .../library.json").
    let mut library = indice_atual(path)?;
    library.remove(&song_id);
    library
        .add(bundle.clone())
        .map_err(|e| format!("erro ao indexar a obra: {e}"))?;
    notation_bundle::bundle_store::save_library(path, &library)
        .map_err(|e| format!("erro ao salvar o índice: {e}"))
}

/// **O caminho único**: grava `cifra` como uma revisão da obra, pelo núcleo, e leva
/// o resultado ao disco. `destino` vazio deixa o núcleo decidir pela origem (a
/// gerada fica ao lado do trabalho do músico).
pub(crate) fn gravar_a_cifra(
    path: &std::path::Path,
    id: &str,
    mut bundle: SongBundle,
    cifra: &str,
    origem: Origem,
    destino: Option<Destino>,
) -> Result<ResultadoDaCifra, String> {
    let tinha_cifra = bundle.tem_cifra();
    let em_uso_antes = bundle.historico().atual_rev().map(str::to_owned);
    let destino = destino.unwrap_or_else(|| destino_de(&bundle, origem));
    let dados = NovaRevisao::nova(origem, destino).com_em(crate::backup::agora_utc());
    let resultado = bundle
        .gravar_revisao(cifra, dados)
        .map_err(|e| format!("cifra inválida: {e}"))?;
    persistir(path, id, &bundle, "erro ao salvar a cifra")?;

    let (efeito, rev) = match resultado {
        ResultadoDaRevisao::Criada(rev) => (EfeitoDaGravacao::Criada, Some(rev)),
        ResultadoDaRevisao::Repetida(rev) => (EfeitoDaGravacao::Repetida, Some(rev)),
        ResultadoDaRevisao::SemCifra(_) => (EfeitoDaGravacao::SemCifra, None),
    };
    let em_uso_agora = bundle.historico().atual_rev().map(str::to_owned);
    let em_uso = rev.is_some() && rev == em_uso_agora;
    // O destino do "desfazer": o que estava em uso; se a obra ainda não tinha
    // histórico, é a revisão `anterior` que o núcleo acabou de criar (o pai).
    let rev_anterior = if em_uso && em_uso_antes != em_uso_agora {
        em_uso_antes.or_else(|| {
            bundle
                .historico()
                .atual()
                .and_then(|a| a.pai())
                .map(str::to_owned)
        })
    } else {
        None
    };
    Ok(ResultadoDaCifra {
        resumo: summary_do_bundle(&bundle),
        efeito,
        rev,
        em_uso,
        tinha_cifra,
        rev_anterior,
    })
}

/// Carrega a obra **que existe** (o histórico é de uma obra, não se cria aqui).
fn obra_existente(path: &std::path::Path, id: &str) -> Result<SongBundle, String> {
    bundle_gravado(&path.join(id))?.ok_or_else(|| format!("a obra {id} não existe na biblioteca"))
}

/// Lê o histórico de revisões da cifra de uma obra.
///
/// # Errors
///
/// Devolve erro quando o `id` não serve de nome de arquivo, a obra não existe ou
/// não pode ser lida.
pub fn listar_revisoes_da_cifra(base_dir: String, id: String) -> Result<HistoricoDaCifra, String> {
    let id = id_de_arquivo(&id)?;
    let bundle = obra_existente(base_dir.as_ref(), &id)?;
    Ok(historico_da_ponte(bundle.historico()))
}

/// Lê o **texto** de uma revisão (ChordPro canônico) — para a tela comparar com a
/// em uso ou mostrar antes de voltar a ela.
///
/// # Errors
///
/// Devolve erro quando o `id` não serve de nome de arquivo, a obra não existe ou
/// a revisão não está no histórico dela.
pub fn ler_revisao_da_cifra(base_dir: String, id: String, rev: String) -> Result<String, String> {
    let id = id_de_arquivo(&id)?;
    let bundle = obra_existente(base_dir.as_ref(), &id)?;
    bundle
        .historico()
        .buscar(&rev)
        .map(|r| r.texto().to_owned())
        .ok_or_else(|| format!("a revisão {rev} não está no histórico da obra {id}"))
}

/// **Volta** a uma revisão: ela passa a ser a em uso, e a música da obra passa a
/// ser a dela. Nada é apagado — voltar é mover o ponteiro, e o que estava em uso
/// continua no histórico (e dá para voltar a ele).
///
/// # Errors
///
/// Devolve erro quando o `id` não serve de nome de arquivo, a obra não existe, a
/// revisão não está no histórico ou o bundle não pode ser salvo.
pub fn usar_revisao_da_cifra(
    base_dir: String,
    id: String,
    rev: String,
) -> Result<HistoricoDaCifra, String> {
    let id = id_de_arquivo(&id)?;
    let path: &std::path::Path = base_dir.as_ref();
    let mut bundle = obra_existente(path, &id)?;
    bundle
        .adotar_revisao(&rev)
        .map_err(|e| format!("não foi possível voltar à revisão {rev}: {e}"))?;
    persistir(path, &id, &bundle, "erro ao salvar a obra")?;
    Ok(historico_da_ponte(bundle.historico()))
}

/// **Fixa** (ou solta) uma revisão: a fixa a poda automática não leva.
///
/// # Errors
///
/// Devolve erro quando o `id` não serve de nome de arquivo, a obra não existe, a
/// revisão não está no histórico ou o bundle não pode ser salvo.
pub fn fixar_revisao_da_cifra(
    base_dir: String,
    id: String,
    rev: String,
    fixa: bool,
) -> Result<HistoricoDaCifra, String> {
    let id = id_de_arquivo(&id)?;
    let path: &std::path::Path = base_dir.as_ref();
    let mut bundle = obra_existente(path, &id)?;
    bundle
        .fixar_revisao(&rev, fixa)
        .map_err(|e| format!("não foi possível fixar a revisão {rev}: {e}"))?;
    persistir(path, &id, &bundle, "erro ao salvar a obra")?;
    Ok(historico_da_ponte(bundle.historico()))
}

/// **Apaga** uma revisão, uma a uma, por pedido do músico (a tela confirma antes).
/// A em uso e a fixa não saem: a obra nunca fica sem a cifra que usa.
///
/// # Errors
///
/// Devolve erro quando o `id` não serve de nome de arquivo, a obra não existe, a
/// revisão não está no histórico, está em uso ou fixa, ou o bundle não pode ser
/// salvo.
pub fn apagar_revisao_da_cifra(
    base_dir: String,
    id: String,
    rev: String,
) -> Result<HistoricoDaCifra, String> {
    let id = id_de_arquivo(&id)?;
    let path: &std::path::Path = base_dir.as_ref();
    let mut bundle = obra_existente(path, &id)?;
    bundle
        .apagar_revisao(&rev)
        .map_err(|e| format!("não foi possível apagar a revisão {rev}: {e}"))?;
    persistir(path, &id, &bundle, "erro ao salvar a obra")?;
    Ok(historico_da_ponte(bundle.historico()))
}
