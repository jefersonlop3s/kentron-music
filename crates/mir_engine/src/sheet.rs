//! Monta a cifra: `Song` do domínio a partir do relatório e da letra alinhada.
//!
//! A colocação do acorde é **mecânica e independente de o nome do acorde estar
//! certo**: o tempo de cada acorde dentro da linha alinhada vira índice de sílaba
//! (ADR-0012 §3). Se o acorde detectado é candidato, a *posição* dele sobre a
//! letra continua sendo a posição que o áudio indica.
//!
//! A saída é `notation_bundle::chordpro::Song` — o mesmo objeto que o app já
//! desenha. Não há formato paralelo a manter.

use std::collections::HashMap;

use notation_bundle::chordpro::{ChordPlacement, Line, Section, Song};

use crate::lyrics::{Fonograma, LinhaAlinhada, Origem, Veredito, silabas, veredito_pd};
use crate::report::Report;

/// Ficha da cifra: a **obra** e a **gravação**, que são coisas diferentes
/// (ADR-0012). O título batiza o arquivo; a origem responde pelo texto; o
/// fonograma diz de quem é o áudio analisado.
#[derive(Debug, Clone)]
pub struct Ficha {
    pub titulo: String,
    pub origem: Origem,
    /// Gravação analisada. `None` = não declarada, e a cifra diz isso.
    pub fonograma: Option<Fonograma>,
    /// Ano corrente, para a regra de domínio público ser explícita e testável.
    pub ano_corrente: u16,
}

/// O nome **estrutural** da seção na cifra: `Seção A`, `Seção B`…
///
/// Os rótulos semânticos que o analisador infere por posição e recorrência
/// (`introducao`, `refrao_candidato`, `secao_repetida`, `interludio_candidato`)
/// **não entram aqui**: heurística não afirma papel de seção. Quem decide o
/// papel depois da cifra pronta é a análise de letra + acordes (LLM, quando
/// houver), e até então a cifra só mostra a letra de seção que a estrutura
/// mediu. Sem trecho (`?`), numera-se por ordem de aparição.
fn nome_da_secao(trecho: &str, indice: usize) -> String {
    let trecho = trecho.trim();
    if trecho.is_empty() || trecho == "?" {
        format!("Seção {}", indice + 1)
    } else {
        format!("Seção {trecho}")
    }
}

