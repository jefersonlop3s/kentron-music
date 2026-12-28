//! Barras de ligação: colcheias e semicolcheias do mesmo tempo saem unidas.
//!
//! Sem `<beam>` cada nota sai com a sua bandeirola em quem desenha só o que o
//! arquivo marca. O MuseScore as punha sozinho.

/// Uma figura que entra em barra: onde acaba a sua nota no texto e quantas
/// barras ela pede (colcheia 1, semicolcheia 2).
struct Figura {
    fim: usize,
    niveis: usize,
}

/// Marca as barras de um compasso já escrito. `por_tempo` é quanto dura um
/// tempo, nas divisões do compasso. O tempo e a figura maior que a colcheia
/// separam os grupos; pausa curta dentro do tempo fica debaixo da barra; no
/// acorde, só a primeira nota leva a marca.
pub(super) fn marcar(compasso: &str, por_tempo: u32) -> String {
    let mut grupos: Vec<Vec<Figura>> = Vec::new();
    let mut aberto: Option<u32> = None;
    let mut posicao = 0;
    let mut inicio = 0;
    while let Some(i) = compasso[inicio..].find("<note>") {
        let de = inicio + i;
        let Some(tamanho) = compasso[de..].find("</note>") else {
            break;
        };
        let nota = &compasso[de..de + tamanho];
        inicio = de + tamanho;
        if nota.contains("<chord/>") {
            continue;
        }
        let niveis = match nota {
            n if n.contains("<type>eighth</type>") => 1,
            n if n.contains("<type>16th</type>") => 2,
            _ => 0,
        };
        let tempo = posicao / por_tempo.max(1);
        if niveis == 0 {
            aberto = None;
        } else if !nota.contains("<rest/>") {
            // As marcas entram antes das ligaduras, se a nota as tiver.
            let fim = de + nota.find("<notations>").unwrap_or(tamanho);
            let figura = Figura { fim, niveis };
            match grupos.last_mut() {
                Some(grupo) if aberto == Some(tempo) => grupo.push(figura),
                _ => grupos.push(vec![figura]),
            }
            aberto = Some(tempo);
        }
        posicao += duracao(nota);
    }

    let mut saida = String::with_capacity(compasso.len());
    let mut copiado = 0;
    for grupo in grupos.iter().filter(|g| g.len() > 1) {
        for (i, figura) in grupo.iter().enumerate() {
            saida.push_str(&compasso[copiado..figura.fim]);
            copiado = figura.fim;
            for nivel in 1..=figura.niveis {
                let antes = i > 0 && grupo[i - 1].niveis >= nivel;
                let depois = grupo.get(i + 1).is_some_and(|f| f.niveis >= nivel);
                let marca = match (antes, depois) {
                    (true, true) => "continue",
                    (false, true) => "begin",
                    (true, false) => "end",
                    // Semicolcheia sozinha na segunda barra: o toco aponta
                    // para dentro do grupo.
                    (false, false) if i > 0 => "backward hook",
                    (false, false) => "forward hook",
                };
                saida.push_str(&format!("<beam number=\"{nivel}\">{marca}</beam>"));
            }
        }
    }
    saida.push_str(&compasso[copiado..]);
    saida
}

fn duracao(nota: &str) -> u32 {
    nota.split_once("<duration>")
        .and_then(|(_, resto)| resto.split_once('<'))
        .and_then(|(valor, _)| valor.parse().ok())
        .unwrap_or(0)
}

#[cfg(test)]
mod testes {
    use super::marcar;

    fn nota(tipo: &str, duracao: u32, extra: &str) -> String {
        format!("<note>{extra}<duration>{duracao}</duration><type>{tipo}</type></note>\n")
    }

    fn marcas(xml: &str) -> Vec<String> {
        xml.lines()
            .map(|linha| {
                linha
                    .split("<beam number=\"")
                    .skip(1)
                    .map(|b| b.split('<').next().unwrap().replace("\">", " "))
                    .collect::<Vec<_>>()
                    .join(",")
            })
            .collect()
    }

    #[test]
    fn liga_por_tempo_e_poe_o_toco_para_dentro() {
        let p = "<pitch/>";
        // Colcheia pontuada + semicolcheia, depois duas colcheias.
        let compasso = [
            nota("eighth", 3, p),
            nota("16th", 1, p),
            nota("eighth", 2, p),
            nota("eighth", 2, p),
        ]
        .concat();
        assert_eq!(
            marcas(&marcar(&compasso, 4)),
            ["1 begin", "1 end,2 backward hook", "1 begin", "1 end"]
        );
    }

    #[test]
    fn pausa_acorde_e_figura_longa() {
        let p = "<pitch/>";
        let compasso = [
            // A pausa curta no meio do tempo fica debaixo da barra.
            nota("16th", 1, p),
            nota("16th", 1, "<rest/>"),
            nota("eighth", 2, p),
            // No acorde só a primeira leva a marca.
            nota("eighth", 2, p),
            nota("eighth", 2, "<chord/><pitch/>"),
            nota("eighth", 2, p),
            nota("quarter", 4, p),
        ]
        .concat();
        assert_eq!(
            marcas(&marcar(&compasso, 4)),
            [
                "1 begin,2 forward hook",
                "",
                "1 end",
                "1 begin",
                "",
                "1 end",
                ""
            ]
        );
    }

    #[test]
    fn a_marca_vem_antes_da_ligadura() {
        let p = "<pitch/>";
        let ligada = "<note><pitch/><duration>2</duration><type>eighth</type><notations><tied type=\"start\"/></notations></note>\n";
        let saida = marcar(&[nota("eighth", 2, p), ligada.to_string()].concat(), 4);
        assert!(saida.contains("<beam number=\"1\">end</beam><notations>"));
    }
}
