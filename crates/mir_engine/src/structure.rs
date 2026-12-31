//! Andamento e estrutura.
//!
//! - **Andamento**: autocorrelação da novidade espectral na faixa de 60–200 BPM,
//!   com dobra do resultado quando a estimativa cai no harmônico.
//! - **Batidas**: picos da novidade acima de um limiar móvel, com distância
//!   mínima entre eles.
//! - **Estrutura**: cortes por **proeminência local** da novidade — o pico tem
//!   de superar a média da vizinhança e o percentil da curva. Cada trecho ganha
//!   uma assinatura (croma médio) e trechos parecidos recebem o mesmo rótulo
//!   (A, B, C…).
//!
//!   O critério anterior (limiar global + `trecho_minimo_s`) cortava **na grade
//!   do parâmetro**: medido no Harmonix Set em 2026-12-09, 23 de 26 faixas
//!   tinham intervalo mediano de **~15,2 s** entre seções com `trecho_minimo_s
//!   = 15` (CV de 0,00 em algumas) — a música ficava de fora. Com proeminência,
//!   o padrão de 15 s desaparece e a F de fronteiras sobe.
//!
//! **Rótulo não é semântica.** O motor detecta repetição e contraste; chamar um
//! trecho de "refrão" é inferência por posição e recorrência, para o músico
//! confirmar — não é compreensão musical.

use serde::Serialize;

use crate::spectrum::{Chroma, Spectrogram};

/// Andamento estimado.
#[derive(Debug, Clone, Serialize)]
pub struct Tempo {
    pub bpm: f32,
    /// Instantes das batidas detectadas, em segundos.
    pub batidas_s: Vec<f32>,
}

/// Um trecho da estrutura.
#[derive(Debug, Clone, Serialize)]
pub struct Section {
    pub inicio_s: f32,
    pub fim_s: f32,
    /// Rótulo de repetição: `A`, `B`, `C`…
    pub rotulo: String,
    /// Papel **inferido** por posição e recorrência.
    pub papel: String,
    /// Energia média do trecho, relativa à média da música.
    pub energia_relativa: f32,
}

/// Picos de uma curva, com limiar móvel e distância mínima.
/// Janela (±) da média local usada como base do pico, em segundos. Uma seção
/// de música tem 10–30 s; ±20 s dá a base sem engolir o próprio pico.
const JANELA_PROEMINENCIA_S: f32 = 20.0;

/// Quanto o pico tem de superar a média local para ser fronteira.
const FATOR_PROMINENCIA: f32 = 1.2;

/// Percentil da curva abaixo do qual o pico nem é considerado.
const PERCENTIL_FRONTEIRA: f32 = 0.70;

/// Raio do kernel de tabuleiro de Foote, em segundos.
///
/// **Sondado em 2026-12-09**: ±4 s (0,32) não bate o ±8 s (0,33) no Harmonix
/// Set — o tamanho do kernel não é a alavanca da F; o que limita é a novidade.
const JANELA_FOOTE_S: usize = 8;

/// Picos **proeminentes** da novidade: máximos locais que superam a média da
/// vizinhança de ±[`JANELA_PROEMINENCIA_S`] e o percentil
/// [`PERCENTIL_FRONTEIRA`] da curva, respeitando o espaçamento mínimo.
fn picos_prominentes(curva: &[f32], fps: f32, distancia_min_s: f32) -> Vec<usize> {
    if curva.len() < 3 {
        return Vec::new();
    }
    let janela = ((JANELA_PROEMINENCIA_S * fps) as usize).max(1);
    // Média local por soma de prefixo: O(n), sem janela deslizante aninhada.
    let mut prefixo = vec![0.0f64; curva.len() + 1];
    for (i, v) in curva.iter().enumerate() {
        prefixo[i + 1] = prefixo[i] + f64::from(*v);
    }
    let mut ordenada = curva.to_vec();
    ordenada.sort_by(|a, b| a.partial_cmp(b).unwrap_or(std::cmp::Ordering::Equal));
    let indice = ((ordenada.len() as f32 * PERCENTIL_FRONTEIRA) as usize)
        .min(ordenada.len().saturating_sub(1));
    let piso = ordenada[indice];
    let distancia = ((distancia_min_s * fps) as usize).max(1);
    let mut saida: Vec<usize> = Vec::new();
    for i in 1..curva.len() - 1 {
        if curva[i] < piso || curva[i] < curva[i - 1] || curva[i] < curva[i + 1] {
            continue;
        }
        let de = i.saturating_sub(janela);
        let ate = (i + janela).min(curva.len());
        let base = ((prefixo[ate] - prefixo[de]) / (ate - de) as f64) as f32;
        if base <= f32::EPSILON || curva[i] < FATOR_PROMINENCIA * base {
            continue;
        }
        if saida.last().is_some_and(|&u| i - u < distancia) {
            continue;
        }
        saida.push(i);
    }
    saida
}