/// Monta a cifra com letra e acordes.
///
/// A procedência viaja na cifra em **dois eixos** (ADR-0012): `lyrics_source` +
/// `work_status` para a obra, `recording_source` para a gravação, e
/// `lyrics_scope` para onde ela pode circular. Ninguém deve confundir texto do
/// usuário com domínio público, nem obra de 1822 com a gravação de ontem.
#[must_use]
pub fn montar(relatorio: &Report, alinhadas: &[LinhaAlinhada], ficha: &Ficha) -> Song {
    let mut metadata: HashMap<String, String> = HashMap::new();
    metadata.insert("title".to_owned(), ficha.titulo.clone());
    metadata.insert("key".to_owned(), relatorio.tonalidade.rotulo().to_owned());
    metadata.insert("tempo".to_owned(), format!("{:.0}", relatorio.tempo.bpm));
    metadata.insert(
        "duration".to_owned(),
        format!("{:.0}", relatorio.audio.duracao_s),
    );
    metadata.insert("source".to_owned(), "mir_engine".to_owned());
    // O compasso **não** entra como `time`. O nome do motor acerta 1 de 8 no
    // gabarito independente de `David Bennett` — gravá-lo como fato seria pior
    // que não gravar. A leitura vai como **comentário**, e `{time: …}` fica para
    // o músico: a diretiva é a decisão dele, não o palpite do motor.
    let mut comentario = relatorio.compasso.leitura.sugestao();
    // A **grade** entra aqui quando — e só quando — ela é **confiável**
    // (`Compasso::grade_confiavel`): quantos compassos, de quantos segundos. É o
    // que o músico precisa para contar a barra, e é o que o motor **tem** (a
    // barra em segundos, não o nome). Sem grade confiável, nada de barra: contar
    // errado é pior que não contar, e o `time` continua sendo decisão do músico.
    if relatorio.compasso.grade_confiavel() && relatorio.compasso.compasso_s > 0.0 {
        let barra = relatorio.compasso.compasso_s;
        let total = ((relatorio.audio.duracao_s - relatorio.compasso.inicio_s) / barra)
            .floor()
            .max(0.0);
        if !comentario.is_empty() {
            comentario.push_str(" · ");
        }
        comentario.push_str(&format!("grade: {total:.0} compassos de {barra:.2} s"));
    }
    if !comentario.is_empty() {
        metadata.insert("comment".to_owned(), comentario);
    }
    metadata.insert("lyrics_source".to_owned(), ficha.origem.descricao());
    metadata.insert(
        "lyrics_scope".to_owned(),
        ficha.origem.escopo().nome().to_owned(),
    );
    if let Some(obra) = obra_da_origem(&ficha.origem) {
        // O veredito sai **com a regra** que o produziu: quem lê a cifra sabe por
        // que ela é de domínio público, e em que jurisdição.
        let veredito = veredito_pd(obra, crate::lyrics::Jurisdicao::Brasil, ficha.ano_corrente);
        metadata.insert("work_status".to_owned(), veredito.resumo());
        if let Veredito::Indeterminado { motivo } = veredito {
            metadata.insert("work_note".to_owned(), motivo);
        }
    }
    match &ficha.fonograma {
        Some(fonograma) => {
            let mut descricao = fonograma.descricao.clone();
            if let Some(ano) = fonograma.ano {
                descricao = format!("{descricao}; {ano}");
            }
            if let Some(titular) = &fonograma.titular {
                descricao = format!("{descricao}; titular: {titular}");
            }
            metadata.insert("recording_source".to_owned(), descricao);
        }
        // Sem fonograma declarado, a cifra **diz que não sabe** — não omite.
        None => {
            metadata.insert(
                "recording_source".to_owned(),
                "não declarada (gravação não é obra: tem titular próprio)".to_owned(),
            );
        }
    }

    let mut sections: Vec<Section> = Vec::new();

    // Instrumental antes da primeira linha cantada: aparece como seção, porque
    // o músico precisa saber que não errou a contagem de compasso.
    if let Some(primeira) = alinhadas.first() {
        let introducao = acordes_no_intervalo(relatorio, 0.0, primeira.inicio_s);
        if !introducao.is_empty() {
            sections.push(Section {
                name: Some("Introdução · só instrumento".to_owned()),
                lines: vec![Line {
                    chords: introducao,
                    text: String::new(),
                }],
            });
        }
    }

    // Agrupa linhas consecutivas do mesmo trecho numa seção da cifra.
    let mut inicio = 0usize;
    let mut numero_da_secao = 0usize;
    while inicio < alinhadas.len() {
        let mut fim = inicio + 1;
        while fim < alinhadas.len() && alinhadas[fim].trecho == alinhadas[inicio].trecho {
            fim += 1;
        }
        let grupo = &alinhadas[inicio..fim];
        let nome = nome_da_secao(&grupo[0].trecho, numero_da_secao);
        numero_da_secao += 1;
        sections.push(Section {
            name: Some(nome),
            lines: grupo
                .iter()
                .map(|linha| Line {
                    chords: acordes_da_linha(relatorio, linha),
                    text: linha.texto.clone(),
                })
                .collect(),
        });
        inicio = fim;
    }

    Song { metadata, sections }
}

/// As barras que caem dentro de uma linha, na **régua da linha**: a posição de
/// sílaba onde o músico tem de traçá-las — a mesma régua em que os acordes já caem.
///
/// A régua do tempo é o **`compasso_s`** — a duração da barra em segundos —, que é
/// o invariante: o **nome** do compasso erra 7 de 8 no gabarito independente, mas
/// a duração da barra o áudio fixa (`crate::compasso`, doc de `compasso_s`).
///
/// E a grade só sai quando é **confiável** ([`crate::compasso::Compasso::grade_confiavel`]):
/// barra no **nível errado** é pior que barra nenhuma — o músico conta e canta
/// errado. É a mesma disciplina do `time`, que também não é gravado por palpite.
///
/// Vetor vazio quando a grade não é confiável, quando a linha não tem sílaba, ou
/// quando nenhuma barra cai dentro dela.
#[must_use]
pub fn barras_da_linha(relatorio: &Report, linha: &LinhaAlinhada) -> Vec<usize> {
    let compasso = &relatorio.compasso;
    if !compasso.grade_confiavel() || compasso.compasso_s <= 0.0 {
        return Vec::new();
    }
    let inicios = silabas(&linha.texto);
    if inicios.is_empty() {
        return Vec::new();
    }
    let duracao = (linha.fim_s - linha.inicio_s).max(0.001);
    let limite = linha.texto.chars().count();
    let barra = compasso.compasso_s;
    // A **primeira barra depois** do começo da linha: a barra que coincide com o
    // começo da linha é o começo dela, não uma marca.
    let mut n = ((linha.inicio_s - compasso.inicio_s) / barra + 0.001).floor() + 1.0;
    let mut posicoes = Vec::new();
    loop {
        let t = compasso.inicio_s + n * barra;
        if t >= linha.fim_s || n > 10_000.0 {
            break;
        }
        let relativo = ((t - linha.inicio_s) / duracao).clamp(0.0, 0.999);
        let indice = ((relativo * inicios.len() as f32) as usize).min(inicios.len() - 1);
        posicoes.push(inicios[indice].min(limite));
        n += 1.0;
    }
    posicoes
}

