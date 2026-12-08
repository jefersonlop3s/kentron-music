//! Envelope por nota — **decaimento** por evento, com abstenção.
//!
//! # O que está provado (2026-12-08)
//!
//! - **Percussão × fontes com altura:** funciona. No stem de bateria do *Tudo é
//!   Teu*, 28 de 39 notas isoladas saem `Percussivo` (retenção 0,12 em 100 ms).
//! - **Sustentado:** órgão e guitarra com efeito, nas amostras importadas, dão
//!   retenção ≥ 0,88 em 300 ms e saem `Sustentado`.
//! - **Amostra isolada de uma nota:** piano → `Medio` (0,83/0,43), violão →
//!   `Curto` (0,31/0,15) — 5 de 5 corretos.
//!
//! # O que **não** está provado — a classe é do envelope, não do instrumento
//!
//! **Experimento controlado (SampleTank 4, o MESMO instrumento):** a passagem
//! *legato* deu **13 de 13 `Medio`** e a *staccato* deu **13 de 13 `Curto`**.
//! O mesmo piano muda de classe com a **articulação**.
//!
//! Some-se a escala real de violão (notas deixadas soar ~2 s), que caiu como
//! `Medio` em **11 de 13**: o decaimento relativo ao pico depende da **mão**.
//! E nos stems separados o quadro não fecha (guitarra do *Tudo é Teu*: 8 médio /
//! 6 sustentado / 2 curto) por causa do vazamento guitarra↔piano (0,27).
//!
//! **Consequência de produto:** este módulo mede a **articulação** — curto,
//! médio, sustentado, percussivo — e devolve `Indefinido` perto da fronteira.
//! Ele **não identifica instrumento**: piano × violão exige features invariantes
//! ao toque (transiente de ataque, inarmonicidade) e material de piano acústico.
//!
//! O que ele **não** faz em nenhum caso: separar o mix. O envelope descreve uma
//! fonte; num mix ele mede a mistura.

use crate::wav::Audio;

/// Passo do envelope, em segundos. 10 ms — a mesma resolução da medição das
/// amostras (2026-12-08).
const PASSO_S: f32 = 0.01;

/// Janela de busca do pico depois do onset (o ataque não é instantâneo).
const JANELA_PICO_S: f32 = 0.08;

/// Piso relativo: onsets cujo pico não chega a esta fração do pico do arquivo
/// são ruído de fundo, não nota.
const PISO_RELATIVO: f32 = 0.02;

/// Folga mínima até o próximo onset para a nota contar como **isolada**.
///
/// Sem ela, um stem polifônico mede **sobreposição**: o onset de uma nota cai
/// sob o sustain de outra e a retenção em 300 ms sobe (medido em 2026-12-08: o
/// stem de guitarra do *Tudo é Teu* dava 0,80, porque quase tudo toca junto).
/// 350 ms cobre a janela de 300 ms com folga.
pub const FOLGA_ISOLADA_S: f32 = 0.35;

/// Fronteiras de decisão e a margem de **abstenção** em volta delas.
const RET_300_SUSTENTADO: f32 = 0.70; // ≥: sustentado
const RET_300_MEDIO: f32 = 0.30; // ≥: médio (piano legato)
const RET_100_PERCUSSIVO: f32 = 0.15; // <: percussivo
/// Margem de **abstenção** em volta das fronteiras que separam fontes com
/// altura (curto × médio × sustentado). A percussão é outro fenômeno e
/// não tem banda de abstenção.
const MARGEM: f32 = 0.04;

/// O que o envelope de uma nota diz sobre o instrumento.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Classe {
    /// Decaimento curto: nota que não fica (staccato, corda pinçada).
    ///
    /// **Não** é "violão": o mesmo piano tocado staccato cai aqui (medido em
    /// 2026-12-08, 13 de 13 no SampleTank).
    Curto,
    /// Decaimento médio: sustenta centenas de ms e cai (piano legato, nota
    /// deixada soar).
    Medio,
    /// Praticamente não decai: órgão, pad, guitarra com efeito/sustentada.
    Sustentado,
    /// Quase não retém nada no primeiro 100 ms: percussão.
    Percussivo,
    /// Nenhuma classe passa a margem — o motor **não afirma**.
    Indefinido,
}

/// Uma nota medida: o envelope em volta do ataque.
#[derive(Debug, Clone, Copy, PartialEq)]
pub struct Nota {
    /// Início do ataque, em segundos.
    pub inicio_s: f32,
    /// Pico de RMS logo depois do ataque.
    pub pico: f32,
    /// RMS em +100 ms / pico.
    pub retencao_100ms: f32,
    /// RMS em +300 ms / pico.
    pub retencao_300ms: f32,
    /// Tempo do piso (10% do pico) até o pico, em ms.
    pub ataque_ms: f32,
    /// Classe decidida (ou [`Classe::Indefinido`]).
    pub classe: Classe,
}