fn picos(curva: &[f32], fps: f32, distancia_min_s: f32, fator: f32) -> Vec<usize> {
    if curva.is_empty() {
        return Vec::new();
    }
    let media = curva.iter().sum::<f32>() / curva.len() as f32;
    let variancia =
        curva.iter().map(|v| (v - media) * (v - media)).sum::<f32>() / curva.len() as f32;
    let limiar = media + fator * variancia.sqrt();
    let distancia = ((distancia_min_s * fps) as usize).max(1);
    let mut saida: Vec<usize> = Vec::new();
    for i in 1..curva.len().saturating_sub(1) {
        if curva[i] >= limiar
            && curva[i] >= curva[i - 1]
            && curva[i] > curva[i + 1]
            && saida.last().is_none_or(|&u| i - u >= distancia)
        {
            saida.push(i);
        }
    }
    saida
}

/// Estima andamento e batidas pela novidade espectral.
#[must_use]
pub fn estimate_tempo(spectro: &Spectrogram, taxa: u32) -> Tempo {
    let novidade = spectro.novidade();
    let fps = spectro.quadros_por_segundo(taxa).max(1.0);
    if novidade.len() < 8 {
        return Tempo {
            bpm: 0.0,
            batidas_s: Vec::new(),
        };
    }
    // Remove o nível médio: autocorrelação de sinal com offset não acha período.
    let media = novidade.iter().sum::<f32>() / novidade.len() as f32;
    let curva: Vec<f32> = novidade.iter().map(|v| (v - media).max(0.0)).collect();
    let min_lag = (fps * 60.0 / 200.0) as usize;
    // Áudio curto demais para o menor lag: sem período, devolve vazio em vez
    // de estourar a subtração no correlacionamento.
    if curva.len() <= min_lag + 2 {
        return Tempo {
            bpm: 0.0,
            batidas_s: Vec::new(),
        };
    }
    let max_lag = ((fps * 60.0 / 60.0) as usize)
        .min(curva.len() / 2)
        .max(min_lag + 1)
        .min(curva.len() - 1);
    let correlacao = |lag: usize| -> f32 {
        (0..curva.len() - lag)
            .map(|i| curva[i] * curva[i + lag])
            .sum()
    };
    let mut melhor = (min_lag, f32::MIN);
    for lag in min_lag..max_lag {
        let soma = correlacao(lag);
        if soma > melhor.1 {
            melhor = (lag, soma);
        }
    }
    // **Interpolação parabólica do pico.** Sem ela o BPM só assume `60·fps/lag`
    // com lag **inteiro** — degraus de ~5% que ainda dependem da taxa de
    // amostragem do arquivo. Medido em 2026-11-22: 161,5 · 117,5 · 107,7 (44,1 kHz)
    // e 165,4 · 175,8 · 127,8 (48 kHz) são **todos** lags inteiros, e o mesmo
    // `Me Derramar` deu 117,2 no original e 117,5 no corte a 22 kHz. Com a grade
    // derivando 5% por batida o acento não alinha dentro do compasso — e é a
    // mesma interpolação que o espectro já usa nos picos (`spectrum::para_cada_pico`).
    let lag = if melhor.0 > min_lag && melhor.0 + 1 < max_lag {
        let (a, b, c) = (correlacao(melhor.0 - 1), melhor.1, correlacao(melhor.0 + 1));
        let denominador = a - 2.0 * b + c;
        if denominador.abs() > f32::EPSILON {
            (melhor.0 as f32 + 0.5 * (a - c) / denominador)
                .clamp(melhor.0 as f32 - 0.5, melhor.0 as f32 + 0.5)
        } else {
            melhor.0 as f32
        }
    } else {
        melhor.0 as f32
    };
    let mut bpm = 60.0 * fps / lag;
    // Abaixo de 70 pode ser o harmônico de um pulso rápido ou uma balada lenta:
    // só dobra quando o pulso rápido aparece no áudio.
    if bpm < 70.0 {
        let caixa = ataques_da_caixa(spectro, taxa);
        if tem_o_dobro(&[&curva, &caixa], lag) {
            bpm *= 2.0;
        }
    }
    while bpm > 190.0 {
        bpm /= 2.0;
    }
    let batidas_s = picos(&novidade, fps, 0.25, 0.8)
        .into_iter()
        .map(|i| i as f32 / fps)
        .collect();
    Tempo { bpm, batidas_s }
}

