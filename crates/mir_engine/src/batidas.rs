//! Batidas e primeiro tempo por um rastreador treinado (ADR-0075): o `small0`
//! do [Beat This!](https://github.com/CPJKU/beat_this) (MIT), convertido para
//! ONNX. Sem o peso nas opções, o motor segue só com o DSP.
//!
//! O preparo do espectrograma, os blocos e a leitura dos picos repetem o
//! original; a medição está em
//! `docs/insights/2026-12-28-beat-this-batidas-e-compasso.md`.

use std::sync::Arc;

use rustfft::FftPlanner;
use rustfft::num_complex::Complex;
use sha2::{Digest, Sha256};

use crate::wav::Audio;

/// Nome do arquivo de pesos.
pub const PESOS_ARQUIVO: &str = "beat_this_small0.onnx";
/// SHA-256 do peso aprovado, registrado no `models/MANIFEST.toml`.
pub const PESOS_SHA256: &str = "c6c97ac085ff6d681685edb8ad3068c2d7325d8526669d108eaf1a22b76237a1";
/// Fração dos compassos com a mesma contagem a partir da qual ela é afirmada.
///
/// Calibrado nas 17 faixas do gabarito de compasso que estavam no disco e nas
/// seis do teste: acima disto, a única contagem diferente da anotada foi um 6/8
/// lido como 3/4, que o DSP também lê assim.
pub const CONCORDANCIA_MINIMA: f32 = 0.65;

const TAXA: u32 = 22_050;
const N_FFT: usize = 1024;
/// 50 quadros por segundo.
const SALTO: usize = 441;
const QUADROS_POR_S: f32 = 50.0;
const BANDAS: usize = 128;
const BLOCO: usize = 1500;
const BORDA: usize = 6;

/// O peso do rastreador, já conferido.
#[derive(Clone)]
pub struct PesoDeBatidas(Arc<[u8]>);

impl std::fmt::Debug for PesoDeBatidas {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        write!(f, "PesoDeBatidas({} bytes)", self.0.len())
    }
}

impl PesoDeBatidas {
    /// Aceita só o peso aprovado.
    ///
    /// # Errors
    ///
    /// Quando o SHA-256 não confere.
    pub fn novo(bytes: Vec<u8>) -> Result<Self, String> {
        let lido = format!("{:x}", Sha256::digest(&bytes));
        if lido != PESOS_SHA256 {
            return Err(format!(
                "o peso do rastreador de batidas não é o aprovado: sha256 {lido}"
            ));
        }
        Ok(Self(bytes.into()))
    }
}

/// O que o modelo ouviu: os instantes das batidas e dos primeiros tempos.
#[derive(Debug, Clone, Default)]
pub struct Rastreio {
    pub batidas_s: Vec<f32>,
    /// Cada um é uma das batidas.
    pub primeiros_s: Vec<f32>,
}

/// O que o rastreio diz do andamento e do compasso.
#[derive(Debug, Clone)]
pub struct Medida {
    /// Duração da batida: a média dos intervalos regulares.
    pub periodo_s: f32,
    /// Batidas por compasso mais frequente, de 2 a 6.
    pub batidas_por_compasso: u8,
    /// O instante de cada batida, a partir do primeiro tempo 1. A que o modelo
    /// pulou é preenchida e a subdivisão que ele marcou a mais é descartada.
    pub tempos_s: Vec<f32>,
    /// Em que tempo do compasso cai a primeira batida, de 1 em diante.
    pub entrada_no_tempo: u8,
    /// Posição, em `batidas_s`, do tempo 1 dentro do ciclo.
    pub fase: u8,
    /// Fração dos compassos com essa contagem.
    pub concordancia: f32,
    /// Distância dela para a segunda contagem mais frequente.
    pub margem: f32,
}

impl Medida {
    /// O andamento como o app o mostra: em 6/8, a figura é a colcheia e o BPM é
    /// o da semínima.
    #[must_use]
    pub fn bpm(&self) -> f32 {
        let figura = if self.batidas_por_compasso == 6 {
            30.0
        } else {
            60.0
        };
        figura / self.periodo_s
    }

    /// O primeiro tempo 1 da música, em segundos.
    #[must_use]
    pub fn inicio_s(&self) -> f32 {
        self.tempos_s.first().copied().unwrap_or(0.0)
    }
}

