//! Baixo por quadro: a nota mais grave que o ouvido separa do resto.
//!
//! O croma dobra o espectro em 12 classes e **descarta o registro** — é o que
//! dá invariância a transposição, a dobramento e a voicing, e é também o que
//! torna `C`, `C/E` e `C/G` indistinguíveis: as três têm as mesmas três classes.
//! Aqui o registro é justamente o ponto, então a banda é a do baixo/contrabaixo
//! e a decisão **não** usa o croma dobrado.
//!
//! **A banda 30–400 Hz é medida (2026-12-04):** o baixo de 4 cordas vai de E1
//! (41,2) a G4 (392); o 5 cordas desce a B0 (30,87) e o 6 sobe ao Dó agudo. A
//! banda antiga (40–250) cortava o Si grave e o agudo do baixo — e o agudo é
//! onde ele **é** a guitarra/teclas em frequência. Por isso o **timbre** entra
//! junto: envelope harmônico, HNR, centroide e sustentação separam o baixo do
//! bumbo, da guitarra e do piano (ver `docs/insights/2026-12-04-timbre-do-baixo-as-features.md`).
//!
//! A evidência vem de **soma harmônica**: o baixo costuma ter fundamental fraca
//! (a corda e a caixa do instrumento comem o fundamental, e o alto-falante de
//! celular não reproduz 41 Hz), e quem o revela são o 2º e o 3º harmônicos.
//! Somar os harmônicos de cada candidato identifica a fundamental mesmo quando
//! ela não aparece no espectro.
//!
//! **Viés declarado, não acidental:** entre candidatos com evidência parecida,
//! vence o **mais grave**. É o que o ouvido faz ao separar baixo de acorde: o
//! dó de um piano e o dó de um baixo têm a mesma classe e papéis diferentes, e
//! o que os separa é o registro.
//!
//! **Limite conhecido e medido:** com janela de 4096 a 44,1 kHz o bin vale
//! 10,77 Hz, e um semitom só fica mais largo que um bin acima de ~181 Hz. Na
//! banda do baixo o detector depende de **picos interpolados**, não de
//! resolução de bin — a mesma razão pela qual o croma usa interpolação
//! parabólica (ver `spectrum::chroma`).

use crate::spectrum::{Spectrogram, para_cada_pico};
use crate::wav::Audio;

/// Banda onde se procura a fundamental do baixo (30–400 Hz — E1 a G4, com o Si
/// grave do 5 cordas).
const BANDA_HZ: (f32, f32) = (30.0, 400.0);
/// Harmônicos somados na evidência de cada candidato.
const HARMONICOS: u32 = 4;
/// Candidatos a 85% ou mais do melhor vencem se forem mais graves.
const MARGEM_GRAVE: f32 = 0.85;
/// Fração mínima de quadros que precisam concordar com a nota do baixo para
/// que ela seja usada na cifra.
///
/// **Medido no repertório (2026-11-22):** abaixo de 0,40 o quadro discorda de
/// si mesmo na maior parte do tempo e a barra vira ruído — a nota sai da
/// maioria, mas por pouco. Acima disso a inversão é estável.
pub const CONFIANCA_MINIMA: f32 = 0.40;
/// Tolerância de casamento, em **fração de bin** convertida para semitons.
///
/// Fixa em 0,5 semitom, ela é apertada demais no grave: com janela de 4096 a
/// 48 kHz um bin tem 11,7 Hz, e a 65 Hz isso é **1,3 semitom** — os harmônicos
/// reais do C1 (32,7 Hz) caíam fora e o detector escolhia C2. Medido na
/// cromática C1→C3 (2026-12-04): 15/25 no Fuzz e 22/25 no Amp, com o C1 perdido.
const TOLERANCIA_BINS: f32 = 0.35;

/// Tolerância da **soma de energia** sobre os harmônicos (o HNR). Mais generosa
/// que a do detector: aqui não se escolhe nota, mede-se a fração de energia que
/// está na série harmônica — apertada no grave, ela subestimava o HNR (0,36 num
/// Eb2 limpo, que o gate então rejeitava).
const TOLERANCIA_HNR_BINS: f32 = 1.0;

// ── Gate de timbre (2026-12-04) ────────────────────────────────────────────
// Medido em duas músicas e quatro stems (docs/insights/2026-12-04-timbre-do-
// baixo-as-features.md). **Hipótese** até mais referências: o baixo verdadeiro
// tem h2/h3 fortes e próximos, HNR 0,63, centroide 229 e sustentação 0,63; o
// bumbo cai no h3−h2 (−3,6) e na sustentação (0,38); a guitarra no HNR (0,21) e
// no centroide (1183); o piano na flatness (0,04). O Moises mata o envelope
// (h2 −30,3).
/// HNR mínimo (fração harmônica da banda) — abaixo disso é ruído/bumbo.
const HNR_MIN: f32 = 0.40;
/// Centroide máximo do quadro (Hz) — a guitarra e o piano são brilhantes.
const CENTROIDE_MAX: f32 = 900.0;
/// Duração mínima de uma nota da linha (s).
const NOTA_MIN_S: f32 = 0.08;
/// Quadros sem nota tolerados dentro de uma nota (o ataque perde o F0).
const BURACO_MAX: u32 = 2;

/// Nomes de tônica na mesma convenção do resto do motor (bemóis nas pretas).
const NOMES: [&str; 12] = [
    "C", "Db", "D", "Eb", "E", "F", "Gb", "G", "Ab", "A", "Bb", "B",
];

/// O timbre de um quadro — o que separa o baixo do bumbo, da guitarra e do piano.
#[derive(Debug, Clone, Copy)]
pub struct Timbre {
    /// 2º harmônico relativo à fundamental, em dB.
    pub h2: f32,
    /// 3º harmônico relativo à fundamental, em dB.
    pub h3: f32,
    /// Centroide espectral do quadro (Hz).
    pub centroide: f32,
}

