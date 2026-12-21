//! **Letra × batida e compasso** (E-001/E-005, item 3 do roteiro de 2026-12-21).
//!
//! O alinhamento por tempos de palavra (`aderencia::alinhar_por_tempos`) diz
//! **quando** cada palavra foi cantada, em segundos. Este módulo a **coloca na
//! grade rítmica**: em que compasso, em que tempo e em que subdivisão caiu, e
//! a que distância do tatum mais próximo. É a ponte que falta para a cifra por
//! compassos poder dizer "a sílaba X cai no tempo 3 do compasso 12".
//!
//! Só **mede e posiciona**; não move nenhum tempo. Mover (encaixar a palavra no
//! tatum) só se justifica se a medição em gravações reais mostrar que a voz
//! cai perto da grade — o que `medir` quantifica contra o acaso (fase uniforme)
//! e contra o viés sistemático do ASR (`vies_mediano_s`).

use crate::compasso::GradeRitmica;
use serde::Serialize;

/// Onde um instante caiu na grade.
#[derive(Debug, Clone, Copy, PartialEq, Serialize)]
pub struct PosicaoNoCompasso {
    /// Compasso, contado do primeiro tempo 1 da grade (0). Negativo = anacruse
    /// (antes do primeiro tempo 1).
    pub compasso: i64,
    /// Tempo dentro do compasso, de 1 a `batidas_por_compasso`.
    pub tempo: u8,
    /// Subdivisão do tempo (0 = em cima da batida; `tatum_divisor / 2` = o
    /// contratempo, no 4/4 com tatum 2).
    pub subdivisao: u8,
    /// Instante do tatum mais próximo, em segundos.
    pub tatum_s: f32,
    /// `t − tatum_s`: positivo = depois da grade.
    pub desvio_s: f32,
    /// Duração do tatum nesta região, em segundos (a escala do desvio).
    pub tatum_dur_s: f32,
}

/// Posição de `t` na grade, ou `None` fora dela (antes da primeira batida, a
/// mais de um período depois da última, ou grade sem duas batidas).
#[must_use]
pub fn posicao(grade: &GradeRitmica, t: f32) -> Option<PosicaoNoCompasso> {
    let batidas = &grade.batidas_s;
    let bpc = i64::from(grade.batidas_por_compasso.max(1));
    let div = usize::from(grade.tatum_divisor.max(1));
    if batidas.len() < 2 || !t.is_finite() || t < batidas[0] {
        return None;
    }
    let i = batidas.partition_point(|&b| b <= t) - 1;
    let periodo = if i + 1 < batidas.len() {
        batidas[i + 1] - batidas[i]
    } else {
        // Depois da última batida: vale o último período, por um período só.
        let p = batidas[i] - batidas[i - 1];
        if t > batidas[i] + p {
            return None;
        }
        p
    };
    if periodo <= 0.0 {
        return None;
    }
    let fracao = (t - batidas[i]) / periodo;
    let mut k = (fracao * div as f32).round() as usize;
    let mut batida = i;
    if k >= div {
        k = 0;
        batida += 1;
    }
    let tatum_s = if k == 0 && batida > i {
        if batida < batidas.len() {
            batidas[batida]
        } else {
            batidas[i] + periodo
        }
    } else {
        batidas[i] + periodo * k as f32 / div as f32
    };
    let relativa = batida as i64 - i64::from(grade.fase_compasso);
    Some(PosicaoNoCompasso {
        compasso: relativa.div_euclid(bpc),
        tempo: (relativa.rem_euclid(bpc) + 1) as u8,
        subdivisao: k as u8,
        tatum_s,
        desvio_s: t - tatum_s,
        tatum_dur_s: periodo / div as f32,
    })
}

