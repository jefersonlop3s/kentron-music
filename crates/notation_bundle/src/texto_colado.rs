//! Cifra **copiada do jeito que veio**: o acorde em cima da letra, como os sites
//! e as mensagens a trazem, vira o [ChordPro](crate::chordpro) que o app guarda.
//!
//! O músico não conhece o nome "ChordPro" e não tem por que conhecer (E-016 F2.3).
//! Antes, a linha de acordes entrava como letra e a música ficava com zero acordes,
//! sem aviso. Aqui, quem já vem em `ChordPro` passa intacto; o resto é convertido
//! linha a linha, e o que não se reconhece continua no texto.

use std::str::FromStr;

use crate::chord_naming::{Chord, Note};
use crate::chordpro::ChordProParser;

/// O que se entendeu do texto. A tela mostra para a pessoa conferir e corrigir.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct CifraColada {
    /// O texto pronto para guardar, sem o título e o artista achados no cabeçalho.
    pub chordpro: String,
    pub titulo: String,
    pub artista: Option<String>,
    pub tom: Option<String>,
    /// `true` quando o tom saiu dos acordes, e não do texto.
    pub tom_deduzido: bool,
    /// Quantos acordes diferentes há na cifra.
    pub acordes: usize,
}

/// Lê um texto colado em qualquer das duas formas.
///
/// # Errors
///
/// Texto vazio, ou um compasso que não existe (a regra de
/// [`crate::chordpro::metro_valido`]).
pub fn reconhecer(texto: &str) -> Result<CifraColada, String> {
    let linhas: Vec<String> = texto.lines().map(limpar).collect();
    if linhas.iter().all(String::is_empty) {
        return Err("texto vazio".to_owned());
    }
    let mut dados = Dados::default();
    let corpo = if linhas.iter().any(|linha| tem_acorde_entre_colchetes(linha)) {
        linhas
    } else {
        converter(&linhas, &mut dados)
    };
    let mut chordpro = corpo.join("\n").trim_matches('\n').to_owned();
    chordpro.push('\n');

    let song = ChordProParser::parse(&chordpro)?;
    let mut escritos: Vec<&str> = Vec::new();
    for linha in song.sections.iter().flat_map(|secao| &secao.lines) {
        escritos.extend(linha.chords.iter().map(|c| c.chord.as_str()));
    }
    let declarado = |chave: &str| {
        song.metadata
            .get(chave)
            .map(|valor| valor.trim().to_owned())
            .filter(|valor| !valor.is_empty())
    };
    let tom = declarado("key").or(dados.tom);
    let deduzido = if tom.is_none() {
        tom_provavel(&escritos)
    } else {
        None
    };
    let mut distintos = escritos.clone();
    distintos.sort_unstable();
    distintos.dedup();
    Ok(CifraColada {
        titulo: declarado("title").or(dados.titulo).unwrap_or_default(),
        artista: declarado("artist").or(dados.artista),
        tom_deduzido: deduzido.is_some(),
        tom: tom.or(deduzido),
        acordes: distintos.len(),
        chordpro,
    })
}

/// O texto com o título, o artista e o tom que a pessoa confirmou. Vazio tira a
/// diretiva: o app não guarda um campo em branco.
#[must_use]
pub fn com_dados(chordpro: &str, titulo: &str, artista: &str, tom: &str) -> String {
    let mut saida = String::new();
    for (chave, valor) in [("title", titulo), ("artist", artista), ("key", tom)] {
        // O valor vai numa linha só e entre chaves: quebra ou chave o partiria.
        let valor: String = valor
            .chars()
            .map(|c| if c.is_control() { ' ' } else { c })
            .filter(|c| !matches!(c, '{' | '}'))
            .collect();
        if !valor.trim().is_empty() {
            saida.push_str(&format!("{{{chave}: {}}}\n", valor.trim()));
        }
    }
    let corpo: Vec<&str> = chordpro
        .lines()
        .filter(|linha| {
            !matches!(
                diretiva(linha),
                Some((chave, _)) if ["title", "artist", "key"]
                    .iter()
                    .any(|dado| chave.eq_ignore_ascii_case(dado))
            )
        })
        .collect();
    let corpo = corpo.join("\n");
    saida.push('\n');
    saida.push_str(corpo.trim_matches('\n'));
    saida.push('\n');
    saida
}