/// Uma nota da **linha do baixo** (uma corrida de quadros com a mesma nota).
#[derive(Debug, Clone, serde::Serialize)]
pub struct NotaBaixo {
    pub inicio_s: f32,
    pub fim_s: f32,
    pub midi: u8,
    /// Nome com oitava (`E1`, `Bb1`).
    pub nota: String,
    /// Mediana do HNR no trecho — a confiança de que é nota, não ruído.
    pub confianca: f32,
    /// 2º/3º harmônicos relativos à fundamental (dB, medianas).
    pub h2: f32,
    pub h3: f32,
    /// Centroide espectral mediano (Hz).
    pub centroide: f32,
    /// Sustentação: energia no fim do trecho / pico.
    pub sustentacao: f32,
}

/// Baixo estimado por quadro, em nota MIDI.
pub struct Baixo {
    /// `None` quando o quadro não tem evidência suficiente na banda.
    pub quadros: Vec<Option<u8>>,
    /// Fração da energia da banda que está sobre os harmônicos da nota escolhida.
    ///
    /// **Perto de zero = o que há ali é percussivo, não é nota.** É o que separa
    /// o baixo do **bumbo**, que vive na mesma faixa e não tem altura. Sem isso,
    /// "tem energia no grave" não distingue "o baixo está tocando" de "o bumbo
    /// bateu" — e a abstenção do detector fica sem julgamento.
    pub tonalidade: Vec<f32>,
    /// Timbre de cada quadro (só quando há nota).
    pub timbre: Vec<Option<Timbre>>,
    /// Energia da banda do baixo por quadro (para a sustentação).
    pub energia: Vec<f32>,
    pub fps: f32,
    /// F0 do quadro pela autocorrelação **longa** (170 ms). Só é usada na linha,
    /// e só quando a nota dura ≥ 0,25 s: em nota curta a janela longa mistura
    /// vizinhas, em nota longa ela resolve o semitom do grave.
    pub f0_longo: Vec<Option<f32>>,
    /// Tonalidade e timbre calculados para a nota **grave** que a janela longa
    /// sugere (quando ela é uma oitava abaixo da nota do quadro). Sem isto o
    /// gate julga a nota corrigida com as features da nota errada e a rejeita.
    pub tonalidade_longa: Vec<Option<f32>>,
    pub timbre_longo: Vec<Option<Timbre>>,
}

/// Nome da nota com oitava, como o músico lê (`E2`, `Bb1`).
#[must_use]
pub fn nome(midi: u8) -> String {
    let classe = usize::from(midi) % 12;
    let oitava = i32::from(midi) / 12 - 1;
    format!("{}{}", NOMES[classe], oitava)
}

/// Estima a fundamental mais grave por quadro.
///
/// Devolve `quadros` vazios quando o áudio é curto demais para uma janela.
#[must_use]
pub fn extrair(spectro: &Spectrogram, taxa: u32, audio: Option<&Audio>) -> Baixo {
    let hz_por_bin = taxa as f32 / spectro.janela as f32;
    let (de_hz, ate_hz) = BANDA_HZ;
    // Candidatos: toda nota MIDI cuja fundamental cai na banda.
    let primeira = (69.0 + 12.0 * (de_hz / 440.0).log2()).ceil() as u8;
    let ultima = (69.0 + 12.0 * (ate_hz / 440.0).log2()).floor() as u8;
    let mut quadros = Vec::with_capacity(spectro.quadros.len());
    let mut tonalidades: Vec<f32> = Vec::with_capacity(spectro.quadros.len());
    let mut timbres: Vec<Option<Timbre>> = Vec::with_capacity(spectro.quadros.len());
    let mut energias: Vec<f32> = Vec::with_capacity(spectro.quadros.len());
    let mut f0_longos: Vec<Option<f32>> = Vec::with_capacity(spectro.quadros.len());
    let mut tonalidades_longas: Vec<Option<f32>> = Vec::with_capacity(spectro.quadros.len());
    let mut timbres_longos: Vec<Option<Timbre>> = Vec::with_capacity(spectro.quadros.len());
    let fps = spectro.quadros_por_segundo(taxa);
    for (indice, mags) in spectro.quadros.iter().enumerate() {
        let mut picos: Vec<(f32, f32)> = Vec::new();
        para_cada_pico(mags, hz_por_bin, |hz, magnitude| {
            // Os harmônicos passam da banda: um baixo em 41 Hz tem o 4º em
            // 165 Hz, mas um em 220 Hz tem o 4º em 880 Hz.
            if (de_hz..=ate_hz * HARMONICOS as f32).contains(&hz) {
                picos.push((69.0 + 12.0 * (hz / 440.0).log2(), magnitude));
            }
        });
        if picos.is_empty() {
            quadros.push(None);
            tonalidades.push(0.0);
            timbres.push(None);
            energias.push(energia_da_banda(mags, hz_por_bin));
            continue;
        }
        let mut notas: Vec<(u8, f32)> = Vec::new();
        for midi in primeira..=ultima {
            let mut evidencia = 0.0f32;
            for h in 1..=HARMONICOS {
                let alvo = f32::from(midi) + 12.0 * (h as f32).log2();
                let peso = 1.0 / h as f32;
                // um bin de resolução, em semitons, na frequência do harmônico
                let alvo_hz = 440.0 * 2f32.powf((alvo - 69.0) / 12.0);
                let tol = 12.0 * (1.0 + TOLERANCIA_BINS * hz_por_bin / alvo_hz).log2();
                for &(midi_pico, magnitude) in &picos {
                    if (midi_pico - alvo).abs() <= tol {
                        evidencia += peso * magnitude;
                    }
                }
            }
            if evidencia > 0.0 {
                notas.push((midi, evidencia));
            }
        }
        if notas.is_empty() {
            quadros.push(None);
            tonalidades.push(0.0);
            timbres.push(None);
            energias.push(energia_da_banda(mags, hz_por_bin));
            continue;
        }
        let melhor = notas.iter().map(|&(_, e)| e).fold(0.0f32, f32::max);
        // Viés para o grave: entre os que empatam na margem, o mais grave vence.
        let escolhido = notas
            .iter()
            .filter(|&&(_, e)| e >= MARGEM_GRAVE * melhor)
            .map(|&(m, _)| m)
            .min();
        // No grave a FFT não separa semitons (B0 e C1 a 0,15 bin numa janela de
        // 4096 a 48 kHz): a autocorrelação do tempo resolve abaixo do bin, e o
        // snap só acontece quando ela está a menos de meio semitom.
        let mut f0_longo_quadro = None;
        let escolhido = match (audio, escolhido) {
            (Some(a), Some(m)) if m <= LIMITE_ACF_LONGO => {
                // 170 ms: usado pela linha só quando a nota dura o bastante
                f0_longo_quadro = f0_do_quadro(a, fps, indice, 0.170);
                if m <= LIMITE_ACF {
                    Some(corrigir_grave(a, fps, indice, m))
                } else {
                    Some(m)
                }
            }
            _ => escolhido,
        };
        f0_longos.push(f0_longo_quadro);
        // features da nota grave sugerida pela janela longa (para o gate da linha)
        let mut tonalidade_longa = None;
        let mut timbre_longo = None;
        if let Some(f0) = f0_longo_quadro {
            if let Some(grave) = nota_pelo_f0(escolhido.unwrap_or(0), f0) {
                if grave <= LIMITE_ACF && escolhido.is_some_and(|m| m.saturating_sub(grave) >= 10) {
                    tonalidade_longa = Some(tonalidade(mags, &picos, hz_por_bin, grave));
                    timbre_longo = Some(timbre(mags, hz_por_bin, grave));
                }
            }
        }
        tonalidades_longas.push(tonalidade_longa);
        timbres_longos.push(timbre_longo);
        quadros.push(escolhido);
        tonalidades.push(escolhido.map_or(0.0, |nota| tonalidade(mags, &picos, hz_por_bin, nota)));
        timbres.push(escolhido.map(|nota| timbre(mags, hz_por_bin, nota)));
        energias.push(energia_da_banda(mags, hz_por_bin));
    }
    Baixo {
        quadros,
        tonalidade: tonalidades,
        timbre: timbres,
        energia: energias,
        fps: spectro.quadros_por_segundo(taxa),
        f0_longo: f0_longos,
        tonalidade_longa: tonalidades_longas,
        timbre_longo: timbres_longos,
    }
}

