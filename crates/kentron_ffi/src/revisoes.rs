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
    DadosDaBanda, Destino, Historico, LIMITE_DE_REVISOES, NovaRevisao, Origem, Recebimento,
    ResultadoDaRevisao,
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
        Some(OrigemDaCifra::Banda) => Err(
            "a origem \"banda\" só vem da chave do par que mandou a cifra; use receber_cifra_da_banda"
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

/// O que a cifra que a banda mandou **é**, para quem a recebe (ADR-0040, fatia 4).
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum ClasseDaRecebida {
    /// A obra não tinha cifra (ou não existia): a da banda é a primeira revisão e está em uso.
    Nova,
    /// Já é uma revisão da obra e não espera decisão: nada a fazer.
    JaTinha,
    /// **Atualização** da cifra do músico (parte da que está em uso): entrou no histórico e
    /// espera a decisão dele.
    Atualizacao,
    /// **Outro caminho** (não parte da que está em uso, ou não disse de onde veio): entrou
    /// no histórico e espera a decisão dele.
    OutroCaminho,
    /// Atualização que o músico escolheu aceitar sozinha: já está em uso.
    AtualizadaSozinha,
    /// O texto não tem cifra e a obra também não: nada foi gravado.
    SemCifra,
}

/// O que a gravação de uma cifra da banda fez.
#[derive(Debug, Clone)]
pub struct RecebidaDaBanda {
    /// O que a cifra é para esta obra.
    pub classe: ClasseDaRecebida,
    /// A identidade da revisão (o hash do texto que o núcleo calculou — não o que a banda
    /// declarou).
    pub rev: String,
    /// `true` quando a revisão é a que a obra usa agora.
    pub em_uso: bool,
}

/// O maior autor que o histórico guarda: a chave de um par tem 64 dígitos.
const MAIOR_AUTOR: usize = 128;

/// **Recebe** uma cifra que a banda mandou. Em todos os casos em que a obra ainda não a tinha
/// ela **entra no histórico** (o músico não perde nada por receber, nem a dele nem a da banda)
/// com origem `banda` e o `autor` dado; quem decide qual fica em uso é o músico
/// ([`usar_revisao_da_cifra`] ou [`manter_revisao_da_cifra`]).
///
/// `autor` é **a chave autenticada do par**, que o transporte garante: nunca o que o pedido
/// alega. `hash` e `pai` são o que quem mandou **declara**: o `hash` é conferido contra o texto
/// (o núcleo o recalcula) e o `pai` só serve para dizer se é uma atualização da cifra em uso ou
/// outro caminho. Um aparelho antigo que manda sem nenhum dos dois cai em "outro caminho".
///
/// # Errors
///
/// Devolve erro quando o `id` não serve de nome de arquivo, o autor é vazio ou comprido demais,
/// a cifra não é um ChordPro com título, ou o bundle não pode ser salvo.
pub fn receber_cifra_da_banda(
    base_dir: String,
    id: String,
    chordpro: String,
    autor: String,
    hash: Option<String>,
    pai: Option<String>,
    aceitar_atualizacao: bool,
) -> Result<RecebidaDaBanda, String> {
    let id = id_de_arquivo(&id)?;
    let autor = autor.trim().to_owned();
    if autor.is_empty() || autor.len() > MAIOR_AUTOR || autor.chars().any(char::is_control) {
        return Err("o autor da cifra da banda não é uma chave válida".to_owned());
    }
    let path: &std::path::Path = base_dir.as_ref();
    let song = notation_bundle::chordpro::ChordProParser::parse(&chordpro)
        .map_err(|e| format!("ChordPro inválido: {e}"))?;
    let song_id = SongId::new(&id).map_err(|e| format!("id inválido: {e}"))?;
    let mut bundle = match crate::bridge::bundle_gravado(&path.join(&id))? {
        Some(existente) => existente,
        None => obra_nova_so_com_titulo(
            &song_id,
            song.metadata.get("title").map_or("", String::as_str),
        )?,
    };
    let antes = bundle.historico().clone();
    let dados = DadosDaBanda {
        autor,
        em: Some(crate::backup::agora_utc()),
        pai,
        hash,
        aceitar_atualizacao,
    };
    let recebimento = bundle
        .receber_da_banda(&chordpro, dados)
        .map_err(|e| format!("cifra inválida: {e}"))?;
    let (classe, rev) = match recebimento {
        Recebimento::Nova(rev) => (ClasseDaRecebida::Nova, rev),
        Recebimento::JaTinha(rev) => (ClasseDaRecebida::JaTinha, rev),
        Recebimento::Atualizacao(rev) => (ClasseDaRecebida::Atualizacao, rev),
        Recebimento::OutroCaminho(rev) => (ClasseDaRecebida::OutroCaminho, rev),
        Recebimento::AtualizadaSozinha(rev) => (ClasseDaRecebida::AtualizadaSozinha, rev),
        Recebimento::SemCifra(rev) => (ClasseDaRecebida::SemCifra, rev),
    };
    // Só grava quando o histórico mudou: receber de novo o que já está nele não reescreve a
    // obra (a sincronização repete a lista inteira a cada rodada).
    if bundle.historico() != &antes {
        persistir(path, &id, &bundle, "erro ao salvar a cifra da banda")?;
    }
    // A obra de antes do histórico não tem revisão em uso gravada: o texto que ela tem **é**
    // a em uso, e receber esse mesmo texto é "já tinha" — e em uso.
    let atual = bundle.historico().atual_rev();
    let em_uso =
        atual == Some(rev.as_str()) || (atual.is_none() && classe == ClasseDaRecebida::JaTinha);
    Ok(RecebidaDaBanda {
        classe,
        rev,
        em_uso,
    })
}

/// O músico escolheu **manter a dele**: a revisão que veio da banda continua no histórico
/// (pode voltar a ela quando quiser), deixa de esperar decisão, e a pergunta não volta. A em
/// uso não muda.
///
/// # Errors
///
/// Devolve erro quando o `id` não serve de nome de arquivo, a obra não existe, a revisão não
/// está no histórico ou o bundle não pode ser salvo.
pub fn manter_revisao_da_cifra(
    base_dir: String,
    id: String,
    rev: String,
) -> Result<HistoricoDaCifra, String> {
    let id = id_de_arquivo(&id)?;
    let path: &std::path::Path = base_dir.as_ref();
    let mut bundle = obra_existente(path, &id)?;
    bundle
        .decidir_revisao(&rev)
        .map_err(|e| format!("não foi possível manter a revisão {rev}: {e}"))?;
    persistir(path, &id, &bundle, "erro ao salvar a obra")?;
    Ok(historico_da_ponte(bundle.historico()))
}

#[cfg(test)]
mod testes_da_banda {
    //! Receber a cifra da banda na ponte (ADR-0040, fatia 4): o que entra no histórico, o que
    //! a tela pode decidir e o que o disco guarda. O núcleo tem a bateria própria das regras
    //! de ascendência; aqui se prova que a ponte as leva ao disco e recusa o que não serve.
    use super::*;
    use crate::bridge::{carregar_da_biblioteca, listar_biblioteca, salvar_na_biblioteca};
    use notation_bundle::revisao::hash_do_texto;
    use std::path::PathBuf;

    struct Scratch(PathBuf);

    impl Scratch {
        fn novo(nome: &str) -> Self {
            let base =
                std::env::temp_dir().join(format!("kentron-banda-{}-{nome}", std::process::id()));
            let _ = std::fs::remove_dir_all(&base);
            std::fs::create_dir_all(&base).expect("scratch");
            Self(base)
        }

        fn base(&self) -> String {
            self.0.join("b").to_string_lossy().into_owned()
        }
    }

    impl Drop for Scratch {
        fn drop(&mut self) {
            let _ = std::fs::remove_dir_all(&self.0);
        }
    }

    fn cifra(letra: &str) -> String {
        format!("{{title: Santo}}\n{{key: C}}\n\n[Verse]\n[C]{letra}\n")
    }

    fn rev_de(letra: &str) -> String {
        let song = notation_bundle::chordpro::ChordProParser::parse(&cifra(letra)).expect("cifra");
        hash_do_texto(&notation_bundle::chordpro::write(&song))
    }

    const ANA: &str = "a1b2c3";

    fn receber(
        s: &Scratch,
        letra: &str,
        pai: Option<String>,
        sozinha: bool,
    ) -> Result<RecebidaDaBanda, String> {
        receber_cifra_da_banda(
            s.base(),
            "santo".to_owned(),
            cifra(letra),
            ANA.to_owned(),
            None,
            pai,
            sozinha,
        )
    }

    /// Uma obra do músico com duas revisões ("um" e "dois"; a "dois" em uso).
    fn obra_do_musico(s: &Scratch) {
        for letra in ["um", "dois"] {
            salvar_na_biblioteca(s.base(), "santo".into(), cifra(letra), None).expect("grava");
        }
    }

    fn historico(s: &Scratch) -> HistoricoDaCifra {
        listar_revisoes_da_cifra(s.base(), "santo".into()).expect("histórico")
    }

    #[test]
    fn obra_que_o_aparelho_nao_tem_entra_com_a_origem_e_o_autor_da_banda() {
        let s = Scratch::novo("nova");

        let r = receber(&s, "da banda", None, false).expect("recebe");

        assert_eq!(r.classe, ClasseDaRecebida::Nova);
        assert_eq!(r.rev, rev_de("da banda"));
        assert!(r.em_uso);
        let h = historico(&s);
        assert_eq!(h.revisoes.len(), 1);
        assert_eq!(h.revisoes[0].origem, OrigemDaCifra::Banda);
        assert_eq!(h.revisoes[0].autor.as_deref(), Some(ANA));
        assert!(!h.revisoes[0].pendente);
        // A data é a deste aparelho ao receber: a banda não manda relógio que valha.
        let em = h.revisoes[0].em.as_deref().expect("a revisão traz a data");
        assert!(em.starts_with("20") && em.ends_with('Z'), "UTC: {em}");
        // A biblioteca a lista: o índice acompanhou.
        let lista = listar_biblioteca(s.base()).expect("lista");
        assert_eq!(lista.len(), 1);
    }

    #[test]
    fn a_atualizacao_entra_pendente_e_a_cifra_do_musico_continua_em_uso() {
        let s = Scratch::novo("atualizacao");
        obra_do_musico(&s);

        let r = receber(&s, "tres", Some(rev_de("dois")), false).expect("recebe");

        assert_eq!(r.classe, ClasseDaRecebida::Atualizacao);
        assert!(!r.em_uso);
        let h = historico(&s);
        assert_eq!(h.em_uso.as_deref(), Some(rev_de("dois").as_str()));
        let nova = h.revisoes.iter().find(|x| x.rev == r.rev).expect("entrou");
        assert!(nova.pendente);
        assert_eq!(nova.origem, OrigemDaCifra::Banda);
        assert_eq!(nova.autor.as_deref(), Some(ANA));
        assert_eq!(nova.pai.as_deref(), Some(rev_de("dois").as_str()));
        let texto = carregar_da_biblioteca(s.base(), "santo".into()).expect("carrega");
        assert!(
            texto.contains("dois"),
            "a obra segue com a do músico: {texto}"
        );
    }

    #[test]
    fn sem_pai_declarado_e_outro_caminho() {
        let s = Scratch::novo("outro-caminho");
        obra_do_musico(&s);

        let r = receber(&s, "tres", None, false).expect("recebe");

        assert_eq!(r.classe, ClasseDaRecebida::OutroCaminho);
        let h = historico(&s);
        let nova = h.revisoes.iter().find(|x| x.rev == r.rev).expect("entrou");
        assert_eq!(nova.pai, None);
    }

    #[test]
    fn o_hash_declarado_que_nao_bate_nao_deixa_o_pai_valer() {
        let s = Scratch::novo("hash-mente");
        obra_do_musico(&s);

        let r = receber_cifra_da_banda(
            s.base(),
            "santo".into(),
            cifra("tres"),
            ANA.into(),
            Some(rev_de("outra")),
            Some(rev_de("dois")),
            false,
        )
        .expect("recebe");

        assert_eq!(r.classe, ClasseDaRecebida::OutroCaminho);
        assert_eq!(
            r.rev,
            rev_de("tres"),
            "a identidade é a que o núcleo calculou"
        );
    }

    #[test]
    fn receber_de_novo_o_que_ja_esta_no_historico_nao_reescreve_a_obra() {
        let s = Scratch::novo("sem-reescrever");
        obra_do_musico(&s);
        receber(&s, "tres", Some(rev_de("dois")), false).expect("primeira");
        let meta = PathBuf::from(s.base()).join("santo/meta.json");
        let marca = std::time::UNIX_EPOCH + std::time::Duration::from_secs(1_000_000_000);
        std::fs::File::options()
            .write(true)
            .open(&meta)
            .expect("abre")
            .set_modified(marca)
            .expect("marca");

        let r = receber(&s, "tres", Some(rev_de("dois")), false).expect("segunda");

        assert_eq!(r.classe, ClasseDaRecebida::Atualizacao, "segue perguntando");
        assert_eq!(historico(&s).revisoes.len(), 3, "sem duplicar");
        let depois = std::fs::metadata(&meta)
            .and_then(|m| m.modified())
            .expect("data");
        assert_eq!(depois, marca, "nada mudou: nada foi regravado");
    }

    #[test]
    fn manter_a_minha_decide_sem_trocar_e_a_pergunta_nao_volta() {
        let s = Scratch::novo("manter");
        obra_do_musico(&s);
        let r = receber(&s, "tres", Some(rev_de("dois")), false).expect("recebe");

        let h = manter_revisao_da_cifra(s.base(), "santo".into(), r.rev.clone()).expect("mantém");

        assert_eq!(h.em_uso.as_deref(), Some(rev_de("dois").as_str()));
        let mantida = h.revisoes.iter().find(|x| x.rev == r.rev).expect("segue");
        assert!(!mantida.pendente, "decidida");
        let de_novo = receber(&s, "tres", Some(rev_de("dois")), false).expect("de novo");
        assert_eq!(de_novo.classe, ClasseDaRecebida::JaTinha);
    }

    #[test]
    fn usar_a_da_banda_depois_de_receber_a_torna_a_em_uso_e_a_do_musico_fica() {
        let s = Scratch::novo("usar");
        obra_do_musico(&s);
        let r = receber(&s, "tres", Some(rev_de("dois")), false).expect("recebe");

        let h = usar_revisao_da_cifra(s.base(), "santo".into(), r.rev.clone()).expect("usa");

        assert_eq!(h.em_uso.as_deref(), Some(r.rev.as_str()));
        assert!(
            h.revisoes.iter().any(|x| x.rev == rev_de("dois")),
            "a dele fica"
        );
        assert!(h.revisoes.iter().all(|x| !x.pendente));
        let texto = carregar_da_biblioteca(s.base(), "santo".into()).expect("carrega");
        assert!(texto.contains("tres"), "{texto}");
    }

    #[test]
    fn aceitar_sozinha_leva_a_atualizacao_para_a_em_uso() {
        let s = Scratch::novo("sozinha");
        obra_do_musico(&s);

        let r = receber(&s, "tres", Some(rev_de("dois")), true).expect("recebe");

        assert_eq!(r.classe, ClasseDaRecebida::AtualizadaSozinha);
        assert!(r.em_uso);
        let texto = carregar_da_biblioteca(s.base(), "santo".into()).expect("carrega");
        assert!(texto.contains("tres"), "{texto}");
    }

    #[test]
    fn aceitar_sozinha_nao_leva_outro_caminho_para_a_em_uso() {
        let s = Scratch::novo("sozinha-outro");
        obra_do_musico(&s);

        let r = receber(&s, "tres", Some(rev_de("um")), true).expect("recebe");

        assert_eq!(r.classe, ClasseDaRecebida::OutroCaminho);
        assert!(!r.em_uso);
    }

    #[test]
    fn autor_vazio_comprido_ou_com_controle_e_recusado_e_nada_e_gravado() {
        let s = Scratch::novo("autor");
        for autor in [
            String::new(),
            "   ".to_owned(),
            "a".repeat(MAIOR_AUTOR + 1),
            "ana\nbia".to_owned(),
        ] {
            let erro = receber_cifra_da_banda(
                s.base(),
                "santo".into(),
                cifra("x"),
                autor.clone(),
                None,
                None,
                false,
            )
            .expect_err("recusa");
            assert!(erro.contains("autor"), "{autor:?}: {erro}");
        }
        assert!(
            !PathBuf::from(s.base()).join("santo").exists(),
            "nada foi gravado"
        );
    }

    #[test]
    fn id_que_sai_da_biblioteca_e_recusado() {
        let s = Scratch::novo("id");
        let fora = s.0.join("escapa");
        for id in ["../escapa", "a/b", "..", "a\\b"] {
            receber_cifra_da_banda(
                s.base(),
                id.to_owned(),
                cifra("x"),
                ANA.into(),
                None,
                None,
                false,
            )
            .expect_err(id);
            manter_revisao_da_cifra(s.base(), id.to_owned(), rev_de("x")).expect_err(id);
        }
        assert!(!fora.exists());
    }

    #[test]
    fn os_escritores_comuns_recusam_a_origem_banda() {
        // A origem `banda` não é de quem escreve: só a chave do par que mandou a cifra a dá
        // (`receber_cifra_da_banda`). Os dois escritores de texto a recusam e nada é gravado.
        let s = Scratch::novo("origem-banda");
        obra_do_musico(&s);
        let antes = historico(&s).revisoes.len();
        for escrever in [
            crate::bridge::salvar_cifra_texto(
                s.base(),
                "santo".to_owned(),
                cifra("como se fosse da banda"),
                Some(OrigemDaCifra::Banda),
            ),
            salvar_na_biblioteca(
                s.base(),
                "santo".to_owned(),
                cifra("outra como se fosse da banda"),
                Some(OrigemDaCifra::Banda),
            ),
        ] {
            let erro = escrever.expect_err("a origem banda é recusada");
            assert!(erro.contains("banda"), "{erro}");
        }
        assert_eq!(historico(&s).revisoes.len(), antes);
    }

    #[test]
    fn manter_nao_alcanca_uma_obra_de_fora_da_biblioteca() {
        // Uma obra **de verdade** fora da biblioteca, com uma pendente a decidir: sem o guard
        // do id, `../fora` a alcançaria e a decisão seria gravada nela.
        let s = Scratch::novo("manter-fora");
        obra_do_musico(&s);
        receber(&s, "tres", Some(rev_de("dois")), false).expect("recebe");
        let fora = s.0.join("fora");
        std::fs::rename(s.0.join("b").join("santo"), &fora).expect("move a obra para fora");
        let meta = fora.join("meta.json");
        let antes = std::fs::read(&meta).expect("meta");

        for id in ["../fora", "../fora/", "..\\fora"] {
            manter_revisao_da_cifra(s.base(), id.to_owned(), rev_de("tres")).expect_err(id);
        }

        assert_eq!(
            std::fs::read(&meta).expect("meta"),
            antes,
            "a obra de fora ficou como estava"
        );
    }

    #[test]
    fn nenhuma_funcao_da_ponte_de_revisoes_alcanca_uma_obra_de_fora() {
        // As sete funções públicas deste módulo recebem `base_dir` + `id` (a auditoria de
        // segurança as inventaria). Cada uma recusa um `id` que sai da biblioteca, e a obra
        // **de verdade** que mora fora dela fica byte a byte como estava.
        let s = Scratch::novo("todas-fora");
        obra_do_musico(&s);
        receber(&s, "tres", Some(rev_de("dois")), false).expect("recebe");
        let fora = s.0.join("fora");
        std::fs::rename(s.0.join("b").join("santo"), &fora).expect("move a obra para fora");
        let antes: Vec<_> = ["meta.json", "song.cho"]
            .iter()
            .map(|nome| std::fs::read(fora.join(nome)).ok())
            .collect();
        let rev = rev_de("tres");

        for id in ["../fora", "../fora/", "..\\fora", "..", "a/b"] {
            let i = || id.to_owned();
            listar_revisoes_da_cifra(s.base(), i()).expect_err(id);
            ler_revisao_da_cifra(s.base(), i(), rev.clone()).expect_err(id);
            usar_revisao_da_cifra(s.base(), i(), rev.clone()).expect_err(id);
            fixar_revisao_da_cifra(s.base(), i(), rev.clone(), true).expect_err(id);
            apagar_revisao_da_cifra(s.base(), i(), rev.clone()).expect_err(id);
            manter_revisao_da_cifra(s.base(), i(), rev.clone()).expect_err(id);
            receber_cifra_da_banda(s.base(), i(), cifra("x"), ANA.into(), None, None, false)
                .expect_err(id);
        }

        let depois: Vec<_> = ["meta.json", "song.cho"]
            .iter()
            .map(|nome| std::fs::read(fora.join(nome)).ok())
            .collect();
        assert_eq!(depois, antes, "a obra de fora ficou como estava");
    }

    #[test]
    fn cifra_invalida_ou_sem_titulo_e_recusada_e_a_obra_nao_muda() {
        let s = Scratch::novo("invalida");
        obra_do_musico(&s);
        let antes = historico(&s).revisoes.len();

        let erro = receber_cifra_da_banda(
            s.base(),
            "santo".into(),
            "[C]so acorde, sem titulo\n".into(),
            ANA.into(),
            None,
            None,
            false,
        )
        .expect_err("recusa");

        assert!(erro.contains("cifra"), "{erro}");
        assert_eq!(historico(&s).revisoes.len(), antes);
    }

    #[test]
    fn texto_sem_cifra_numa_obra_nova_nao_cria_obra() {
        let s = Scratch::novo("sem-cifra");

        let r = receber_cifra_da_banda(
            s.base(),
            "santo".into(),
            "{title: Santo}\n".into(),
            ANA.into(),
            None,
            None,
            false,
        )
        .expect("recebe");

        assert_eq!(r.classe, ClasseDaRecebida::SemCifra);
        assert!(!PathBuf::from(s.base()).join("santo").exists());
    }

    #[test]
    fn obra_de_antes_do_historico_que_recebe_o_mesmo_texto_ja_o_tinha_e_esta_em_uso() {
        let s = Scratch::novo("antiga-igual");
        let song = notation_bundle::chordpro::ChordProParser::parse(&cifra("um")).expect("cifra");
        let antiga = SongBundle::new(SongId::new("santo").expect("id"), song).expect("obra");
        notation_bundle::bundle_store::save_bundle(&s.0.join("b/santo"), &antiga, None)
            .expect("gravar a obra de antes do histórico");

        let r = receber(&s, "um", None, false).expect("recebe");

        assert_eq!(r.classe, ClasseDaRecebida::JaTinha);
        assert!(r.em_uso, "o texto que a obra tem é o que está em uso");
        let diferente = receber(&s, "dois", None, false).expect("recebe outra");
        assert_eq!(diferente.classe, ClasseDaRecebida::OutroCaminho);
        assert!(!diferente.em_uso);
    }

    #[test]
    fn manter_uma_revisao_que_nao_existe_e_erro() {
        let s = Scratch::novo("manter-erro");
        obra_do_musico(&s);
        manter_revisao_da_cifra(s.base(), "santo".into(), "0".repeat(64))
            .expect_err("desconhecida");
        manter_revisao_da_cifra(s.base(), "nada".into(), rev_de("dois")).expect_err("sem obra");
    }
}
