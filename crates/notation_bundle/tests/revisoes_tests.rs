//! O histórico de revisões da cifra (ADR-0040, fatia 1): o modelo, a gravação única,
//! a retenção e a persistência com as conferências de integridade.
//!
//! Cada teste de persistência tem um diretório próprio sob o temporário do sistema e o
//! apaga ao terminar. Nenhum processo filho é lançado.

use std::fs;
use std::path::{Path, PathBuf};
use std::sync::atomic::{AtomicU32, Ordering};

use notation_bundle::bundle::{
    BundleError, Gravacao, Library, SongBundle, SongId, Tablatura, Versao,
};
use notation_bundle::bundle_store::{
    self, MANIFEST_FILE, REVISION_DIR, SCHEMA_VERSION, SCHEMA_VERSION_COM_HISTORICO, SONG_FILE,
    StoreError, caminho_da_revisao,
};
use notation_bundle::chordpro::{self, ChordProParser};
use notation_bundle::revisao::{
    Destino, Historico, LIMITE_DE_REVISOES, NovaRevisao, Origem, ResultadoDaRevisao, Revisao,
    hash_do_texto, rev_valida,
};
use serde_json::{Value, json};

static COUNTER: AtomicU32 = AtomicU32::new(0);

struct Scratch(PathBuf);

impl Scratch {
    fn new(name: &str) -> Self {
        let unique = COUNTER.fetch_add(1, Ordering::Relaxed);
        let path = std::env::temp_dir().join(format!(
            "kentron-revisoes-{}-{unique}-{name}",
            std::process::id()
        ));
        fs::create_dir_all(&path).unwrap_or_else(|error| panic!("scratch dir: {error}"));
        Self(path)
    }

    fn path(&self) -> &Path {
        &self.0
    }
}

impl Drop for Scratch {
    fn drop(&mut self) {
        let _ = fs::remove_dir_all(&self.0);
    }
}

// ── fixtures ────────────────────────────────────────────────────────────────

fn cifra(corpo: &str) -> String {
    format!("{{title: Santo}}\n{{key: C}}\n\n[Verse]\n[C]{corpo}\n")
}

/// O texto na forma canônica: a identidade da revisão é o hash dele.
fn canonico(fonte: &str) -> String {
    chordpro::write(&ChordProParser::parse(fonte).expect("fixture parseia"))
}

fn obra(corpo: &str) -> SongBundle {
    let song = ChordProParser::parse(&cifra(corpo)).expect("fixture parseia");
    SongBundle::new(SongId::new("santo").expect("id"), song).expect("tem título")
}

fn nova(origem: Origem, destino: Destino) -> NovaRevisao {
    NovaRevisao::nova(origem, destino)
}

fn gravar(bundle: &mut SongBundle, corpo: &str) -> ResultadoDaRevisao {
    bundle
        .gravar_revisao(&cifra(corpo), nova(Origem::Digitada, Destino::Atual))
        .expect("grava")
}

fn rev_de(corpo: &str) -> String {
    hash_do_texto(&canonico(&cifra(corpo)))
}

fn texto_da_cifra(bundle: &SongBundle) -> String {
    chordpro::write(bundle.song())
}

// ── o modelo: a gravação única ──────────────────────────────────────────────

#[test]
fn hash_do_texto_e_o_sha256_em_hex_minusculo() {
    assert_eq!(
        hash_do_texto("abc"),
        "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"
    );
    assert!(rev_valida(&hash_do_texto("qualquer")));
}

#[test]
fn so_o_hash_de_64_hex_minusculos_serve_de_nome_de_arquivo() {
    let bom = hash_do_texto("x");
    assert!(rev_valida(&bom));
    assert!(!rev_valida(&bom[..63]), "curto demais");
    assert!(!rev_valida(&format!("{bom}0")), "longo demais");
    assert!(!rev_valida(&bom.to_uppercase()), "maiúsculas");
    assert!(
        !rev_valida(&format!("../{}", &bom[3..])),
        "escapa do diretório"
    );
    assert!(!rev_valida(&bom.replace(&bom[..1], "g")), "fora do hex");
}

#[test]
fn os_codigos_de_origem_vao_e_voltam_e_o_desconhecido_nao_vira_outra() {
    for origem in [
        Origem::Anterior,
        Origem::Digitada,
        Origem::Colada,
        Origem::Arquivo,
        Origem::Gerada,
        Origem::Banda,
        Origem::Musicxml,
    ] {
        assert_eq!(Origem::de_codigo(origem.codigo()), Some(origem));
    }
    assert_eq!(Origem::de_codigo("inventada"), None);
    assert_eq!(Origem::de_codigo(""), None);
}

#[test]
fn gravar_o_texto_que_a_obra_ja_tem_nao_cria_historico() {
    let mut bundle = obra("texto");
    let resultado = gravar(&mut bundle, "texto");
    assert_eq!(resultado, ResultadoDaRevisao::Repetida(rev_de("texto")));
    assert!(
        bundle.historico().e_vazio(),
        "sem revisão vazia nem duplicada"
    );
}

