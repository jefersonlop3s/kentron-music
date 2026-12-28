//! O **desenho** da partitura: o MusicXML guardado vira blocos em SVG.
//!
//! Quem desenha é a `stand-engraver` (Apache-2.0). Aqui ficam só três coisas:
//! escolher a parte que se quer ver, repartir a página em blocos que a tela
//! carrega aos poucos e pôr no texto a fonte que o app leva.

use stand_engraver::{LayoutOptions, Page, Score};

/// Altura de página que não acaba: a partitura inteira sai numa só, com as
/// linhas quebradas pela própria biblioteca, e a repartição é feita depois.
const SEM_FIM: f32 = 1.0e6;
/// Pedido fora disto não desenha nada legível.
const LARGURA: std::ops::RangeInclusive<f32> = 20.0..=400.0;
/// Folga acima e abaixo de cada sistema, em espaços de pauta.
const RESPIRO: f32 = 1.5;
const FONTE_DA_BIBLIOTECA: &str = r#"font-family="Times New Roman,Times,serif""#;
const FONTE_DO_APP: &str = r#"font-family="IBMPlexSans""#;

/// Desenha a partitura em blocos, de cima para baixo. `largura` é em espaços de
/// pauta (a distância entre duas linhas). `parte` é a posição na lista de partes
/// da partitura; sem ela, vai a grade inteira.
///
/// # Errors
///
/// Largura fora do que se lê, parte que não existe ou MusicXML que não abre.
pub fn desenhar_partitura(
    musicxml: String,
    parte: Option<u32>,
    largura: f32,
) -> Result<Vec<String>, String> {
    if !LARGURA.contains(&largura) {
        return Err(format!("largura fora do intervalo: {largura}"));
    }
    let escolhida = match parte {
        Some(indice) => so_uma_parte(&musicxml, indice as usize)
            .ok_or_else(|| format!("parte inexistente: {indice}"))?,
        None => musicxml,
    };
    let mut partitura = Score::parse(&escolhida)?;
    // O nome da música já está no alto da tela.
    partitura.title.clear();
    let pagina = partitura
        .layout_with(largura, SEM_FIM, &LayoutOptions::default())
        .into_iter()
        .next()
        .ok_or_else(|| "partitura sem compassos".to_owned())?;
    Ok(em_blocos(pagina))
}

/// Um bloco por sistema, cortado na tinta: o vão que a biblioteca abre entre os
/// sistemas de uma página de papel não serve numa tela de celular.
fn em_blocos(mut pagina: Page) -> Vec<String> {
    let sistemas = std::mem::take(&mut pagina.systems);
    let mut itens = std::mem::take(&mut pagina.items);
    // Os grupos apontam posições da lista inteira.
    pagina.groups.clear();
    let mut blocos = Vec::with_capacity(sistemas.len());
    for (i, &(topo, base)) in sistemas.iter().enumerate() {
        // O que está antes do meio do vão é deste sistema.
        let limite = sistemas
            .get(i + 1)
            .map_or(f32::INFINITY, |proximo| (base + proximo.0) / 2.0);
        let (mut daqui, resto): (Vec<_>, Vec<_>) =
            itens.into_iter().partition(|item| item.y < limite);
        itens = resto;
        for item in &mut daqui {
            item.y -= topo - RESPIRO;
        }
        pagina.items = daqui;
        pagina.height = base - topo + 2.0 * RESPIRO;
        blocos.push(pagina.svg().replacen(FONTE_DA_BIBLIOTECA, FONTE_DO_APP, 1));
    }
    blocos
}

/// A partitura só com a parte pedida. A cifra, as marcas de ensaio e o
/// andamento, que o motor escreve numa parte só, vão junto.
fn so_uma_parte(musicxml: &str, indice: usize) -> Option<String> {
    let listadas = trechos(musicxml, "<score-part id=", "</score-part>\n");
    let partes = trechos(musicxml, "<part id=", "</part>\n");
    let listada = listadas.get(indice)?;
    let parte = partes.get(indice)?;

    let mut avisos: Vec<Vec<&str>> = Vec::new();
    for (i, outra) in partes.iter().enumerate() {
        if i == indice {
            continue;
        }
        for (c, compasso) in trechos(outra, "<measure ", "</measure>").iter().enumerate() {
            if avisos.len() <= c {
                avisos.resize(c + 1, Vec::new());
            }
            avisos[c].extend(compasso.lines().filter(|l| vale_para_todos(l)));
        }
    }

    let primeira_lista = musicxml.find("<score-part id=")?;
    let fim_da_lista = musicxml.find("</part-list>")?;
    let mut saida = musicxml[..primeira_lista].to_owned();
    saida.push_str(listada);
    saida.push_str(&musicxml[fim_da_lista..musicxml.find("<part id=")?]);
    let mut resto = *parte;
    for (c, compasso) in trechos(parte, "<measure ", "</measure>").iter().enumerate() {
        let de = resto.find(compasso)?;
        saida.push_str(&resto[..de]);
        // Depois dos atributos, se houver; senão logo na abertura.
        let meio = compasso
            .find("</attributes>\n")
            .map(|i| i + "</attributes>\n".len())
            .or_else(|| compasso.find('\n').map(|i| i + 1))
            .unwrap_or(compasso.len());
        saida.push_str(&compasso[..meio]);
        for aviso in avisos.get(c).into_iter().flatten() {
            saida.push_str(aviso);
            saida.push('\n');
        }
        saida.push_str(&compasso[meio..]);
        resto = &resto[de + compasso.len()..];
    }
    saida.push_str(resto);
    saida.push_str("</score-partwise>\n");
    Some(saida)
}

