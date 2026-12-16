//! Da análise à **partitura/tablatura**: a transcrição que o MusicXML e o GPIF
//! escrevem (R4, corte B).
//!
//! O que o motor **tem** para isso já está medido no relatório: a grade de
//! compasso confiável (`Compasso::grade_confiavel`), os acordes por trecho, a
//! linha do baixo por quadro (`crate::baixo`) e o tom. O que ele **não tem** é
//! um rastreador de pitch para instrumento harmônico — por isso a partitura é
//! uma **cifra com grade e linha do baixo**, não uma redução de piano.
//!
//! Duas disciplinas valem aqui:
//!
//! 1. **Sem grade confiável, não há notação.** Barra no lugar errado é pior que
//!    barra nenhuma; a transcrição **abstém** e devolve o motivo, em vez de
//!    inventar compassos.
//! 2. **A tablatura é a posição mais econômica** (menor traste) na afinação
//!    declarada — contrabaixo de 4 cordas, E1–A1–D2–G2. A mesma altura tem
//!    várias posições; o motor escolhe uma e diz a afinação, para o músico
//!    conferir. Nota fora do braço não é silenciada: é contada em
//!    [`Transcricao::notas_fora_da_afinacao`].

use notation_bundle::chordpro::metro_valido;
use notation_bundle::notacao::{
    CompassoNotado, EventoNotado, Instrumento, NotaNotada, Partitura, TRASTE_MAX,
};

use crate::report::Report;

/// Afinação padrão do contrabaixo de 4 cordas (MIDI, da mais grave para a mais
/// aguda): E1, A1, D2, G2.
pub const AFINACAO_CONTRABAIXO: [u8; 4] = [28, 33, 38, 43];

/// Resultado da transcrição: a partitura e o que ficou de fora com motivo.
#[derive(Debug, Clone)]
pub struct Transcricao {
    pub partitura: Partitura,
    /// Notas da linha do baixo fora do braço na afinação de
    /// [`AFINACAO_CONTRABAIXO`].
    pub notas_fora_da_afinacao: usize,
    /// Notas cujo início caiu fora dos compassos completos transcritos
    /// (antes de `inicio_s` ou depois do último compasso inteiro).
    pub notas_fora_da_grade: usize,
    /// Notas cuja duração foi cortada na borda do compasso (ou empurrada para
    /// não sobrepor a anterior na mesma barra).
    pub notas_cortadas_no_compasso: usize,
}

/// Posição mais econômica de uma altura MIDI numa afinação de cordas soltas.
///
/// As cordas vão da mais grave para a mais aguda (como em
/// [`AFINACAO_CONTRABAIXO`]); a corda devolvida está na **numeração GPIF/ATEX**
/// (1 = mais aguda). Entre as posições cabíveis no braço (`0..=traste_max`),
/// vence o **menor traste**; sem posição, `None` (o chamador conta a nota, não
/// inventa corda).
#[must_use]
pub fn posicao_no_braco(midi: u8, cordas: &[u8], traste_max: u8) -> Option<(u8, u8)> {
    let mut melhor: Option<(u8, u8)> = None;
    for (indice, &aberta) in cordas.iter().enumerate() {
        if midi < aberta {
            continue;
        }
        let traste = midi - aberta;
        if traste > traste_max {
            continue;
        }
        let corda = (cordas.len() - indice) as u8;
        if melhor.is_none_or(|(_, melhor_traste)| traste < melhor_traste) {
            melhor = Some((corda, traste));
        }
    }
    melhor
}

/// Escolhe a fórmula de compasso para a notação.
///
/// O nome sugerido pelo motor é a primeira escolha; se ele falta, a primeira
/// alternativa consistente com a barra medida (ex.: `3/4` ou `6/8`); se não há
/// nome nem alternativa, cai em `N/4` a partir das batidas medidas. A fórmula
/// continua sendo **sugestão** do motor — o músico pode trocar no app.
fn assinatura(compasso: &crate::compasso::Compasso) -> Result<(u8, u8), String> {
    if let Some(nome) = &compasso.leitura.nome {
        if let Ok(metro) = metro_valido(nome) {
            return Ok(metro);
        }
    }
    for alternativa in &compasso.leitura.alternativas {
        if let Ok(metro) = metro_valido(alternativa) {
            return Ok(metro);
        }
    }
    if compasso.batidas_por_compasso > 0 {
        return metro_valido(&format!("{}/4", compasso.batidas_por_compasso));
    }
    Err("compasso indeterminado".to_owned())
}