#[test]
fn a_primeira_gravacao_guarda_o_que_a_obra_tinha_e_a_nova() {
    let mut bundle = obra("antes");
    let resultado = gravar(&mut bundle, "depois");

    assert_eq!(resultado, ResultadoDaRevisao::Criada(rev_de("depois")));
    let historico = bundle.historico();
    assert_eq!(historico.revisoes().len(), 2);
    let anterior = &historico.revisoes()[0];
    let depois = &historico.revisoes()[1];
    assert_eq!(anterior.rev(), rev_de("antes"));
    assert_eq!(anterior.origem(), Origem::Anterior);
    assert_eq!(anterior.pai(), None);
    assert_eq!(depois.rev(), rev_de("depois"));
    assert_eq!(depois.origem(), Origem::Digitada);
    assert_eq!(
        depois.pai(),
        Some(anterior.rev()),
        "o pai é o que estava em uso"
    );
    assert_eq!(historico.atual_rev(), Some(depois.rev()));
    assert_eq!(
        texto_da_cifra(&bundle),
        depois.texto(),
        "a música é a da atual"
    );
}

#[test]
fn o_pai_de_cada_revisao_e_a_que_estava_em_uso() {
    let mut bundle = obra("um");
    gravar(&mut bundle, "dois");
    gravar(&mut bundle, "tres");

    let revisoes = bundle.historico().revisoes();
    assert_eq!(revisoes[2].pai(), Some(rev_de("dois").as_str()));
    assert_eq!(revisoes[1].pai(), Some(rev_de("um").as_str()));
}

#[test]
fn regravar_como_atual_o_texto_pendente_da_banda_o_da_por_decidido() {
    let mut bundle = obra("minha");
    bundle
        .gravar_revisao(&cifra("da banda"), nova(Origem::Banda, Destino::Pendente))
        .expect("grava");
    let resultado = bundle
        .gravar_revisao(&cifra("da banda"), nova(Origem::Colada, Destino::Atual))
        .expect("grava");

    assert_eq!(resultado, ResultadoDaRevisao::Repetida(rev_de("da banda")));
    let revisao = bundle
        .historico()
        .buscar(&rev_de("da banda"))
        .expect("está");
    assert!(!revisao.e_pendente());
    assert_eq!(
        revisao.origem(),
        Origem::Banda,
        "a origem é a de quando chegou"
    );
    assert_eq!(
        bundle.historico().atual_rev(),
        Some(rev_de("da banda").as_str())
    );
}

#[test]
fn gravar_de_novo_o_mesmo_texto_nao_duplica() {
    let mut bundle = obra("antes");
    gravar(&mut bundle, "depois");
    let resultado = gravar(&mut bundle, "depois");

    assert_eq!(resultado, ResultadoDaRevisao::Repetida(rev_de("depois")));
    assert_eq!(bundle.historico().revisoes().len(), 2);
}

#[test]
fn gravar_um_texto_antigo_e_voltar_a_ele_sem_criar_revisao() {
    let mut bundle = obra("antes");
    gravar(&mut bundle, "depois");
    let resultado = gravar(&mut bundle, "antes");

    assert_eq!(resultado, ResultadoDaRevisao::Repetida(rev_de("antes")));
    assert_eq!(bundle.historico().revisoes().len(), 2);
    assert_eq!(
        bundle.historico().atual_rev(),
        Some(rev_de("antes").as_str())
    );
    assert_eq!(texto_da_cifra(&bundle), canonico(&cifra("antes")));
}

#[test]
fn a_revisao_gerada_entra_no_historico_sem_trocar_o_trabalho_do_musico() {
    let mut bundle = obra("meu trabalho");
    let resultado = bundle
        .gravar_revisao(
            &cifra("da análise"),
            nova(Origem::Gerada, Destino::Guardada),
        )
        .expect("grava");

    assert_eq!(resultado, ResultadoDaRevisao::Criada(rev_de("da análise")));
    let historico = bundle.historico();
    assert_eq!(historico.atual_rev(), Some(rev_de("meu trabalho").as_str()));
    assert_eq!(texto_da_cifra(&bundle), canonico(&cifra("meu trabalho")));
    let gerada = historico
        .buscar(&rev_de("da análise"))
        .expect("está no histórico");
    assert_eq!(gerada.origem(), Origem::Gerada);
    assert!(!gerada.e_pendente());
}

#[test]
fn a_revisao_da_banda_fica_pendente_ate_o_musico_decidir() {
    let mut bundle = obra("minha");
    bundle
        .gravar_revisao(
            &cifra("da banda"),
            nova(Origem::Banda, Destino::Pendente)
                .com_autor("a1b2")
                .com_em("2026-12-15T10:00:00Z"),
        )
        .expect("grava");
    let rev = rev_de("da banda");

    let recebida = bundle.historico().buscar(&rev).expect("recebida");
    assert!(recebida.e_pendente());
    assert_eq!(recebida.autor(), Some("a1b2"));
    assert_eq!(recebida.em(), Some("2026-12-15T10:00:00Z"));
    assert_eq!(
        texto_da_cifra(&bundle),
        canonico(&cifra("minha")),
        "não mexe na minha"
    );

    bundle.decidir_revisao(&rev).expect("decide");
    assert!(!bundle.historico().buscar(&rev).expect("segue").e_pendente());
    assert_eq!(
        texto_da_cifra(&bundle),
        canonico(&cifra("minha")),
        "manter a minha não adota"
    );
}