/// Notas até este MIDI passam pela autocorrelação (C2, 65,4 Hz).
const LIMITE_ACF: u8 = 36;

/// Até este MIDI (A2) a janela **longa** é calculada: a FFT pode ler o grave uma
/// oitava acima (D#1 → D#2, 39) e a linha precisa da estimativa longa para descer.
const LIMITE_ACF_LONGO: u8 = 45;

/// Corrige a nota de um quadro grave pela autocorrelação do sinal no tempo.
fn corrigir_grave(audio: &Audio, fps: f32, indice: usize, atual: u8) -> u8 {
    let Some(f0) = f0_do_quadro(audio, fps, indice, 0.085) else {
        return atual;
    };
    nota_pelo_f0(atual, f0).unwrap_or(atual)
}

/// Nota que o F0 sugere, com meio semitom de tolerância.
fn nota_pelo_f0(_atual: u8, f0: f32) -> Option<u8> {
    if f0 <= 0.0 {
        return None;
    }
    let midi = 69.0 + 12.0 * (f0 / 440.0).log2();
    let arredondado = midi.round();
    if (midi - arredondado).abs() <= 0.5 && (0.0..=127.0).contains(&arredondado) {
        Some(arredondado as u8)
    } else {
        None
    }
}

/// F0 do quadro pela autocorrelação, na janela pedida (segundos).
fn f0_do_quadro(audio: &Audio, fps: f32, indice: usize, janela_s: f32) -> Option<f32> {
    let taxa = audio.taxa as f32;
    let centro = (indice as f32 / fps * taxa) as usize;
    // 85 ms (2,8 períodos de um C1) para a decisão por quadro; a linha usa a de
    // 170 ms quando a nota dura, porque lá o semitom do grave separa.
    let janela = ((janela_s * taxa) as usize).min(audio.amostras.len());
    if centro + janela > audio.amostras.len() {
        return None;
    }
    f0_por_autocorrelacao(&audio.amostras[centro..centro + janela], taxa)
}

/// F0 pela autocorrelação (FFT), com interpolação parabólica do pico.
///
/// Resolve abaixo do bin da STFT: com 85 ms de janela, um C1 (32,7 Hz) tem
/// 2,8 períodos, e a autocorrelação acha o período sem a quantização de 11,7 Hz.
fn f0_por_autocorrelacao(x: &[f32], taxa: f32) -> Option<f32> {
    use rustfft::FftPlanner;
    use rustfft::num_complex::Complex;
    let n = x.len();
    if n < 512 {
        return None;
    }
    let media = x.iter().sum::<f32>() / n as f32;
    let nfft = (2 * n).next_power_of_two();
    let mut planner = FftPlanner::<f32>::new();
    let fft = planner.plan_fft_forward(nfft);
    let ifft = planner.plan_fft_inverse(nfft);
    let mut buf = vec![Complex::new(0.0f32, 0.0); nfft];
    for i in 0..n {
        let hann = 0.5 - 0.5 * (2.0 * std::f32::consts::PI * i as f32 / (n - 1) as f32).cos();
        buf[i] = Complex::new((x[i] - media) * hann, 0.0);
    }
    fft.process(&mut buf);
    for v in buf.iter_mut() {
        *v = Complex::new(v.norm_sqr(), 0.0);
    }
    ifft.process(&mut buf);
    let ac: Vec<f32> = buf.iter().map(|c| c.re).collect();
    let lo = (taxa / 80.0) as usize;
    let hi = ((taxa / 25.0) as usize).min(n - 1);
    if lo + 1 >= hi || ac[0] <= f32::EPSILON {
        return None;
    }
    let mut k = lo;
    for j in lo..hi {
        if ac[j] > ac[k] {
            k = j;
        }
    }
    if ac[k] < 0.3 * ac[0] || k == 0 || k + 1 >= ac.len() {
        return None;
    }
    let (a, b, c) = (ac[k - 1], ac[k], ac[k + 1]);
    let den = a - 2.0 * b + c;
    let delta = if den.abs() > f32::EPSILON {
        0.5 * (a - c) / den
    } else {
        0.0
    };
    let lag = k as f32 + delta;
    if lag <= 0.0 {
        return None;
    }
    Some(taxa / lag)
}