/// Converte um instante em segundos para `(compasso, tick)` na grade completa.
fn posicao_na_grade(
    tempo_s: f32,
    inicio_s: f32,
    compasso_s: f32,
    ticks_barra: u32,
    n_barras: usize,
) -> Option<(usize, u32)> {
    if !tempo_s.is_finite() || compasso_s <= 0.0 || n_barras == 0 {
        return None;
    }
    let relativo = tempo_s - inicio_s;
    if relativo < -0.05 {
        return None;
    }
    let relativo = relativo.max(0.0);
    let indice = (relativo / compasso_s).floor() as usize;
    let dentro_s = relativo - indice as f32 * compasso_s;
    let mut tick = ((dentro_s / compasso_s) * ticks_barra as f32).round() as u32;
    let mut indice = indice;
    if tick >= ticks_barra {
        indice += 1;
        tick = 0;
    }
    if indice >= n_barras {
        return None;
    }
    Some((indice, tick))
}

/// Transcreve a análise para [`Partitura`] (cifra com grade + linha do baixo).
///
/// # Errors
///
/// Devolve a razão quando a grade **não é confiável** (o motor não desenha
/// compasso em cima de palpite), quando o compasso não tem fórmula válida, ou
/// quando o áudio não contém ao menos um compasso inteiro a partir de
/// `inicio_s`.
pub fn transcrever(relatorio: &Report, titulo: &str) -> Result<Transcricao, String> {
    let compasso = &relatorio.compasso;
    if !compasso.grade_confiavel() {
        return Err(format!(
            "sem grade confiável para notação: {} batida(s), margem {:.3}, aviso de nível {}, métrica instável {} — {}",
            compasso.batidas_por_compasso,
            compasso.margem,
            if compasso.aviso_de_nivel.is_some() {
                "sim"
            } else {
                "não"
            },
            if compasso.metrica_instavel {
                "sim"
            } else {
                "não"
            },
            compasso.regra
        ));
    }
    let assinatura = assinatura(compasso)?;
    let ticks_barra = notation_bundle::notacao::metro_valido_em_ticks(assinatura)?;
    let compasso_s = compasso.compasso_s;
    if !compasso_s.is_finite() || compasso_s <= 0.0 {
        return Err("compasso sem duração em segundos".to_owned());
    }
    let inicio_s = compasso.inicio_s;
    let duracao_s = relatorio.audio.duracao_s;
    if duracao_s <= inicio_s + compasso_s {
        return Err(format!(
            "áudio curto demais para um compasso inteiro: {duracao_s:.2} s, início {inicio_s:.2} s, barra {compasso_s:.2} s"
        ));
    }
    let n_barras = ((duracao_s - inicio_s) / compasso_s).floor() as usize;
    if n_barras == 0 {
        return Err("nenhum compasso inteiro na grade".to_owned());
    }
    let escala = ticks_barra as f32 / compasso_s;
    let mut barras: Vec<Vec<EventoNotado>> = vec![Vec::new(); n_barras];

    // Acordes por trecho: entram como eventos só de acorde na posição do tempo.
    for trecho in &relatorio.chords {
        let Some((indice, tick)) =
            posicao_na_grade(trecho.inicio_s, inicio_s, compasso_s, ticks_barra, n_barras)
        else {
            continue;
        };
        let ja_existe = barras[indice].iter().any(|e| {
            e.inicio_ticks == tick
                && e.notas.is_empty()
                && e.acorde.as_deref() == Some(trecho.acorde.as_str())
        });
        if !ja_existe {
            barras[indice].push(EventoNotado {
                inicio_ticks: tick,
                duracao_ticks: 0,
                notas: Vec::new(),
                acorde: Some(trecho.acorde.clone()),
            });
        }
    }

    // Linha do baixo -> notas com corda/traste e quantização.
    let mut por_barra: Vec<Vec<(u32, u32, NotaNotada)>> = vec![Vec::new(); n_barras];
    let mut notas_fora_da_afinacao = 0usize;
    let mut notas_fora_da_grade = 0usize;
    let mut notas_cortadas_no_compasso = 0usize;
    for nota in &relatorio.linha_baixo {
        let Some((indice, inicio_tick)) =
            posicao_na_grade(nota.inicio_s, inicio_s, compasso_s, ticks_barra, n_barras)
        else {
            notas_fora_da_grade += 1;
            continue;
        };
        let Some((corda, traste)) = posicao_no_braco(nota.midi, &AFINACAO_CONTRABAIXO, TRASTE_MAX)
        else {
            notas_fora_da_afinacao += 1;
            continue;
        };
        let duracao_s = (nota.fim_s - nota.inicio_s).max(0.0);
        let duracao_ticks = (duracao_s * escala).round().max(1.0) as u32;
        por_barra[indice].push((
            inicio_tick,
            duracao_ticks,
            NotaNotada {
                midi: nota.midi,
                corda: Some(corda),
                traste: Some(traste),
            },
        ));
    }

    let mut tem_notas = false;
    for (indice, mut lista) in por_barra.into_iter().enumerate() {
        lista.sort_by_key(|(inicio, _, _)| *inicio);
        let mut cursor = 0u32;
        for (inicio, mut duracao, nota) in lista {
            let mut inicio = inicio;
            if inicio < cursor {
                inicio = cursor;
                notas_cortadas_no_compasso += 1;
            }
            if inicio >= ticks_barra {
                notas_cortadas_no_compasso += 1;
                continue;
            }
            let disponivel = ticks_barra - inicio;
            if duracao > disponivel {
                duracao = disponivel;
                notas_cortadas_no_compasso += 1;
            }
            let duracao = duracao.max(1);
            barras[indice].push(EventoNotado {
                inicio_ticks: inicio,
                duracao_ticks: duracao,
                notas: vec![nota],
                acorde: None,
            });
            cursor = inicio + duracao;
            tem_notas = true;
        }
    }

    let instrumento = if tem_notas {
        Instrumento {
            nome: "Contrabaixo (4 cordas)".to_owned(),
            cordas: Some(AFINACAO_CONTRABAIXO.to_vec()),
        }
    } else {
        Instrumento {
            nome: "Cifra".to_owned(),
            cordas: None,
        }
    };
    let tom = relatorio.tonalidade.rotulo();
    let partitura = Partitura {
        titulo: titulo.to_owned(),
        artista: None,
        tom: if tom == "?" {
            None
        } else {
            Some(tom.to_owned())
        },
        compasso: assinatura,
        bpm: if compasso.periodo_s > 0.0 {
            60.0 / compasso.periodo_s
        } else {
            relatorio.tempo.bpm
        },
        instrumento,
        compassos: barras
            .into_iter()
            .map(|eventos| CompassoNotado { eventos })
            .collect(),
    };
    partitura.validar()?;
    Ok(Transcricao {
        partitura,
        notas_fora_da_afinacao,
        notas_fora_da_grade,
        notas_cortadas_no_compasso,
    })
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn posicao_no_braco_escolhe_o_menor_traste() {
        let cordas = AFINACAO_CONTRABAIXO;
        assert_eq!(posicao_no_braco(28, &cordas, TRASTE_MAX), Some((4, 0)));
        assert_eq!(posicao_no_braco(33, &cordas, TRASTE_MAX), Some((3, 0)));
        assert_eq!(posicao_no_braco(36, &cordas, TRASTE_MAX), Some((3, 3)));
        assert_eq!(posicao_no_braco(38, &cordas, TRASTE_MAX), Some((2, 0)));
        assert_eq!(posicao_no_braco(43, &cordas, TRASTE_MAX), Some((1, 0)));
        // Sol2# (44): corda 1, traste 1; a corda 2 exigiria traste 6.
        assert_eq!(posicao_no_braco(44, &cordas, TRASTE_MAX), Some((1, 1)));
        // Ré3 (50): corda 2 traste 12 × corda 1 traste 7 -> vence 7.
        assert_eq!(posicao_no_braco(50, &cordas, TRASTE_MAX), Some((1, 7)));
        assert_eq!(posicao_no_braco(27, &cordas, TRASTE_MAX), None);
        assert_eq!(posicao_no_braco(68, &cordas, TRASTE_MAX), None);
    }

    #[test]
    fn posicao_na_grade_quantiza_e_trata_borda() {
        // 4/4: 16 ticks por barra de 2 s; início em 0.
        assert_eq!(posicao_na_grade(0.0, 0.0, 2.0, 16, 4), Some((0, 0)));
        assert_eq!(posicao_na_grade(0.5, 0.0, 2.0, 16, 4), Some((0, 4)));
        assert_eq!(posicao_na_grade(1.98, 0.0, 2.0, 16, 4), Some((1, 0)));
        assert_eq!(posicao_na_grade(7.5, 0.0, 2.0, 16, 4), Some((3, 12)));
        assert_eq!(posicao_na_grade(7.99, 0.0, 2.0, 16, 4), None);
        assert_eq!(posicao_na_grade(8.0, 0.0, 2.0, 16, 4), None);
        assert_eq!(posicao_na_grade(-1.0, 0.0, 2.0, 16, 4), None);
    }
}