#[test]
fn adotar_a_revisao_da_banda_passa_a_ser_a_atual_e_a_musica() {
    let mut bundle = obra("minha");
    bundle
        .gravar_revisao(&cifra("da banda"), nova(Origem::Banda, Destino::Pendente))
        .expect("grava");
    let rev = rev_de("da banda");

    bundle.adotar_revisao(&rev).expect("adota");

    assert_eq!(bundle.historico().atual_rev(), Some(rev.as_str()));
    assert!(!bundle.historico().buscar(&rev).expect("está").e_pendente());
    assert_eq!(texto_da_cifra(&bundle), canonico(&cifra("da banda")));
}

#[test]
fn o_pai_declarado_por_quem_mandou_vence_o_padrao() {
    let mut bundle = obra("minha");
    let pai_dele = hash_do_texto("o texto de que ele partiu");
    bundle
        .gravar_revisao(
            &cifra("dele"),
            nova(Origem::Banda, Destino::Pendente).com_pai(pai_dele.clone()),
        )
        .expect("grava");

    let dele = bundle.historico().buscar(&rev_de("dele")).expect("está");
    assert_eq!(dele.pai(), Some(pai_dele.as_str()));
}

#[test]
fn texto_sem_titulo_ou_que_nao_parseia_e_recusado_e_a_obra_nao_muda() {
    let mut bundle = obra("antes");
    gravar(&mut bundle, "depois");
    let antes = bundle.clone();

    let sem_titulo = bundle.gravar_revisao("[C]so acorde\n", nova(Origem::Colada, Destino::Atual));
    assert!(matches!(sem_titulo, Err(BundleError::MissingTitle)));
    let invalido = bundle.gravar_revisao("{title: X\n", nova(Origem::Colada, Destino::Atual));
    assert!(invalido.is_err(), "ChordPro quebrado não vira revisão");
    let pai_ruim = bundle.gravar_revisao(
        &cifra("novo"),
        nova(Origem::Banda, Destino::Pendente).com_pai("../etc/passwd"),
    );
    assert!(matches!(pai_ruim, Err(BundleError::InvalidRevisionId(_))));

    assert_eq!(bundle, antes, "em erro, nada muda");
}

#[test]
fn a_revisao_nao_pode_ser_o_proprio_pai() {
    let rev = hash_do_texto("texto");
    let erro = Revisao::nova("texto", Some(rev.clone()), Origem::Digitada).expect_err("ciclo");
    assert!(matches!(erro, BundleError::RevisionCycle(r) if r == rev));
}

#[test]
fn com_song_sem_titulo_e_recusado_com_e_sem_historico() {
    let sem_titulo = ChordProParser::parse("{key: C}\n\n[C]texto\n").expect("parseia");

    let sem_historico = obra("a").com_song(sem_titulo.clone());
    assert!(matches!(sem_historico, Err(BundleError::MissingTitle)));

    let mut com_historico = obra("a");
    gravar(&mut com_historico, "b");
    assert!(matches!(
        com_historico.com_song(sem_titulo),
        Err(BundleError::MissingTitle)
    ));
}

#[test]
fn registrar_o_que_o_historico_ja_tem_nao_duplica_e_so_decide_se_for_a_atual() {
    let a = Revisao::nova("a", None, Origem::Digitada).expect("a");
    let b = Revisao::nova("b", Some(a.rev().to_owned()), Origem::Banda).expect("b");
    let mut historico = Historico::vazio();
    historico.registrar(a.clone(), Destino::Atual);
    historico.registrar(b.clone(), Destino::Pendente);

    historico.registrar(b.clone(), Destino::Guardada);
    assert!(
        historico.buscar(b.rev()).expect("b").e_pendente(),
        "guardar de novo não decide"
    );
    assert_eq!(historico.atual_rev(), Some(a.rev()));

    historico.registrar(b.clone(), Destino::Atual);
    assert_eq!(historico.revisoes().len(), 2, "não duplicou");
    assert!(
        !historico.buscar(b.rev()).expect("b").e_pendente(),
        "virar a atual decide"
    );
    assert_eq!(historico.atual_rev(), Some(b.rev()));
}

#[test]
fn com_song_sem_historico_troca_a_musica_e_nao_inventa_historico() {
    let bundle = obra("antes");
    let song = ChordProParser::parse(&cifra("trocada")).expect("parseia");
    let bundle = bundle.com_song(song).expect("troca");

    assert!(bundle.historico().e_vazio());
    assert_eq!(texto_da_cifra(&bundle), canonico(&cifra("trocada")));
}

#[test]
fn com_song_com_historico_registra_a_revisao_e_mantem_a_atual_em_dia() {
    let mut bundle = obra("antes");
    gravar(&mut bundle, "depois");
    let song = ChordProParser::parse(&cifra("terceira")).expect("parseia");
    let bundle = bundle.com_song(song).expect("troca");

    let historico = bundle.historico();
    assert_eq!(historico.revisoes().len(), 3);
    assert_eq!(historico.atual_rev(), Some(rev_de("terceira").as_str()));
    assert_eq!(
        historico.atual().expect("atual").texto(),
        texto_da_cifra(&bundle)
    );
}