/// A cifra em texto com as **barras traçadas** na letra (E-005 F4.1).
///
/// Onde [`barras_da_linha`] dá as **posições**, esta insere o `|` na **régua da
/// linha** — a mesma em que os acordes caem —, e só quando a grade é confiável
/// (senão a linha sai sem barra). É a cifra que o músico conta; o `time` continua
/// decisão dele.
#[must_use]
pub fn cifra_com_barras(relatorio: &Report, alinhadas: &[LinhaAlinhada], ficha: &Ficha) -> String {
    let mut saida = format!("{{title: {}}}\n", ficha.titulo);
    saida.push_str(&format!("{{key: {}}}\n", relatorio.tonalidade.rotulo()));
    saida.push_str(&format!("{{tempo: {:.0}}}\n\n", relatorio.tempo.bpm));
    for linha in alinhadas {
        saida.push_str(&com_barras(
            &linha.texto,
            &barras_da_linha(relatorio, linha),
        ));
        saida.push('\n');
    }
    saida
}

/// O que a cifra **só de acordes** precisa do relatório — sem letra.
pub struct CifraDeAcordes<'a> {
    /// Título da obra (o da versão, não o do arquivo).
    pub titulo: &'a str,
    /// Tom lido (`—` quando não há evidência).
    pub tom: &'a str,
    /// Andamento lido.
    pub bpm: f32,
    /// Compasso sugerido (ex.: `4/4`), quando o motor decidiu.
    pub compasso: Option<&'a str>,
    /// Os acordes no tempo: `(inicio_s, acorde)`.
    pub acordes: &'a [(f32, String)],
    /// As seções: `(inicio_s, fim_s, rótulo)`.
    pub secoes: &'a [(f32, f32, Option<String>)],
}

/// A cifra **de acordes** (sem letra): o que o import salva para a obra não ficar
/// sem notação.
///
/// Existe porque o import persistia a gravação e a obra abria **vazia** — o dono
/// cobrou "cadê a cifra?" em 2026-12-02. O motor já lê os acordes; aqui eles viram
/// ChordPro de verdade (título, tom, andamento, seções), e a tela do leitor
/// desenha o que ela já sabe desenhar.
#[must_use]
pub fn cifra_de_acordes(cifra: &CifraDeAcordes<'_>) -> String {
    let mut saida = format!("{{title: {}}}\n", cifra.titulo);
    saida.push_str(&format!("{{key: {}}}\n", cifra.tom));
    saida.push_str(&format!("{{tempo: {:.0}}}\n", cifra.bpm));
    if let Some(compasso) = cifra.compasso {
        saida.push_str(&format!("{{time: {compasso}}}\n"));
    }
    saida.push('\n');

    let secoes: Vec<(f32, f32, Option<String>)> = if cifra.secoes.is_empty() {
        // Sem seções: um bloco só com tudo (a tela não inventa estrutura).
        let fim = cifra.acordes.last().map_or(0.0, |(inicio, _)| inicio + 4.0);
        vec![(0.0, fim, None)]
    } else {
        cifra.secoes.to_vec()
    };

    for (indice, (inicio, fim, rotulo)) in secoes.iter().enumerate() {
        let nome = rotulo
            .clone()
            .filter(|r| !r.trim().is_empty())
            .unwrap_or_else(|| format!("Parte {}", indice + 1));
        saida.push_str(&format!("[{nome}]\n"));
        let mut na_linha = 0usize;
        let mut anterior: Option<&str> = None;
        for (quando, acorde) in cifra.acordes {
            if *quando < *inicio || *quando >= *fim {
                continue;
            }
            // Repetir o mesmo acorde em sequência não diz nada na cifra.
            if anterior == Some(acorde.as_str()) {
                continue;
            }
            anterior = Some(acorde.as_str());
            saida.push_str(&format!("[{acorde}] "));
            na_linha += 1;
            if na_linha == 4 {
                saida.push('\n');
                na_linha = 0;
            }
        }
        if na_linha != 0 {
            saida.push('\n');
        }
        saida.push('\n');
    }
    saida
}

/// Insere o `|` na posição de cada barra (na régua de caractere da linha).
fn com_barras(texto: &str, barras: &[usize]) -> String {
    if barras.is_empty() {
        return texto.to_owned();
    }
    let mut saida = String::new();
    for (indice, caractere) in texto.chars().enumerate() {
        if barras.contains(&indice) {
            saida.push('|');
        }
        saida.push(caractere);
    }
    saida.push('|');
    saida
}