/// Magnitude no bin mais próximo (com o piso/clamp).
fn magnitude(mags: &[f32], bin: f32) -> f32 {
    if mags.is_empty() {
        return 0.0;
    }
    let i = (bin.round() as usize).min(mags.len() - 1);
    mags[i]
}

/// O timbre do quadro na nota escolhida: h2/h3 sobre a fundamental e centroide.
fn timbre(mags: &[f32], hz_por_bin: f32, nota: u8) -> Timbre {
    let freq = 440.0 * 2f32.powf((f32::from(nota) - 69.0) / 12.0);
    let h1 = magnitude(mags, freq / hz_por_bin) + 1e-9;
    let h2 = magnitude(mags, 2.0 * freq / hz_por_bin) + 1e-9;
    let h3 = magnitude(mags, 3.0 * freq / hz_por_bin) + 1e-9;
    // Centroide **na banda do baixo** (30–400 Hz), não no espectro inteiro: o
    // ataque de uma nota de baixo é largo e, somado até 24 kHz, dava 2533 Hz num
    // C2 limpo — estourando o corte de 900 que existe para barrar guitarra e
    // teclas. A referência (Python) sempre mediu na banda.
    let (de_hz, ate_hz) = BANDA_HZ;
    let lo = (de_hz / hz_por_bin).ceil() as usize;
    let hi = ((ate_hz / hz_por_bin).floor() as usize).min(mags.len().saturating_sub(1));
    let (soma, peso) = if lo < hi && !mags.is_empty() {
        let banda = &mags[lo..=hi];
        (
            banda.iter().sum::<f32>(),
            banda
                .iter()
                .enumerate()
                .map(|(i, m)| (i + lo) as f32 * m)
                .sum::<f32>(),
        )
    } else {
        (0.0, 0.0)
    };
    let centroide = if soma > f32::EPSILON {
        peso / soma * hz_por_bin
    } else {
        0.0
    };
    Timbre {
        h2: 20.0 * (h2 / h1).log10(),
        h3: 20.0 * (h3 / h1).log10(),
        centroide,
    }
}

/// Energia da banda do baixo no quadro (para a sustentação).
fn energia_da_banda(mags: &[f32], hz_por_bin: f32) -> f32 {
    let (de_hz, ate_hz) = BANDA_HZ;
    let lo = (de_hz / hz_por_bin).ceil() as usize;
    let hi = ((ate_hz / hz_por_bin).floor() as usize).min(mags.len().saturating_sub(1));
    if lo >= hi || mags.is_empty() {
        return 0.0;
    }
    mags[lo..=hi].iter().sum()
}

/// Fração da energia da banda (40–250 Hz) que cai sobre os harmônicos da nota.
///
/// Um baixo emite série harmônica: quase toda a energia da banda fica sobre os
/// harmônicos dela. Um **bumbo** tem energia na mesma faixa e **não tem altura**
/// — a energia se espalha e sobra pouco sobre qualquer série. É o que distingue
/// "o baixo está tocando" de "o bumbo bateu", e sem isso a abstenção do detector
/// fica sem julgamento: energia no grave não é o mesmo que nota no grave.
fn tonalidade(mags: &[f32], picos: &[(f32, f32)], hz_por_bin: f32, nota: u8) -> f32 {
    let (de_hz, ate_hz) = BANDA_HZ;
    if mags.is_empty() {
        return 0.0;
    }
    let lo = (de_hz / hz_por_bin).ceil() as usize;
    let hi = ((ate_hz / hz_por_bin).floor() as usize).min(mags.len() - 1);
    if lo >= hi {
        return 0.0;
    }
    let total: f32 = mags[lo..=hi].iter().sum();
    if total <= f32::EPSILON {
        return 0.0;
    }
    let midi_lo = 69.0 + 12.0 * (de_hz / 440.0).log2();
    let midi_hi = 69.0 + 12.0 * (ate_hz / 440.0).log2();
    let mut harmonica = 0.0f32;
    for &(midi_pico, magnitude) in picos {
        if !(midi_lo..=midi_hi).contains(&midi_pico) {
            continue;
        }
        // Conta **todos** os harmônicos que cabem na banda, não só 4: num C1 o 4º
        // harmônico está em 131 Hz e o resto da banda (até 400) ficava como
        // "não harmônico" — HNR 0,37 num baixo limpo (medido 2026-12-04).
        for h in 1..=32 {
            let alvo = f32::from(nota) + 12.0 * (h as f32).log2();
            if alvo > midi_hi {
                break;
            }
            let alvo_hz = 440.0 * 2f32.powf((alvo - 69.0) / 12.0);
            let tol = 12.0 * (1.0 + TOLERANCIA_HNR_BINS * hz_por_bin / alvo_hz).log2();
            if (midi_pico - alvo).abs() <= tol {
                harmonica += magnitude;
                break;
            }
        }
    }
    (harmonica / total).min(1.0)
}

impl Baixo {
    /// Tonalidade média num intervalo, de 0 a 1.
    #[must_use]
    pub fn tonalidade_do_trecho(&self, inicio_s: f32, fim_s: f32) -> f32 {
        if self.tonalidade.is_empty() || self.fps <= 0.0 {
            return 0.0;
        }
        let inicio = ((inicio_s * self.fps) as usize).min(self.tonalidade.len());
        let fim = ((fim_s * self.fps) as usize).min(self.tonalidade.len());
        if inicio >= fim {
            return 0.0;
        }
        self.tonalidade[inicio..fim].iter().sum::<f32>() / (fim - inicio) as f32
    }