/// Quanto o meio período precisa repetir, perto do período inteiro, para o
/// andamento dobrar.
const APOIO_PARA_DOBRAR: f32 = 0.65;

/// Ataques na banda da pele da caixa, sem o nível médio.
fn ataques_da_caixa(spectro: &Spectrogram, taxa: u32) -> Vec<f32> {
    let energia = spectro.energia_banda(
        taxa,
        crate::percussao::CAIXA_DE_HZ,
        crate::percussao::CAIXA_ATE_HZ,
    );
    let mut anterior = energia.first().copied().unwrap_or(0.0);
    let subidas: Vec<f32> = energia
        .iter()
        .map(|&e| {
            let subida = (e - anterior).max(0.0);
            anterior = e;
            subida
        })
        .collect();
    let media = subidas.iter().sum::<f32>() / subidas.len().max(1) as f32;
    subidas.iter().map(|v| (v - media).max(0.0)).collect()
}

/// O pulso no **dobro** do andamento existe? Compara, em cada curva de ataques,
/// a repetição no meio período com a do período inteiro e tira a média.
///
/// A regra anterior dobrava tudo abaixo de 70 sem olhar, e entregava 134 numa
/// balada de 67. Medido em 2026-12-28 nas faixas que caem abaixo de 70: as sete
/// anotadas do Harmonix Set que são mesmo rápidas ficam em 0,72 ou mais, e a
/// balada em 0,57. **É pouca folga e poucas faixas**: perto de 70 e de 140 os
/// dois níveis quase empatam, e a autocorrelação sozinha não decide todos.
fn tem_o_dobro(curvas: &[&[f32]], periodo: f32) -> bool {
    let repete = |curva: &[f32], lag: f32| -> f32 {
        let media_em = |l: usize| -> f32 {
            if l >= curva.len() {
                return 0.0;
            }
            let soma: f32 = curva.iter().zip(&curva[l..]).map(|(a, b)| a * b).sum();
            soma / (curva.len() - l) as f32
        };
        // ±2%: o período não cai num quadro inteiro.
        [-0.02f32, -0.01, 0.0, 0.01, 0.02]
            .iter()
            .map(|folga| {
                let l = lag * (1.0 + folga);
                let (i, f) = (l as usize, l.fract());
                media_em(i) * (1.0 - f) + media_em(i + 1) * f
            })
            .fold(0.0, f32::max)
    };
    let razoes: Vec<f32> = curvas
        .iter()
        .filter_map(|curva| {
            let inteiro = repete(curva, periodo);
            (inteiro > f32::EPSILON).then(|| repete(curva, periodo * 0.5) / inteiro)
        })
        .collect();
    !razoes.is_empty() && razoes.iter().sum::<f32>() / razoes.len() as f32 >= APOIO_PARA_DOBRAR
}