/// O que o cabeçalho dos sites diz em volta da cifra.
#[derive(Default)]
struct Dados {
    titulo: Option<String>,
    artista: Option<String>,
    tom: Option<String>,
}

/// Tabulação e espaço duro viram espaço: a coluna é o que liga o acorde à letra.
fn limpar(linha: &str) -> String {
    let mut saida = String::new();
    let mut coluna = 0;
    for c in linha.chars() {
        match c {
            '\t' => {
                let ate = 8 - coluna % 8;
                saida.extend(std::iter::repeat_n(' ', ate));
                coluna += ate;
            }
            '\u{feff}' | '\u{200b}' | '\r' => {}
            '\u{a0}' | '\u{2007}' | '\u{202f}' => {
                saida.push(' ');
                coluna += 1;
            }
            '♯' => {
                saida.push('#');
                coluna += 1;
            }
            '♭' => {
                saida.push('b');
                coluna += 1;
            }
            outro => {
                saida.push(outro);
                coluna += 1;
            }
        }
    }
    saida.trim_end().to_owned()
}

fn diretiva(linha: &str) -> Option<(&str, &str)> {
    let dentro = linha.trim().strip_prefix('{')?.strip_suffix('}')?;
    let (chave, valor) = dentro.split_once(':')?;
    Some((chave.trim(), valor.trim()))
}

/// `[Am]` dentro do texto é ChordPro; `[Refrão]` sozinho é só um nome de seção.
fn tem_acorde_entre_colchetes(linha: &str) -> bool {
    linha.split('[').skip(1).any(|pedaco| {
        pedaco.split_once(']').is_some_and(|(dentro, _)| {
            let sem_marca = dentro.trim_start_matches(['^', '>']);
            e_acorde(sem_marca.trim_end_matches("<>"))
        })
    })
}

/// `true` para o que se escreve como acorde: fundamental maiúscula, sufixo só com
/// o vocabulário de cifra, baixo opcional. É mais estrito que [`Chord`], que aceita
/// qualquer sufixo: aqui "Cada" e "Amor" têm de ficar na letra.
#[must_use]
pub fn e_acorde(texto: &str) -> bool {
    if !texto.starts_with(|c: char| ('A'..='G').contains(&c)) {
        return false;
    }
    let Ok(acorde) = Chord::from_str(texto) else {
        return false;
    };
    let mut resto = acorde.suffix.as_str();
    while !resto.is_empty() {
        let pedaco = [
            "maj", "min", "dim", "aug", "sus", "add", "alt", "omit", "no", "m", "M",
        ]
        .iter()
        .find_map(|palavra| resto.strip_prefix(palavra));
        resto = match pedaco {
            Some(depois) => depois,
            None => {
                let mut letras = resto.chars();
                match letras.next() {
                    Some(c) if c.is_ascii_digit() || "#b+-°ºøØΔ(),/".contains(c) => {
                        letras.as_str()
                    }
                    _ => return false,
                }
            }
        };
    }
    true
}

/// Um pedaço da linha de acordes e a coluna em que ele começa.
struct Pedaco<'a> {
    coluna: usize,
    texto: &'a str,
    acorde: bool,
}

/// A linha de acordes, partida; `None` se há nela algo que não é de cifra.
fn linha_de_acordes(linha: &str) -> Option<Vec<Pedaco<'_>>> {
    let mut pedacos = Vec::new();
    let mut coluna = 0;
    for parte in linha.split(' ') {
        let largura = parte.chars().count();
        if !parte.is_empty() {
            // "(G D)": os parênteses cercam a repetição, não o acorde.
            let mut miolo = parte;
            let mut antes = 0;
            if !e_acorde(miolo) {
                miolo = parte.trim_start_matches(['(', '|']);
                antes = parte.chars().count() - miolo.chars().count();
                if !e_acorde(miolo) {
                    miolo = miolo.trim_end_matches([')', '|', ',', '.']);
                }
            }
            if e_acorde(miolo) {
                pedacos.push(Pedaco {
                    coluna: coluna + antes,
                    texto: miolo,
                    acorde: true,
                });
            } else if marca_de_cifra(parte) {
                pedacos.push(Pedaco {
                    coluna,
                    texto: parte,
                    acorde: false,
                });
            } else {
                return None;
            }
        }
        coluna += largura + 1;
    }
    pedacos.iter().any(|p| p.acorde).then_some(pedacos)
}