#[test]
fn o_historico_reconstruido_recusa_repetida_atual_desconhecida_e_ciclo() {
    let a = Revisao::nova("a", None, Origem::Digitada).expect("a");
    let b = Revisao::nova("b", None, Origem::Digitada).expect("b");

    let repetida = Historico::de_partes(vec![a.clone(), a.clone()], Some(a.rev().to_owned()));
    assert!(matches!(repetida, Err(BundleError::DuplicateRevision(_))));

    let desconhecida = Historico::de_partes(vec![a.clone()], Some(b.rev().to_owned()));
    assert!(matches!(desconhecida, Err(BundleError::UnknownRevision(_))));

    let sem_atual = Historico::de_partes(vec![a.clone()], None);
    assert!(matches!(sem_atual, Err(BundleError::UnknownRevision(_))));

    // a → b → a: cada pai é o hash do texto da outra.
    let ciclo_a = Revisao::nova("a", Some(b.rev().to_owned()), Origem::Digitada).expect("a");
    let ciclo_b = Revisao::nova("b", Some(a.rev().to_owned()), Origem::Digitada).expect("b");
    let ciclo = Historico::de_partes(
        vec![ciclo_a.clone(), ciclo_b],
        Some(ciclo_a.rev().to_owned()),
    );
    assert!(matches!(ciclo, Err(BundleError::RevisionCycle(_))));

    // Pai que não está na lista (podado) não é ciclo.
    let orfa = Revisao::nova("c", Some(a.rev().to_owned()), Origem::Digitada).expect("c");
    assert!(Historico::de_partes(vec![orfa.clone()], Some(orfa.rev().to_owned())).is_ok());
}

// ── o modelo: apagar, fixar e a retenção ────────────────────────────────────

#[test]
fn apagar_recusa_a_atual_e_a_fixa_e_apaga_as_outras() {
    let mut bundle = obra("um");
    gravar(&mut bundle, "dois");
    gravar(&mut bundle, "tres");
    let atual = rev_de("tres");
    let fixa = rev_de("dois");
    bundle.fixar_revisao(&fixa, true).expect("fixa");

    assert!(matches!(
        bundle.apagar_revisao(&atual),
        Err(BundleError::RevisionInUse(_))
    ));
    assert!(matches!(
        bundle.apagar_revisao(&fixa),
        Err(BundleError::RevisionInUse(_))
    ));
    assert!(matches!(
        bundle.apagar_revisao(&hash_do_texto("não existe")),
        Err(BundleError::UnknownRevision(_))
    ));

    bundle
        .apagar_revisao(&rev_de("um"))
        .expect("apaga a antiga");
    assert!(bundle.historico().buscar(&rev_de("um")).is_none());

    bundle.fixar_revisao(&fixa, false).expect("solta");
    bundle.apagar_revisao(&fixa).expect("agora apaga");
    assert_eq!(bundle.historico().revisoes().len(), 1);
}

#[test]
fn o_limite_e_o_da_adr_vinte_por_obra() {
    assert_eq!(LIMITE_DE_REVISOES, 20, "ADR-0040, ponto 4");
}

#[test]
fn passou_do_limite_saem_as_mais_antigas_que_nao_estao_protegidas() {
    let mut bundle = obra("zero");
    for i in 1..=30 {
        gravar(&mut bundle, &format!("texto {i}"));
    }

    let historico = bundle.historico();
    assert_eq!(historico.revisoes().len(), LIMITE_DE_REVISOES);
    assert!(
        historico.buscar(&rev_de("zero")).is_none(),
        "a mais antiga saiu"
    );
    assert!(historico.buscar(&rev_de("texto 10")).is_none());
    assert!(
        historico.buscar(&rev_de("texto 11")).is_some(),
        "as 20 mais novas ficam"
    );
    assert_eq!(historico.atual_rev(), Some(rev_de("texto 30").as_str()));
}

#[test]
fn a_atual_a_fixa_e_a_pendente_nao_saem_por_limite() {
    let mut bundle = obra("zero");
    bundle
        .gravar_revisao(&cifra("da banda"), nova(Origem::Banda, Destino::Pendente))
        .expect("grava");
    gravar(&mut bundle, "texto 1");
    bundle
        .fixar_revisao(&rev_de("texto 1"), true)
        .expect("fixa");
    for i in 2..=40 {
        gravar(&mut bundle, &format!("texto {i}"));
    }

    let historico = bundle.historico();
    assert_eq!(historico.revisoes().len(), LIMITE_DE_REVISOES);
    assert!(
        historico
            .buscar(&rev_de("da banda"))
            .expect("pendente fica")
            .e_pendente()
    );
    assert!(
        historico
            .buscar(&rev_de("texto 1"))
            .expect("fixa fica")
            .fixa()
    );
    assert_eq!(historico.atual_rev(), Some(rev_de("texto 40").as_str()));
}

#[test]
fn se_so_sobram_protegidas_o_historico_passa_do_limite_e_nada_se_perde() {
    let mut bundle = obra("zero");
    let total = LIMITE_DE_REVISOES + 2;
    for i in 1..=total {
        gravar(&mut bundle, &format!("texto {i}"));
        bundle
            .fixar_revisao(&rev_de(&format!("texto {i}")), true)
            .expect("fixa");
    }

    let historico = bundle.historico();
    assert!(historico.revisoes().len() > LIMITE_DE_REVISOES);
    for i in 1..=total {
        assert!(
            historico.buscar(&rev_de(&format!("texto {i}"))).is_some(),
            "texto {i}"
        );
    }
}