/// Em que compasso uma linha começa, **dizendo quando não dá para saber**.
#[derive(Debug, Clone, Copy, PartialEq, Serialize)]
pub struct CompassoDaLinha {
    /// Compasso do instante declarado (mesma contagem de [`PosicaoNoCompasso`]).
    pub compasso: i64,
    /// Tempo (1…) do instante declarado — **só vale com `ambiguo == false`**
    /// quando a incerteza é maior que uma batida.
    pub tempo: u8,
    /// A incerteza do instante cruza uma fronteira de compasso (ou sai da
    /// grade): o compasso pode ser o vizinho. É o aviso que a tela deve dar.
    pub ambiguo: bool,
}

/// Compasso em que a linha começa em `inicio_s`, dado o erro esperado do tempo
/// (`incerteza_s`, ±). **Não encaixa nada**: o ASR mede o canto com erro de
/// centenas de ms (ver `medir`), então o que se afirma é o compasso, e só com
/// a ressalva de `ambiguo` quando a incerteza alcança o compasso vizinho.
#[must_use]
pub fn compasso_da_linha(
    grade: &GradeRitmica,
    inicio_s: f32,
    incerteza_s: f32,
) -> Option<CompassoDaLinha> {
    let centro = posicao(grade, inicio_s)?;
    let incerteza = incerteza_s.abs();
    let ambiguo = [inicio_s - incerteza, inicio_s + incerteza]
        .iter()
        .any(|&t| posicao(grade, t).is_none_or(|p| p.compasso != centro.compasso));
    Some(CompassoDaLinha {
        compasso: centro.compasso,
        tempo: centro.tempo,
        ambiguo,
    })
}

/// O resumo de uma gravação: as palavras caem perto da grade, ou é acaso?
#[derive(Debug, Clone, PartialEq, Serialize)]
pub struct MedidaDeBatida {
    /// Palavras que caíram dentro da grade (as que contam).
    pub n: usize,
    /// Palavras fora da grade (antes da primeira batida ou depois da última).
    pub fora_da_grade: usize,
    /// Mediana de `|desvio| / tatum`: 0 = em cima do tatum; **0,25 é o acaso**
    /// (fase uniforme); 0,5 = sempre no meio entre dois tatums.
    pub mediana_relativa: f32,
    /// Mediana de `|desvio|`, em ms.
    pub mediana_abs_ms: f32,
    /// Mediana do desvio **com sinal**, em ms: o viés sistemático (atraso do
    /// ASR contra a grade). Perto de 0 = sem viés.
    pub vies_mediano_s: f32,
    /// Fração das palavras a menos de `JANELA_S` do tatum.
    pub fracao_na_janela: f32,
    /// A mesma fração esperada **por acaso** nesta grade (fase uniforme).
    pub fracao_na_janela_por_acaso: f32,
    /// Quantas palavras caíram em cada tempo do compasso (índice 0 = tempo 1).
    pub palavras_por_tempo: Vec<usize>,
}

/// Meia largura da janela "em cima da grade": ±50 ms.
pub const JANELA_S: f32 = 0.05;