/// O que aparece entre os acordes sem ser acorde: barra, repetição, silêncio.
fn marca_de_cifra(parte: &str) -> bool {
    let sem_cerca = parte.trim_matches(['(', ')']);
    let sem_x = sem_cerca.trim_matches(['x', 'X']);
    matches!(parte, "N.C." | "NC" | "%")
        || parte.chars().all(|c| "|-–/:().,".contains(c))
        || (sem_x.len() < sem_cerca.len()
            && !sem_x.is_empty()
            && sem_x.chars().all(|c| c.is_ascii_digit()))
}

/// `[Refrão]`, `[Intro] G D`, `Refrão:` e `Intro: G D`: o nome e o que vem depois.
fn secao(linha: &str) -> Option<(&str, &str)> {
    let limpa = linha.trim();
    if let Some(dentro) = limpa.strip_prefix('[') {
        let (nome, resto) = dentro.split_once(']')?;
        let nome = nome.trim();
        return (!nome.is_empty() && !nome.contains('[')).then_some((nome, resto));
    }
    let (nome, resto) = limpa.split_once(':')?;
    let nome = nome.trim();
    let primeira = nome.split([' ', '-']).next()?.to_lowercase();
    const NOMES: [&str; 25] = [
        "intro",
        "introdução",
        "introduccion",
        "introducción",
        "verso",
        "verse",
        "estrofe",
        "estrofa",
        "parte",
        "primeira",
        "segunda",
        "refrão",
        "refrao",
        "estribillo",
        "coro",
        "chorus",
        "ponte",
        "puente",
        "bridge",
        "pré",
        "pre",
        "solo",
        "interlúdio",
        "final",
        "outro",
    ];
    let depois_e_cifra = resto.trim().is_empty() || linha_de_acordes(resto).is_some();
    (NOMES.contains(&primeira.as_str()) && nome.chars().count() <= 24 && depois_e_cifra)
        .then_some((nome, resto))
}

/// O valor de `Tom: G`, `Key: G`, `Tono: G`. Com capotraste, os sites dizem o tom
/// que soa e a forma em que os acordes estão escritos: vale a forma, que é a cifra.
fn tom_do_cabecalho(linha: &str) -> Option<String> {
    let (rotulo, resto) = linha.split_once(':')?;
    if !["tom", "key", "tono", "tonalidade"].contains(&rotulo.trim().to_lowercase().as_str()) {
        return None;
    }
    let forma = resto.split_once(" de ").map_or(resto, |(_, forma)| forma);
    let tom = forma.split_whitespace().next()?.trim_matches(['(', ')']);
    e_tom(tom).then(|| tom.to_owned())
}

fn e_tom(texto: &str) -> bool {
    e_acorde(texto)
        && Chord::from_str(texto)
            .is_ok_and(|c| c.bass.is_none() && (c.suffix.is_empty() || c.suffix == "m"))
}

fn e_capotraste(linha: &str) -> bool {
    let baixa = linha.trim().to_lowercase();
    baixa.starts_with("capo") && baixa.chars().any(|c| c.is_ascii_digit())
}