    /// Nota mais frequente num intervalo, e a fração de quadros que a sustenta.
    ///
    /// `None` quando não há um único quadro com evidência no intervalo.
    #[must_use]
    pub fn do_trecho(&self, inicio_s: f32, fim_s: f32) -> Option<(u8, f32)> {
        if self.quadros.is_empty() || self.fps <= 0.0 {
            return None;
        }
        let inicio = ((inicio_s * self.fps) as usize).min(self.quadros.len());
        let fim = ((fim_s * self.fps) as usize).min(self.quadros.len());
        if inicio >= fim {
            return None;
        }
        // Conta por **classe de altura**, não por nota MIDI: o baixo alternando
        // E1 e E2 é a mesma nota para a harmonia, e contar MIDI exato dividia a
        // confiança pela metade — erro medido no repertório em 2026-11-22. A
        // oitava continua sendo devolvida (é registro), mas não decide a nota.
        let mut classes: Vec<(u8, Vec<(u8, usize)>)> = Vec::new();
        let mut com_evidencia = 0usize;
        for nota in self.quadros[inicio..fim].iter().flatten() {
            com_evidencia += 1;
            let classe = nota % 12;
            let i = match classes.iter().position(|(c, _)| *c == classe) {
                Some(i) => i,
                None => {
                    classes.push((classe, Vec::new()));
                    classes.len() - 1
                }
            };
            let midis = &mut classes[i].1;
            match midis.iter_mut().find(|(m, _)| m == nota) {
                Some((_, n)) => *n += 1,
                None => midis.push((*nota, 1)),
            }
        }
        if com_evidencia == 0 {
            return None;
        }
        classes.sort_by_key(|(_, midis)| {
            std::cmp::Reverse(midis.iter().map(|(_, n)| n).sum::<usize>())
        });
        let (_, midis) = &mut classes[0];
        let total: usize = midis.iter().map(|(_, n)| n).sum();
        midis.sort_by_key(|(_, n)| std::cmp::Reverse(*n));
        Some((midis[0].0, total as f32 / com_evidencia as f32))
    }

    /// Nota final da corrida, com a janela longa quando ela dura o bastante.
    fn nota_da_corrida(&self, midi: u8, inicio: usize, fim: usize) -> (u8, bool) {
        let duracao_s = (fim - inicio) as f32 / self.fps;
        if duracao_s < 0.25 {
            return (midi, false);
        }
        let mut valores: Vec<f32> = (inicio..fim)
            .filter_map(|i| self.f0_longo.get(i).copied().flatten())
            .collect();
        if valores.is_empty() {
            return (midi, false);
        }
        let mediana_f0 = mediana(&mut valores);
        if mediana_f0 <= 0.0 {
            return (midi, false);
        }
        let m = 69.0 + 12.0 * (mediana_f0 / 440.0).log2();
        let arredondado = m.round();
        // Só aceita se cair no grave (≤ C2) e for a mesma nota ou uma oitava
        // abaixo: a FFT lia D#1 como D#2, e a corrida já chega com a nota alta.
        let alvo = arredondado as u8;
        let plausivel = (0.0..=127.0).contains(&arredondado)
            && alvo <= LIMITE_ACF
            && (alvo == midi || midi.saturating_sub(alvo) >= 10);
        if (m - arredondado).abs() <= 0.5 && plausivel {
            (alvo, true)
        } else {
            (midi, false)
        }
    }

    /// A **linha do baixo**: as notas (corridas de quadros com a mesma nota),
    /// filtradas pelo gate de timbre. É a linha, não o trecho de acorde.
    #[must_use]
    pub fn linha(&self) -> Vec<NotaBaixo> {
        self.linha_com_espectro(None)
    }