/// Mede onde os `inicios_s` das palavras caem na grade. `None` sem palavra
/// dentro da grade.
#[must_use]
pub fn medir(inicios_s: &[f32], grade: &GradeRitmica) -> Option<MedidaDeBatida> {
    let mut relativos = Vec::new();
    let mut absolutos = Vec::new();
    let mut com_sinal = Vec::new();
    let mut dentro = 0usize;
    let mut por_acaso = 0.0f32;
    let mut por_tempo = vec![0usize; usize::from(grade.batidas_por_compasso.max(1))];
    let mut fora = 0usize;
    for &t in inicios_s {
        let Some(p) = posicao(grade, t) else {
            fora += 1;
            continue;
        };
        relativos.push(p.desvio_s.abs() / p.tatum_dur_s);
        absolutos.push(p.desvio_s.abs());
        com_sinal.push(p.desvio_s);
        if p.desvio_s.abs() <= JANELA_S {
            dentro += 1;
        }
        // Com fase uniforme, P(|desvio| ≤ J) = min(1, 2J / tatum).
        por_acaso += (2.0 * JANELA_S / p.tatum_dur_s).min(1.0);
        if let Some(c) = por_tempo.get_mut(usize::from(p.tempo) - 1) {
            *c += 1;
        }
    }
    let n = relativos.len();
    if n == 0 {
        return None;
    }
    let mediana = |v: &mut Vec<f32>| {
        v.sort_by(|a, b| a.total_cmp(b));
        let m = v.len() / 2;
        if v.len() % 2 == 1 {
            v[m]
        } else {
            (v[m - 1] + v[m]) / 2.0
        }
    };
    Some(MedidaDeBatida {
        n,
        fora_da_grade: fora,
        mediana_relativa: mediana(&mut relativos),
        mediana_abs_ms: mediana(&mut absolutos) * 1000.0,
        vies_mediano_s: mediana(&mut com_sinal),
        fracao_na_janela: dentro as f32 / n as f32,
        fracao_na_janela_por_acaso: por_acaso / n as f32,
        palavras_por_tempo: por_tempo,
    })
}

#[cfg(test)]
mod tests {
    use super::*;

    /// Grade 4/4 a 120 BPM (0,5 s por batida), tatum 1/2, primeira batida em
    /// `inicio` e tempo 1 na batida de índice `fase`.
    fn grade(inicio: f32, batidas: usize, fase: u8) -> GradeRitmica {
        let batidas_s: Vec<f32> = (0..batidas).map(|i| inicio + 0.5 * i as f32).collect();
        GradeRitmica {
            fonte: "teste".into(),
            periodos_locais_s: vec![0.5; batidas - 1],
            batidas_s,
            tatum_divisor: 2,
            batidas_por_compasso: 4,
            fase_compasso: fase,
            escore_compasso: 0.5,
            margem_compasso: 0.2,
            bpm_mediano: 120.0,
            periodo_mediano_s: 0.5,
            periodo_min_s: 0.5,
            periodo_max_s: 0.5,
            compassos_estimados: batidas / 4,
            confianca: 0.6,
            forca_pulso: 0.5,
            desvio_periodo_relativo: 0.0,
            estabilidade_periodo: 1.0,
            margem_nivel: 0.1,
            coerencia_bumbo_caixa: None,
            fase_bumbo_coincide: true,
            margem_fase_bumbo: 0.0,
            escores_por_compasso: vec![0.0; 5],
        }
    }

    #[test]
    fn posicao_diz_compasso_tempo_e_subdivisao() {
        let g = grade(1.0, 40, 1); // tempo 1 na batida de índice 1 (t = 1,5 s)
        // t = 1,5 → compasso 0, tempo 1, em cima.
        let p = posicao(&g, 1.5).unwrap();
        assert_eq!((p.compasso, p.tempo, p.subdivisao), (0, 1, 0));
        assert!(p.desvio_s.abs() < 1e-5);
        // t = 2,5 → batida 3 → tempo 3 do compasso 0, contratempo 0,25 s depois = subdivisão 1.
        let p = posicao(&g, 2.76).unwrap();
        assert_eq!((p.compasso, p.tempo, p.subdivisao), (0, 3, 1));
        assert!((p.desvio_s - 0.01).abs() < 1e-4);
        // Segundo compasso começa 2 s depois do primeiro tempo 1.
        let p = posicao(&g, 3.5).unwrap();
        assert_eq!((p.compasso, p.tempo), (1, 1));
        // Antes do primeiro tempo 1: anacruse (compasso −1, tempo 4).
        let p = posicao(&g, 1.0).unwrap();
        assert_eq!((p.compasso, p.tempo), (-1, 4));
    }

