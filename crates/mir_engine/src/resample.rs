//! Reamostragem de taxa por **sinc janelado** (Blackman), escrita aqui — sem
//! dependência nova, como o resto do DSP do motor.
//!
//! Existe por um requisito do **modelo**, não por preferência: o `htdemucs_6s`
//! (ONNX) só aceita 44 100 Hz, e as gravações reais chegam em 48 000 Hz (medido
//! em 2026-12-01: **40 de 40** arquivos do acervo do dono são 48 kHz). Sem
//! converter, o separador recusa todo o material — o que bloqueava a F3.
//!
//! O filtro é um `sinc` com corte em `min(taxa_in, taxa_out)/2` (para
//! **anti-alias** ao reduzir a taxa) e janela de Blackman; a soma dos pesos é
//! normalizada por amostra, então o ganho DC fica exatamente 1 (sem ondulação de
//! borda). Precisão de sobra para o que o separador consome.

/// Meia-largura do kernel, em amostras de entrada (129 taps ao todo).
///
/// A largura não é enfeite: 48 kHz e 44,1 kHz são **próximas**, então o
/// anti-alias tem de cortar logo acima da Nyquist de saída (22,05 kHz) — uma
/// janela curta deixaria passar o conteúdo de 22–24 kHz, que dobra para dentro da
/// banda. Com a transição de Blackman (~`5,5/N`), 129 taps põem a stopband onde
/// precisa; medido no teste `acima_da_nova_nyquist_e_atenuado`.
const MEIA_JANELA: isize = 64;

/// `sinc(t) = sin(πt)/(πt)`, com `sinc(0) = 1`.
pub(crate) fn sinc(t: f64) -> f64 {
    if t.abs() < 1e-9 {
        1.0
    } else {
        let x = std::f64::consts::PI * t;
        x.sin() / x
    }
}

/// Janela de Blackman sobre `u ∈ [-1, 1]` (fora da janela devolve 0).
pub(crate) fn blackman(u: f64) -> f64 {
    if u.abs() > 1.0 {
        return 0.0;
    }
    let x = std::f64::consts::PI * u;
    0.42 + 0.5 * x.cos() + 0.08 * (2.0 * x).cos()
}

/// Reamostra `entrada` de `taxa_in` para `taxa_out` (ambas em Hz).
///
/// Taxas iguais devolvem uma **cópia** (nada é tocado). Sem amostras devolve
/// vazio. O comprimento de saída é `floor(n * taxa_out / taxa_in)`.
///
/// **Otimização (2026-12-23):** para a razão racional `taxa_in/taxa_out`, as
/// fases fracionárias do grão se repetem a cada `taxa_out/gcd` amostras; a
/// tabela de coeficientes é calculada **uma vez** por fase e o laço de saída
/// é um produto vetorial em `f32` sobre amostras contíguas. Antes, cada tap
/// chamava `sinc` + `blackman` (`sin`/`cos` em `f64`) para **cada amostra de
/// saída** — no aparelho, isso dominava os minutos de preparação antes do 1º
/// chunk. A tabela tem no máximo 4096 fases; taxas com denominador maior caem
/// no cálculo direto, sem tabela.
#[must_use]
pub fn reamostrar(entrada: &[f32], taxa_in: u32, taxa_out: u32) -> Vec<f32> {
    if entrada.is_empty() || taxa_in == 0 || taxa_out == 0 {
        return Vec::new();
    }
    if taxa_in == taxa_out {
        return entrada.to_vec();
    }

    let g = mdc(taxa_in as u64, taxa_out as u64);
    let up = taxa_in as u64 / g; // amostras de entrada por passo
    let down = taxa_out as u64 / g; // fases fracionárias
    // Mantém a mesma regra de comprimento da versão anterior (floor em f64);
    // o inteiro exato poderia diferir em 1 amostra em múltiplos exatos.
    let razao = f64::from(taxa_in) / f64::from(taxa_out);
    let n_saida = ((entrada.len() as f64) / razao).floor() as usize;
    if n_saida == 0 {
        return Vec::new();
    }
    if down > MAX_FASES_TABELA {
        return reamostrar_direto(entrada, taxa_in, taxa_out);
    }

    let corte = corte_do_filtro(taxa_in, taxa_out);
    let inicio_k = -MEIA_JANELA + 1;
    let fim_k = MEIA_JANELA;
    let k_count = (fim_k - inicio_k + 1) as usize;
    let n_fases = down as usize;
    let mut tabela = vec![0.0f32; n_fases * k_count];
    for fase in 0..n_fases {
        let frac = fase as f64 / down as f64;
        for (j, k) in (inicio_k..=fim_k).enumerate() {
            let dist = frac - k as f64;
            let peso = corte * sinc(corte * dist) * blackman(dist / MEIA_JANELA as f64);
            tabela[fase * k_count + j] = peso as f32;
        }
    }

    let n = entrada.len() as isize;
    let mut saida = Vec::with_capacity(n_saida);
    for i in 0..n_saida {
        let num = i as u64 * up;
        let base = (num / down) as isize;
        let fase = (num % down) as usize;
        let k0 = inicio_k.max(-base);
        let k1 = fim_k.min(n - 1 - base);
        if k0 > k1 {
            saida.push(0.0);
            continue;
        }
        let inicio = (base + k0) as usize;
        let j0 = (k0 - inicio_k) as usize;
        let qtd = (k1 - k0 + 1) as usize;
        let pesos = &tabela[fase * k_count + j0..fase * k_count + j0 + qtd];
        let amostras = &entrada[inicio..inicio + qtd];
        let mut acc = 0.0f32;
        let mut peso_total = 0.0f32;
        for (amostra, peso) in amostras.iter().zip(pesos) {
            acc += amostra * peso;
            peso_total += peso;
        }
        saida.push(if peso_total.abs() > 1e-12 {
            acc / peso_total
        } else {
            0.0
        });
    }
    saida
}