/// Segmenta a música e rotula por repetição.
#[must_use]
pub fn segment(
    spectro: &Spectrogram,
    chroma: &Chroma,
    taxa: u32,
    trecho_minimo_s: f32,
) -> Vec<Section> {
    // A novidade crua tem pico a cada batida (escala de 20 ms). Estrutura vive
    // na escala de **1 s**: a curva é reduzida antes de procurar fronteira. Sem
    // isso, a proeminência acha 42 seções onde há 9 (medido em `0001_12step`).
    let fina = spectro.novidade();
    let fps_fino = spectro.quadros_por_segundo(taxa).max(1.0);
    let passo = (fps_fino.round() as usize).max(1);
    let novidade: Vec<f32> = fina
        .chunks(passo)
        .map(|bloco| bloco.iter().sum::<f32>() / bloco.len() as f32)
        .collect();
    let fps = fps_fino / passo as f32;
    let duracao = novidade.len() as f32 / fps;
    if duracao <= 0.0 {
        return Vec::new();
    }
    // Fronteiras por proeminência local. Antes o limiar era **global** (média +
    // 2σ) e o corte respeitava `trecho_minimo_s` (15 s): numa música com
    // novidade periódica isso vira uma **grade**, e o pico escolhido é só "o
    // primeiro depois de 15 s". Medido no Harmonix Set (2026-12-09): 23 de 26
    // faixas com intervalo mediano ≈15,2 s entre seções. Agora o pico tem de
    // superar a média de ±20 s **e** o percentil 90 da curva.
    // Fronteira de seção: **novidade de matriz de auto-similaridade** (Foote).
    //
    // Uma curva escalar de mudança não localiza a fronteira — medido em
    // 2026-12-09 no Harmonix Set: com `1 − cos` de croma, a mediana da distância
    // entre o corte e a fronteira real ficou em **5,5 s** e a F não saiu de
    // 0,27. A matriz diz o que a curva não diz: *o trecho antes se parece com o
    // antes* e *o depois com o depois*, e a fronteira é onde essa diagonal quebra
    // — o kernel de tabuleiro de Foote mede exatamente isso.
    let segundos = novidade.len().max(2);
    let bandas = [
        (60.0, 120.0),
        (120.0, 250.0),
        (250.0, 500.0),
        (500.0, 1_000.0),
        (1_000.0, 2_000.0),
        (2_000.0, 4_000.0),
        (4_000.0, 8_000.0),
    ];
    // Assinatura por segundo: croma normalizado + energia de banda em escala log.
    // Croma sozinho confunde verso e refrão (mesmo campo harmônico); a energia
    // por banda traz a instrumentação (entra bateria, entra voz de apoio).
    let mut assinaturas: Vec<[f32; 19]> = Vec::with_capacity(segundos);
    // Uma vez para a música inteira: cada banda percorre todos os quadros.
    let energias: Vec<Vec<f32>> = bandas
        .iter()
        .map(|(f_baixa, f_alta)| spectro.energia_banda(taxa, *f_baixa, *f_alta))
        .collect();
    for k in 0..segundos {
        let (de, ate) = (k as f32, (k + 1) as f32);
        let croma = chroma.media(de, ate);
        let norma: f32 = croma.iter().map(|v| v * v).sum::<f32>().sqrt().max(1e-6);
        let mut vetor = [0.0f32; 19];
        for (i, v) in croma.iter().enumerate() {
            vetor[i] = v / norma;
        }
        for (i, energia) in energias.iter().enumerate() {
            let a = ((de * fps_fino) as usize).min(energia.len().saturating_sub(1));
            let b = ((ate * fps_fino) as usize).min(energia.len());
            let media = if b > a {
                energia[a..b].iter().sum::<f32>() / (b - a) as f32
            } else {
                0.0
            };
            // `log1p` comprime a faixa dinâmica; sem isso o grave domina a norma.
            vetor[12 + i] = (1.0 + 1_000.0 * media.max(0.0)).ln();
        }
        let norma: f32 = vetor.iter().map(|v| v * v).sum::<f32>().sqrt().max(1e-6);
        for v in &mut vetor {
            *v /= norma;
        }
        assinaturas.push(vetor);
    }
    let mut auto_similaridade = vec![vec![0.0f32; segundos]; segundos];
    for i in 0..segundos {
        for j in i..segundos {
            let cos: f32 = assinaturas[i]
                .iter()
                .zip(&assinaturas[j])
                .map(|(a, b)| a * b)
                .sum();
            auto_similaridade[i][j] = cos;
            auto_similaridade[j][i] = cos;
        }
    }
    // O kernel é **proporcional** ao material: ±8 s exige ≥17 s de áudio (e um
    // trecho precisa de pelo menos 4 s de cada lado para o tabuleiro comparar).
    // Fixo, um clipe de 16 s ficava com **zero** fronteira (medido no teste
    // sintético de 2 voltas: caiu de 3 trechos para 2).
    let raio = JANELA_FOOTE_S.min(segundos / 4).max(1);
    let mut mudanca = vec![0.0f32; segundos];
    let centro = segundos.saturating_sub(raio);
    for (i, valor) in mudanca
        .iter_mut()
        .enumerate()
        .take(centro)
        .skip(raio.min(centro))
    {
        let mut soma = 0.0f32;
        for a in -(raio as i32)..=(raio as i32) {
            if a == 0 {
                continue;
            }
            for b in -(raio as i32)..=(raio as i32) {
                if b == 0 {
                    continue;
                }
                // Tabuleiro: positivo fora da diagonal, negativo dentro dela.
                let sinal = if (a > 0) == (b > 0) { 1.0 } else { -1.0 };
                let peso = (-((a * a + b * b) as f32) / (2.0 * (raio as f32 / 2.0).powi(2))).exp();
                let (x, y) = (i as i32 + a, i as i32 + b);
                soma += sinal * peso * auto_similaridade[x as usize][y as usize];
            }
        }
        *valor = soma;
    }
    let mut cortes: Vec<f32> = vec![0.0];
    for i in picos_prominentes(&mudanca, 1.0, trecho_minimo_s) {
        // O pico `i` é a **centro** da janela de tabuleiro da matriz de
        // auto-similaridade, cujas assinaturas são os blocos de 1 s `[i, i+1)`.
        // A troca de bloco `i−1 → i` acontece no instante `i` (o início do
        // bloco novo), não em `i−1`: numa troca sintética de acorde aos 10,0 s
        // o pico saía em 9,0 s (1 s adiantado). Medido no Harmonix (26 faixas):
        // corrigir a fronteira para `i+1` sobe a F média de 0,348 para **0,382**
        // (o deslocamento +1,0 s é o vértice da varredura; +0,5 fica 0,374 e
        // +1,5 cai para 0,363). É a mesma convenção que o alinhamento usa ao
        // ancorar linhas no início de seção.
        let t = i as f32 + 1.0;
        if t - cortes.last().copied().unwrap_or(0.0) >= trecho_minimo_s {
            cortes.push(t);
        }
    }
    cortes.push(duracao);

    // Assinatura por trecho (croma médio) e energia relativa (novidade média).
    let energia_total = novidade.iter().sum::<f32>() / novidade.len() as f32;
    let mut assinaturas: Vec<[f32; 12]> = Vec::new();
    let mut trechos: Vec<(f32, f32, f32)> = Vec::new();
    for par in cortes.windows(2) {
        let (inicio, fim) = (par[0], par[1]);
        let inicio_q = ((inicio * fps) as usize).min(novidade.len());
        let fim_q = ((fim * fps) as usize).min(novidade.len());
        let energia = if fim_q > inicio_q {
            novidade[inicio_q..fim_q].iter().sum::<f32>() / (fim_q - inicio_q) as f32
        } else {
            0.0
        };
        assinaturas.push(chroma.media(inicio, fim));
        trechos.push((inicio, fim, energia));
    }

    // Agrupa por semelhança de croma: cosseno acima de 0,95 é o mesmo rótulo.
    // 0,9 criava agrupamento excessivo (seções diferentes com perfil harmônico
    // parecido eram tratadas como a mesma seção).
    let mut rotulos: Vec<usize> = Vec::new();
    let mut proximo = 0usize;
    for (i, assinatura) in assinaturas.iter().enumerate() {
        let norma = (assinatura.iter().map(|v| v * v).sum::<f32>()).sqrt();
        let mut achado = None;
        if norma > 0.0 {
            for (j, anterior) in assinaturas[..i].iter().enumerate() {
                let norma_j = (anterior.iter().map(|v| v * v).sum::<f32>()).sqrt();
                if norma_j <= 0.0 {
                    continue;
                }
                let cos: f32 =
                    (0..12).map(|k| assinatura[k] * anterior[k]).sum::<f32>() / (norma * norma_j);
                if cos > 0.95 {
                    achado = Some(rotulos[j]);
                    break;
                }
            }
        }
        match achado {
            Some(rotulo) => rotulos.push(rotulo),
            None => {
                rotulos.push(proximo);
                proximo += 1;
            }
        }
    }

    // Papel inferido: posição manda; a seção MAIS repetida é a candidata a
    // refrão; as outras que também voltam são seções repetidas; o que aparece
    // uma vez só, no meio, é candidato a interlúdio. É inferência, não semântica.
    let contagem_por_rotulo: Vec<usize> = (0..proximo)
        .map(|r| rotulos.iter().filter(|&&x| x == r).count())
        .collect();
    let mais_repetido = contagem_por_rotulo
        .iter()
        .enumerate()
        .max_by_key(|&(_, &n)| n)
        .map(|(r, &n)| (r, n))
        .unwrap_or((0, 0));

    trechos
        .iter()
        .enumerate()
        .map(|(i, &(inicio, fim, energia))| {
            let rotulo = rotulos[i];
            let repeticoes = contagem_por_rotulo[rotulo];
            let papel = if i == 0 {
                "introducao".to_owned()
            } else if i == trechos.len() - 1 {
                "final".to_owned()
            } else if rotulo == mais_repetido.0 && mais_repetido.1 >= 2 {
                "refrao_candidato".to_owned()
            } else if repeticoes >= 2 {
                "secao_repetida".to_owned()
            } else {
                "interludio_candidato".to_owned()
            };
            Section {
                inicio_s: inicio,
                fim_s: fim,
                rotulo: format!("{}", (b'A' + rotulo as u8) as char),
                papel,
                energia_relativa: if energia_total > 0.0 {
                    energia / energia_total
                } else {
                    1.0
                },
            }
        })
        .collect()
}