/// Quantos bytes a **raiz** de um nome de acorde ocupa: a letra e **todos** os
/// acidentes que a seguem (`F##` = 3, `Bbb` = 3, `C#` = 2, `D` = 1).
///
/// Antes o código assumia **um** acidente e `F##` era lido como `F#` + sufixo
/// `#` — o acidente duplo virava ruído no sufixo (medido nas fixtures de
/// 2026-12-10: `F##` transposto por 0 saía `Gb#`).
fn tamanho_da_raiz(nome: &str) -> usize {
    let bytes = nome.as_bytes();
    let mut n = 1usize;
    while n < bytes.len() && (bytes[n] == b'#' || bytes[n] == b'b') {
        n += 1;
    }
    n
}

/// Acordes de um intervalo qualquer, já sem repetir vizinho.
/// O nome **transposto** pelo grau: a raiz e o baixo da barra mudam de classe; a
/// qualidade fica. `D9/F#` (grau 0 em D) em C vira **`C9/E`**.
#[must_use]
pub fn transpor_nome(nome: &str, grau: u8, de: usize, para: usize) -> String {
    let novo = (para + usize::from(grau)) % 12;
    let raiz_len = tamanho_da_raiz(nome);
    let resto = &nome[raiz_len.min(nome.len())..];
    // A barra é **baixo** só quando o que vem depois dela é nota. Em `C6/9` o
    // `9` é sufixo, e tratá-lo como baixo virava `D6/D` (medido nas fixtures).
    let barra = resto
        .split_once('/')
        .filter(|(_, baixo)| crate::chords::classe_do_nome(baixo).is_some());
    if let Some((qualidade, baixo)) = barra {
        let classe_baixo = crate::chords::classe_do_nome(baixo).unwrap_or(0);
        let grau_baixo = (classe_baixo + 12 - de % 12) % 12;
        let novo_baixo = (para + grau_baixo) % 12;
        format!(
            "{}{}/{}",
            crate::chords::nome_da_classe(novo),
            qualidade,
            crate::chords::nome_da_classe(novo_baixo)
        )
    } else {
        format!("{}{}", crate::chords::nome_da_classe(novo), resto)
    }
}

/// Desloca **raiz e baixo** por um intervalo fixo de semitons, sem tom de origem.
///
/// É o caminho para cifra **sem graus** (análise anterior à estrutura, ADR-0030):
/// a transposição por intervalo preserva a qualidade e evita a grafia de dois
/// acidentes que o motor de harmonia usa (`Gb` +3 → `Bbb`); aqui sai **`A`**,
/// como o músico lê.
#[must_use]
pub fn transpor_por_intervalo(nome: &str, delta: usize) -> String {
    let raiz_len = tamanho_da_raiz(nome);
    let classe = crate::chords::classe_do_nome(&nome[..raiz_len.min(nome.len())]).unwrap_or(0);
    transpor_nome(nome, classe as u8, 0, delta % 12)
}

/// (tônica, menor) a partir do rótulo do tom (`C`, `Am`, `Bbm`).
pub(crate) fn tom_do_rotulo(rotulo: &str) -> Option<(usize, bool)> {
    let rotulo = rotulo.trim();
    let (base, menor) = match rotulo.strip_suffix('m') {
        Some(b) if !b.is_empty() => (b, true),
        _ => (rotulo, false),
    };
    crate::chords::classe_do_nome(base).map(|t| (t, menor))
}

/// Separa raiz e sufixo de um nome de acorde (`D5` → `D` + `5`).
fn dividir_acorde(nome: &str) -> Option<(usize, &str)> {
    let mut fim = 0;
    for (i, c) in nome.char_indices() {
        match i {
            0 if ('A'..='G').contains(&c) => fim = c.len_utf8(),
            1 if c == '#' || c == 'b' => fim = i + c.len_utf8(),
            _ => break,
        }
    }
    crate::chords::classe_do_nome(&nome[..fim]).map(|c| (c, &nome[fim..]))
}

/// O tom que a **cifra** usa: o **ciclo** quando existe (medido: 0,744 contra
/// 0,633 do perfil de croma), senão o perfil. Um tom errado renomeia a cifra
/// inteira — é a razão de a escolha ser explícita e testada.
pub(crate) fn tom_da_cifra(relatorio: &Report) -> String {
    relatorio.ciclo.as_ref().map_or_else(
        || relatorio.tonalidade.rotulo().to_owned(),
        |e| e.nome.clone(),
    )
}

