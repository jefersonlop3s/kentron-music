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

use std::collections::{BTreeMap, BTreeSet, HashSet};

use notation_bundle::chordpro::metro_valido;
use notation_bundle::notacao::{
    CompassoNotado, EventoNotado, Instrumento, NotaNotada, Partitura, TICKS_POR_SEMINIMA,
    TRASTE_MAX,
};

use crate::compasso::GradeContinua;
use crate::pitch_polifonico::{
    ATAQUE_BAIXA_CONFIANCA, Limiares, NotaPolifonica, decodificar_com, inferir,
};
use crate::report::Report;
use crate::wav::Audio;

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
    /// Quando, na gravação, cada compasso acontece.
    pub relogio: RelogioDosCompassos,
}

/// Onde os compassos caem na gravação, e quais notas o músico deve conferir.
#[derive(Debug, Clone, Default, PartialEq)]
pub struct RelogioDosCompassos {
    /// O segundo em que cada compasso começa, e por último o fim do derradeiro:
    /// sempre um a mais que os compassos.
    pub bordas_s: Vec<f32>,
    /// As notas escritas com alguma dúvida: `(compasso, tick, altura)`.
    pub a_conferir: BTreeSet<(usize, u32, u8)>,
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
    let mut a_conferir = BTreeSet::new();
    for (indice, mut lista) in por_barra.into_iter().enumerate() {
        lista.sort_by_key(|(inicio, _, _)| *inicio);
        let mut cursor = 0u32;
        for (inicio, mut duracao, nota) in lista {
            let original = inicio;
            let mut inicio = inicio;
            if inicio < cursor {
                inicio = cursor;
                notas_cortadas_no_compasso += 1;
            }
            if inicio >= ticks_barra {
                // Não sobrou lugar no compasso: a nota fica de fora, e é assim
                // que ela conta.
                notas_fora_da_grade += 1;
                continue;
            }
            if inicio != original {
                a_conferir.insert((indice, inicio, nota.midi));
            }
            let disponivel = ticks_barra - inicio;
            if duracao > disponivel {
                duracao = disponivel;
                notas_cortadas_no_compasso += 1;
                a_conferir.insert((indice, inicio, nota.midi));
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
        relogio: RelogioDosCompassos {
            bordas_s: (0..=n_barras)
                .map(|barra| inicio_s + barra as f32 * compasso_s)
                .collect(),
            a_conferir,
        },
    })
}

/// Teto de densidade do portão diagnóstico polifônico, em notas/segundo.
///
/// Não é limiar de acurácia: é guarda de sanidade medida no material local —
/// silêncio/ruído branco/rosa deram 0 notas, misturas reais 1,4–2,3 notas/s e o
/// *Take Five* real (piano solo denso) 6,1 notas/s; acima de 10/s a transcrição
/// não é publicada.
pub const DENSIDADE_MAXIMA_NOTAS_POR_S: f32 = 10.0;

/// Limiar histórico de amplitude (mantido para compatibilidade); a marcação
/// publicada usa [`ATAQUE_BAIXA_CONFIANCA`] (ataque discrimina mais no
/// gabarito próprio).
pub const AMPLITUDE_BAIXA_CONFIANCA: f32 = 0.5;

/// Resultado da transcrição polifônica (piano) sobre a grade contínua.
#[derive(Debug, Clone)]
pub struct TranscricaoPolifonica {
    pub partitura: Partitura,
    /// Notas detectadas pelo rastreador, antes do portão/quantização.
    pub notas_detectadas: usize,
    /// Notas efetivamente escritas na partitura (após deduplicação).
    pub notas_notadas: usize,
    /// Notas cujo início caiu fora dos compassos completos da grade.
    pub notas_fora_da_grade: usize,
    /// Notas cortadas na borda do compasso.
    pub notas_cortadas_no_compasso: usize,
    /// Notas com ataque abaixo de [`ATAQUE_BAIXA_CONFIANCA`] (mantidas na
    /// partitura, contadas como baixa confiança).
    pub notas_baixa_confianca: usize,
    /// Margem do compasso vencedor na grade contínua.
    pub margem_grade: f32,
    /// Votos no compasso vencedor / total de blocos de 50 pulsos.
    pub votos_do_compasso: usize,
    pub total_de_blocos: usize,
    /// Quando, na gravação, cada compasso acontece.
    pub relogio: RelogioDosCompassos,
}

/// Portão de confiança da grade contínua (usado antes de rodar a inferência).
///
/// # Errors
///
/// Devolve o motivo quando a grade não é confiável ([`GradeContinua::confiavel`]).
pub fn portao_de_grade(grade: &GradeContinua) -> Result<(), String> {
    if grade.confiavel() {
        return Ok(());
    }
    let votos = grade
        .votos_dos_blocos
        .iter()
        .filter(|&&k| k == grade.batidas_por_compasso)
        .count();
    Err(format!(
        "grade contínua sem confiança para notação polifônica: {}/4, margem {:.3} (mínima 0,06), {}/{} bloco(s)",
        grade.batidas_por_compasso,
        grade.margem_compasso,
        votos,
        grade.votos_dos_blocos.len()
    ))
}

/// Portão de sanidade da transcrição polifônica (grade + notas + densidade).
///
/// # Errors
///
/// Devolve o primeiro motivo de abstenção: grade não confiável, nenhuma nota
/// reconhecida (silêncio/ruído) ou densidade acima de
/// [`DENSIDADE_MAXIMA_NOTAS_POR_S`].
pub fn portao_polifonico(
    grade: &GradeContinua,
    notas: &[NotaPolifonica],
    duracao_s: f32,
) -> Result<(), String> {
    portao_de_grade(grade)?;
    if notas.is_empty() {
        return Err(
            "transcrição polifônica sem notas (silêncio/ruído ou modelo não reconheceu)".to_owned(),
        );
    }
    if !duracao_s.is_finite() || duracao_s <= 0.0 {
        return Err(format!(
            "duração inválida para o portão polifônico: {duracao_s}"
        ));
    }
    let densidade = notas.len() as f32 / duracao_s;
    if densidade > DENSIDADE_MAXIMA_NOTAS_POR_S {
        return Err(format!(
            "densidade de notas {densidade:.1}/s acima do teto {DENSIDADE_MAXIMA_NOTAS_POR_S:.1}/s — transcrição não publicada"
        ));
    }
    Ok(())
}

/// Converte um instante em posição **em batidas** na grade contínua
/// (fracionária entre batidas rastreadas; `tempos` já inclui a batida final
/// extrapolada para fechar o último compasso).
fn tempo_para_posicao_em_batidas(tempos: &[f32], t: f32) -> Option<f32> {
    if tempos.len() < 2 || !t.is_finite() {
        return None;
    }
    if t < tempos[0] || t > *tempos.last()? {
        return None;
    }
    let idx = tempos.partition_point(|&b| b <= t);
    let j = idx.saturating_sub(1).min(tempos.len() - 2);
    let dt = tempos[j + 1] - tempos[j];
    if dt <= 0.0 {
        return None;
    }
    Some(j as f32 + ((t - tempos[j]) / dt).clamp(0.0, 1.0))
}

/// Posição em batidas → tick da grade simbólica (relativo ao início do 1º
/// compasso completo), ou `None` se estiver fora dos compassos.
fn posicao_para_tick(pos: f32, i0: usize, ticks_barra: u32, n_barras: usize) -> Option<u32> {
    let relativa = pos - i0 as f32;
    if relativa < -0.05 {
        return None;
    }
    let tick = (relativa.max(0.0) * TICKS_POR_SEMINIMA as f32).round() as u32;
    if tick >= ticks_barra * n_barras as u32 {
        return None;
    }
    Some(tick)
}

/// Monta a [`Partitura`] polifônica (piano) a partir da **grade contínua** e das
/// notas transcritas (função pura; o portão de grade é conferido aqui também).
///
/// Cada batida rastreada equivale a uma semínima (`4` ticks), então o compasso
/// de `k` batidas tem `4k` ticks (5/4 = 20). O tempo é mapeado linearmente entre
/// batidas consecutivas (o solo acelera/retarda); notas que atravessam a borda
/// do compasso são cortadas e contadas. A partitura usa o BPM mediano da grade
/// (a variação de tempo não é escrita no MusicXML).
///
/// # Errors
///
/// Devolve razão quando a grade não é confiável, não há compasso completo, não
/// há batidas suficientes ou nenhuma nota cai na grade.
pub fn montar_partitura_polifonica(
    grade: &GradeContinua,
    notas: &[NotaPolifonica],
    titulo: &str,
) -> Result<TranscricaoPolifonica, String> {
    portao_de_grade(grade)?;
    let k = usize::from(grade.batidas_por_compasso);
    let i0 = usize::from(grade.fase_compasso);
    if k < 2 || i0 >= k {
        return Err(format!(
            "compasso/fase inválidos na grade contínua: {k} batidas, fase {i0}"
        ));
    }
    if grade.batidas_s.len() < i0 + k {
        return Err(format!(
            "batidas insuficientes para um compasso de {k} batidas: {} batida(s), fase {i0}",
            grade.batidas_s.len()
        ));
    }
    let compasso = (k as u8, 4u8);
    let ticks_barra = notation_bundle::notacao::metro_valido_em_ticks(compasso)?;
    let n_barras = (grade.batidas_s.len() - i0) / k;
    if n_barras == 0 {
        return Err("nenhum compasso completo na grade contínua".to_owned());
    }
    let mut tempos = grade.batidas_s.clone();
    let ultimo_intervalo = if tempos.len() >= 2 {
        tempos[tempos.len() - 1] - tempos[tempos.len() - 2]
    } else {
        grade.periodo_mediano_s
    };
    if !ultimo_intervalo.is_finite() || ultimo_intervalo <= 0.0 {
        return Err("intervalo final inválido na grade contínua".to_owned());
    }
    let ultimo = tempos[tempos.len() - 1];
    tempos.push(ultimo + ultimo_intervalo);
    let total_ticks = ticks_barra * n_barras as u32;
    let mut por_barra: Vec<Vec<(u32, u32, u8)>> = vec![Vec::new(); n_barras];
    let mut notas_fora_da_grade = 0usize;
    let mut notas_cortadas_no_compasso = 0usize;
    let mut notas_baixa_confianca = 0usize;
    let mut a_conferir = BTreeSet::new();
    for nota in notas {
        let fraca = nota.ataque < ATAQUE_BAIXA_CONFIANCA;
        if fraca {
            notas_baixa_confianca += 1;
        }
        let Some(pos_ini) = tempo_para_posicao_em_batidas(&tempos, nota.inicio_s) else {
            notas_fora_da_grade += 1;
            continue;
        };
        let Some(tick_ini) = posicao_para_tick(pos_ini, i0, ticks_barra, n_barras) else {
            notas_fora_da_grade += 1;
            continue;
        };
        let pos_fim = tempo_para_posicao_em_batidas(&tempos, nota.fim_s)
            .unwrap_or(i0 as f32 + (n_barras * k) as f32);
        let tick_fim = posicao_para_tick(pos_fim, i0, ticks_barra, n_barras).unwrap_or(total_ticks);
        let bruto = tick_fim.saturating_sub(tick_ini).max(1);
        let barra = (tick_ini / ticks_barra) as usize;
        let tick = tick_ini % ticks_barra;
        let disponivel = ticks_barra - tick;
        let duracao = bruto.min(disponivel);
        if bruto > disponivel {
            notas_cortadas_no_compasso += 1;
        }
        if fraca || bruto > disponivel {
            a_conferir.insert((barra, tick, nota.midi));
        }
        por_barra[barra].push((tick, duracao, nota.midi));
    }
    let mut notas_notadas = 0usize;
    let mut compassos = Vec::with_capacity(n_barras);
    for mut lista in por_barra {
        lista.sort_by_key(|&(tick, dur, midi)| (tick, midi, std::cmp::Reverse(dur)));
        let mut visto: HashSet<(u32, u8)> = HashSet::new();
        let mut por_inicio_duracao: BTreeMap<(u32, u32), Vec<u8>> = BTreeMap::new();
        for (tick, duracao, midi) in lista {
            if !visto.insert((tick, midi)) {
                continue;
            }
            por_inicio_duracao
                .entry((tick, duracao))
                .or_default()
                .push(midi);
        }
        let mut eventos = Vec::with_capacity(por_inicio_duracao.len());
        for ((inicio_ticks, duracao_ticks), mut midis) in por_inicio_duracao {
            midis.sort_unstable();
            let notas_evento: Vec<NotaNotada> = midis
                .into_iter()
                .map(|midi| {
                    notas_notadas += 1;
                    NotaNotada {
                        midi,
                        corda: None,
                        traste: None,
                    }
                })
                .collect();
            eventos.push(EventoNotado {
                inicio_ticks,
                duracao_ticks,
                notas: notas_evento,
                acorde: None,
            });
        }
        compassos.push(CompassoNotado { eventos });
    }
    if notas_notadas == 0 {
        return Err("nenhuma nota caiu dentro dos compassos da grade contínua".to_owned());
    }
    let partitura = Partitura {
        titulo: titulo.to_owned(),
        artista: None,
        tom: None,
        compasso,
        bpm: grade.bpm_mediano,
        instrumento: Instrumento {
            nome: "Piano".to_owned(),
            cordas: None,
        },
        compassos,
    };
    partitura.validar()?;
    let votos_do_compasso = grade
        .votos_dos_blocos
        .iter()
        .filter(|&&v| v == grade.batidas_por_compasso)
        .count();
    Ok(TranscricaoPolifonica {
        partitura,
        notas_detectadas: notas.len(),
        notas_notadas,
        notas_fora_da_grade,
        notas_cortadas_no_compasso,
        notas_baixa_confianca,
        margem_grade: grade.margem_compasso,
        votos_do_compasso,
        total_de_blocos: grade.votos_dos_blocos.len(),
        relogio: RelogioDosCompassos {
            bordas_s: (0..=n_barras).map(|barra| tempos[i0 + barra * k]).collect(),
            a_conferir,
        },
    })
}

/// Pipeline diagnóstico completo: grade contínua → portão → Basic Pitch →
/// portão de notas → [`Partitura`] polifônica em compasso (piano).
///
/// **Não altera `analisar` nem [`transcrever`]**: é o caminho novo, atrás de
/// `--musicxml-polifonico`, para solo/piano com tempo variável.
///
/// # Errors
///
/// Devolve o motivo quando a grade contínua falta ou não é confiável, quando o
/// modelo falha, ou quando o portão polifônico abstém (sem notas/densidade).
pub fn transcrever_polifonico(
    audio: &Audio,
    titulo: &str,
    modelo: &std::path::Path,
    limiares: &Limiares,
) -> Result<TranscricaoPolifonica, String> {
    let grade = crate::compasso::rastrear_grade(audio).ok_or_else(|| {
        "sem grade contínua: sem periodicidade grave ou batidas insuficientes".to_owned()
    })?;
    portao_de_grade(&grade)?;
    let ativacoes = inferir(audio, modelo)?;
    let notas = decodificar_com(&ativacoes, limiares);
    portao_polifonico(&grade, &notas, audio.duracao())?;
    montar_partitura_polifonica(&grade, &notas, titulo)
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

    fn grade_sintetica_5_4() -> GradeContinua {
        GradeContinua {
            batidas_s: (0..20).map(|i| i as f32 * 0.5).collect(),
            bpm_mediano: 120.0,
            periodo_mediano_s: 0.5,
            periodo_min_s: 0.5,
            periodo_max_s: 0.5,
            batidas_por_compasso: 5,
            fase_compasso: 0,
            margem_compasso: 0.2,
            escore_compasso: 0.4,
            escores_por_compasso: vec![0.0; 6],
            votos_dos_blocos: vec![5, 5, 5, 5],
            compassos_estimados: 4,
        }
    }

    fn nota(inicio_s: f32, fim_s: f32, midi: u8, amplitude: f32) -> NotaPolifonica {
        NotaPolifonica {
            inicio_s,
            fim_s,
            midi,
            amplitude,
            ataque: amplitude,
            pico: amplitude,
            preenchimento: 1.0,
        }
    }

    #[test]
    fn transcricao_polifonica_mapeia_notas_na_grade_continua_5_4() {
        let grade = grade_sintetica_5_4();
        let mut notas = Vec::new();
        for midi in [60u8, 64, 67] {
            notas.push(nota(0.0, 0.5, midi, 0.8));
        }
        notas.push(nota(1.0, 2.0, 72, 0.8));
        notas.push(nota(2.25, 2.65, 65, 0.8)); // atravessa a barra em 2,5 s
        notas.push(nota(2.5, 3.0, 48, 0.3)); // baixa confiança (contada)
        notas.push(nota(-0.5, -0.1, 50, 0.8)); // antes da grade
        notas.push(nota(10.5, 10.7, 52, 0.8)); // depois da grade
        let t = montar_partitura_polifonica(&grade, &notas, "Teste 5/4").expect("montar");
        assert_eq!(t.partitura.compasso, (5, 4));
        assert_eq!(t.partitura.ticks_da_barra().expect("ticks"), 20);
        assert_eq!(t.partitura.compassos.len(), 4);
        t.partitura.validar().expect("partitura válida");
        let xml = notation_bundle::musicxml::write(&t.partitura).expect("musicxml");
        let _lido = notation_bundle::musicxml::parse(&xml).expect("parser lê o MusicXML de volta");
        let barra0 = &t.partitura.compassos[0].eventos;
        let inicio = barra0
            .iter()
            .find(|e| e.inicio_ticks == 0)
            .expect("acorde no tempo 0");
        let acorde: Vec<u8> = inicio.notas.iter().map(|n| n.midi).collect();
        assert_eq!(acorde, vec![60, 64, 67]);
        assert_eq!(inicio.duracao_ticks, 4);
        let melodia = barra0
            .iter()
            .find(|e| e.inicio_ticks == 8)
            .expect("melodia no tempo 2 (tick 8)");
        assert_eq!(melodia.notas[0].midi, 72);
        assert_eq!(melodia.duracao_ticks, 8);
        let cortada = barra0
            .iter()
            .find(|e| e.inicio_ticks == 18)
            .expect("nota que atravessa o compasso");
        assert_eq!(cortada.duracao_ticks, 2, "deve ser cortada no fim da barra");
        let barra1 = &t.partitura.compassos[1].eventos;
        assert_eq!(barra1.len(), 1);
        assert_eq!(barra1[0].inicio_ticks, 0);
        assert_eq!(barra1[0].notas[0].midi, 48);
        assert_eq!(barra1[0].duracao_ticks, 4);
        assert_eq!(t.notas_detectadas, 8);
        assert_eq!(t.notas_notadas, 6);
        assert_eq!(t.notas_fora_da_grade, 2);
        assert_eq!(t.notas_cortadas_no_compasso, 1);
        assert_eq!(t.notas_baixa_confianca, 1);
        assert_eq!(t.margem_grade, 0.2);
        assert_eq!(t.votos_do_compasso, 4);
        assert_eq!(t.total_de_blocos, 4);
        // Cada compasso no segundo em que ele acontece, com o fim do último.
        assert_eq!(t.relogio.bordas_s, vec![0.0, 2.5, 5.0, 7.5, 10.0]);
        // A cortada na borda está marcada para conferir, no lugar onde foi escrita.
        assert!(
            t.relogio
                .a_conferir
                .iter()
                .any(|&(barra, tick, _)| (barra, tick) == (0, 18))
        );
    }

    #[test]
    fn transcricao_polifonica_abstem_quando_grade_ou_notas_falham() {
        let mut grade = grade_sintetica_5_4();
        let notas = vec![nota(0.5, 1.0, 60, 0.8)];
        assert!(portao_de_grade(&grade).is_ok());
        assert!(montar_partitura_polifonica(&grade, &notas, "ok").is_ok());
        // Margem insuficiente.
        grade.margem_compasso = 0.01;
        assert!(portao_de_grade(&grade).is_err());
        assert!(montar_partitura_polifonica(&grade, &notas, "x").is_err());
        // Maioria de blocos contra o vencedor.
        grade.margem_compasso = 0.2;
        grade.votos_dos_blocos = vec![5, 5, 4, 4];
        assert!(portao_polifonico(&grade, &notas, 10.0).is_err());
        grade.votos_dos_blocos = vec![5, 5, 5, 5];
        // Sem notas (silêncio/ruído).
        assert!(portao_polifonico(&grade, &[], 10.0).is_err());
        // Densidade acima do teto (101 notas em 10 s = 10,1 notas/s).
        let muitas: Vec<NotaPolifonica> = (0..101)
            .map(|i| nota(i as f32 * 0.1, i as f32 * 0.1 + 0.1, 60, 0.8))
            .collect();
        let erro = portao_polifonico(&grade, &muitas, 10.0).expect_err("densidade deve abster");
        assert!(erro.contains("densidade"), "{erro}");
        // Sem compasso completo (4 batidas para 5/4).
        let curta = GradeContinua {
            batidas_s: vec![0.0, 0.5, 1.0, 1.5],
            ..grade
        };
        assert!(montar_partitura_polifonica(&curta, &notas, "curta").is_err());
    }
}