/// O instante da batida `indice` de um mapa de batidas. Antes do começo e depois
/// do fim, segue no período médio.
#[must_use]
pub fn instante(tempos_s: &[f32], periodo_s: f32, indice: i64) -> f32 {
    let (Some(&primeiro), Some(&ultimo)) = (tempos_s.first(), tempos_s.last()) else {
        return indice as f32 * periodo_s;
    };
    let fim = tempos_s.len() as i64 - 1;
    if indice < 0 {
        primeiro + indice as f32 * periodo_s
    } else if indice > fim {
        ultimo + (indice - fim) as f32 * periodo_s
    } else {
        tempos_s[indice as usize]
    }
}

/// O mapa recomeçado na batida `desvio`; negativo completa o que veio antes.
#[must_use]
pub fn a_partir_de(tempos_s: &[f32], periodo_s: f32, desvio: i64) -> Vec<f32> {
    if tempos_s.is_empty() {
        return Vec::new();
    }
    (desvio..(tempos_s.len() as i64).max(desvio + 1))
        .map(|i| instante(tempos_s, periodo_s, i))
        .collect()
}

/// O mapa contado pelo dobro (uma batida no meio de cada duas) ou pela metade
/// (uma sim, uma não). O primeiro tempo continua sendo o primeiro.
#[must_use]
pub fn na_oitava(tempos_s: &[f32], dobrar: bool) -> Vec<f32> {
    if dobrar {
        let mut saida: Vec<f32> = tempos_s
            .windows(2)
            .flat_map(|w| [w[0], (w[0] + w[1]) / 2.0])
            .collect();
        saida.extend(tempos_s.last());
        saida
    } else {
        tempos_s.iter().step_by(2).copied().collect()
    }
}

fn mais_frequente(valores: impl Iterator<Item = i64>) -> Vec<(i64, usize)> {
    let mut contagem = std::collections::BTreeMap::new();
    for valor in valores {
        *contagem.entry(valor).or_insert(0usize) += 1;
    }
    let mut ordem: Vec<(i64, usize)> = contagem.into_iter().collect();
    ordem.sort_by(|a, b| b.1.cmp(&a.1).then(a.0.cmp(&b.0)));
    ordem
}

/// Lê o andamento e o compasso de um rastreio. `None` quando há pouco para medir.
#[must_use]
pub fn medir(rastreio: &Rastreio) -> Option<Medida> {
    let batidas = &rastreio.batidas_s;
    if batidas.len() < 8 || rastreio.primeiros_s.len() < 3 {
        return None;
    }
    let mut intervalos: Vec<f32> = batidas.windows(2).map(|w| w[1] - w[0]).collect();
    intervalos.sort_by(f32::total_cmp);
    let mediana = intervalos[intervalos.len() / 2];
    let perto: Vec<f32> = intervalos
        .into_iter()
        .filter(|x| (x - mediana).abs() <= 0.2 * mediana)
        .collect();
    let p = perto.iter().sum::<f32>() / perto.len().max(1) as f32;
    if !(p.is_finite() && p > 0.0) {
        return None;
    }
    // Cada batida ganha o seu número. O intervalo regular vale uma; os outros se
    // acumulam, e assim dois meios tempos somam um em vez de dois.
    let mut lugar = vec![0i64];
    let mut mapa = vec![batidas[0]];
    // O quanto a batida que ocupa o último número dista dele.
    let mut folga = 0.0f32;
    let mut acumulado = 0.0f32;
    for par in batidas.windows(2) {
        let passo = (par[1] - par[0]) / p;
        let anterior = lugar[lugar.len() - 1];
        if (passo - 1.0).abs() <= 0.2 {
            acumulado = (anterior + 1) as f32;
        } else {
            acumulado += passo;
        }
        let numero = (acumulado.round() as i64).max(anterior);
        lugar.push(numero);
        let erro = (acumulado - numero as f32).abs();
        let t = par[1];
        if numero as usize >= mapa.len() {
            let de = mapa[mapa.len() - 1];
            let vaos = numero as usize + 1 - mapa.len();
            mapa.extend((1..=vaos).map(|i| de + (t - de) * i as f32 / vaos as f32));
            folga = erro;
        } else if erro < folga {
            mapa[numero as usize] = t;
            folga = erro;
        }
    }

    let primeiros: Vec<usize> = rastreio
        .primeiros_s
        .iter()
        .filter_map(|t| batidas.iter().position(|b| (b - t).abs() < 1.0e-3))
        .collect();
    if primeiros.len() < 3 {
        return None;
    }
    let compassos = primeiros.len() - 1;
    let contagens = mais_frequente(primeiros.windows(2).map(|w| lugar[w[1]] - lugar[w[0]]));
    let (m, vezes) = contagens[0];
    if !(2..=6).contains(&m) {
        return None;
    }
    let segunda = contagens.get(1).map_or(0, |c| c.1);
    let resto = mais_frequente(primeiros.iter().map(|&i| lugar[i].rem_euclid(m)))[0].0;
    let fase = mais_frequente(primeiros.iter().map(|&i| i as i64 % m))[0].0;
    Some(Medida {
        periodo_s: p,
        batidas_por_compasso: m as u8,
        tempos_s: mapa.split_off((resto as usize).min(mapa.len())),
        entrada_no_tempo: ((m - resto) % m + 1) as u8,
        fase: fase as u8,
        concordancia: vezes as f32 / compassos as f32,
        margem: (vezes - segunda) as f32 / compassos as f32,
    })
}