/// Troca a forma "acorde em cima da letra" pelo acorde dentro da linha.
fn converter(linhas: &[String], dados: &mut Dados) -> Vec<String> {
    let inicio = tirar_cabecalho(linhas, dados);
    let mut saida = Vec::new();
    let mut i = inicio;
    while i < linhas.len() {
        let linha = linhas[i].as_str();
        i += 1;
        if linha.trim().is_empty() || diretiva(linha).is_some() {
            saida.push(linha.to_owned());
        } else if let Some(tom) = tom_do_cabecalho(linha) {
            dados.tom.get_or_insert(tom);
        } else if e_capotraste(linha) {
            // Não é letra: fica guardado como comentário, fora da leitura.
            saida.push(format!("# {}", linha.trim()));
        } else if let Some((nome, resto)) = secao(linha) {
            saida.push(format!("[{nome}]"));
            if let Some(pedacos) = linha_de_acordes(resto) {
                saida.push(so_acordes(&pedacos));
            } else if !resto.trim().is_empty() {
                saida.push(resto.trim().to_owned());
            }
        } else if let Some(pedacos) = linha_de_acordes(linha) {
            match linhas.get(i).filter(|proxima| e_letra(proxima)) {
                Some(letra) => {
                    saida.push(juntar(&pedacos, letra));
                    i += 1;
                }
                None => saida.push(so_acordes(&pedacos)),
            }
        } else {
            saida.push(linha.to_owned());
        }
    }
    saida
}

fn e_letra(linha: &str) -> bool {
    !linha.trim().is_empty()
        && diretiva(linha).is_none()
        && secao(linha).is_none()
        && tom_do_cabecalho(linha).is_none()
        && linha_de_acordes(linha).is_none()
}

/// As primeiras linhas dos sites: o nome da música e o de quem canta, antes de
/// qualquer acorde. Devolve onde a cifra começa. Bloco de três linhas ou mais é
/// letra, e fica onde está.
fn tirar_cabecalho(linhas: &[String], dados: &mut Dados) -> usize {
    let primeira = linhas
        .iter()
        .position(|linha| !linha.trim().is_empty())
        .unwrap_or(0);
    let bloco: Vec<&str> = linhas[primeira..]
        .iter()
        .take_while(|linha| e_letra(linha) && !e_capotraste(linha))
        .map(|linha| linha.trim())
        .collect();
    let depois = primeira + bloco.len();
    let sobra_cifra = linhas[depois..]
        .iter()
        .any(|linha| linha_de_acordes(linha).is_some() || secao(linha).is_some());
    let (titulo, artista) = match bloco.as_slice() {
        [so] => match so.split_once(" - ") {
            Some((titulo, artista)) => (titulo.trim(), Some(artista.trim())),
            None => (*so, None),
        },
        [titulo, artista] => (*titulo, Some(*artista)),
        _ => return 0,
    };
    if !sobra_cifra {
        return 0;
    }
    dados.titulo = Some(titulo.to_owned());
    dados.artista = artista.map(str::to_owned);
    depois
}