/// Nome do acorde na **cifra** (modo simplificado): a voz `5`/`sus` vira a
/// tríade do grau estável do tom (ADR-0030). Sem tom ou fora dos graus estáveis,
/// o nome fica como está — o modo avançado mostra a voz.
#[must_use]
pub fn nome_do_acorde_no_tom(nome: &str, tom: &str) -> String {
    let Some((tonica_tom, menor)) = tom_do_rotulo(tom) else {
        return nome.to_owned();
    };
    let Some((classe, sufixo)) = dividir_acorde(nome) else {
        return nome.to_owned();
    };
    let qualidade = match sufixo {
        "5" => crate::chords::Qualidade::Potencia,
        "sus4" => crate::chords::Qualidade::SusQuatro,
        "sus2" => crate::chords::Qualidade::SusDois,
        _ => return nome.to_owned(),
    };
    crate::chords::nome_pelo_tom(classe, qualidade, tonica_tom, menor)
        .unwrap_or_else(|| nome.to_owned())
}

fn acordes_no_intervalo(relatorio: &Report, inicio_s: f32, fim_s: f32) -> Vec<ChordPlacement> {
    let mut colocados: Vec<ChordPlacement> = Vec::new();
    let mut anterior = String::new();
    let mut position = 0usize;
    for trecho in &relatorio.chords {
        // O micro-acorde é subordinado ao acorde do compasso: o simplificado o
        // absorve (ADR-0030). O avançado o mostra pela lista da análise.
        if trecho.micro
            || trecho.fim_s <= inicio_s
            || trecho.inicio_s >= fim_s
            || trecho.acorde == anterior
        {
            continue;
        }
        let nome = nome_do_acorde_no_tom(&trecho.acorde, &tom_da_cifra(relatorio));
        position += nome.chars().count() + 1;
        colocados.push(ChordPlacement {
            position: position - (nome.chars().count() + 1),
            chord: nome.clone(),
            articulacao: None,
        });
        anterior = nome;
    }
    colocados
}

/// A ficha da obra, quando a origem carrega uma.
fn obra_da_origem(origem: &Origem) -> Option<&crate::lyrics::Obra> {
    match origem {
        Origem::DominioPublico { obra } => Some(obra),
        Origem::ExtraidaPeloUsuario { obra, .. } => obra.as_ref(),
        Origem::DoUsuario { .. } => None,
    }
}

/// Diz se a cifra pode circular publicamente.
///
/// Cifra nascida de **extração pelo usuário** é privada do grupo (ADR-0012):
/// publicar é o que a licença coletiva do usuário cobre, e o app não substitui a
/// licença dele. Aqui é portão, não aviso: reprova.
///
/// # Errors
///
/// Erro com o motivo quando o escopo declarado é `grupo`.
pub fn pode_publicar(musica: &Song) -> Result<(), String> {
    let escopo = musica
        .metadata
        .get("lyrics_scope")
        .map_or("público", String::as_str);
    if escopo == "grupo" {
        let origem = musica
            .metadata
            .get("lyrics_source")
            .map_or("origem não declarada", String::as_str);
        return Err(format!(
            "cifra com escopo privado do grupo não vai para publicação ({origem}); \
             publicar depende da licença coletiva do usuário"
        ));
    }
    Ok(())
}

/// Coloca cada acorde sobre a sílaba que o tempo dele indica.
/// Os acordes **na cabeça das batidas** — a leitura que o músico faz.
///
/// O dono (2026-12-02): *"se o motor cospe um monte de acorde que não estão na
/// cabeça dos tempos, para um músico isso é inútil"*. Com grade confiável, o
/// acorde publicado é o **que está soando na batida** — não cada troca que o
/// detector viu. Uma troca fora da batida entra na batida seguinte (é o que o
/// músico conta), e batidas com o mesmo acorde são fundidas: `| C - Am7 |` vira
/// dois acordes numa barra de quatro tempos, `| G |` um só.
///
/// Devolve `(instante, acorde)` em ordem.
#[must_use]
pub fn acordes_na_grade(
    inicio_grade_s: f32,
    periodo_s: f32,
    inicio_s: f32,
    fim_s: f32,
    acordes: &[crate::chords::ChordSegment],
    tom: &str,
) -> Vec<(f32, String)> {
    if periodo_s <= 0.0 || fim_s <= inicio_s {
        return Vec::new();
    }
    let soando_em = |t: f32| -> Option<String> {
        acordes
            .iter()
            .rfind(|trecho| trecho.inicio_s <= t + 0.001 && trecho.fim_s > t)
            .map(|trecho| nome_do_acorde_no_tom(&trecho.acorde, tom))
    };
    let mut saida: Vec<(f32, String)> = Vec::new();
    let mut anterior: Option<String> = None;
    // O acorde **no começo da linha** entra na coluna 0: sem isto, a primeira
    // batida depois do início jogava o acorde no meio da palavra ("gra[C]ce").
    if let Some(acorde) = soando_em(inicio_s) {
        anterior = Some(acorde.clone());
        saida.push((inicio_s, acorde));
    }
    // A primeira batida **depois** do começo da linha.
    let mut n = ((inicio_s - inicio_grade_s) / periodo_s).ceil().max(0.0);
    loop {
        let t = inicio_grade_s + n * periodo_s;
        if t >= fim_s || n > 1_000_000.0 {
            break;
        }
        n += 1.0;
        if t <= inicio_s + 0.001 {
            continue;
        }
        let Some(acorde) = soando_em(t) else { continue };
        if anterior.as_deref() == Some(acorde.as_str()) {
            continue;
        }
        anterior = Some(acorde.clone());
        saida.push((t, acorde));
    }
    saida
}