#[test]
fn a_atual_nao_sai_nem_sendo_a_mais_antiga() {
    let mut bundle = obra("zero");
    for i in 1..LIMITE_DE_REVISOES {
        gravar(&mut bundle, &format!("texto {i}"));
    }
    // Voltar à mais antiga: ela é a atual, e as outras que chegam não a movem.
    let mais_antiga = bundle.historico().revisoes()[0].rev().to_owned();
    bundle.adotar_revisao(&mais_antiga).expect("volta");
    for i in 0..5 {
        bundle
            .gravar_revisao(
                &cifra(&format!("gerada {i}")),
                nova(Origem::Gerada, Destino::Guardada),
            )
            .expect("grava");
    }

    let historico = bundle.historico();
    assert_eq!(historico.revisoes().len(), LIMITE_DE_REVISOES);
    assert_eq!(historico.atual_rev(), Some(mais_antiga.as_str()));
    assert_eq!(
        historico
            .atual()
            .expect("a atual segue no histórico")
            .texto(),
        texto_da_cifra(&bundle)
    );
}

// ── a persistência ──────────────────────────────────────────────────────────

fn manifesto(dir: &Path) -> Value {
    serde_json::from_str(&fs::read_to_string(dir.join(MANIFEST_FILE)).expect("lê")).expect("json")
}

fn grava_manifesto(dir: &Path, valor: &Value) {
    fs::write(
        dir.join(MANIFEST_FILE),
        serde_json::to_string_pretty(valor).expect("json"),
    )
    .expect("grava");
}

fn salvar(dir: &Path, bundle: &SongBundle) {
    bundle_store::save_bundle(dir, bundle, Some("2026-12-15T10:00:00Z")).expect("salva");
}

fn obra_com_historico() -> SongBundle {
    let mut bundle = obra("antes");
    bundle
        .gravar_revisao(
            &cifra("depois"),
            nova(Origem::Colada, Destino::Atual)
                .com_autor("eu")
                .com_em("2026-12-15T09:00:00Z")
                .com_rotulo("domingo"),
        )
        .expect("grava");
    bundle
        .gravar_revisao(
            &cifra("da banda"),
            nova(Origem::Banda, Destino::Pendente).com_autor("a1b2"),
        )
        .expect("grava");
    bundle.fixar_revisao(&rev_de("antes"), true).expect("fixa");
    bundle
}

fn arquivos_de_revisao(dir: &Path) -> Vec<String> {
    let mut nomes: Vec<String> = fs::read_dir(dir.join(REVISION_DIR))
        .map(|entradas| {
            entradas
                .map(|e| {
                    e.expect("entrada")
                        .file_name()
                        .to_string_lossy()
                        .into_owned()
                })
                .collect()
        })
        .unwrap_or_default();
    nomes.sort();
    nomes
}

#[test]
fn obra_sem_historico_grava_como_sempre_gravou() {
    let scratch = Scratch::new("sem-historico");
    let dir = scratch.path().join("santo");
    salvar(&dir, &obra("texto"));

    let json = manifesto(&dir);
    assert_eq!(json["schema_version"], SCHEMA_VERSION);
    assert!(
        json.get("revisoes").is_none(),
        "nenhum campo novo no manifesto"
    );
    assert!(json.get("atual").is_none());
    assert!(!dir.join(REVISION_DIR).exists(), "nenhuma pasta nova");
    assert_eq!(json["files"], json!([SONG_FILE]));
}

#[test]
fn obra_com_historico_vai_e_volta_inteira() {
    let scratch = Scratch::new("vai-e-volta");
    let dir = scratch.path().join("santo");
    let bundle = obra_com_historico();
    let manifest = bundle_store::save_bundle(&dir, &bundle, None).expect("salva");

    assert_eq!(manifest.schema_version, SCHEMA_VERSION_COM_HISTORICO);
    assert_eq!(
        manifesto(&dir)["schema_version"],
        SCHEMA_VERSION_COM_HISTORICO
    );
    assert_eq!(manifest.revisoes.len(), 3);
    assert_eq!(manifest.atual.as_deref(), Some(rev_de("depois").as_str()));
    for revisao in bundle.historico().revisoes() {
        assert!(manifest.files.contains(&caminho_da_revisao(revisao.rev())));
    }
    assert_eq!(
        fs::read_to_string(dir.join(SONG_FILE)).expect("lê"),
        bundle.historico().atual().expect("atual").texto(),
        "song.cho é o texto da atual, byte a byte"
    );

    let lida = bundle_store::load_bundle(&dir).expect("carrega");
    assert_eq!(
        lida.historico(),
        bundle.historico(),
        "tudo volta: texto, pai, origem, autor, data, rótulo, flags"
    );
    assert_eq!(texto_da_cifra(&lida), texto_da_cifra(&bundle));
}

#[test]
fn manifesto_v3_antigo_carrega_sem_historico_e_a_primeira_gravacao_o_cria() {
    let scratch = Scratch::new("v3-antigo");
    let dir = scratch.path().join("santo");
    fs::create_dir_all(&dir).expect("dir");
    grava_manifesto(
        &dir,
        &json!({"schema_version": 3, "id": "santo", "updated_at": null, "files": ["song.cho"]}),
    );
    fs::write(dir.join(SONG_FILE), cifra("antiga")).expect("song");

    let mut lida = bundle_store::load_bundle(&dir).expect("v3 carrega");
    assert!(
        lida.historico().e_vazio(),
        "obra antiga é uma revisão implícita"
    );

    gravar(&mut lida, "nova");
    salvar(&dir, &lida);

    let relida = bundle_store::load_bundle(&dir).expect("carrega");
    let revisoes = relida.historico().revisoes();
    assert_eq!(revisoes.len(), 2);
    assert_eq!(revisoes[0].origem(), Origem::Anterior);
    assert_eq!(revisoes[0].texto(), canonico(&cifra("antiga")));
    assert_eq!(revisoes[1].pai(), Some(revisoes[0].rev()));
}