#[cfg(test)]
mod testes_do_andamento {
    use super::{estimate_tempo, tem_o_dobro};
    use crate::spectrum::Spectrogram;

    const FPS: f32 = 43.07;

    /// Um minuto de ataques a `bpm`, com uma força por subdivisão da batida.
    fn pulso(bpm: f32, subdivisoes: &[f32]) -> Vec<f32> {
        let mut curva = vec![0.0f32; (FPS * 60.0) as usize];
        let passo = 60.0 / bpm / subdivisoes.len() as f32;
        for k in 0.. {
            let quadro = (k as f32 * passo * FPS).round() as usize;
            if quadro + 1 >= curva.len() {
                break;
            }
            let forca = subdivisoes[k % subdivisoes.len()];
            curva[quadro] += forca;
            curva[quadro + 1] += 0.5 * forca;
        }
        curva
    }

    fn dobra(bpm: f32, subdivisoes: &[f32]) -> bool {
        tem_o_dobro(&[&pulso(bpm, subdivisoes)], FPS * 60.0 / bpm)
    }

    #[test]
    fn balada_lenta_nao_dobra() {
        assert!(!dobra(66.0, &[1.0]), "pulso reto");
        assert!(!dobra(68.0, &[1.0, 0.3]), "com a colcheia fraca");
    }