/// Índice da sílaba onde um acorde em `quando` cai.
///
/// Com `tempos_silabas` medidos (tempo das palavras transcritas), usa o início
/// de cada sílaba: o acorde fica na última sílaba que já começou. Sem essa
/// medida (alinhamento por energia ou letra sem transcrição), distribui o
/// tempo da linha uniformemente pelas sílabas, como antes.
fn indice_da_silaba(linha: &LinhaAlinhada, inicios: &[usize], quando: f32) -> usize {
    if inicios.is_empty() {
        return 0;
    }
    if linha.tempos_silabas.len() == inicios.len() {
        let mut indice = 0usize;
        for (i, &t) in linha.tempos_silabas.iter().enumerate() {
            if t <= quando + 0.03 {
                indice = i;
            } else {
                break;
            }
        }
        return indice.min(inicios.len() - 1);
    }
    let duracao = (linha.fim_s - linha.inicio_s).max(0.001);
    let relativo = ((quando - linha.inicio_s) / duracao).clamp(0.0, 0.999);
    ((relativo * inicios.len() as f32) as usize).min(inicios.len() - 1)
}

fn acordes_da_linha(relatorio: &Report, linha: &LinhaAlinhada) -> Vec<ChordPlacement> {
    let inicios = silabas(&linha.texto);
    if inicios.is_empty() {
        return Vec::new();
    }
    let limite = linha.texto.chars().count();
    let mut colocados: Vec<ChordPlacement> = Vec::new();
    // Com **grade confiável**, um acorde por batida (o que soa), fundindo iguais.
    // Sem grade, a troca que o detector viu, como antes — o motor não inventa
    // uma batida que não mediu.
    let instantes: Vec<(f32, String)> =
        if relatorio.compasso.grade_confiavel() && relatorio.compasso.periodo_s > 0.0 {
            acordes_na_grade(
                relatorio.compasso.inicio_s,
                relatorio.compasso.periodo_s,
                linha.inicio_s,
                linha.fim_s,
                &relatorio.chords,
                &tom_da_cifra(relatorio),
            )
        } else {
            relatorio
                .chords
                .iter()
                .filter(|trecho| trecho.fim_s > linha.inicio_s && trecho.inicio_s < linha.fim_s)
                .map(|trecho| (trecho.inicio_s, trecho.acorde.clone()))
                .collect()
        };
    for (quando, acorde) in instantes {
        let indice = indice_da_silaba(linha, &inicios, quando);
        colocados.push(ChordPlacement {
            position: inicios[indice].min(limite),
            chord: acorde,
            articulacao: None,
        });
    }
    colocados
}

#[cfg(test)]
mod testes_da_grade {
    use super::{acordes_na_grade, com_barras, indice_da_silaba, silabas};
    use crate::chords::{ChordSegment, OrigemDaTerca, Qualidade};

    fn trecho(inicio_s: f32, fim_s: f32, acorde: &str) -> ChordSegment {
        ChordSegment {
            inicio_s,
            fim_s,
            acorde: acorde.to_owned(),
            confianca: 0.9,
            tonica: 0,
            qualidade: Qualidade::Maior,
            origem_terca: OrigemDaTerca::Template,
            terca_razao: 0.0,
            potencia_no_croma: false,
            grau: None,
            diatonico: None,
            acorde_avancado: String::new(),
            extensoes: Vec::new(),
            qualidade_simplificada: crate::chords::Qualidade::Maior,
            sustentacao: [0.0; 12],
            micro: false,
            posicao_compasso: None,
            deslocamento_tatum: None,
        }
    }