fn vale_para_todos(linha: &str) -> bool {
    linha.starts_with("<direction")
        && ["<rehearsal>", "<words>", "<sound tempo="]
            .iter()
            .any(|marca| linha.contains(marca))
}

/// Cada pedaço que começa em `abre` e termina em `fecha`, na ordem.
fn trechos<'a>(texto: &'a str, abre: &str, fecha: &str) -> Vec<&'a str> {
    let mut saida = Vec::new();
    let mut resto = texto;
    while let Some(de) = resto.find(abre) {
        let Some(ate) = resto[de..].find(fecha) else {
            break;
        };
        let fim = de + ate + fecha.len();
        saida.push(&resto[de..fim]);
        resto = &resto[fim..];
    }
    saida
}

#[cfg(test)]
mod testes {
    use super::*;

    fn partitura(compassos: usize) -> String {
        let atributos = "<attributes><divisions>4</divisions><time><beats>4</beats><beat-type>4</beat-type></time><clef><sign>G</sign><line>2</line></clef></attributes>\n";
        let nota = "<note><pitch><step>C</step><octave>5</octave></pitch><duration>16</duration><type>whole</type></note>\n";
        let mut xml = "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n<score-partwise version=\"3.1\">\n<work><work-title>Santo</work-title></work>\n<part-list>\n<score-part id=\"P1\"><part-name>Voz</part-name></score-part>\n<score-part id=\"P2\"><part-name>Harmonia</part-name></score-part>\n</part-list>\n".to_owned();
        for (id, sobre) in [
            ("P1", "<rehearsal>Refrão</rehearsal>"),
            ("P2", "<words>Am7</words>"),
        ] {
            xml.push_str(&format!("<part id=\"{id}\">\n"));
            for c in 1..=compassos {
                xml.push_str(&format!("<measure number=\"{c}\">\n"));
                if c == 1 {
                    xml.push_str(atributos);
                    xml.push_str(&format!("<direction placement=\"above\"><direction-type>{sobre}</direction-type></direction>\n"));
                }
                xml.push_str(nota);
                xml.push_str("</measure>\n");
            }
            xml.push_str("</part>\n");
        }
        xml.push_str("</score-partwise>\n");
        xml
    }

    #[test]
    fn uma_parte_leva_a_cifra_e_as_marcas_das_outras() {
        for (indice, nome) in [(0, "Voz"), (1, "Harmonia")] {
            let so = so_uma_parte(&partitura(2), indice).unwrap();
            assert_eq!(so.matches("<score-part id=").count(), 1, "{so}");
            assert_eq!(so.matches("<part id=").count(), 1);
            assert!(so.contains(&format!("<part-name>{nome}</part-name>")));
            assert_eq!(so.matches("Refrão").count(), 1);
            assert_eq!(so.matches("Am7").count(), 1);
        }
        assert!(so_uma_parte(&partitura(2), 2).is_none());
    }

    #[test]
    fn desenha_em_blocos_com_a_fonte_do_app_e_sem_o_titulo() {
        let blocos = desenhar_partitura(partitura(40), Some(0), 56.0).unwrap();
        assert!(blocos.len() > 1, "{}", blocos.len());
        for bloco in &blocos {
            assert!(bloco.starts_with("<svg "));
            assert!(bloco.contains(FONTE_DO_APP));
            assert!(!bloco.contains("Times") && !bloco.contains("Santo"));
        }
        let texto = blocos.concat();
        assert!(texto.contains("Refr") && texto.contains("Am7"));
        // A grade inteira também sai.
        assert!(
            !desenhar_partitura(partitura(40), None, 56.0)
                .unwrap()
                .is_empty()
        );
    }

    #[test]
    fn pedido_que_nao_desenha_vira_erro() {
        assert!(desenhar_partitura(partitura(2), Some(9), 56.0).is_err());
        assert!(desenhar_partitura(partitura(2), None, 1.0).is_err());
        assert!(desenhar_partitura("isto não é partitura".into(), None, 56.0).is_err());
    }
}