fn hz_para_mel(f: f64) -> f64 {
    let passo = 200.0 / 3.0;
    if f < 1000.0 {
        f / passo
    } else {
        1000.0 / passo + (f / 1000.0).ln() / (6.4f64.ln() / 27.0)
    }
}

fn mel_para_hz(m: f64) -> f64 {
    let passo = 200.0 / 3.0;
    let corte = 1000.0 / passo;
    if m < corte {
        m * passo
    } else {
        1000.0 * ((6.4f64.ln() / 27.0) * (m - corte)).exp()
    }
}

/// Espectrograma mel logarítmico, quadro a quadro, `BANDAS` valores por quadro.
fn espectrograma(x: &[f32]) -> Vec<f32> {
    let bins = N_FFT / 2 + 1;
    let (de, ate) = (hz_para_mel(30.0), hz_para_mel(11_000.0));
    let pontos: Vec<f64> = (0..BANDAS + 2)
        .map(|i| mel_para_hz(de + (ate - de) * i as f64 / (BANDAS + 1) as f64))
        .collect();
    let filtros: Vec<Vec<(usize, f32)>> = pontos
        .windows(3)
        .map(|p| {
            (0..bins)
                .filter_map(|k| {
                    let f = k as f64 * f64::from(TAXA / 2) / (bins - 1) as f64;
                    let sobe = (f - p[0]) / (p[1] - p[0]);
                    let desce = (p[2] - f) / (p[2] - p[1]);
                    let v = sobe.min(desce).max(0.0);
                    (v > 0.0).then_some((k, v as f32))
                })
                .collect()
        })
        .collect();
    let janela: Vec<f32> = (0..N_FFT)
        .map(|i| 0.5 - 0.5 * (2.0 * std::f32::consts::PI * i as f32 / N_FFT as f32).cos())
        .collect();
    let n = x.len() as isize;
    // As bordas são refletidas, como no original.
    let amostra = |i: isize| -> f32 {
        let i = i.abs();
        let i = if i >= n { 2 * n - 2 - i } else { i };
        x[i.clamp(0, n - 1) as usize]
    };
    let fft = FftPlanner::<f32>::new().plan_fft_forward(N_FFT);
    let quadros = 1 + x.len() / SALTO;
    let mut saida = Vec::with_capacity(quadros * BANDAS);
    let mut tampao = vec![Complex::new(0.0f32, 0.0); N_FFT];
    let escala = 1.0 / (N_FFT as f32).sqrt();
    for quadro in 0..quadros {
        let inicio = (quadro * SALTO) as isize - (N_FFT / 2) as isize;
        for (i, c) in tampao.iter_mut().enumerate() {
            *c = Complex::new(amostra(inicio + i as isize) * janela[i], 0.0);
        }
        fft.process(&mut tampao);
        let modulo: Vec<f32> = tampao[..bins].iter().map(|c| c.norm() * escala).collect();
        for filtro in &filtros {
            let energia: f32 = filtro.iter().map(|&(k, v)| v * modulo[k]).sum();
            saida.push((1000.0 * energia).ln_1p());
        }
    }
    saida
}