    #[test]
    fn a_grade_da_um_acorde_por_batida_e_funde_o_mesmo() {
        // Compasso 4/4 de 1,8 s (batida 0,45 s): C na primeira metade, Am7 na
        // segunda — o músico lê `| C - Am7 |`, não quatro acordes.
        let acordes = vec![trecho(0.0, 0.9, "C"), trecho(0.9, 1.8, "Am7")];
        let batidas = acordes_na_grade(0.0, 0.45, 0.0, 1.8, &acordes, "C");
        let nomes: Vec<&str> = batidas.iter().map(|(_, a)| a.as_str()).collect();
        assert_eq!(
            nomes,
            ["C", "Am7"],
            "um acorde por troca, na cabeça da batida"
        );
        assert_eq!(batidas[0].0, 0.0);
        assert!((batidas[1].0 - 0.9).abs() < 1e-4);
    }

    #[test]
    fn a_transposicao_leva_a_raiz_e_o_baixo() {
        // D → C: o `i` (D) vira C; o `D9/F#` vira `C9/E`; o `D5` vira `C5`.
        assert_eq!(super::transpor_nome("Dm", 0, 2, 0), "Cm");
        assert_eq!(super::transpor_nome("D9/F#", 0, 2, 0), "C9/E");
        assert_eq!(super::transpor_nome("D5", 0, 2, 0), "C5");
        assert_eq!(super::transpor_nome("A", 7, 2, 0), "G");
        assert_eq!(super::transpor_nome("Bm", 9, 2, 0), "Am");
        // A → C (+3) por **intervalo**: `Gb` é `A` (não `Bbb`), e o baixo vai junto.
        assert_eq!(super::transpor_por_intervalo("A", 3), "C");
        assert_eq!(super::transpor_por_intervalo("Gb5", 3), "A5");
        assert_eq!(super::transpor_por_intervalo("Bm7", 3), "Dm7");
        assert_eq!(super::transpor_por_intervalo("D/F#", 3), "F/A");
    }

    #[test]
    fn a_cifra_nomeia_a_voz_pelo_tom() {
        // O que soa é `5`; o que se lê é a função (ADR-0030).
        assert_eq!(super::nome_do_acorde_no_tom("D5", "Dm"), "Dm", "i");
        assert_eq!(super::nome_do_acorde_no_tom("Bb5", "Dm"), "Bb", "VI");
        assert_eq!(super::nome_do_acorde_no_tom("F5", "Dm"), "F", "III");
        assert_eq!(
            super::nome_do_acorde_no_tom("G5", "Dm"),
            "G5",
            "IV/iv é mistura"
        );
        assert_eq!(
            super::nome_do_acorde_no_tom("D5", "C"),
            "D5",
            "ii é mistura"
        );
        assert_eq!(super::nome_do_acorde_no_tom("G5", "C"), "G", "V");
        assert_eq!(
            super::nome_do_acorde_no_tom("Dm7", "Dm"),
            "Dm7",
            "já tem terça"
        );
        assert_eq!(
            super::nome_do_acorde_no_tom("D/F#", "D"),
            "D/F#",
            "inversão medida passa pela cifra"
        );
        assert_eq!(super::nome_do_acorde_no_tom("D5", "?"), "D5", "sem tom");
    }

    #[test]
    fn o_acorde_da_batida_e_o_que_esta_soando_nao_o_ultimo_detectado() {
        // Troca fora da batida (entre 2 e 3) não muda o acorde da batida 2.
        let acordes = vec![trecho(0.0, 0.5, "G"), trecho(0.5, 2.0, "D")];
        let batidas = acordes_na_grade(0.0, 0.5, 0.0, 2.0, &acordes, "C");
        let nomes: Vec<&str> = batidas.iter().map(|(_, a)| a.as_str()).collect();
        assert_eq!(nomes, ["G", "D"]);
    }

    #[test]
    fn sem_batida_valida_nao_inventa_nada() {
        assert!(acordes_na_grade(0.0, 0.0, 0.0, 2.0, &[], "C").is_empty());
        assert!(acordes_na_grade(0.0, 0.5, 2.0, 2.0, &[], "C").is_empty());
    }

    #[test]
    fn o_acorde_cai_na_silaba_que_comecou_pelo_tempo_medido() {
        // "Santo santo": 4 sílabas em 0, 1, 3 e 4 s (longo em "san-").
        let linha = crate::lyrics::LinhaAlinhada {
            indice: 0,
            inicio_s: 0.0,
            fim_s: 5.0,
            texto: "Santo santo".to_owned(),
            trecho: "A".to_owned(),
            papel: "?".to_owned(),
            lufs_medio: 0.0,
            repetida: false,
            confianca: 0.8,
            tempos_silabas: vec![0.0, 1.0, 3.0, 4.0],
        };
        let inicios = silabas("Santo santo");
        assert_eq!(inicios.len(), 4);
        // Em 2,5 s a divisão uniforme daria índice 2, mas a sílaba medida só
        // começa em 3,0 s: o acorde fica na sílaba 1 ("san-" do 1º santo).
        assert_eq!(indice_da_silaba(&linha, &inicios, 2.5), 1);
        assert_eq!(indice_da_silaba(&linha, &inicios, 0.0), 0);
        assert_eq!(indice_da_silaba(&linha, &inicios, 3.5), 2);
        assert_eq!(indice_da_silaba(&linha, &inicios, 4.0), 3);
    }