#[test]
fn manifesto_mais_novo_que_o_historico_e_recusado() {
    let scratch = Scratch::new("v5");
    let dir = scratch.path().join("santo");
    fs::create_dir_all(&dir).expect("dir");
    grava_manifesto(
        &dir,
        &json!({"schema_version": SCHEMA_VERSION_COM_HISTORICO + 1, "id": "santo", "files": ["song.cho"]}),
    );
    fs::write(dir.join(SONG_FILE), cifra("x")).expect("song");

    match bundle_store::load_bundle(&dir).expect_err("recusa") {
        StoreError::UnsupportedSchema { found, supported } => {
            assert_eq!(found, SCHEMA_VERSION_COM_HISTORICO + 1);
            assert_eq!(supported, SCHEMA_VERSION_COM_HISTORICO);
        }
        outro => panic!("esperava UnsupportedSchema, veio {outro:?}"),
    }
}

#[test]
fn o_indice_da_biblioteca_e_as_agendas_seguem_na_versao_antiga() {
    let scratch = Scratch::new("indice");
    let mut biblioteca = Library::new();
    biblioteca.add(obra_com_historico()).expect("add");
    for bundle in biblioteca.iter() {
        salvar(&scratch.path().join(bundle.id().as_str()), bundle);
    }
    bundle_store::save_library(scratch.path(), &biblioteca).expect("índice");

    let indice: Value = serde_json::from_str(
        &fs::read_to_string(scratch.path().join(bundle_store::LIBRARY_FILE)).expect("lê"),
    )
    .expect("json");
    assert_eq!(
        indice["schema_version"], SCHEMA_VERSION,
        "um build antigo ainda lê o índice"
    );

    let lida = bundle_store::load_library(scratch.path()).expect("carrega");
    let santo = lida.get(&SongId::new("santo").expect("id")).expect("está");
    assert_eq!(santo.historico().revisoes().len(), 3);
}

#[test]
fn a_poda_leva_o_arquivo_da_revisao_e_a_obra_segue_legivel() {
    let scratch = Scratch::new("poda");
    let dir = scratch.path().join("santo");
    let mut bundle = obra("zero");
    for i in 1..=(LIMITE_DE_REVISOES + 8) {
        gravar(&mut bundle, &format!("texto {i}"));
        salvar(&dir, &bundle);
    }

    let nomes = arquivos_de_revisao(&dir);
    assert_eq!(
        nomes.len(),
        LIMITE_DE_REVISOES,
        "um arquivo por revisão que ficou"
    );
    assert!(
        !nomes.contains(&format!("{}.cho", rev_de("zero"))),
        "a que saiu levou o arquivo"
    );
    let lida = bundle_store::load_bundle(&dir).expect("segue legível");
    assert_eq!(lida.historico().revisoes().len(), LIMITE_DE_REVISOES);
    assert!(
        lida.historico().revisoes()[0]
            .pai()
            .is_some_and(|pai| lida.historico().buscar(pai).is_none()),
        "o pai da mais antiga que ficou foi podado e isso não é erro"
    );
}

#[test]
fn guardar_o_resto_da_obra_junto_com_o_historico() {
    let scratch = Scratch::new("resto");
    let dir = scratch.path().join("santo");
    let versao = Versao::nova()
        .da_obra("santo")
        .com_tom("D")
        .com_gravacao(Gravacao::nova("ab".repeat(32), "/audio/santo.flac"));
    let mut bundle = obra("antes")
        .com_musicxml("<score-partwise/>")
        .com_tablatura(Tablatura::nova("solo", "<GPIF/>").expect("tab"))
        .expect("tab")
        .com_versao(versao.clone());
    gravar(&mut bundle, "depois");
    salvar(&dir, &bundle);

    let lida = bundle_store::load_bundle(&dir).expect("carrega");
    assert_eq!(lida.musicxml(), Some("<score-partwise/>"));
    assert_eq!(lida.tabs().len(), 1);
    assert_eq!(lida.versao(), &versao);
    assert_eq!(lida.historico(), bundle.historico());
}

#[test]
fn exportar_a_obra_leva_o_historico() {
    let scratch = Scratch::new("exporta");
    let dir = scratch.path().join("santo");
    let copia = scratch.path().join("copia");
    let bundle = obra_com_historico();
    salvar(&dir, &bundle);

    bundle_store::export_bundle(&dir, &copia).expect("exporta");

    let lida = bundle_store::load_bundle(&copia).expect("a cópia carrega");
    assert_eq!(lida.historico(), bundle.historico());
}

// ── a persistência: o que a leitura recusa ─────────────────────────────────

fn salva_obra_com_historico(nome: &str) -> (Scratch, PathBuf, SongBundle) {
    let scratch = Scratch::new(nome);
    let dir = scratch.path().join("santo");
    let bundle = obra_com_historico();
    salvar(&dir, &bundle);
    (scratch, dir, bundle)
}

fn motivo(erro: StoreError) -> &'static str {
    match erro {
        StoreError::RevisionIntegrity { motivo, .. } => motivo,
        outro => panic!("esperava RevisionIntegrity, veio {outro:?}"),
    }
}