/// O resumo de um arquivo: quantas notas e o quanto de cada classe.
#[derive(Debug, Clone, PartialEq)]
pub struct Distribuicao {
    pub notas: usize,
    pub curto: usize,
    pub medio: usize,
    pub sustentado: usize,
    pub percussivo: usize,
    pub indefinido: usize,
    /// Mediana da retenção em 100 ms (só notas medidas).
    pub mediana_100ms: f32,
    /// Mediana da retenção em 300 ms.
    pub mediana_300ms: f32,
}

/// Envelope de RMS com passo de 10 ms.
fn envelope(audio: &Audio) -> Vec<f32> {
    let passo = ((audio.taxa as f32 * PASSO_S) as usize).max(1);
    audio
        .amostras
        .chunks(passo)
        .map(|bloco| {
            let soma: f32 = bloco.iter().map(|v| v * v).sum();
            (soma / bloco.len() as f32).sqrt()
        })
        .collect()
}

fn mediana(valores: &mut [f32]) -> f32 {
    if valores.is_empty() {
        return 0.0;
    }
    valores.sort_by(|a, b| a.partial_cmp(b).unwrap_or(std::cmp::Ordering::Equal));
    valores[valores.len() / 2]
}

fn classificar(ret100: f32, ret300: f32) -> Classe {
    if ret100 < RET_100_PERCUSSIVO {
        return Classe::Percussivo;
    }
    if (ret300 - RET_300_SUSTENTADO).abs() < MARGEM || (ret300 - RET_300_MEDIO).abs() < MARGEM {
        return Classe::Indefinido;
    }
    if ret300 >= RET_300_SUSTENTADO {
        Classe::Sustentado
    } else if ret300 >= RET_300_MEDIO {
        Classe::Medio
    } else {
        Classe::Curto
    }
}

/// Mede o envelope por nota e devolve as notas.
///
/// O onset vem de [`crate::onset`] sobre a novidade do envelope; o pico é o
/// máximo nos 80 ms seguintes; as retenções são lidas em +100 ms e +300 ms
/// relativas ao pico. Nota cujo pico não alcança 2% do maior pico do arquivo é
/// descartada (ruído), e nota sem 300 ms de cauda disponível também.
#[must_use]
pub fn notas(audio: &Audio) -> Vec<Nota> {
    notas_internas(audio, false)
}

/// Como [`notas`], só com as notas **isoladas** — sem outro ataque a menos de
/// [`FOLGA_ISOLADA_S`]. É a leitura que corresponde ao decaimento do instrumento;
/// a de todas as notas mede o adensamento.
#[must_use]
pub fn notas_isoladas(audio: &Audio) -> Vec<Nota> {
    notas_internas(audio, true)
}

fn notas_internas(audio: &Audio, apenas_isoladas: bool) -> Vec<Nota> {
    let env = envelope(audio);
    if env.len() < 4 {
        return Vec::new();
    }
    let novidade = crate::onset::fluxo_espectral(&env);
    let onsets = crate::onset::detectar(&novidade, 1.0 / PASSO_S);
    let teto = env.iter().copied().fold(0.0f32, f32::max);
    if teto <= f32::EPSILON {
        return Vec::new();
    }
    let janela_pico = (JANELA_PICO_S / PASSO_S).round() as usize;
    let a100 = (0.10 / PASSO_S).round() as usize;
    let a300 = (0.30 / PASSO_S).round() as usize;

    let mut saida = Vec::new();
    for (indice_onset, (inicio_s, _)) in onsets.iter().copied().enumerate() {
        if apenas_isoladas {
            let proximo = onsets.get(indice_onset + 1).map(|(t, _)| *t);
            let folga = proximo.map_or(f32::INFINITY, |t| t - inicio_s);
            if folga < FOLGA_ISOLADA_S {
                continue;
            }
        }
        let inicio = (inicio_s / PASSO_S).round() as usize;
        if inicio >= env.len() {
            continue;
        }
        let fim_pico = (inicio + janela_pico).min(env.len());
        let (pico_idx, pico) =
            (inicio..fim_pico)
                .map(|i| (i, env[i]))
                .fold((inicio, 0.0f32), |melhor, atual| {
                    if atual.1 > melhor.1 { atual } else { melhor }
                });
        if pico < PISO_RELATIVO * teto || pico_idx + a300 >= env.len() {
            continue;
        }
        let ret100 = env[pico_idx + a100] / pico;
        let ret300 = env[pico_idx + a300] / pico;

        // Ataque: do último quadro em que o envelope estava em 10% do pico,
        // **limitado a 250 ms** — sem o limite, uma nota que soa sobre o sustain
        // da anterior faz a busca voltar segundos (medido em 2026-12-08: ataque
        // de 7.860 ms no piano legato do SampleTank).
        let limite = (0.25 / PASSO_S) as usize;
        let inicio_busca = pico_idx.saturating_sub(limite);
        let mut antes = pico_idx;
        while antes > inicio_busca && env[antes] > 0.1 * pico {
            antes -= 1;
        }
        let ataque_ms = (pico_idx - antes) as f32 * PASSO_S * 1000.0;

        saida.push(Nota {
            inicio_s,
            pico,
            retencao_100ms: ret100,
            retencao_300ms: ret300,
            ataque_ms,
            classe: classificar(ret100, ret300),
        });
    }
    saida
}

