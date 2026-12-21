//! Mede **onde as palavras cantadas caem na grade rítmica** (item 3 do roteiro
//! de 2026-12-21; `letra_batida::medir`).
//!
//! Uso: `cargo run -q --release -p mir_engine --example medir_letra_batida -- gravacao.mp3 asr.json`
//! (o JSON é o `-ojf` do whisper.cpp). Imprime uma linha `chave=valor` com o
//! resumo e, em seguida, o histograma do desvio relativo ao tatum e o mapa de
//! palavras por tempo do compasso. O **acaso** (fase uniforme) vale 0,25 de
//! mediana relativa; só o que fica claramente abaixo disso é sinal.

use mir_engine::aderencia::PalavraAsr;
use mir_engine::letra_batida;

fn main() -> Result<(), Box<dyn std::error::Error>> {
    let args: Vec<String> = std::env::args().collect();
    let audio = mir_engine::decode::abrir(std::path::Path::new(&args[1]))?;
    let json = std::fs::read_to_string(&args[2])?;
    let (palavras, inicios_de_segmento) = palavras_do_json(&json);
    let Some(grade) = mir_engine::compasso::grade_ritmica(&audio, 0.0, None) else {
        println!("sem_grade=1 palavras={}", palavras.len());
        return Ok(());
    };
    // `CONTROLE=1`: troca as palavras por inícios **colados na grade** (um por
    // tatum com ±30 ms de ruído, meio espalhados). Prova positiva do
    // instrumento: se ele não enxergar a concentração aqui, não vale nada.
    let mut palavras = palavras;
    if std::env::var_os("CONTROLE").is_some() {
        let mut estado = 12_345_u32;
        let div = usize::from(grade.tatum_divisor.max(1));
        palavras = grade
            .batidas_s
            .windows(2)
            .enumerate()
            .flat_map(|(i, w)| {
                (0..div).map(move |k| (i, k, w[0] + (w[1] - w[0]) * k as f32 / div as f32))
            })
            .filter(|(i, k, _)| (i * 7 + k * 3) % 5 < 3)
            .map(|(_, _, t)| {
                estado = estado.wrapping_mul(1_664_525).wrapping_add(1_013_904_223);
                let ruido = ((estado >> 8) as f32 / (1u32 << 24) as f32 - 0.5) * 0.06;
                PalavraAsr {
                    texto: "x".into(),
                    inicio_s: t + ruido,
                    fim_s: t + ruido + 0.2,
                }
            })
            .collect();
    }
    let inicios: Vec<f32> = palavras.iter().map(|p| p.inicio_s).collect();
    let Some(m) = letra_batida::medir(&inicios, &grade) else {
        println!("sem_palavra_na_grade=1 palavras={}", palavras.len());
        return Ok(());
    };
    println!(
        "bpm={:.1} compasso={}/4 fase={} tatum=1/{} confiavel={} palavras={} dentro={} fora={} \
         mediana_rel={:.3} mediana_abs_ms={:.0} vies_ms={:.0} na_janela={:.3} por_acaso={:.3} por_tempo={:?}",
        grade.bpm_mediano,
        grade.batidas_por_compasso,
        grade.fase_compasso,
        grade.tatum_divisor,
        grade.confiavel(),
        palavras.len(),
        m.n,
        m.fora_da_grade,
        m.mediana_relativa,
        m.mediana_abs_ms,
        m.vies_mediano_s * 1000.0,
        m.fracao_na_janela,
        m.fracao_na_janela_por_acaso,
        m.palavras_por_tempo
    );
    // Varredura de deslocamento: o ASR tem um viés sistemático (atraso) contra a
    // grade? Para cada definição de "início da palavra", desloca todos os
    // inícios de −0,5 a +0,5 s e guarda a mediana relativa. Controle: o mesmo
    // número de inícios **uniformes** na mesma faixa — o mínimo da varredura de
    // um material sem relação com a grade mostra quanto o ruído sozinho "acha".
    let definicoes: [(&str, Vec<f32>); 4] = [
        ("inicio", palavras.iter().map(|p| p.inicio_s).collect()),
        (
            "fim_da_anterior",
            palavras.windows(2).map(|w| w[0].fim_s).collect(),
        ),
        (
            "meio",
            palavras
                .iter()
                .map(|p| (p.inicio_s + p.fim_s) / 2.0)
                .collect(),
        ),
        ("fim", palavras.iter().map(|p| p.fim_s).collect()),
    ];
    let (ini, fim) = (
        inicios.iter().copied().fold(f32::INFINITY, f32::min),
        inicios.iter().copied().fold(f32::NEG_INFINITY, f32::max),
    );
    let mut estado = 0x9E37_79B9_u32;
    let nulo: Vec<f32> = inicios
        .iter()
        .map(|_| {
            estado = estado.wrapping_mul(1_664_525).wrapping_add(1_013_904_223);
            ini + (fim - ini) * (estado >> 8) as f32 / (1u32 << 24) as f32
        })
        .collect();
    let varrer = |base: &[f32]| -> (f32, f32, f32) {
        let mut melhor = (f32::INFINITY, 0.0f32);
        let mut em_zero = f32::NAN;
        for passo in -25..=25 {
            let d = passo as f32 * 0.02;
            let deslocados: Vec<f32> = base.iter().map(|t| t + d).collect();
            if let Some(m) = letra_batida::medir(&deslocados, &grade) {
                if m.mediana_relativa < melhor.0 {
                    melhor = (m.mediana_relativa, d);
                }
                if passo == 0 {
                    em_zero = m.mediana_relativa;
                }
            }
        }
        (em_zero, melhor.0, melhor.1)
    };
    for (nome, base) in &definicoes {
        let (zero, minimo, em) = varrer(base);
        println!(
            "varredura {nome}: em_zero={zero:.3} minimo={minimo:.3} em_deslocamento={em:+.2}s"
        );
    }
    let (zero, minimo, em) = varrer(&nulo);
    println!(
        "varredura controle_uniforme: em_zero={zero:.3} minimo={minimo:.3} em_deslocamento={em:+.2}s"
    );
    // `VOZ=<vocals.wav>` (stem de voz separado): os **ataques da própria voz**
    // caem na grade? Separa "o cantor está fora da grade / a grade erra" de "o
    // ASR erra o tempo". E: a palavra do ASR cai perto de algum ataque vocal?
    if let Some(caminho) = std::env::var_os("VOZ") {
        let voz = mir_engine::wav::ler_arquivo(std::path::Path::new(&caminho))?;
        let spectro = mir_engine::spectrum::Spectrogram::new(&voz, 2048, 512);
        let ataques: Vec<f32> =
            mir_engine::onset::detectar_banda(&spectro, voz.taxa, 200.0, 4000.0)
                .into_iter()
                .map(|(t, _)| t)
                .collect();
        if let Some(m) = letra_batida::medir(&ataques, &grade) {
            println!(
                "voz: ataques={} mediana_rel={:.3} na_janela={:.3} por_acaso={:.3}",
                m.n, m.mediana_relativa, m.fracao_na_janela, m.fracao_na_janela_por_acaso
            );
        }
        // Distância de cada palavra do ASR ao ataque vocal mais próximo.
        let mut dist: Vec<f32> = inicios
            .iter()
            .filter_map(|&t| {
                ataques
                    .iter()
                    .map(|&a| a - t)
                    .min_by(|x, y| x.abs().total_cmp(&y.abs()))
            })
            .collect();
        dist.sort_by(f32::total_cmp);
        let mediana = |v: &[f32]| v.get(v.len() / 2).copied().unwrap_or(f32::NAN);
        let abs: Vec<f32> = {
            let mut a: Vec<f32> = dist.iter().map(|d| d.abs()).collect();
            a.sort_by(f32::total_cmp);
            a
        };
        println!(
            "voz×asr: palavras={} mediana_assinada_ms={:.0} mediana_abs_ms={:.0} ate_100ms={:.1}%",
            dist.len(),
            mediana(&dist) * 1000.0,
            mediana(&abs) * 1000.0,
            abs.iter().filter(|d| **d <= 0.1).count() as f32 / abs.len().max(1) as f32 * 100.0
        );
    }
    // Começos de frase (primeira palavra de cada segmento): caem no tempo 1?
    // Acaso: 1 em `batidas_por_compasso` dentro de ±meia batida.
    let mut no_tempo_1 = 0usize;
    let mut contados = 0usize;
    for &t in &inicios_de_segmento {
        if let Some(p) = letra_batida::posicao(&grade, t) {
            contados += 1;
            let perto =
                p.subdivisao == 0 || usize::from(p.subdivisao) == usize::from(grade.tatum_divisor);
            if p.tempo == 1 && perto {
                no_tempo_1 += 1;
            }
        }
    }
    println!(
        "frases: {contados} · no tempo 1 (em cima da batida): {no_tempo_1} = {:.1}% · acaso ≈ {:.1}%",
        no_tempo_1 as f32 / contados.max(1) as f32 * 100.0,
        100.0
            / f32::from(grade.batidas_por_compasso.max(1))
            / f32::from(grade.tatum_divisor.max(1))
    );
    // Histograma do |desvio| / tatum em 5 faixas de 0,1 (uniforme = 20% cada).
    let mut faixas = [0usize; 5];
    for &t in &inicios {
        if let Some(p) = letra_batida::posicao(&grade, t) {
            let r = (p.desvio_s.abs() / p.tatum_dur_s).min(0.4999);
            faixas[(r * 10.0) as usize] += 1;
        }
    }
    let total: usize = faixas.iter().sum();
    println!(
        "hist_rel(0,1 em 0,1)={:?}",
        faixas
            .iter()
            .map(|&c| (c as f32 / total.max(1) as f32 * 1000.0).round() / 10.0)
            .collect::<Vec<_>>()
    );
    Ok(())
}