/// Denominador máximo para a tabela de fases (≈ 2 MB com 128 taps em f32).
const MAX_FASES_TABELA: u64 = 4096;

fn mdc(mut a: u64, mut b: u64) -> u64 {
    while b != 0 {
        let r = a % b;
        a = b;
        b = r;
    }
    a.max(1)
}

fn corte_do_filtro(taxa_in: u32, taxa_out: u32) -> f64 {
    let nyq_in = f64::from(taxa_in) / 2.0;
    let nyq_out = f64::from(taxa_out) / 2.0;
    let n_taps = (2 * MEIA_JANELA + 1) as f64;
    let transicao_hz = 5.5 / n_taps * f64::from(taxa_in);
    ((nyq_out - transicao_hz / 2.0) / nyq_in).clamp(0.0, 1.0)
}

/// Caminho sem tabela para razões com denominador grande (mesma matemática).
fn reamostrar_direto(entrada: &[f32], taxa_in: u32, taxa_out: u32) -> Vec<f32> {
    let razao = f64::from(taxa_in) / f64::from(taxa_out);
    let n_saida = ((entrada.len() as f64) / razao).floor() as usize;
    let corte = corte_do_filtro(taxa_in, taxa_out);
    let mut saida = Vec::with_capacity(n_saida);
    for n in 0..n_saida {
        let centro = n as f64 * razao;
        let base = centro.floor() as isize;
        let mut acc = 0.0f64;
        let mut peso_total = 0.0f64;
        for k in (-MEIA_JANELA + 1)..=MEIA_JANELA {
            let idx = base + k;
            if idx < 0 || idx >= entrada.len() as isize {
                continue;
            }
            let dist = centro - idx as f64;
            let peso = corte * sinc(corte * dist) * blackman(dist / MEIA_JANELA as f64);
            acc += f64::from(entrada[idx as usize]) * peso;
            peso_total += peso;
        }
        saida.push(if peso_total.abs() > 1e-12 {
            (acc / peso_total) as f32
        } else {
            0.0
        });
    }
    saida
}

#[cfg(test)]
mod testes {
    use super::{blackman, reamostrar, sinc};

    fn senoide(freq: f64, taxa: u32, dur_s: f64) -> Vec<f32> {
        let n = (taxa as f64 * dur_s) as usize;
        (0..n)
            .map(|i| (2.0 * std::f64::consts::PI * freq * i as f64 / taxa as f64).sin() as f32)
            .collect()
    }

    fn rms(x: &[f32]) -> f64 {
        if x.is_empty() {
            return 0.0;
        }
        (x.iter().map(|&v| f64::from(v) * f64::from(v)).sum::<f64>() / x.len() as f64).sqrt()
    }

    #[test]
    fn taxas_iguais_devolve_copia_intacta() {
        let x = senoide(1000.0, 44_100, 0.1);
        assert_eq!(reamostrar(&x, 44_100, 44_100), x);
    }

    #[test]
    fn vazio_devolve_vazio() {
        assert!(reamostrar(&[], 48_000, 44_100).is_empty());
    }

    #[test]
    fn comprimento_sai_na_razao_das_taxas() {
        // 1 s a 48 kHz → ~1 s a 44,1 kHz.
        let x = senoide(1000.0, 48_000, 1.0);
        let y = reamostrar(&x, 48_000, 44_100);
        let esperado = (x.len() as f64 * 44_100.0 / 48_000.0).floor() as usize;
        assert!(
            (y.len() as i64 - esperado as i64).abs() <= 1,
            "len={} esperado≈{}",
            y.len(),
            esperado
        );
    }