/// Resume o arquivo em contagem por classe e medianas das retenções.
#[must_use]
pub fn distribuicao(audio: &Audio) -> Distribuicao {
    let medidas = notas_isoladas(audio);
    let mut r100: Vec<f32> = medidas.iter().map(|n| n.retencao_100ms).collect();
    let mut r300: Vec<f32> = medidas.iter().map(|n| n.retencao_300ms).collect();
    let contar = |alvo: Classe| medidas.iter().filter(|n| n.classe == alvo).count();
    Distribuicao {
        notas: medidas.len(),
        curto: contar(Classe::Curto),
        medio: contar(Classe::Medio),
        sustentado: contar(Classe::Sustentado),
        percussivo: contar(Classe::Percussivo),
        indefinido: contar(Classe::Indefinido),
        mediana_100ms: mediana(&mut r100),
        mediana_300ms: mediana(&mut r300),
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::collections::HashMap;

    fn audio_de(dur_s: f32, gerar: impl Fn(f32) -> f32) -> Audio {
        let taxa = 44_100;
        let n = (taxa as f32 * dur_s) as usize;
        Audio {
            metadados: HashMap::new(),
            taxa,
            canais: 1,
            amostras: (0..n).map(|i| gerar(i as f32 / taxa as f32)).collect(),
        }
    }

    /// Curto: τ = 90 ms reproduz a amostra medida (retenção 0,31 em 100 ms
    /// e 0,036 em 300 ms) — violão C4 de 2026-12-08.
    fn curto(dur: f32) -> Audio {
        audio_de(dur, |t| {
            let fase = t % 0.5;
            0.5 * (-fase / 0.09).exp() * (2.0 * std::f32::consts::PI * 261.6 * t).sin()
        })
    }

    /// Médio: τ = 350 ms reproduz o piano medido (0,83 em 100 ms, 0,42 em 300 ms).
    fn medio(dur: f32) -> Audio {
        audio_de(dur, |t| {
            let fase = t % 0.5;
            0.5 * (-fase / 0.35).exp() * (2.0 * std::f32::consts::PI * 261.6 * t).sin()
        })
    }

    /// Sustentado: envelope constante.
    fn sustentado(dur: f32) -> Audio {
        audio_de(dur, |t| {
            0.5 * (2.0 * std::f32::consts::PI * 261.6 * t).sin()
                * if t > 0.02 { 1.0 } else { t / 0.02 }
        })
    }

    #[test]
    fn curto_decai_rapido() {
        let d = distribuicao(&curto(4.0));
        assert!(d.notas >= 5, "esperava várias notas, veio {}", d.notas);
        assert!(d.curto > d.notas / 2, "curto: {d:?}");
        assert!(
            d.mediana_100ms < 0.6,
            "retenção 100 ms alta: {}",
            d.mediana_100ms
        );
    }

    #[test]
    fn medio_sustenta_mais_que_o_curto() {
        let rapido = distribuicao(&curto(4.0));
        let longo = distribuicao(&medio(4.0));
        assert!(
            longo.mediana_300ms > rapido.mediana_300ms + 0.15,
            "médio 300 ms {:.3} devia passar o curto {:.3}",
            longo.mediana_300ms,
            rapido.mediana_300ms
        );
        assert!(
            longo.medio + longo.sustentado > longo.notas / 2,
            "médio: {longo:?}"
        );
    }

    #[test]
    fn ataque_nao_volta_alem_de_250_ms() {
        // Nota que soa sobre o sustain de outra: a busca do piso de 10% não pode
        // voltar segundos (medido no SampleTank legato, 2026-12-08).
        let audio = audio_de(3.0, |t| {
            0.4 * (0.6 + 0.4 * (t * 3.0).sin()) * (2.0 * std::f32::consts::PI * 261.6 * t).sin()
        });
        for n in notas(&audio) {
            assert!(n.ataque_ms <= 250.0, "ataque fora do limite: {n:?}");
        }
    }

    #[test]
    fn sustentado_nao_decai() {
        // Envelope constante tem pouca novidade: o onset pode não aparecer. Se
        // aparecer, tem de ser sustentado — nunca curto.
        for n in notas(&sustentado(3.0)) {
            assert_ne!(n.classe, Classe::Curto, "{n:?}");
        }
    }

    #[test]
    fn silencio_nao_inventa_nota() {
        let silencio = audio_de(2.0, |_| 0.0);
        assert!(notas(&silencio).is_empty());
    }

    #[test]
    fn fronteira_abstem() {
        // ret300 exatamente na fronteira tecla/sustentado (0,70) fica indefinida.
        assert_eq!(classificar(0.8, 0.71), Classe::Indefinido);
        assert_eq!(classificar(0.8, 0.80), Classe::Sustentado);
        assert_eq!(classificar(0.9, 0.40), Classe::Medio);
        assert_eq!(classificar(0.3, 0.10), Classe::Curto);
        assert_eq!(classificar(0.10, 0.02), Classe::Percussivo);
    }
}