/// As palavras e o instante da **primeira palavra de cada segmento** (o começo
/// de cada frase cantada, o candidato natural a cair no tempo 1).
fn palavras_do_json(json: &str) -> (Vec<PalavraAsr>, Vec<f32>) {
    let Ok(v) = serde_json::from_str::<serde_json::Value>(json) else {
        return (Vec::new(), Vec::new());
    };
    let mut out = Vec::new();
    let mut segmentos = Vec::new();
    let Some(segs) = v["transcription"].as_array() else {
        return (out, segmentos);
    };
    let mut vistos: std::collections::HashMap<String, usize> = std::collections::HashMap::new();
    for seg in segs {
        let texto = seg["text"].as_str().unwrap_or("").trim().to_lowercase();
        let n = vistos.entry(texto).or_insert(0);
        *n += 1;
        if *n > 2 {
            continue; // alucinação em laço: o mesmo trecho repetido
        }
        let Some(toks) = seg["tokens"].as_array() else {
            continue;
        };
        let antes = out.len();
        let mut cur: Option<(String, f32, f32)> = None;
        for tk in toks {
            let text = tk["text"].as_str().unwrap_or("");
            if text.is_empty() || text.starts_with('[') || text.starts_with("<|") {
                continue;
            }
            let mut from = tk["offsets"]["from"].as_f64().unwrap_or(-1.0) / 1000.0;
            let mut to = tk["offsets"]["to"].as_f64().unwrap_or(-1.0) / 1000.0;
            // `DTW=1`: usa o `t_dtw` do token (centésimos de segundo; exige
            // `whisper-cli -dtw <modelo> -nfa`) como o instante do token.
            if std::env::var_os("DTW").is_some() {
                let Some(t) = tk["t_dtw"].as_f64().filter(|t| *t >= 0.0) else {
                    continue;
                };
                from = t / 100.0;
                to = from;
            }
            if from < 0.0 {
                continue;
            }
            if text.starts_with(' ') {
                if let Some(c) = cur.take() {
                    out.push(PalavraAsr {
                        texto: c.0,
                        inicio_s: c.1,
                        fim_s: c.2,
                    });
                }
                cur = Some((text.trim().to_string(), from as f32, to as f32));
            } else if let Some(c) = cur.as_mut() {
                c.0.push_str(text);
                c.2 = to as f32;
            }
        }
        if let Some(c) = cur.take() {
            out.push(PalavraAsr {
                texto: c.0,
                inicio_s: c.1,
                fim_s: c.2,
            });
        }
        if let Some(primeira) = out.get(antes) {
            segmentos.push(primeira.inicio_s);
        }
    }
    (out, segmentos)
}