    /// A linha com o **espectro**: o gate passa a julgar a série harmônica da
    /// **nota da corrida**, não a de cada quadro. Sem isto, um trecho em que o
    /// detector alterna a fundamental e a oitava (mesma classe) tem o HNR medido
    /// em duas séries diferentes e é rejeitado — o caso do D#1 medido em
    /// 2026-12-04 (medianas 0,25 e 0,47 misturadas davam 0,36).
    #[must_use]
    pub fn linha_com_espectro(&self, espectro: Option<(&Spectrogram, u32)>) -> Vec<NotaBaixo> {
        if self.quadros.is_empty() || self.fps <= 0.0 {
            return Vec::new();
        }
        let minimo = ((NOTA_MIN_S * self.fps).round() as usize).max(2);
        let mut saida = Vec::new();
        let mut i = 0;
        while i < self.quadros.len() {
            let Some(midi) = self.quadros[i] else {
                i += 1;
                continue;
            };
            let mut contagem: std::collections::HashMap<u8, usize> =
                std::collections::HashMap::new();
            contagem.insert(midi, 1);
            let inicio = i;
            let mut ultimo = i;
            let mut j = i + 1;
            let mut buraco = 0u32;
            while j < self.quadros.len() {
                match self.quadros[j] {
                    // No grave o detector alterna entre a nota e a oitava acima
                    // (mesma classe): a corrida é por classe ali e a nota emitida
                    // é a mais frequente. Acima de A2, MIDI exato.
                    Some(m)
                        if m == midi
                            || (m <= LIMITE_ACF_LONGO
                                && midi <= LIMITE_ACF_LONGO
                                && m % 12 == midi % 12) =>
                    {
                        if m != midi {
                            *contagem.entry(m).or_insert(0) += 1;
                        }
                        buraco = 0;
                        ultimo = j;
                        j += 1;
                    }
                    None if buraco < BURACO_MAX => {
                        buraco += 1;
                        j += 1;
                    }
                    _ => break,
                }
            }
            let fim = ultimo + 1;
            // Janela adaptativa: nota longa usa a estimativa de 170 ms (resolve
            // o semitom no grave); nota curta fica com a de 85 ms.
            let mut votos: Vec<(u8, usize)> = contagem.into_iter().collect();
            votos.sort_by_key(|&(m, n)| (std::cmp::Reverse(n), m));
            let midi = votos[0].0;
            let (midi, usou_longa) = self.nota_da_corrida(midi, inicio, fim);
            if fim - inicio >= minimo {
                let mut h2s = Vec::new();
                let mut h3s = Vec::new();
                let mut centros = Vec::new();
                let mut hnrs = Vec::new();
                let mut energias = Vec::new();
                let (de_hz, ate_hz) = BANDA_HZ;
                let recalcular =
                    espectro.filter(|(esp, _)| esp.quadros.len() == self.quadros.len());
                for k in inicio..fim {
                    if let Some((esp, taxa_esp)) = recalcular {
                        // série harmônica da nota da CORRIDA
                        let hz_por_bin = taxa_esp as f32 / esp.janela as f32;
                        let mags = &esp.quadros[k];
                        let mut picos = Vec::new();
                        para_cada_pico(mags, hz_por_bin, |hz, magnitude| {
                            if (de_hz..=ate_hz * HARMONICOS as f32).contains(&hz) {
                                picos.push((69.0 + 12.0 * (hz / 440.0).log2(), magnitude));
                            }
                        });
                        let t = timbre(mags, hz_por_bin, midi);
                        h2s.push(t.h2);
                        h3s.push(t.h3);
                        centros.push(t.centroide);
                        hnrs.push(tonalidade(mags, &picos, hz_por_bin, midi));
                    } else {
                        // sem espectro: usa o que o quadro guardou
                        let timbre_k = if usou_longa {
                            self.timbre_longo
                                .get(k)
                                .copied()
                                .flatten()
                                .or_else(|| self.timbre.get(k).copied().flatten())
                        } else {
                            self.timbre.get(k).copied().flatten()
                        };
                        if let Some(t) = timbre_k {
                            h2s.push(t.h2);
                            h3s.push(t.h3);
                            centros.push(t.centroide);
                        }
                        let tonalidade_k = if usou_longa {
                            self.tonalidade_longa
                                .get(k)
                                .copied()
                                .flatten()
                                .or_else(|| self.tonalidade.get(k).copied())
                        } else {
                            self.tonalidade.get(k).copied()
                        };
                        hnrs.push(tonalidade_k.unwrap_or(0.0));
                    }
                    energias.push(self.energia.get(k).copied().unwrap_or(0.0));
                }
                let pico = energias.iter().copied().fold(0.0f32, f32::max);
                // A nota acaba quando a energia cai a 10% do pico: sem isso o run
                // carrega a cauda até o silêncio e a sustentação desaba (medido:
                // C3/C4 limpos com 0,10-0,11 e rejeitados).
                let fim_nota = energias
                    .iter()
                    .rposition(|&e| e >= 0.1 * pico)
                    .map_or(fim, |ultimo_acima| inicio + ultimo_acima + 1);
                energias.truncate(fim_nota - inicio);
                let sustentacao = if pico <= f32::EPSILON || energias.is_empty() {
                    0.0
                } else {
                    let corte = (energias.len() * 7 / 10).min(energias.len() - 1);
                    let cauda = &energias[corte..];
                    (cauda.iter().sum::<f32>() / cauda.len() as f32) / pico
                };
                let fim = fim_nota;
                let t = Timbre {
                    h2: mediana(&mut h2s),
                    h3: mediana(&mut h3s),
                    centroide: mediana(&mut centros),
                };
                let hnr = mediana(&mut hnrs);
                if passa(&t, hnr, sustentacao) {
                    saida.push(NotaBaixo {
                        inicio_s: inicio as f32 / self.fps,
                        fim_s: fim as f32 / self.fps,
                        midi,
                        nota: nome(midi),
                        confianca: hnr,
                        h2: t.h2,
                        h3: t.h3,
                        centroide: t.centroide,
                        sustentacao,
                    });
                }
            }
            i = j.max(i + 1);
        }
        saida
    }
}

/// Mediana de um vetor (0 quando vazio).
fn mediana(v: &mut [f32]) -> f32 {
    if v.is_empty() {
        return 0.0;
    }
    v.sort_by(|a, b| a.partial_cmp(b).unwrap_or(std::cmp::Ordering::Equal));
    v[v.len() / 2]
}