    #[test]
    fn pulso_rapido_lido_pela_metade_dobra() {
        // 128 BPM com o acento alternado: a repetição mais forte fica em 64.
        assert!(dobra(64.0, &[1.0, 0.8]));
        assert!(dobra(63.0, &[1.0, 1.0]));
    }

    /// Meio minuto de um toque curto em cada batida.
    fn toques(bpm: f32) -> crate::wav::Audio {
        let taxa = 44_100u32;
        let passo = 60.0 / bpm;
        let amostras = (0..taxa as usize * 30)
            .map(|i| {
                let t = i as f32 / taxa as f32;
                let desde = t % passo;
                (-30.0 * desde).exp() * (2.0 * std::f32::consts::PI * 220.0 * desde).sin()
            })
            .collect();
        crate::wav::Audio {
            metadados: std::collections::HashMap::new(),
            amostras,
            taxa,
            canais: 1,
        }
    }

    #[test]
    fn do_audio_ao_bpm_a_balada_sai_no_proprio_andamento() {
        for bpm in [66.0f32, 67.0] {
            let audio = toques(bpm);
            let spectro = Spectrogram::new(&audio, 4096, 1024);
            let lido = estimate_tempo(&spectro, audio.taxa).bpm;
            assert!((lido / bpm - 1.0).abs() < 0.03, "{bpm} lido como {lido}");
        }
    }

    #[test]
    fn sem_ataque_nao_dobra() {
        assert!(!tem_o_dobro(&[&vec![0.0; 2000]], 40.0));
    }
}