/// Instantes dos máximos positivos em ±3 quadros; vizinhos viram a média.
fn picos(v: &[f32]) -> Vec<f32> {
    let brutos = (0..v.len()).filter(|&i| {
        v[i] > 0.0 && (i.saturating_sub(3)..(i + 4).min(v.len())).all(|j| v[j] <= v[i])
    });
    let mut juntos: Vec<(f32, f32)> = Vec::new();
    for p in brutos.map(|i| i as f32) {
        match juntos.last_mut() {
            Some((media, c)) if p - *media <= 1.0 => {
                *c += 1.0;
                *media += (p - *media) / *c;
            }
            _ => juntos.push((p, 1.0)),
        }
    }
    juntos.into_iter().map(|(m, _)| m / QUADROS_POR_S).collect()
}

/// Das ativações às batidas; cada primeiro tempo vai para a batida mais próxima.
fn ler(batida: &[f32], primeiro: &[f32]) -> Rastreio {
    let batidas_s = picos(batida);
    let mut primeiros_s: Vec<f32> = picos(primeiro)
        .into_iter()
        .filter_map(|t| {
            batidas_s
                .iter()
                .copied()
                .min_by(|x, y| (x - t).abs().total_cmp(&(y - t).abs()))
        })
        .collect();
    primeiros_s.dedup();
    Rastreio {
        batidas_s,
        primeiros_s,
    }
}

/// Roda o modelo em blocos de 30 s e devolve as ativações da música inteira.
#[cfg(not(target_arch = "wasm32"))]
fn ativacoes(mel: &[f32], peso: &PesoDeBatidas) -> Result<[Vec<f32>; 2], String> {
    use ort::session::Session;
    use ort::value::TensorRef;

    let erro = |e: &dyn std::fmt::Display| format!("rastreador de batidas: {e}");
    // Só na CPU: com o CoreML o grafo é fatiado, a resposta muda e demora mais.
    let mut sessao = Session::builder(crate::onnx::ambiente()?)
        .map_err(|e| erro(&e))?
        .with_intra_threads(crate::onnx::threads())
        .map_err(|e| erro(&e))?
        .with_auto_device(ort::session::builder::AutoDevicePolicy::PreferCPU)
        .map_err(|e| erro(&e))?
        .with_execution_providers([ort::ep::CPU::default().with_arena_allocator(false).build()])
        .map_err(|e| erro(&e))?
        .with_memory_pattern(false)
        .map_err(|e| erro(&e))?
        .commit_from_memory(&peso.0)
        .map_err(|e| erro(&e))?;

    let n = mel.len() / BANDAS;
    let util = BLOCO - 2 * BORDA;
    let mut inicios = Vec::new();
    let mut s = -(BORDA as isize);
    while s < n as isize - BORDA as isize {
        inicios.push(s);
        s += util as isize;
    }
    if n > util {
        // O último bloco encosta no fim, em vez de sair quase todo vazio.
        if let Some(ultimo) = inicios.last_mut() {
            *ultimo = n as isize - (BLOCO - BORDA) as isize;
        }
    }
    let mut saida = [vec![-1000.0f32; n], vec![-1000.0f32; n]];
    // De trás para a frente: na sobreposição vale o primeiro bloco.
    for &s in inicios.iter().rev() {
        let de = s.max(0) as usize;
        let ate = ((s + BLOCO as isize) as usize).min(n);
        let esquerda = (-s).max(0) as usize;
        let direita = (s + BLOCO as isize - n as isize).clamp(0, BORDA as isize) as usize;
        let tamanho = esquerda + (ate - de) + direita;
        let mut bloco = vec![0.0f32; BLOCO * BANDAS];
        bloco[esquerda * BANDAS..(esquerda + ate - de) * BANDAS]
            .copy_from_slice(&mel[de * BANDAS..ate * BANDAS]);
        let entrada =
            TensorRef::from_array_view((vec![1i64, BLOCO as i64, BANDAS as i64], bloco.as_slice()))
                .map_err(|e| erro(&e))?;
        let resposta = sessao
            .run(ort::inputs!["spect" => entrada])
            .map_err(|e| erro(&e))?;
        for (nome, destino) in ["beat", "downbeat"].into_iter().zip(&mut saida) {
            let (_, dados) = resposta[nome]
                .try_extract_tensor::<f32>()
                .map_err(|e| erro(&e))?;
            if dados.len() < tamanho {
                return Err(erro(&"saída menor que o bloco"));
            }
            let miolo = dados.iter().enumerate().take(tamanho.saturating_sub(BORDA));
            for (i, &valor) in miolo.skip(BORDA) {
                let posicao = s + i as isize;
                if posicao >= 0 && (posicao as usize) < n {
                    destino[posicao as usize] = valor;
                }
            }
        }
    }
    Ok(saida)
}