    #[test]
    fn arredonda_para_a_batida_seguinte_e_fica_fora_da_grade() {
        let g = grade(0.0, 8, 0);
        // 0,49 s está 10 ms antes da batida 1 → tempo 2, desvio negativo.
        let p = posicao(&g, 0.49).unwrap();
        assert_eq!((p.compasso, p.tempo, p.subdivisao), (0, 2, 0));
        assert!((p.desvio_s + 0.01).abs() < 1e-4);
        assert!(posicao(&g, -0.1).is_none(), "antes da primeira batida");
        assert!(posicao(&g, 99.0).is_none(), "muito depois da última");
        assert!(posicao(&g, f32::NAN).is_none());
    }

    #[test]
    fn medir_separa_palavras_na_grade_do_acaso() {
        let g = grade(0.0, 200, 0);
        // Palavras exatamente nos tatums (a cada 0,25 s) com 10 ms de jitter.
        let na_grade: Vec<f32> = (1..60).map(|i| 0.25 * i as f32 + 0.01).collect();
        let m = medir(&na_grade, &g).unwrap();
        assert!(m.mediana_relativa < 0.06, "{}", m.mediana_relativa);
        assert!((m.fracao_na_janela - 1.0).abs() < 1e-6);
        assert!(m.fracao_na_janela_por_acaso < 0.45);
        assert!((m.vies_mediano_s - 0.01).abs() < 1e-4);
        // No meio entre dois tatums (125 ms): é o pior caso, 0,5 do tatum.
        let fora_de_fase: Vec<f32> = (1..60).map(|i| 0.25 * i as f32 + 0.125).collect();
        let m = medir(&fora_de_fase, &g).unwrap();
        assert!(m.mediana_relativa > 0.45, "{}", m.mediana_relativa);
        assert!(m.fracao_na_janela < 0.05);
        // Fase uniforme: a mediana converge para o acaso (0,25).
        let uniforme: Vec<f32> = (0..400).map(|i| 1.0 + 0.0613 * i as f32).collect();
        let m = medir(&uniforme, &g).unwrap();
        assert!(
            (m.mediana_relativa - 0.25).abs() < 0.04,
            "{}",
            m.mediana_relativa
        );
        assert!(
            (m.fracao_na_janela - m.fracao_na_janela_por_acaso).abs() < 0.08,
            "{} vs {}",
            m.fracao_na_janela,
            m.fracao_na_janela_por_acaso
        );
    }

    #[test]
    fn compasso_da_linha_avisa_quando_a_incerteza_cruza_o_compasso() {
        let g = grade(0.0, 40, 0); // compassos de 2 s: [0,2) [2,4) …
        // No meio do compasso 1 (t = 3,0) com ±0,3 s: cabe, sem aviso.
        let c = compasso_da_linha(&g, 3.0, 0.3).unwrap();
        assert_eq!((c.compasso, c.tempo, c.ambiguo), (1, 3, false));
        // Logo depois da barra (t = 4,1) com ±0,3 s: pode ser o compasso 1.
        let c = compasso_da_linha(&g, 4.1, 0.3).unwrap();
        assert_eq!((c.compasso, c.ambiguo), (2, true));
        // Logo antes da barra (t = 3,9) com ±0,3 s: pode ser o compasso 2.
        assert!(compasso_da_linha(&g, 3.9, 0.3).unwrap().ambiguo);
        // Sem incerteza nunca é ambíguo; fora da grade não há resposta.
        assert!(!compasso_da_linha(&g, 4.01, 0.0).unwrap().ambiguo);
        assert!(compasso_da_linha(&g, -5.0, 0.3).is_none());
        // Incerteza que sai da grade também é ambígua (não dá para afirmar).
        assert!(compasso_da_linha(&g, 0.1, 0.3).unwrap().ambiguo);
    }