    #[test]
    fn sem_tempo_medido_a_silaba_volta_para_a_divisao_uniforme() {
        let linha = crate::lyrics::LinhaAlinhada {
            indice: 0,
            inicio_s: 0.0,
            fim_s: 5.0,
            texto: "Santo santo".to_owned(),
            trecho: "A".to_owned(),
            papel: "?".to_owned(),
            lufs_medio: 0.0,
            repetida: false,
            confianca: 0.8,
            tempos_silabas: Vec::new(),
        };
        let inicios = silabas("Santo santo");
        assert_eq!(indice_da_silaba(&linha, &inicios, 2.5), 2);
        assert_eq!(indice_da_silaba(&linha, &inicios, 4.9), 3);
    }

    #[test]
    fn sem_barra_a_linha_sai_intacta() {
        assert_eq!(com_barras("Santo, santo", &[]), "Santo, santo");
    }

    #[test]
    fn a_barra_cai_na_posicao_da_silaba() {
        assert_eq!(com_barras("Santo santo", &[0, 6]), "|Santo |santo|");
    }
}

#[cfg(test)]
mod testes_da_cifra_de_acordes {
    use super::*;

    #[test]
    fn a_secao_na_cifra_e_neutra_e_nao_afirma_papel_heurístico() {
        // Os nomes de máquina continuam no analisador, mas a cifra não os
        // repete como se fossem fato: só o trecho estrutural.
        assert_eq!(nome_da_secao("A", 0), "Seção A");
        assert_eq!(nome_da_secao("B", 3), "Seção B");
        assert_eq!(nome_da_secao("?", 0), "Seção 1");
        assert_eq!(nome_da_secao("?", 2), "Seção 3");
        for (trecho, nome) in [("A", nome_da_secao("A", 0)), ("?", nome_da_secao("?", 0))] {
            assert!(!nome.contains("candidato"), "{trecho} → {nome}");
            assert!(!nome.contains("repetida"), "{trecho} → {nome}");
            assert!(!nome.contains("introdução"), "{trecho} → {nome}");
            assert!(!nome.contains("interlúdio"), "{trecho} → {nome}");
        }
    }

    #[test]
    fn monta_o_chordpro_com_secoes_e_sem_repetir_vizinho() {
        let acordes = vec![
            (0.0f32, "D".to_owned()),
            (2.0, "D".to_owned()),
            (4.0, "A".to_owned()),
            (6.0, "Bm".to_owned()),
            (8.0, "G".to_owned()),
            (20.0, "D".to_owned()),
            (22.0, "A".to_owned()),
        ];
        let secoes = vec![
            (0.0f32, 10.0f32, Some("Verso".to_owned())),
            (10.0, 30.0, None),
        ];
        let cifra = cifra_de_acordes(&CifraDeAcordes {
            titulo: "Um Lugar para 2",
            tom: "D",
            bpm: 76.0,
            compasso: Some("4/4"),
            acordes: &acordes,
            secoes: &secoes,
        });
        assert!(cifra.contains("{title: Um Lugar para 2}"), "{cifra}");
        assert!(cifra.contains("{key: D}"), "{cifra}");
        assert!(cifra.contains("{tempo: 76}"), "{cifra}");
        assert!(cifra.contains("{time: 4/4}"), "{cifra}");
        assert!(cifra.contains("[Verso]"), "{cifra}");
        assert!(
            cifra.contains("[Parte 2]"),
            "sem rótulo vira Parte N: {cifra}"
        );
        assert!(
            cifra.contains("[D] [A] [Bm] [G]"),
            "quatro acordes por linha, sem repetir D: {cifra}"
        );
        assert!(
            !cifra.contains("[D] [D]"),
            "o acorde repetido em sequência não entra: {cifra}"
        );
    }

    #[test]
    fn sem_secoes_gera_um_bloco_unico() {
        let acordes = vec![(0.0f32, "G".to_owned()), (2.0, "C".to_owned())];
        let cifra = cifra_de_acordes(&CifraDeAcordes {
            titulo: "Sem estrutura",
            tom: "G",
            bpm: 120.0,
            compasso: None,
            acordes: &acordes,
            secoes: &[],
        });
        assert!(cifra.contains("[Parte 1]"), "{cifra}");
        assert!(cifra.contains("[G] [C]"), "{cifra}");
        assert!(
            !cifra.contains("{time:"),
            "sem compasso não inventa: {cifra}"
        );
    }
}