/// O quadro/nota passa no gate de timbre do baixo?
fn passa(t: &Timbre, hnr: f32, sustentacao: f32) -> bool {
    // Os cortes de h2/h3 absolutos saíram em 2026-12-04: eles codificavam o
    // timbre de UMA gravação. Medido no baixo solo (Intro Naves Imperiais), o
    // h2 é -14,2 dB e o h3-h2 é -11,5 dB — um baixo real, com fundamental forte,
    // era rejeitado em bloco (0 notas em 68 s). O que fica separa contaminação
    // sem depender do brilho do instrumento: HNR (energia nos harmônicos), o
    // centroide (a guitarra/teclas são brilhantes) e a sustentação (o bumbo
    // bate e morre).
    // A sustentação também saiu (2026-12-04): ela mede o **decaimento**, e um
    // baixo pinçado decai a 14% do pico em 1,4 s — nota real, rejeitada. Medido:
    // na verdade pura (no sustentação 590 notas / 91,2 s / 95,5%) × (548 / 83,7 s
    // / 96,1%); o acerto global sobe de 22,6% para 24,4%. No mix a pureza cai 3
    // pontos (56% → 53%), o preço declarado. O que fica separa contaminação sem
    // depender de brilho nem de decaimento: HNR e centroide (na banda).
    let _ = sustentacao;
    hnr >= HNR_MIN && t.centroide <= CENTROIDE_MAX
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::wav::Audio;
    use std::collections::HashMap;
    use std::f32::consts::PI;

    /// Soma de harmônicos com amplitudes 1/h, como um instrumento de corda.
    fn tom(freq: f32, duracao_s: f32, harmonicos: u32) -> Vec<f32> {
        let taxa = 44_100u32;
        let n = (duracao_s * taxa as f32) as usize;
        (0..n)
            .map(|i| {
                let t = i as f32 / taxa as f32;
                (1..=harmonicos)
                    .map(|h| (1.0 / h as f32) * (2.0 * PI * freq * h as f32 * t).sin())
                    .sum::<f32>()
                    / harmonicos as f32
            })
            .collect()
    }

    /// Um tom com o **envelope do baixo medido** (h2 0,6; h3 0,65 — a verdade
    /// do `so_bass`), não a série 1/h genérica.
    fn tom_baixo(freq: f32, duracao_s: f32) -> Vec<f32> {
        let taxa = 44_100u32;
        let n = (duracao_s * taxa as f32) as usize;
        let amplitudes = [1.0f32, 0.6, 0.65, 0.35, 0.1, 0.05];
        (0..n)
            .map(|i| {
                let t = i as f32 / taxa as f32;
                amplitudes
                    .iter()
                    .enumerate()
                    .map(|(k, a)| a * (2.0 * PI * freq * (k + 1) as f32 * t).sin())
                    .sum::<f32>()
            })
            .collect()
    }

    fn analisar(amostras: Vec<f32>) -> Baixo {
        let audio = Audio {
            metadados: HashMap::new(),
            amostras,
            taxa: 44_100,
            canais: 1,
        };
        let spectro = Spectrogram::new(&audio, 4096, 1024);
        extrair(&spectro, audio.taxa, Some(&audio))
    }

    #[test]
    fn acha_o_baixo_em_mi1() {
        // E1 = 41,20 Hz, a corda mais grave do baixo.
        let baixo = analisar(tom(41.20, 2.0, 6));
        let (midi, confianca) = baixo.do_trecho(0.4, 1.6).expect("sem baixo");
        assert_eq!(midi, 28, "esperava E1 (28), veio {}", nome(midi));
        assert!(confianca > 0.5, "confiança baixa: {confianca}");
    }

    #[test]
    fn acha_o_baixo_em_la1() {
        let baixo = analisar(tom(55.00, 2.0, 6));
        let (midi, _) = baixo.do_trecho(0.4, 1.6).expect("sem baixo");
        assert_eq!(midi, 33, "esperava A1 (33), veio {}", nome(midi));
    }

    #[test]
    fn fundamental_fraca_nao_engana() {
        // 2º e 3º harmônicos fortes, fundamental quase ausente: o que a caixa do
        // instrumento e o alto-falante pequeno fazem com o grave. A soma
        // harmônica resolve sem o fundamental.
        let taxa = 44_100u32;
        let n = (2.0 * taxa as f32) as usize;
        let f = 41.20f32;
        let amostras: Vec<f32> = (0..n)
            .map(|i| {
                let t = i as f32 / taxa as f32;
                0.05 * (2.0 * PI * f * t).sin()
                    + 0.5 * (2.0 * PI * 2.0 * f * t).sin()
                    + 0.4 * (2.0 * PI * 3.0 * f * t).sin()
            })
            .collect();
        let baixo = analisar(amostras);
        let (midi, _) = baixo.do_trecho(0.4, 1.6).expect("sem baixo");
        assert_eq!(midi, 28, "esperava E1 (28), veio {}", nome(midi));
    }

    #[test]
    fn distingue_as_tres_posicoes_do_mesmo_acorde() {
        // A tríade de Dó é a mesma nas três; o que muda é o baixo. O croma não
        // separa (determinístico: mesmas 3 classes), o registro separa.
        // C2 = 36, E2 = 40, G2 = 43 — fundamental, 1ª e 2ª inversão.
        for &(baixo_hz, esperado) in &[(65.41f32, 36u8), (82.41, 40), (98.00, 43)] {
            // Baixo e tríade no mesmo nível: com o baixo abafado o detector
            // escolhe a nota grave mais forte do acorde, que é o que o ouvido
            // também faz — mas isso não é o caso de teste.
            let mut amostras = tom(baixo_hz, 2.0, 8);
            let mut triade = vec![0.0f32; amostras.len()];
            for f in [130.81f32, 164.81, 196.00] {
                for (soma, nota) in triade.iter_mut().zip(tom(f, 2.0, 6)) {
                    *soma += nota / 3.0;
                }
            }
            for (a, b) in amostras.iter_mut().zip(triade) {
                *a += b;
            }
            let baixo = analisar(amostras);
            let (midi, _) = baixo.do_trecho(0.4, 1.6).expect("sem baixo");
            assert_eq!(
                midi,
                esperado,
                "esperava {} como baixo, veio {}",
                nome(esperado),
                nome(midi)
            );
        }
    }

    #[test]
    fn alternar_oitava_nao_derruba_a_confianca() {
        // E1 (41,20) e E2 (82,41) são a mesma nota para a harmonia. Contar nota
        // MIDI exata dividia a confiança pela metade; contar classe de altura
        // não. A oitava devolvida é a mais frequente.
        let mut amostras = tom(41.20, 2.0, 6);
        amostras.extend(tom(82.41, 2.0, 6));
        let baixo = analisar(amostras);
        let (midi, confianca) = baixo.do_trecho(0.4, 3.6).expect("sem baixo");
        assert_eq!(midi % 12, 4, "esperava a classe de Mi, veio {}", nome(midi));
        assert!(
            confianca > 0.85,
            "alternar oitavas não pode derrubar a confiança: {confianca}"
        );
    }

    #[test]
    fn tonalidade_separa_nota_de_ruido() {
        // Série harmônica: quase toda a energia da banda cai sobre os harmônicos.
        let com_nota = analisar(tom(82.41, 2.0, 8));
        let t_nota = com_nota.tonalidade_do_trecho(0.4, 1.6);
        // Ruído de banda larga: energia espalhada, sobra pouco sobre qualquer série.
        // É o que um bumbo faz na mesma faixa — energia sem altura.
        let ruido: Vec<f32> = (0..(44_100 * 2))
            .map(|i| {
                let x = (i as f32 * 12.9898).sin() * 43_758.547;
                x - x.floor() - 0.5
            })
            .collect();
        let t_ruido = analisar(ruido).tonalidade_do_trecho(0.4, 1.6);
        assert!(t_nota > 0.40, "nota tonal devia passar de 0,40: {t_nota}");
        assert!(
            t_ruido < 0.30,
            "ruído não pode parecer nota, veio {t_ruido}"
        );
        assert!(
            t_nota > t_ruido * 1.5,
            "separação pequena: nota {t_nota} vs ruído {t_ruido}"
        );
    }

    #[test]
    fn silencio_nao_inventa_baixo() {
        let baixo = analisar(vec![0.0; 44_100 * 2]);
        assert!(baixo.do_trecho(0.4, 1.6).is_none());
    }

    #[test]
    fn a_linha_do_baixo_passa_o_gate() {
        let baixo = analisar(tom_baixo(41.20, 2.0));
        let linha = baixo.linha();
        assert!(
            !linha.is_empty(),
            "a linha não pode ficar vazia no tom puro"
        );
        assert_eq!(linha[0].midi, 28, "esperava E1: {:?}", linha);
        assert!(linha[0].confianca >= HNR_MIN, "HNR baixo: {linha:?}");
        assert!(linha[0].centroide <= CENTROIDE_MAX, "centroide: {linha:?}");
        // o centroide é medido na banda: um tom puro de baixo não pode dar milhares
        assert!(
            linha[0].centroide <= 400.0,
            "centroide fora da banda: {linha:?}"
        );
    }

    #[test]
    fn baixo_com_fundamental_forte_passa_o_gate() {
        // O caso medido em 2026-12-04 (baixo solo): h2 -14,2 dB e h3-h2 -11,5 dB.
        // Um baixo real com fundamental dominante não pode ser rejeitado.
        let escuro = Timbre {
            h2: -14.2,
            h3: -25.7,
            centroide: 861.0,
        };
        assert!(passa(&escuro, 0.94, 0.84), "baixo escuro devia passar");
        // e o que continua barrado: brilho, ruído e golpe que morre
        assert!(!passa(
            &Timbre {
                centroide: 1200.0,
                ..escuro
            },
            0.94,
            0.84
        ));
        assert!(!passa(&escuro, 0.20, 0.84));
    }

    #[test]
    fn a_autocorrelacao_acha_o_c1_abaixo_do_bin() {
        // C1 (32,7 Hz) com 6 harmônicos: na FFT de 4096 a 48 kHz o bin tem
        // 11,7 Hz e B0/C1 ficam a 0,15 bin; a autocorrelação resolve no tempo.
        let taxa = 48_000u32;
        let n = 4096usize;
        let x: Vec<f32> = (0..n)
            .map(|i| {
                let t = i as f32 / taxa as f32;
                (1..=6)
                    .map(|h| (0.5 * (2.0 * PI * h as f32 * 32.703 * t).sin()) / (h as f32 + 1.0))
                    .sum()
            })
            .collect();
        let f = f0_por_autocorrelacao(&x, taxa as f32).expect("f0 do C1");
        let cents = 1200.0 * (f / 32.703).log2();
        assert!(cents.abs() < 50.0, "C1 com {cents:.0} cents de erro");
    }

    #[test]
    fn a_fundamental_fraca_com_terceiro_forte_nao_vira_oitava() {
        // Eb1 (38,9 Hz) com as amplitudes medidas no take real de 2026-12-04:
        // h1 fraco (-11,5 dB), h2 forte, h3 quase igual ao h2. O detector lia
        // Eb2 e a linha ficava vazia; a corrida por classe e o gate na série da
        // corrida devolvem a fundamental.
        let taxa = 44_100u32;
        let n = (2.0 * taxa as f32) as usize;
        let amplitudes = [0.27f32, 1.0, 0.9, 0.55, 0.18];
        let amostras = (0..n)
            .map(|i| {
                let t = i as f32 / taxa as f32;
                amplitudes
                    .iter()
                    .enumerate()
                    .map(|(h, a)| a * (2.0 * PI * (h as f32 + 1.0) * 38.891 * t).sin())
                    .sum::<f32>()
                    * 0.3
            })
            .collect();
        let linha = analisar(amostras).linha();
        assert!(!linha.is_empty(), "a linha não pode ficar vazia");
        assert_eq!(linha[0].midi % 12, 3, "esperava Eb: {:?}", linha);
    }

    #[test]
    fn o_ruido_nao_entra_na_linha() {
        let ruido: Vec<f32> = (0..(44_100 * 2))
            .map(|i| {
                let x = (i as f32 * 12.9898).sin() * 43_758.547;
                x - x.floor() - 0.5
            })
            .collect();
        assert!(
            analisar(ruido).linha().is_empty(),
            "ruído sem altura não pode virar nota"
        );
    }

    #[test]
    fn a_banda_cobre_o_si_grave_e_o_agudo() {
        // B0 = 30,87 Hz (5 cordas) e D4 = 293,66 (o agudo do baixo, medido no
        // so_bass); a banda antiga (40–250) cortava os dois.
        let grave = analisar(tom_baixo(30.87, 2.0)).linha();
        assert_eq!(
            grave.first().map(|n| n.midi),
            Some(23),
            "esperava B0: {grave:?}"
        );
        let agudo = analisar(tom_baixo(293.66, 2.0)).linha();
        assert_eq!(
            agudo.first().map(|n| n.midi),
            Some(62),
            "esperava D4: {agudo:?}"
        );
    }

    #[test]
    fn a_linha_separa_duas_notas() {
        let mut amostras = tom_baixo(41.20, 1.0);
        amostras.extend(tom_baixo(55.00, 1.0));
        let linha = analisar(amostras).linha();
        assert!(linha.len() >= 2, "esperava duas notas: {linha:?}");
        assert_eq!(linha[0].midi, 28);
        assert_eq!(linha[1].midi, 33);
    }

    #[test]
    fn nome_escreve_oitava() {
        assert_eq!(nome(28), "E1");
        assert_eq!(nome(33), "A1");
        assert_eq!(nome(36), "C2");
        assert_eq!(nome(40), "E2");
    }
}