    /// Bateria sintética de verdade (áudio, não grade pronta): bumbo em todas as
    /// batidas e caixa no 2 e no 4, `bpm` fixo, `segundos` de duração.
    fn bateria(bpm: f32, segundos: f32) -> crate::wav::Audio {
        const TAXA: u32 = 22_050;
        let n = (segundos * TAXA as f32) as usize;
        let mut amostras = vec![0.0f32; n];
        let periodo = 60.0 / bpm;
        let mut ruido = 7_u32;
        for batida in 0..((segundos / periodo) as usize) {
            let inicio = (batida as f32 * periodo * TAXA as f32) as usize;
            for k in 0..(0.12 * TAXA as f32) as usize {
                let t = k as f32 / TAXA as f32;
                if let Some(a) = amostras.get_mut(inicio + k) {
                    *a += 0.9 * (2.0 * std::f32::consts::PI * 55.0 * t).sin() * (-t * 35.0).exp();
                }
            }
            if batida % 4 == 1 || batida % 4 == 3 {
                for k in 0..(0.1 * TAXA as f32) as usize {
                    ruido = ruido.wrapping_mul(1_664_525).wrapping_add(1_013_904_223);
                    let r = (ruido >> 8) as f32 / (1u32 << 24) as f32 - 0.5;
                    let t = k as f32 / TAXA as f32;
                    if let Some(a) = amostras.get_mut(inicio + k) {
                        *a += 0.6 * r * (-t * 40.0).exp();
                    }
                }
            }
        }
        crate::wav::Audio {
            metadados: std::collections::HashMap::new(),
            amostras,
            taxa: TAXA,
            canais: 1,
        }
    }

    /// De ponta a ponta com áudio de verdade: a grade que o motor **detecta** na
    /// bateria posiciona e mede as palavras — coladas nos tatums o instrumento
    /// vê a concentração; espalhadas ao acaso, vê o acaso (0,25).
    #[test]
    fn do_audio_a_medida_ve_a_voz_na_grade_e_ve_o_acaso() {
        let audio = bateria(120.0, 40.0);
        let grade = crate::compasso::grade_ritmica(&audio, 120.0, None).expect("grade da bateria");
        // O instrumento não decide o compasso (a grade é o que o detector achou);
        // o que se prova aqui é a medida contra o áudio de verdade.
        assert!(grade.batidas_s.len() > 40, "{}", grade.batidas_s.len());
        // Palavras nos tatums reais da bateria (a cada 0,25 s) com ±20 ms.
        let mut estado = 99_u32;
        let na_grade: Vec<f32> = (2..150)
            .map(|i| {
                estado = estado.wrapping_mul(1_664_525).wrapping_add(1_013_904_223);
                let ruido = ((estado >> 8) as f32 / (1u32 << 24) as f32 - 0.5) * 0.04;
                0.25 * i as f32 + ruido
            })
            .collect();
        let m = medir(&na_grade, &grade).unwrap();
        assert!(m.mediana_relativa < 0.2, "{m:?}");
        assert!(
            m.fracao_na_janela > m.fracao_na_janela_por_acaso + 0.1,
            "{m:?}"
        );
        // Acaso: inícios sem relação com a grade.
        let ao_acaso: Vec<f32> = (0..400).map(|i| 2.0 + 0.0733 * i as f32).collect();
        let m = medir(&ao_acaso, &grade).unwrap();
        assert!((m.mediana_relativa - 0.25).abs() < 0.05, "{m:?}");
    }

    #[test]
    fn medir_conta_as_palavras_por_tempo_e_as_fora_da_grade() {
        let g = grade(0.0, 16, 0); // grade vai até 7,5 s (+0,5)
        let m = medir(&[0.0, 0.5, 1.0, 1.5, 2.0, 50.0, -3.0], &g).unwrap();
        assert_eq!(m.n, 5);
        assert_eq!(m.fora_da_grade, 2);
        assert_eq!(m.palavras_por_tempo, vec![2, 1, 1, 1]);
        assert!(medir(&[99.0], &g).is_none());
    }
}