#[test]
fn texto_de_revisao_adulterado_e_recusado() {
    let (_scratch, dir, _) = salva_obra_com_historico("adulterada");
    let alvo = dir.join(caminho_da_revisao(&rev_de("da banda")));
    fs::write(&alvo, canonico(&cifra("outra coisa"))).expect("adultera");

    let erro = bundle_store::load_bundle(&dir).expect_err("recusa");
    assert_eq!(motivo(erro), "text does not hash to the revision id");
}

#[test]
fn revisao_sem_arquivo_em_disco_e_recusada() {
    let (_scratch, dir, _) = salva_obra_com_historico("sem-arquivo");
    fs::remove_file(dir.join(caminho_da_revisao(&rev_de("da banda")))).expect("remove");

    let erro = bundle_store::load_bundle(&dir).expect_err("recusa");
    assert!(matches!(erro, StoreError::MissingFile { .. }), "{erro:?}");
}

#[test]
fn revisao_fora_do_inventario_e_recusada() {
    let (_scratch, dir, _) = salva_obra_com_historico("fora-do-inventario");
    let rev = rev_de("da banda");
    let mut json = manifesto(&dir);
    let sem: Vec<Value> = json["files"]
        .as_array()
        .expect("files")
        .iter()
        .filter(|f| f.as_str() != Some(caminho_da_revisao(&rev).as_str()))
        .cloned()
        .collect();
    json["files"] = Value::from(sem);
    grava_manifesto(&dir, &json);

    let erro = bundle_store::load_bundle(&dir).expect_err("recusa");
    assert_eq!(motivo(erro), "revision is not declared in files");
}

#[test]
fn texto_declarado_sem_entrada_no_manifesto_e_recusado() {
    let (_scratch, dir, _) = salva_obra_com_historico("sem-entrada");
    let extra = hash_do_texto("extra");
    fs::write(dir.join(caminho_da_revisao(&extra)), "extra").expect("escreve");
    let mut json = manifesto(&dir);
    json["files"]
        .as_array_mut()
        .expect("files")
        .push(Value::from(caminho_da_revisao(&extra)));
    grava_manifesto(&dir, &json);

    let erro = bundle_store::load_bundle(&dir).expect_err("recusa");
    assert_eq!(
        motivo(erro),
        "revision text declared without a manifest entry"
    );
}

#[test]
fn origem_desconhecida_e_recusada() {
    let (_scratch, dir, _) = salva_obra_com_historico("origem");
    let mut json = manifesto(&dir);
    json["revisoes"][0]["origem"] = Value::from("inventada");
    grava_manifesto(&dir, &json);

    let erro = bundle_store::load_bundle(&dir).expect_err("recusa");
    assert_eq!(motivo(erro), "unknown origin");
}

#[test]
fn atual_que_nao_esta_no_historico_e_recusada() {
    let (_scratch, dir, _) = salva_obra_com_historico("atual-fantasma");
    let mut json = manifesto(&dir);
    json["atual"] = Value::from(hash_do_texto("fantasma"));
    grava_manifesto(&dir, &json);

    let erro = bundle_store::load_bundle(&dir).expect_err("recusa");
    assert!(
        matches!(erro, StoreError::Bundle(BundleError::UnknownRevision(_))),
        "{erro:?}"
    );
}

#[test]
fn atual_sem_nenhuma_revisao_e_recusada() {
    let scratch = Scratch::new("atual-solta");
    let dir = scratch.path().join("santo");
    fs::create_dir_all(&dir).expect("dir");
    grava_manifesto(
        &dir,
        &json!({
            "schema_version": SCHEMA_VERSION_COM_HISTORICO, "id": "santo", "files": ["song.cho"],
            "atual": hash_do_texto("x"),
        }),
    );
    fs::write(dir.join(SONG_FILE), cifra("x")).expect("song");

    let erro = bundle_store::load_bundle(&dir).expect_err("recusa");
    assert_eq!(
        motivo(erro),
        "atual declared but the manifest lists no revisions"
    );
}

#[test]
fn id_de_revisao_que_escapa_do_diretorio_e_recusado() {
    let (_scratch, dir, _) = salva_obra_com_historico("id-ruim");
    let mut json = manifesto(&dir);
    json["revisoes"][0]["rev"] = Value::from("../../fora");
    grava_manifesto(&dir, &json);

    let erro = bundle_store::load_bundle(&dir).expect_err("recusa");
    assert!(
        matches!(erro, StoreError::Bundle(BundleError::InvalidRevisionId(_))),
        "{erro:?}"
    );
}

#[test]
fn declarar_em_revisoes_um_nome_que_nao_e_hash_e_recusado() {
    let (_scratch, dir, _) = salva_obra_com_historico("nome-sem-hash");
    fs::write(dir.join(REVISION_DIR).join("notas.cho"), "do músico").expect("escreve");
    let mut json = manifesto(&dir);
    json["files"]
        .as_array_mut()
        .expect("files")
        .push(Value::from("revisoes/notas.cho"));
    grava_manifesto(&dir, &json);

    let erro = bundle_store::load_bundle(&dir).expect_err("recusa");
    assert!(
        matches!(erro, StoreError::UnsupportedFile { .. }),
        "{erro:?}"
    );
}