    #[test]
    fn senoide_no_passband_preserva_amplitude() {
        // 1 kHz está bem dentro da banda: sai com a mesma energia (RMS 1/√2).
        let x = senoide(1000.0, 48_000, 0.5);
        let y = reamostrar(&x, 48_000, 44_100);
        // Descarta as bordas (o kernel toca as pontas).
        let miolo = &y[200..y.len() - 200];
        let r = rms(miolo);
        assert!(
            (r - std::f64::consts::FRAC_1_SQRT_2).abs() < 0.02,
            "RMS {r:.4} devia ser ~0,707"
        );
    }

    #[test]
    fn senoide_no_passband_preserva_frequencia() {
        // Conta cruzamentos de zero: 1 kHz em 0,5 s → ~1000 cruzamentos.
        let x = senoide(1000.0, 48_000, 0.5);
        let y = reamostrar(&x, 48_000, 44_100);
        let zeros = y
            .windows(2)
            .filter(|w| (w[0] < 0.0) != (w[1] < 0.0))
            .count();
        let esperado = 1000; // 0,5 s de 1 kHz
        assert!(
            (zeros as i64 - esperado).unsigned_abs() <= 20,
            "cruzamentos {zeros} deviam ser ~{esperado}"
        );
    }

    #[test]
    fn acima_da_nova_nyquist_e_atenuado() {
        // 23 kHz é representável a 48 kHz (Nyquist 24 kHz), mas fica ACIMA da
        // Nyquist de 44,1 kHz (22,05 kHz): o anti-alias tem de derrubá-lo.
        let x = senoide(23_000.0, 48_000, 0.5);
        let y = reamostrar(&x, 48_000, 44_100);
        let miolo = &y[200..y.len() - 200];
        let r = rms(miolo);
        let entrada_rms = rms(&x[200..x.len() - 200]);
        assert!(
            r < entrada_rms * 0.1,
            "23 kHz devia ser forte atenuado: RMS {r:.4} × entrada {entrada_rms:.4}"
        );
    }

    #[test]
    fn tabela_polifasica_bate_com_a_referencia() {
        // A tabela troca f64 por f32 e evita recalcular o kernel; a diferença
        // contra a fórmula direta tem de ser de arredondamento, não de som.
        fn referencia(entrada: &[f32], taxa_in: u32, taxa_out: u32) -> Vec<f32> {
            let razao = f64::from(taxa_in) / f64::from(taxa_out);
            let n_saida = ((entrada.len() as f64) / razao).floor() as usize;
            let nyq_in = f64::from(taxa_in) / 2.0;
            let nyq_out = f64::from(taxa_out) / 2.0;
            let n_taps = (2 * 64 + 1) as f64;
            let transicao_hz = 5.5 / n_taps * f64::from(taxa_in);
            let corte = ((nyq_out - transicao_hz / 2.0) / nyq_in).clamp(0.0, 1.0);
            let mut saida = Vec::with_capacity(n_saida);
            for n in 0..n_saida {
                let centro = n as f64 * razao;
                let base = centro.floor() as isize;
                let mut acc = 0.0f64;
                let mut total = 0.0f64;
                for k in (-64 + 1)..=64 {
                    let idx = base + k;
                    if idx < 0 || idx >= entrada.len() as isize {
                        continue;
                    }
                    let dist = centro - idx as f64;
                    let peso = corte * sinc(corte * dist) * blackman(dist / 64.0);
                    acc += f64::from(entrada[idx as usize]) * peso;
                    total += peso;
                }
                saida.push(if total.abs() > 1e-12 {
                    (acc / total) as f32
                } else {
                    0.0
                });
            }
            saida
        }

        let x = senoide(1234.5, 48_000, 0.12);
        let nova = reamostrar(&x, 48_000, 44_100);
        let refe = referencia(&x, 48_000, 44_100);
        assert_eq!(nova.len(), refe.len());
        let maior = nova
            .iter()
            .zip(&refe)
            .map(|(a, b)| (a - b).abs())
            .fold(0.0f32, f32::max);
        assert!(maior < 2e-4, "diferença máxima {maior}");
    }

    #[test]
    fn aumenta_a_taxa_interpola() {
        // 44,1 kHz → 96 kHz: o comprimento cresce e a senoide se mantém.
        let x = senoide(2000.0, 44_100, 0.25);
        let y = reamostrar(&x, 44_100, 96_000);
        assert!(y.len() > x.len());
        let miolo = &y[400..y.len() - 400];
        assert!((rms(miolo) - std::f64::consts::FRAC_1_SQRT_2).abs() < 0.03);
    }
}