fn juntar(pedacos: &[Pedaco<'_>], letra: &str) -> String {
    let mut caracteres = letra.chars();
    let mut saida = String::new();
    let mut coluna = 0;
    for pedaco in pedacos.iter().filter(|p| p.acorde) {
        while coluna < pedaco.coluna {
            // Acorde depois do fim da letra: o espaço guarda a distância.
            saida.push(caracteres.next().unwrap_or(' '));
            coluna += 1;
        }
        saida.push('[');
        saida.push_str(pedaco.texto);
        saida.push(']');
    }
    saida.extend(caracteres);
    for marca in pedacos
        .iter()
        .filter(|p| !p.acorde && p.texto.contains(['x', 'X']))
    {
        saida.push(' ');
        saida.push_str(marca.texto);
    }
    saida
}

fn so_acordes(pedacos: &[Pedaco<'_>]) -> String {
    pedacos
        .iter()
        .map(|p| {
            if p.acorde {
                format!("[{}]", p.texto)
            } else {
                p.texto.to_owned()
            }
        })
        .collect::<Vec<_>>()
        .join("  ")
}

/// O tom em que os acordes mais cabem, com peso para o primeiro e o último: é onde
/// a música costuma morar. Empate não vira palpite.
fn tom_provavel(acordes: &[&str]) -> Option<String> {
    const MAIOR: [(i32, bool); 6] = [
        (0, false),
        (2, true),
        (4, true),
        (5, false),
        (7, false),
        (9, true),
    ];
    const MENOR: [(i32, bool); 7] = [
        (0, true),
        (3, false),
        (5, true),
        (7, true),
        (7, false),
        (8, false),
        (10, false),
    ];
    let lidos: Vec<(Note, bool)> = acordes
        .iter()
        .filter_map(|texto| Chord::from_str(texto).ok())
        .map(|c| {
            let menor = c.suffix.starts_with('m') && !c.suffix.starts_with("maj");
            (c.root, menor)
        })
        .collect();
    let (primeiro, ultimo) = (*lidos.first()?, *lidos.last()?);
    let mut distintos: Vec<(i32, bool)> =
        lidos.iter().map(|(n, m)| (n.pitch_class(), *m)).collect();
    distintos.sort_unstable();
    distintos.dedup();
    if distintos.len() < 2 {
        return None;
    }

    let mut candidatos: Vec<(usize, Note, bool)> = Vec::new();
    for &(tonica, menor) in &lidos {
        if candidatos
            .iter()
            .any(|(_, nota, m)| nota.pitch_class() == tonica.pitch_class() && *m == menor)
        {
            continue;
        }
        let escala: &[(i32, bool)] = if menor { &MENOR } else { &MAIOR };
        let cabem = lidos
            .iter()
            .filter(|(nota, m)| {
                let grau = (nota.pitch_class() - tonica.pitch_class()).rem_euclid(12);
                escala.contains(&(grau, *m))
            })
            .count();
        // Peso relativo: um décimo da música para a abertura, dois para o fecho.
        let bonus = |quem: (Note, bool), peso: usize| {
            if quem.0.pitch_class() == tonica.pitch_class() && quem.1 == menor {
                peso * lidos.len()
            } else {
                0
            }
        };
        candidatos.push((
            cabem * 10 + bonus(primeiro, 1) + bonus(ultimo, 2),
            tonica,
            menor,
        ));
    }
    candidatos.sort_by_key(|(pontos, ..)| std::cmp::Reverse(*pontos));
    let (pontos, nota, menor) = candidatos[0];
    // Menos de dois terços dentro da escala não sustenta um tom.
    if pontos * 3 < lidos.len() * 20 || candidatos.get(1).is_some_and(|c| c.0 == pontos) {
        return None;
    }
    Some(
        Chord {
            root: nota,
            suffix: if menor { "m".to_owned() } else { String::new() },
            bass: None,
        }
        .to_string(),
    )
}

#[cfg(test)]
mod tests {
    use super::*;

    const EM_CIMA: &str = "\
Rua da Estação
Banda Quintal
Tom: G

[Intro] G  D/F#  Em7  C

[Verso 1]
G                D/F#
Eu deixei a janela aberta pra ouvir
Em7              C9
Cada vagão leva um pedaço do que fui

Refrão:
C    D     G
Volta pra rua
";

    const NA_LINHA: &str = "\
{title: Rua da Estação}
{artist: Banda Quintal}
{key: G}

[Intro]
[G]  [D/F#]  [Em7]  [C]

[Verso 1]
[G]Eu deixei a janel[D/F#]a aberta pra ouvir
[Em7]Cada vagão leva u[C9]m pedaço do que fui

[Refrão]
[C]Volta[D] pra r[G]ua
";

    fn modelo(texto: &str) -> crate::chordpro::Song {
        let lida = reconhecer(texto).expect("lê");
        let pronta = com_dados(
            &lida.chordpro,
            &lida.titulo,
            lida.artista.as_deref().unwrap_or(""),
            lida.tom.as_deref().unwrap_or(""),
        );
        ChordProParser::parse(&pronta).expect("o texto pronto se lê")
    }

    #[test]
    fn as_duas_formas_da_mesma_musica_dao_a_mesma_cifra() {
        assert_eq!(modelo(EM_CIMA), modelo(NA_LINHA));
        let lida = reconhecer(EM_CIMA).expect("lê");
        assert_eq!(lida.titulo, "Rua da Estação");
        assert_eq!(lida.artista.as_deref(), Some("Banda Quintal"));
        assert_eq!(lida.tom.as_deref(), Some("G"));
        assert!(!lida.tom_deduzido);
        assert_eq!(lida.acordes, 6);
    }

    #[test]
    fn chordpro_passa_intacto() {
        let texto = "{title: Santo}\n# comentário\n\n[Refrão]\n[C]Santo, [^G]santo\n";
        assert_eq!(reconhecer(texto).expect("lê").chordpro, texto);
    }

    #[test]
    fn palavra_que_comeca_como_acorde_fica_na_letra() {
        for palavra in [
            "Cada", "Amor", "Deus", "Ele", "Gado", "Bem", "Fim", "Dia", "a", "e", "Casa", "Ao",
        ] {
            assert!(!e_acorde(palavra), "{palavra}");
        }
        for acorde in [
            "C", "Am7", "F#m7(b5)", "Bb7M(9)", "D/F#", "A4/7", "Csus4", "E7(#9)", "G°", "Cadd9",
            "C7M/9", "Fmaj7", "Bø", "D7(13-)",
        ] {
            assert!(e_acorde(acorde), "{acorde}");
        }
    }

    #[test]
    fn acorde_depois_do_fim_da_letra_guarda_a_distancia() {
        let lida = reconhecer("G      D       Em\nSanto\n").expect("lê");
        assert_eq!(lida.chordpro, "[G]Santo  [D]        [Em]\n");
    }

    #[test]
    fn repeticao_e_barra_nao_viram_acorde_nem_somem() {
        let lida = reconhecer("[Solo] | G D | Em C | (2x)\n\nG\nla\n").expect("lê");
        assert!(lida.chordpro.contains("(2x)"), "{}", lida.chordpro);
        assert_eq!(lida.acordes, 4);
    }

    #[test]
    fn com_capotraste_vale_a_forma_em_que_a_cifra_esta_escrita() {
        let texto =
            "Tom: A (forma dos acordes no tom de G)\nCapotraste na 2ª casa\n\nG  D\nla la\n";
        let lida = reconhecer(texto).expect("lê");
        assert_eq!(lida.tom.as_deref(), Some("G"));
        assert!(lida.chordpro.contains("# Capotraste na 2ª casa"));
        assert_eq!(lida.titulo, "");
    }

    #[test]
    fn sem_tom_escrito_o_tom_sai_dos_acordes() {
        let lida = reconhecer("G    D\nla la\nEm   C\nla la\nD    G\nla la\n").expect("lê");
        assert_eq!(lida.tom.as_deref(), Some("G"));
        assert!(lida.tom_deduzido);
        let menor = reconhecer("Am   F\nla la\nG    Em\nla la\nF    Am\nla la\n").expect("lê");
        assert_eq!(menor.tom.as_deref(), Some("Am"));
        // Um acorde só não diz o tom.
        assert_eq!(reconhecer("G\nla la\n").expect("lê").tom, None);
    }

    #[test]
    fn letra_sem_acorde_entra_inteira_e_diz_zero() {
        let texto = "Primeira linha\nSegunda linha\n\nOutra estrofe\n";
        let lida = reconhecer(texto).expect("lê");
        assert_eq!(lida.acordes, 0);
        assert_eq!(lida.chordpro, texto);
        assert_eq!(lida.titulo, "");
    }

    #[test]
    fn tabulacao_e_espaco_duro_nao_desalinham() {
        let lida = reconhecer("G\tD\nEu vou cantando\n").expect("lê");
        assert_eq!(lida.chordpro, "[G]Eu vou c[D]antando\n");
        let duro = reconhecer("G\u{a0}\u{a0}\u{a0}D\nEu vou\n").expect("lê");
        assert_eq!(duro.chordpro, "[G]Eu v[D]ou\n");
    }

    #[test]
    fn com_dados_troca_sem_repetir_e_nao_deixa_partir_a_diretiva() {
        let pronto = com_dados(
            "{title: Velho}\n{time: 6/8}\n[C]la\n",
            "Novo}\n{key: X",
            "",
            "D",
        );
        assert_eq!(
            pronto,
            "{title: Novo key: X}\n{key: D}\n\n{time: 6/8}\n[C]la\n"
        );
    }

    #[test]
    fn texto_vazio_e_erro() {
        assert!(reconhecer(" \n\t\n").is_err());
    }
}