#[test]
fn texto_de_revisao_declarado_numa_obra_sem_historico_e_recusado() {
    let scratch = Scratch::new("historico-vazio");
    let dir = scratch.path().join("santo");
    fs::create_dir_all(dir.join(REVISION_DIR)).expect("dir");
    let rev = hash_do_texto("solto");
    fs::write(dir.join(caminho_da_revisao(&rev)), "solto").expect("texto");
    grava_manifesto(
        &dir,
        &json!({
            "schema_version": SCHEMA_VERSION_COM_HISTORICO, "id": "santo",
            "files": ["song.cho", caminho_da_revisao(&rev)],
        }),
    );
    fs::write(dir.join(SONG_FILE), cifra("x")).expect("song");

    let erro = bundle_store::load_bundle(&dir).expect_err("recusa");
    assert_eq!(
        motivo(erro),
        "revision text declared without a manifest entry"
    );
}

#[test]
fn song_cho_que_nao_e_texto_de_nenhuma_revisao_e_recusado() {
    let (_scratch, dir, _) = salva_obra_com_historico("song-estranho");
    fs::write(dir.join(SONG_FILE), cifra("editado por fora")).expect("edita");

    let erro = bundle_store::load_bundle(&dir).expect_err("recusa");
    assert_eq!(motivo(erro), "song.cho is not the text of any revision");
}

#[test]
fn gravacao_cortada_entre_o_manifesto_e_o_song_cho_vale_o_que_o_leitor_via() {
    let (_scratch, dir, bundle) = salva_obra_com_historico("cortada");
    // O manifesto já aponta para "depois"; o corte deixou o song.cho em "antes".
    let anterior = bundle
        .historico()
        .buscar(&rev_de("antes"))
        .expect("antes")
        .texto()
        .to_owned();
    fs::write(dir.join(SONG_FILE), &anterior).expect("simula o corte");

    let lida = bundle_store::load_bundle(&dir).expect("não brica a obra");

    assert_eq!(lida.historico().atual_rev(), Some(rev_de("antes").as_str()));
    assert_eq!(texto_da_cifra(&lida), anterior);
    assert_eq!(lida.historico().revisoes().len(), 3, "nada some");
}

#[test]
fn sobra_de_gravacao_cortada_em_revisoes_nao_impede_ler_e_o_proximo_salvamento_a_apaga() {
    let (_scratch, dir, bundle) = salva_obra_com_historico("sobra");
    let sobra = dir.join(caminho_da_revisao(&hash_do_texto("texto que nunca entrou")));
    fs::write(&sobra, "texto que nunca entrou").expect("sobra");

    let lida = bundle_store::load_bundle(&dir).expect("a sobra não reprova");
    assert_eq!(lida.historico(), bundle.historico());

    salvar(&dir, &lida);
    assert!(
        !sobra.exists(),
        "o salvamento limpa o que nenhuma revisão explica"
    );
    assert_eq!(arquivos_de_revisao(&dir).len(), 3);
}

#[test]
fn arquivo_estranho_em_revisoes_e_recusado_e_nunca_apagado() {
    let (_scratch, dir, _) = salva_obra_com_historico("estranho");
    // Tem a extensão de revisão, mas o nome não é um hash: não é revisão de ninguém.
    let estranho = dir.join(REVISION_DIR).join("notas.cho");
    fs::write(&estranho, "do músico").expect("escreve");

    let erro = bundle_store::load_bundle(&dir).expect_err("recusa");
    assert!(
        matches!(erro, StoreError::UndeclaredFile { .. }),
        "{erro:?}"
    );

    fs::remove_file(&estranho).expect("tira para salvar");
    fs::write(&estranho, "do músico").expect("volta");
    let bundle = obra_com_historico();
    // O salvamento só apaga nome de revisão: o que não é, fica onde está.
    salvar(&dir, &bundle);
    assert!(estranho.exists(), "limpar não leva o que não é revisão");
}

// ── a premissa do hash ──────────────────────────────────────────────────────

#[test]
fn escrever_depois_de_ler_e_escrever_de_novo_da_o_mesmo_texto() {
    // A identidade da revisão é o hash do texto escrito: se escrever-ler-escrever
    // mudasse o texto, abrir e salvar sem mexer criaria revisão sozinho.
    let golden = Path::new(env!("CARGO_MANIFEST_DIR")).join("tests/golden_chordpro");
    let mut vistos = 0;
    for entrada in fs::read_dir(golden).expect("fixtures") {
        let caminho = entrada.expect("entrada").path();
        if caminho.extension().is_none_or(|e| e != "cho") {
            continue;
        }
        let fonte = fs::read_to_string(&caminho).expect("lê");
        let primeiro = canonico(&fonte);
        assert_eq!(canonico(&primeiro), primeiro, "{}", caminho.display());

        let Ok(song) = ChordProParser::parse(&fonte) else {
            continue;
        };
        if song
            .metadata
            .get("title")
            .is_none_or(|t| t.trim().is_empty())
        {
            continue;
        }
        let mut bundle = SongBundle::new(SongId::new("x").expect("id"), song).expect("título");
        let resultado = bundle
            .gravar_revisao(&fonte, nova(Origem::Arquivo, Destino::Atual))
            .expect("grava");
        assert!(
            matches!(resultado, ResultadoDaRevisao::Repetida(_)),
            "abrir e regravar sem mexer não cria revisão: {}",
            caminho.display()
        );
        vistos += 1;
    }
    assert!(
        vistos >= 3,
        "a premissa foi conferida em fixtures de verdade ({vistos})"
    );
}