#[cfg(target_arch = "wasm32")]
fn ativacoes(_mel: &[f32], _peso: &PesoDeBatidas) -> Result<[Vec<f32>; 2], String> {
    Err("o rastreador de batidas não roda na web".to_owned())
}

/// Ouve a música e devolve as batidas e os primeiros tempos.
///
/// # Errors
///
/// Quando não há áudio ou o modelo não carrega ou não roda.
pub fn rastrear(audio: &Audio, peso: &PesoDeBatidas) -> Result<Rastreio, String> {
    if audio.amostras.is_empty() || audio.taxa == 0 {
        return Err("áudio vazio".to_owned());
    }
    let x = crate::resample::reamostrar(&audio.amostras, audio.taxa, TAXA);
    if x.len() < N_FFT {
        return Err("áudio curto demais".to_owned());
    }
    let [batida, primeiro] = ativacoes(&espectrograma(&x), peso)?;
    Ok(ler(&batida, &primeiro))
}

#[cfg(test)]
mod tests {
    use super::*;

    /// `n` batidas de `p` segundos a partir de `de`, com o tempo 1 a cada `m`,
    /// começando na batida `primeiro`.
    fn regular(de: f32, p: f32, n: usize, m: usize, primeiro: usize) -> Rastreio {
        let batidas_s: Vec<f32> = (0..n).map(|i| de + i as f32 * p).collect();
        let primeiros_s = batidas_s
            .iter()
            .skip(primeiro)
            .step_by(m)
            .copied()
            .collect();
        Rastreio {
            batidas_s,
            primeiros_s,
        }
    }

    #[test]
    fn grade_regular_sai_no_andamento_no_compasso_e_na_fase() {
        let medida = medir(&regular(1.0, 0.5, 64, 4, 2)).expect("há o que medir");
        assert!((medida.periodo_s - 0.5).abs() < 1.0e-4);
        assert!((medida.bpm() - 120.0).abs() < 0.1);
        assert_eq!(medida.batidas_por_compasso, 4);
        assert!((medida.inicio_s() - 2.0).abs() < 1.0e-3);
        // A música entra dois tempos antes do primeiro tempo 1: no tempo 3.
        assert_eq!(medida.entrada_no_tempo, 3);
        assert_eq!(medida.fase, 2);
        assert!((medida.concordancia - 1.0).abs() < 1.0e-6);
    }

    #[test]
    fn batida_pulada_nao_desloca_a_grade() {
        let mut rastreio = regular(0.0, 0.5, 64, 4, 0);
        rastreio.batidas_s.remove(9);
        let medida = medir(&rastreio).expect("há o que medir");
        assert_eq!(medida.batidas_por_compasso, 4);
        assert!((medida.periodo_s - 0.5).abs() < 1.0e-3);
        assert!(medida.inicio_s() < 0.01, "{}", medida.inicio_s());
        // A batida que faltou volta para o mapa, no meio do vão.
        assert!((medida.tempos_s[9] - 4.5).abs() < 1.0e-3);
    }

    #[test]
    fn meio_tempo_marcado_a_mais_nao_vira_batida() {
        let mut rastreio = regular(0.0, 0.5, 64, 4, 0);
        rastreio.batidas_s.insert(10, 4.75);
        let medida = medir(&rastreio).expect("há o que medir");
        assert!((medida.periodo_s - 0.5).abs() < 1.0e-3);
        assert_eq!(medida.tempos_s.len(), 64);
        assert!((medida.tempos_s[10] - 5.0).abs() < 1.0e-3);
    }

    #[test]
    fn o_mapa_acompanha_o_andamento_que_flutua() {
        // Metade a 120, metade a 117: nenhuma grade regular serve às duas.
        let mut t = 0.0f32;
        let batidas_s: Vec<f32> = (0..128)
            .map(|i| {
                let agora = t;
                t += if i < 64 { 0.5 } else { 0.513 };
                agora
            })
            .collect();
        let primeiros_s = batidas_s.iter().step_by(4).copied().collect();
        let medida = medir(&Rastreio {
            batidas_s: batidas_s.clone(),
            primeiros_s,
        })
        .expect("há o que medir");
        assert_eq!(medida.tempos_s, batidas_s);
        assert!(
            (instante(&medida.tempos_s, medida.periodo_s, 120) - batidas_s[120]).abs() < 1.0e-6
        );
    }

    #[test]
    fn recomecar_o_mapa_gira_ou_completa() {
        let mapa = [1.0, 1.5, 2.0, 2.5];
        assert_eq!(a_partir_de(&mapa, 0.5, 2), [2.0, 2.5]);
        assert_eq!(a_partir_de(&mapa, 0.5, -2), [0.0, 0.5, 1.0, 1.5, 2.0, 2.5]);
        assert!(a_partir_de(&[], 0.5, 1).is_empty());
    }

    #[test]
    fn o_mapa_dobra_e_divide_sem_mudar_o_comeco() {
        assert_eq!(na_oitava(&[1.0, 2.0, 3.0], true), [1.0, 1.5, 2.0, 2.5, 3.0]);
        assert_eq!(na_oitava(&[1.0, 1.5, 2.0, 2.5], false), [1.0, 2.0]);
    }

    #[test]
    fn compassos_que_discordam_baixam_a_concordancia() {
        let mut rastreio = regular(0.0, 0.5, 64, 4, 0);
        rastreio.primeiros_s = [0, 4, 7, 12, 14, 20, 24, 27, 32]
            .iter()
            .map(|&i| rastreio.batidas_s[i])
            .collect();
        let medida = medir(&rastreio).expect("há o que medir");
        assert!(medida.concordancia < CONCORDANCIA_MINIMA);
    }

    #[test]
    fn em_seis_por_oito_o_andamento_e_o_da_seminima() {
        let medida = medir(&regular(0.0, 0.25, 96, 6, 0)).expect("há o que medir");
        assert_eq!(medida.batidas_por_compasso, 6);
        assert!((medida.bpm() - 120.0).abs() < 0.1);
    }

    #[test]
    fn pouco_material_nao_vira_medida() {
        assert!(medir(&regular(0.0, 0.5, 6, 4, 0)).is_none());
        assert!(medir(&Rastreio::default()).is_none());
    }

    #[test]
    fn peso_trocado_e_recusado() {
        let erro = PesoDeBatidas::novo(vec![0u8; 16]).expect_err("não é o aprovado");
        assert!(erro.contains("sha256"), "{erro}");
    }

    /// O modelo que vai no app, num clique com o tempo 1 acentuado.
    #[cfg(not(target_arch = "wasm32"))]
    #[test]
    fn o_modelo_do_app_ouve_um_clique_em_quatro() {
        let caminho = std::path::Path::new(env!("CARGO_MANIFEST_DIR"))
            .join("../../apps/kentron_app/assets/models")
            .join(PESOS_ARQUIVO);
        let peso = PesoDeBatidas::novo(std::fs::read(caminho).expect("o peso é versionado"))
            .expect("é o aprovado");
        let taxa = 22_050u32;
        let mut amostras = vec![0.0f32; taxa as usize * 24];
        for batida in 0..47 {
            let (freq, ganho) = if batida % 4 == 0 {
                (80.0, 0.9)
            } else {
                (900.0, 0.4)
            };
            let de = batida * taxa as usize / 2;
            for i in 0..taxa as usize / 10 {
                let t = i as f32 / taxa as f32;
                amostras[de + i] +=
                    ganho * (-t * 40.0).exp() * (2.0 * std::f32::consts::PI * freq * t).sin();
            }
        }
        let audio = Audio {
            metadados: std::collections::HashMap::new(),
            amostras,
            taxa,
            canais: 1,
        };
        let medida = medir(&rastrear(&audio, &peso).expect("roda")).expect("há o que medir");
        assert!((medida.bpm() - 120.0).abs() < 2.0, "{}", medida.bpm());
        assert_eq!(medida.batidas_por_compasso, 4);
    }
}
