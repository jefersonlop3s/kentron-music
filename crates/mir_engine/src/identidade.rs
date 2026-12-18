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

use crate::ataque::Envelope;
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

/// Mínimo de notas isoladas para medir a família (menos que isso = abstenção).
pub const MINIMO_NOTAS: usize = 3;

/// Subida mínima, por quadro de 10 ms e relativa ao pico, para o ataque contar
/// como **instantâneo**.
///
/// Medido na bancada de onset (2026-12-09): ataque real sobe **23%** (piano com
/// pedal, o pior caso) a **100%** (percussão) por quadro; **modulação de
/// amplitude** (tremolo de 2 e 5 Hz) sobe só **6–11%**. 18% fica entre os dois.
const SUBIDA_ATAQUE: f32 = 0.18;

/// Abaixo desta fração do pico o quadro conta como **quieto**.
///
/// É a segunda dimensão que separa um ataque lento de modulação: o pad sobe do
/// **silêncio**; o tremolo oscila **sobre um nível alto** e nunca fica quieto.
const PISO_QUIETO: f32 = 0.10;

/// Busca máxima para trás do início de um ataque lento (o pad de 400 ms).
const BUSCA_SUBIDA_S: f32 = 0.50;

/// Subida mínima, em quadros, para o ataque lento não ser ruído de quadro.
const MIN_SUBIDA_QUADROS: usize = 3;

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
    /// RMS em +1000 ms / pico. `None` quando a nota não tem 1 s de cauda
    /// suficiente — o horizonte de 300 ms não separa órgão de piano com pedal.
    pub retencao_1000ms: Option<f32>,
    /// RMS em +2000 ms / pico. `None` quando falta cauda.
    pub retencao_2000ms: Option<f32>,
    /// Tempo de subida 10%→90% do pico, medido pelo envelope do módulo
    /// [`crate::ataque`], em ms. `None` quando o ponto de 10% não está na
    /// janela (a nota já soava ou não há subida mensurável).
    pub ataque_ms: Option<f32>,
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

/// Instante do ataque, a partir do pico de novidade.
///
/// Devolve `None` quando o candidato **não é ataque**, e é o filtro que a
/// bancada de onset exigiu em 2026-12-09:
///
/// - **ataque instantâneo** (subida ≥ [`SUBIDA_ATAQUE`] num quadro): o instante
///   é o do próprio pico de novidade — piano, violão, percussão;
/// - **ataque lento** (subida menor): só conta se **vier de um nível quieto**
///   (abaixo de [`PISO_QUIETO`]), e então o instante é o **início da subida**,
///   não o pico — é o caso do pad que sobe em 400 ms;
/// - **modulação de amplitude** sobre nível alto (tremolo, leslie): subida
///   pequena e **sem** quadro quieto antes — não é ataque, e reportá-lo
///   inventaria uma nota a cada ciclo do tremolo.
fn instante_do_ataque(env: &[f32], pico_s: f32) -> Option<f32> {
    let indice = ((pico_s / PASSO_S).round() as usize).min(env.len().saturating_sub(1));
    let pico = env[indice];
    if pico <= f32::EPSILON {
        return None;
    }
    let anterior = if indice > 0 { env[indice - 1] } else { 0.0 };
    if (pico - anterior) / pico >= SUBIDA_ATAQUE {
        return Some(pico_s);
    }
    let limite = (BUSCA_SUBIDA_S / PASSO_S).round() as usize;
    let de = indice.saturating_sub(limite);
    let quieto = (de..indice).rev().find(|&k| env[k] < PISO_QUIETO * pico)?;
    if indice - quieto < MIN_SUBIDA_QUADROS {
        return None;
    }
    Some(quieto as f32 * PASSO_S)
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

    // Resolve o instante de ataque de cada pico de novidade. Picos que resolvem
    // para o **mesmo instante** são a mesma nota: o ripple do envelope de um som
    // sustentado produz vários picos numa subida só, e tratá-los como notas
    // separadas fazia-os colidir no filtro de isolamento (medido em 2026-12-09:
    // o pad de 400 ms dava 16 "notas" em 0,01 s e **nenhuma** sobrevivia).
    let mut ataques: Vec<(f32, usize)> = Vec::new();
    for (inicio_s, _) in onsets.iter().copied() {
        let Some(instante) = instante_do_ataque(&env, inicio_s) else {
            continue;
        };
        let bruto = (inicio_s / PASSO_S).round() as usize;
        if let Some(ultimo) = ataques.last_mut() {
            if instante - ultimo.0 < PASSO_S / 2.0 {
                // Mesmo ataque: guarda o pico de novidade **mais forte** (o
                // último bruto), para a janela do pico cobrir a subida.
                ultimo.1 = bruto;
                continue;
            }
        }
        ataques.push((instante, bruto));
    }

    // A única implementação de ataque (10%→90%, envelope de 0,67 ms) fica em
    // `crate::ataque`; aqui só se aplica por nota, com o pico limitado ao
    // próximo onset para a nota seguinte não entrar na janela. A conta inline
    // anterior (quadro de 10 ms, "ainda subia" partindo do pico) dava 0 ms em
    // todo material real porque, numa nota de ataque curto, o pico já está
    // decaindo no quadro seguinte — exatamente o defeito que o registro de
    // 2026-12-09 leu como "o ataque não separa 1a de 1b". Corrigido em
    // 2026-12-18: piano ~17 ms, pad ~113 ms, tonewheel ~482 ms (medido).
    let env_ataque = Envelope::novo(audio);
    let mut saida = Vec::new();
    for (indice_onset, (inicio_ataque_s, pico_novidade)) in ataques.iter().copied().enumerate() {
        if apenas_isoladas {
            let proximo = ataques.get(indice_onset + 1).map(|(t, _)| *t);
            let folga = proximo.map_or(f32::INFINITY, |t| t - inicio_ataque_s);
            if folga < FOLGA_ISOLADA_S {
                continue;
            }
        }
        let inicio = (inicio_ataque_s / PASSO_S).round() as usize;
        if inicio >= env.len() {
            continue;
        }
        // A janela do pico cobre a subida: num ataque lento o pico de amplitude
        // fica **depois** do pico de novidade, e sem isso a retenção sairia
        // maior que 1 (medido no `orgao_C4`, 1,06).
        let fim_pico = (inicio.max(pico_novidade) + janela_pico).min(env.len());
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
        let a1000 = (1.0 / PASSO_S).round() as usize;
        let a2000 = (2.0 / PASSO_S).round() as usize;
        let ret1000 = (pico_idx + a1000 < env.len()).then(|| env[pico_idx + a1000] / pico);
        let ret2000 = (pico_idx + a2000 < env.len()).then(|| env[pico_idx + a2000] / pico);

        // Ataque por nota: 10%→90% do envelope, com o pico limitado ao início
        // da próxima nota (ou 1,2 s, o teto do módulo `ataque`).
        let proximo_inicio = ataques.get(indice_onset + 1).map(|(t, _)| *t);
        let fim_ataque = proximo_inicio.map_or(inicio_ataque_s + 1.2, |t| t);
        let ataque_ms = env_ataque.ataque_ate(inicio_ataque_s, fim_ataque);

        saida.push(Nota {
            inicio_s: inicio_ataque_s,
            pico,
            retencao_100ms: ret100,
            retencao_300ms: ret300,
            retencao_1000ms: ret1000,
            retencao_2000ms: ret2000,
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
    fn ataque_fica_no_limite_da_janela() {
        // Ataque é 10%→90% num envelope de 0,67 ms com teto de 1,2 s e o pico
        // limitado ao próximo onset (medido em 2026-12-18); a busca não volta
        // segundos como a tentativa por quadro de 10 ms (2026-12-08).
        let audio = audio_de(3.0, |t| {
            0.4 * (0.6 + 0.4 * (t * 3.0).sin()) * (2.0 * std::f32::consts::PI * 261.6 * t).sin()
        });
        for n in notas(&audio) {
            if let Some(ms) = n.ataque_ms {
                assert!(ms <= 1200.0 + 1.0, "ataque fora do limite: {n:?}");
            }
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
    fn tremolo_sobre_nivel_alto_nao_vira_nota() {
        // Nota sustentada com modulação de amplitude de 2 Hz a 15% de
        // profundidade. O envelope oscila **sobre um nível alto**, e cada ciclo
        // passava por ataque: a identidade media a modulação como se fosse
        // decaimento de nota. Medido na bancada de onset: a subida é de 6–11%
        // por quadro (o ataque real é 23–100%) e não existe quadro quieto antes.
        let audio = audio_de(4.0, |t| {
            0.3 * (0.85 + 0.15 * (2.0 * std::f32::consts::PI * 2.0 * t).sin())
                * (2.0 * std::f32::consts::PI * 220.0 * t).sin()
        });
        let notas = notas_isoladas(&audio);
        assert!(
            notas.is_empty(),
            "tremolo não tem ataque; veio {:?}",
            notas.iter().map(|n| n.inicio_s).collect::<Vec<_>>()
        );
    }

    #[test]
    fn ataque_lento_e_reportado_no_inicio_da_subida() {
        // Pad que sobe em 400 ms e cala por 1 s, a cada 2,5 s. O pico de
        // novidade fica no meio da subida; o **onset** tem de ir para o começo
        // dela (era reportado 400 ms tarde, no fim da rampa).
        let audio = audio_de(10.0, |t| {
            let local = t % 2.5;
            let env = if local < 0.4 {
                local / 0.4
            } else if local < 1.5 {
                1.0
            } else {
                0.0
            };
            0.3 * env * (2.0 * std::f32::consts::PI * 220.0 * t).sin()
        });
        let inicios: Vec<f32> = notas_isoladas(&audio).iter().map(|n| n.inicio_s).collect();
        assert_eq!(
            inicios.len(),
            4,
            "quatro notas de pad, uma por subida: {inicios:?}"
        );
        for (i, esperado) in [0.0, 2.5, 5.0, 7.5].iter().enumerate() {
            assert!(
                (inicios[i] - esperado).abs() <= 0.10,
                "nota {i} devia estar em {esperado:.2} s, veio {:.2} s",
                inicios[i]
            );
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

    // ── Família do instrumento ──────────────────────────────────────────

    #[test]
    fn a_regra_medida_classifica_os_casos_reais() {
        // (ataque, modulação em cents, retenção) — valores medidos em 2026-12-08.
        assert_eq!(
            classificar_familia(0.0017, 22.0, 0.45, 20.0),
            Familia::Indefinido
        ); // alemão de cauda: a faixa é nylon/arpejo no corpus; abstém
        assert_eq!(
            classificar_familia(0.0001, 22.0, 0.50, 20.0),
            Familia::Indefinido
        ); // Berlin Grand: modulação 22 > 8; abstém
        assert_eq!(
            classificar_familia(0.0210, 0.0, 0.89, 700.0),
            Familia::TecladoSustentado
        ); // órgão
        assert_eq!(classificar_familia(0.0043, 6.4, 0.50, 20.0), Familia::Corda); // violão de aço
        assert_eq!(
            classificar_familia(0.0001, 56.0, 0.40, 20.0),
            Familia::Corda
        ); // nylon com vibrato
        assert_eq!(
            classificar_familia(0.0025, 20.0, 0.45, 20.0),
            Familia::Indefinido
        ); // fronteira de ataque
        assert_eq!(
            classificar_familia(0.0010, 40.0, 0.45, 20.0),
            Familia::Indefinido
        ); // fronteira de modulação
    }

    #[test]
    fn corpus_de_58_nao_chama_corda_de_teclado() {
        // Valores medidos no corpus de 2026-12-12 (55 violões + 3 piano).
        // Nylon cru e arpejo de aço caem na faixa do piano; a regra abstém.
        assert_eq!(
            classificar_familia(0.0002, 11.0, 0.53, 20.0),
            Familia::Indefinido,
            "nylon cru"
        );
        assert_eq!(
            classificar_familia(0.0023, 7.0, 0.68, 20.0),
            Familia::Indefinido,
            "arpejo de aço"
        );
        assert_eq!(
            classificar_familia(0.0191, 19.0, 0.53, 20.0),
            Familia::Corda,
            "stroke de aço"
        );
        assert_eq!(
            classificar_familia(0.0000, 4.0, 0.36, 20.0),
            Familia::Teclado,
            "piano de sampler (evidência forte)"
        );
        // Fora deste corpus: o piano real no microfone tem ataque ruidoso
        // (0,0074) e cai em `Corda` pelo ramo do ataque — limite conhecido da
        // feature, que o próximo trabalho tem de resolver; não é um dos 58.
    }

    /// Tom com decaimento, opcionalmente com vibrato (cents) e ruído de ataque.
    fn tom(dur_s: f32, tau: f32, vibrato_cents: f32, vibrato_hz: f32, ruido_ataque: f32) -> Audio {
        let taxa = 44_100u32;
        let n = (taxa as f32 * dur_s) as usize;
        let mut fase = 0.0f32;
        let mut semente = 1u32;
        let amostras = (0..n)
            .map(|i| {
                let t = i as f32 / taxa as f32;
                let fase_nota = t % 0.5;
                let env = (-fase_nota / tau).exp();
                let desvio =
                    vibrato_cents * (2.0 * std::f32::consts::PI * vibrato_hz * fase_nota).sin();
                let f = 261.6 * 2.0f32.powf(desvio / 1200.0);
                fase += 2.0 * std::f32::consts::PI * f / taxa as f32;
                let mut v = 0.4 * env * fase.sin();
                if fase_nota < 0.02 && ruido_ataque > 0.0 {
                    semente = semente.wrapping_mul(1_664_525).wrapping_add(1_013_904_223);
                    let r = (semente >> 8) as f32 / 16_777_216.0 - 0.5;
                    v += ruido_ataque * r;
                }
                v
            })
            .collect::<Vec<f32>>();
        Audio {
            metadados: HashMap::new(),
            taxa,
            canais: 1,
            amostras,
        }
    }

    /// Notas de 3 s com 1 s de silêncio; `tau` `None` = sustentado (plano),
    /// `Some` = decaimento exponencial. Serve aos horizontes de 1 s e 2 s.
    fn teclado_longo(dur_s: f32, tau: Option<f32>) -> Audio {
        let taxa = 44_100u32;
        let n = (taxa as f32 * dur_s) as usize;
        let periodo = 4.0f32;
        let mut fase = 0.0f32;
        let amostras = (0..n)
            .map(|i| {
                let t = i as f32 / taxa as f32;
                let local = t % periodo;
                let env = if local >= 3.0 {
                    0.0
                } else {
                    tau.map_or(1.0, |tau| (-local / tau).exp())
                };
                fase += 2.0 * std::f32::consts::PI * 220.0 / taxa as f32;
                0.3 * env * fase.sin()
            })
            .collect::<Vec<f32>>();
        Audio {
            metadados: HashMap::new(),
            taxa,
            canais: 1,
            amostras,
        }
    }

    fn mediana_de(notas: &[Nota], campo: fn(&Nota) -> Option<f32>) -> f32 {
        let mut valores: Vec<f32> = notas.iter().filter_map(campo).collect();
        mediana(&mut valores)
    }

    #[test]
    fn retencao_longa_separa_sustentado_de_decaido() {
        // O horizonte de 300 ms não separa órgão de piano com pedal (0,90 × 0,94);
        // em 1 s o sustentado continua plano e o decaído já caiu.
        let sustentado = notas_isoladas(&teclado_longo(12.0, None));
        let decaido = notas_isoladas(&teclado_longo(12.0, Some(0.5)));
        assert!(!sustentado.is_empty() && !decaido.is_empty());
        let s1 = mediana_de(&sustentado, |n| n.retencao_1000ms);
        let d1 = mediana_de(&decaido, |n| n.retencao_1000ms);
        let s2 = mediana_de(&sustentado, |n| n.retencao_2000ms);
        assert!(s1 > 0.8, "sustentado em 1 s: {s1}");
        assert!(d1 < 0.5, "decaído em 1 s: {d1}");
        assert!(s2 > 0.8, "sustentado em 2 s: {s2}");
    }

    #[test]
    fn ataque_lento_do_pad_vira_teclado_sustentado() {
        // A 1b deixa de ser inalcançável prática: o pad com subida linear de
        // 400 ms mede ~320 ms pelo único ataque (10%→90%) e cai em 1b.
        let taxa = 44_100u32;
        let n = (taxa as f32 * 8.0) as usize;
        let amostras = (0..n)
            .map(|i| {
                let t = i as f32 / taxa as f32;
                let local = t % 2.0;
                let env = if local < 0.4 {
                    local / 0.4
                } else if local < 1.5 {
                    1.0
                } else {
                    0.0
                };
                0.3 * env * (2.0 * std::f32::consts::PI * 220.0 * t).sin()
            })
            .collect::<Vec<f32>>();
        let audio = Audio {
            metadados: HashMap::new(),
            taxa,
            canais: 1,
            amostras,
        };
        let v = familia(&audio);
        assert!(
            (v.ataque_ms - 320.0).abs() < 60.0,
            "ataque do pad devia ser ~320 ms: {:.0} ms",
            v.ataque_ms
        );
        assert_eq!(v.familia, Familia::TecladoSustentado);
    }

    #[test]
    fn vibrato_vira_corda_mesmo_com_ataque_limpo() {
        let v = familia(&tom(3.0, 0.35, 60.0, 5.5, 0.0));
        assert!(
            v.modulacao > MODULACAO_CORDA,
            "modulação medida: {}",
            v.modulacao
        );
        assert_eq!(v.familia, Familia::Corda);
    }

    #[test]
    fn teclado_limpo_nao_vira_corda() {
        let v = familia(&tom(3.0, 0.35, 0.0, 0.0, 0.0));
        assert!(v.ataque < ATAQUE_TECLADO, "ataque medido: {}", v.ataque);
        assert!(
            v.modulacao <= MODULACAO_AMBIGUA,
            "modulação: {}",
            v.modulacao
        );
        assert_eq!(v.familia, Familia::Teclado);
    }

    #[test]
    fn ataque_ruidoso_vira_corda() {
        let v = familia(&tom(3.0, 0.35, 0.0, 0.0, 0.6));
        assert!(v.ataque > ATAQUE_CORDA, "ataque medido: {}", v.ataque);
        assert_eq!(v.familia, Familia::Corda);
    }

    #[test]
    fn sustentado_vira_teclado_sustentado() {
        // Envelope estável, sem reentrância de nota: a família vem do envelope
        // global — num sinal contínuo não existe nota isolada para retenção.
        let taxa = 44_100u32;
        let n = (taxa as f32 * 3.0) as usize;
        let amostras = (0..n)
            .map(|i| {
                let t = i as f32 / taxa as f32;
                let env = if t < 0.02 { t / 0.02 } else { 1.0 };
                0.4 * env * (2.0 * std::f32::consts::PI * 261.6 * t).sin()
            })
            .collect::<Vec<f32>>();
        let audio = Audio {
            metadados: HashMap::new(),
            taxa,
            canais: 1,
            amostras,
        };
        assert_eq!(familia(&audio).familia, Familia::TecladoSustentado);
    }
}

// ── Família do instrumento (2026-12-08) ───────────────────────────────────
//
// A regra é a **medida** nesta sessão. Duas classes de teclado (1a/1b) e uma de
// corda (2); a 3 ("com efeito") é **relativa** e não é decidida aqui.
//
// **O que a implementação mostrou (2026-12-08):**
//
// - A **seleção de nota** é o que faz o número: medir em todos os onsets infla
//   a retenção quando as notas soam juntas (pedal). A medição usa **notas
//   isoladas**; sem pelo menos [`MINIMO_NOTAS`], a resposta é **abstenção**.
// - **A família (1 × 2) se sustenta:** piano (alemão, Berlin) e órgão → classe 1;
//   violões e guitarras → classe 2; nylon com solo → 2 (modulação).
// - **A sub-classe 1a × 1b é frágil:** o piano **com pedal** sustenta a energia
//   (variação 0,10) e cai em 1b como o órgão. **Mas 1a e 1b são a mesma classe
//   1** — o produto não muda. O que separa 1a de 1b é a articulação, não o
//   instrumento.
// - O **tempo de ataque** (piano 20 ms × órgão 700 ms, medido nas amostras) é o
//   que separaria 1a de 1b com robustez; a implementação dele no motor ainda
//   precisa de janela limitada (a busca do piso de 10% volta segundos em
//   material contínuo — medido).
/// Família do instrumento, com a abstenção como valor de primeira classe.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Familia {
    /// Classe 1a: **evidência forte** de ataque tonal, sem modulação e sem
    /// sustain. Nylon cru e arpejo de aço caem em `Indefinido` (corpus de 58,
    /// 2026-12-12); `Teclado` não é mais o balde do ataque baixo.
    Teclado,
    /// Classe 1b: sustenta (retenção ≥ 0,70) — órgão, pads.
    TecladoSustentado,
    /// Classe 2: corda — modulação de altura ou ataque ruidoso.
    Corda,
    /// Nenhuma fronteira passou com folga: o motor **não afirma**. Inclui o
    /// nylon cru, o arpejo de aço e o piano real no microfone — a faixa em que
    /// a evidência não separa (corpus de 58, 2026-12-12).
    Indefinido,
}

/// O veredito com as evidências que o sustentam (auditável).
#[derive(Debug, Clone, Copy, PartialEq)]
pub struct Veredito {
    pub familia: Familia,
    /// Flatness do ataque (0–20 ms), mediana das notas.
    pub ataque: f32,
    /// Excursão de altura por nota (p5–p95, cents), mediana.
    pub modulacao: f32,
    /// Retenção de RMS em 300 ms, mediana.
    pub retencao: f32,
    /// Tempo de subida do envelope (10%→90%), mediana das notas com ataque
    /// mensurável; 0 quando nenhuma nota tem medida.
    pub ataque_ms: f32,
}

/// Fronteiras medidas (2026-12-08). Ficam públicas para o teste e a auditoria.
pub const MODULACAO_CORDA: f32 = 45.0;
/// Faixa histórica de ambiguidade; a regra de 2026-12-12 usa
/// [`MODULACAO_TECLADO`] para exigir evidência forte de teclado.
pub const MODULACAO_AMBIGUA: f32 = 35.0;
pub const ATAQUE_CORDA: f32 = 0.0028;
/// Limite histórico de teclado; a regra de 2026-12-12 usa
/// [`ATAQUE_TECLADO_FORTE`] (o corpus mostrou nylon/arpejo na faixa antiga).
pub const ATAQUE_TECLADO: f32 = 0.0022;
pub const RETENCAO_SUSTENTADO: f32 = 0.70;
/// Ataque lento (≥) = teclado sustentado: órgão 700 ms × piano 20 ms (medido).
pub const ATAQUE_LENTO_MS: f32 = 200.0;
/// Fronteiras **fortes** de teclado (2026-12-12): o corpus de 58 (55 violões +
/// 3 piano) mostrou que a faixa antiga (até 0,0022) contém **nylon cru** e
/// **arpejo de aço**; `Teclado` só com ataque quase sem ruído, modulação baixa e
/// retenção curta. Caso contrário, o resultado é `Indefinido`.
pub const ATAQUE_TECLADO_FORTE: f32 = 0.0005;
pub const MODULACAO_TECLADO: f32 = 8.0;
pub const RETENCAO_TECLADO: f32 = 0.60;

/// Decide a família a partir das três features (função pura — testável).
#[must_use]
pub fn classificar_familia(ataque: f32, modulacao: f32, retencao: f32, ataque_ms: f32) -> Familia {
    // A **subida lenta** separa o teclado sustentado (órgão/pad, 440–700 ms) do
    // piano (20 ms) — e é mais robusta que a retenção, que o pedal engana.
    // O órgão ao vivo tem vibrato (52 cents), então vem antes da modulação.
    if ataque_ms >= ATAQUE_LENTO_MS {
        return Familia::TecladoSustentado;
    }
    if modulacao >= MODULACAO_CORDA {
        // Modulação **alta** com **sustentação** alta é ambíguo: guitarra com
        // sustain × órgão com Leslie/roda (o Roland medido dá 52 cents e
        // retenção 0,75 — ataque rápido e distorção, como o dono apontou).
        // As guitarras medidas param em 0,54 de retenção.
        if retencao >= 0.60 {
            return Familia::Indefinido;
        }
        return Familia::Corda;
    }
    if ataque > ATAQUE_CORDA {
        return Familia::Corda;
    }
    // **Teclado exige evidência forte (2026-12-12).** A fronteira antiga
    // (`ataque ≤ 0,0022` e `modulação ≤ 35`) chamava de teclado o nylon cru
    // (0,0002/11 cents), o arpejo de aço (0,0023/7) e o piano real no microfone
    // (0,0024/8). A faixa é compartilhada; o motor **abstém** em vez de afirmar
    // teclado. Só o ataque quase sem ruído, sem modulação e com retenção curta
    // (o piano de sampler, 0,0000–0,0001/4–8/0,31–0,37) passa.
    if ataque <= ATAQUE_TECLADO_FORTE
        && modulacao <= MODULACAO_TECLADO
        && retencao <= RETENCAO_TECLADO
    {
        return Familia::Teclado;
    }
    Familia::Indefinido
}

/// Mede as três features de um áudio e devolve a família com a evidência.
///
/// **Porta a medição de referência** (Python, 2026-12-08): onsets = máximos
/// locais do RMS acima de 18% do pico, distância mínima 220 ms; pico = maior
/// |x| nos 100 ms seguintes; retenção = RMS absoluto em +300 ms / no pico; e a
/// modulação pelo F0 fino. O detector genérico de `onset` e a retenção por
/// quadro **não** reproduziam a medição (piano com 0,81 × 0,43).
#[must_use]
pub fn familia(audio: &Audio) -> Veredito {
    match medir_features(audio) {
        Some((ataque, modulacao, retencao, ataque_ms)) => Veredito {
            familia: classificar_familia(ataque, modulacao, retencao, ataque_ms),
            ataque,
            modulacao,
            retencao,
            ataque_ms,
        },
        None => {
            // Sem nota isolada, o envelope global ainda diz uma coisa: se a
            // energia é **estável** (variação baixa), é teclado sustentado
            // (órgão/pad); se varia, o material não permite medir.
            let env = envelope(audio);
            let familia = if env.len() > 20 {
                let media = env.iter().sum::<f32>() / env.len() as f32;
                let variancia =
                    env.iter().map(|v| (v - media) * (v - media)).sum::<f32>() / env.len() as f32;
                let variacao = if media > 0.0 {
                    variancia.sqrt() / media
                } else {
                    0.0
                };
                if variacao < 0.25 {
                    Familia::TecladoSustentado
                } else {
                    Familia::Indefinido
                }
            } else {
                Familia::Indefinido
            };
            Veredito {
                familia,
                ataque: 0.0,
                modulacao: 0.0,
                retencao: 0.0,
                ataque_ms: 0.0,
            }
        }
    }
}

/// As três features, na **mesma seleção de nota da medição de referência**:
/// notas isoladas (sem outro ataque a menos de [`FOLGA_ISOLADA_S`]).
///
/// A seleção é o que faz o número: medir em todos os onsets infla a retenção
/// quando as notas soam juntas (pedal, legato) — o piano alemão dava 0,84 em
/// todos os onsets e 0,43 nas isoladas (medido em 2026-12-08). Com menos de
/// [`MINIMO_NOTAS`] notas isoladas, o material **não permite** medir, e a
/// resposta é a abstenção — não um número inventado.
fn medir_features(audio: &Audio) -> Option<(f32, f32, f32, f32)> {
    let medidas = notas_isoladas(audio);
    if medidas.len() < MINIMO_NOTAS {
        return None;
    }
    let mut ataques = Vec::new();
    let mut modulacoes = Vec::new();
    let mut retencoes = Vec::new();
    let mut ataques_ms = Vec::new();
    let janela = (0.01 * audio.taxa as f32) as usize;
    for nota in &medidas {
        let inicio = (nota.inicio_s * audio.taxa as f32) as usize;
        let fim = (inicio + (JANELA_PICO_S * audio.taxa as f32) as usize).min(audio.amostras.len());
        if fim <= inicio + 8 {
            continue;
        }
        let pico = inicio
            + audio.amostras[inicio..fim]
                .iter()
                .enumerate()
                .max_by(|a, b| {
                    a.1.abs()
                        .partial_cmp(&b.1.abs())
                        .unwrap_or(std::cmp::Ordering::Equal)
                })
                .map_or(0, |(i, _)| i);
        let depois = pico + (0.3 * audio.taxa as f32) as usize;
        if pico + janela >= audio.amostras.len() || depois + janela >= audio.amostras.len() {
            continue;
        }
        let rms = |de: usize| -> f32 {
            let soma: f32 = audio.amostras[de..de + janela].iter().map(|v| v * v).sum();
            (soma / janela as f32).sqrt()
        };
        let nivel = rms(pico);
        if nivel <= 1e-6 {
            continue;
        }
        retencoes.push(rms(depois) / nivel);
        let janela_ataque = (0.02 * audio.taxa as f32) as usize;
        let fim_ataque = (pico + janela_ataque).min(audio.amostras.len());
        if fim_ataque > pico + 32 {
            ataques.push(flatness(&audio.amostras[pico..fim_ataque], audio.taxa));
        }
        // Tempo de subida: a implementação única de `ataque` (10%→90% por
        // quadro) medida em [`notas_internas`]. Só notas com subida mensurável
        // entram na mediana: `None` não vira 0 e não inventa ataque curto.
        if let Some(a) = nota.ataque_ms {
            ataques_ms.push(a);
        }
        if let Some(m) = modulacao_da_nota(audio, pico) {
            modulacoes.push(m);
        }
    }
    if retencoes.is_empty() {
        return None;
    }
    Some((
        mediana_de(&mut ataques),
        mediana_de(&mut modulacoes),
        mediana_de(&mut retencoes),
        mediana_de(&mut ataques_ms),
    ))
}

fn mediana_de(valores: &mut [f32]) -> f32 {
    if valores.is_empty() {
        return 0.0;
    }
    valores.sort_by(|a, b| a.partial_cmp(b).unwrap_or(std::cmp::Ordering::Equal));
    valores[valores.len() / 2]
}

/// Flatness de potência entre 200 Hz e 8 kHz (0 = tom puro, 1 = ruído branco).
fn flatness(amostras: &[f32], taxa: u32) -> f32 {
    use rustfft::FftPlanner;
    use rustfft::num_complex::Complex;
    let n = amostras.len();
    if n < 64 {
        return 0.0;
    }
    let mut buffer: Vec<Complex<f32>> = amostras
        .iter()
        .enumerate()
        .map(|(i, v)| {
            let janela = 0.5 - 0.5 * (2.0 * std::f32::consts::PI * i as f32 / n as f32).cos();
            Complex::new(v * janela, 0.0)
        })
        .collect();
    FftPlanner::<f32>::new()
        .plan_fft_forward(n)
        .process(&mut buffer);
    let mut potencias: Vec<f32> = Vec::with_capacity(n / 2);
    let mut soma_log = 0.0f32;
    let mut soma = 0.0f32;
    for (k, bin) in buffer.iter().enumerate().take(n / 2).skip(1) {
        let hz = k as f32 * taxa as f32 / n as f32;
        if !(200.0..=8000.0).contains(&hz) {
            continue;
        }
        let p = bin.norm_sqr() + 1e-20;
        potencias.push(p);
        soma_log += p.ln();
        soma += p;
    }
    if potencias.is_empty() || soma <= 0.0 {
        return 0.0;
    }
    ((soma_log / potencias.len() as f32).exp()) / (soma / potencias.len() as f32)
}

/// F0 de um quadro por autocorrelação normalizada, com interpolação parabólica
/// do pico (resolução de ~1 cent, contra os ~10 cents do `pyin`).
fn f0_do_quadro(quadro: &[f32], taxa: u32) -> Option<f32> {
    use rustfft::FftPlanner;
    use rustfft::num_complex::Complex;
    let n = quadro.len();
    let media = quadro.iter().sum::<f32>() / n as f32;
    let mut buffer: Vec<Complex<f32>> = quadro
        .iter()
        .enumerate()
        .map(|(i, v)| {
            let janela = 0.5 - 0.5 * (2.0 * std::f32::consts::PI * i as f32 / n as f32).cos();
            Complex::new((v - media) * janela, 0.0)
        })
        .collect();
    FftPlanner::<f32>::new()
        .plan_fft_forward(n)
        .process(&mut buffer);
    for v in buffer.iter_mut() {
        *v = Complex::new(v.norm_sqr(), 0.0);
    }
    let mut auto = buffer.clone();
    // Autocorrelação = IFFT de |X|² (real).
    let mut plano = FftPlanner::<f32>::new();
    let inversa = plano.plan_fft_inverse(n);
    inversa.process(&mut auto);
    if auto[0].re <= 0.0 {
        return None;
    }
    let norm = auto[0].re;
    let minimo = (taxa as f32 / 1300.0).max(2.0) as usize;
    let maximo = ((taxa as f32 / 70.0) as usize).min(n - 2);
    if maximo <= minimo + 2 {
        return None;
    }
    let mut melhor = minimo;
    let mut valor = f32::MIN;
    for (k, bin) in auto.iter().enumerate().take(maximo).skip(minimo) {
        let v = bin.re / norm;
        if v > valor {
            valor = v;
            melhor = k;
        }
    }
    if valor < 0.6 {
        return None;
    }
    let (a, b, c) = (auto[melhor - 1].re, auto[melhor].re, auto[melhor + 1].re);
    let denom = a - 2.0 * b + c;
    let delta = if denom.abs() > 1e-12 {
        0.5 * (a - c) / denom
    } else {
        0.0
    };
    let lag = melhor as f32 + delta.clamp(-0.5, 0.5);
    if lag <= 0.0 {
        None
    } else {
        Some(taxa as f32 / lag)
    }
}

/// F0 por **YIN** (de Cheveigné & Kawahara, 2002): função de diferença,
/// normalização cumulativa e limiar absoluto. É o estimador que resolve o erro
/// de oitava da autocorrelação (medido: 45/45 no SampleTank E2–C6 contra 53/87
/// da autocorrelação).
fn f0_yin(quadro: &[f32], taxa: u32, fmin: f32, fmax: f32) -> Option<f32> {
    let n = quadro.len();
    let tau_min = (taxa as f32 / fmax).floor().max(2.0) as usize;
    let tau_max = (taxa as f32 / fmin).ceil() as usize;
    if tau_max + 2 >= n || tau_max <= tau_min + 2 {
        return None;
    }
    let w = n - tau_max;
    let mut d = vec![0.0f32; tau_max + 1];
    for (tau, valor) in d.iter_mut().enumerate().skip(1) {
        let mut soma = 0.0f32;
        for j in 0..w {
            let diff = quadro[j] - quadro[j + tau];
            soma += diff * diff;
        }
        *valor = soma;
    }
    // Normalização cumulativa: d'[tau] = d[tau] * tau / soma_{1..tau} d.
    let mut dlinha = vec![1.0f32; tau_max + 1];
    let mut acumulado = 0.0f32;
    for tau in 1..=tau_max {
        acumulado += d[tau];
        dlinha[tau] = if acumulado > 0.0 {
            d[tau] * tau as f32 / acumulado
        } else {
            1.0
        };
    }
    const LIMIAR: f32 = 0.1;
    let mut tau = tau_min;
    let mut escolhido = None;
    while tau <= tau_max {
        if dlinha[tau] < LIMIAR {
            while tau < tau_max && dlinha[tau + 1] < dlinha[tau] {
                tau += 1;
            }
            escolhido = Some(tau);
            break;
        }
        tau += 1;
    }
    let tau = escolhido.unwrap_or_else(|| {
        let mut melhor = tau_min;
        for t in tau_min..=tau_max {
            if dlinha[t] < dlinha[melhor] {
                melhor = t;
            }
        }
        melhor
    });
    if tau <= 1 || tau >= tau_max {
        return Some(taxa as f32 / tau as f32);
    }
    let (a, b, c) = (dlinha[tau - 1], dlinha[tau], dlinha[tau + 1]);
    let denom = a - 2.0 * b + c;
    let delta = if denom.abs() > 1e-9 {
        0.5 * (a - c) / denom
    } else {
        0.0
    };
    let lag = tau as f32 + delta.clamp(-0.5, 0.5);
    if lag > 0.0 {
        Some(taxa as f32 / lag)
    } else {
        None
    }
}

#[cfg(test)]
mod testes_yin {
    use super::*;

    fn senoide(f: f32, n: usize) -> Vec<f32> {
        (0..n)
            .map(|i| (std::f32::consts::TAU * f * i as f32 / 22_050.0).sin())
            .collect()
    }

    #[test]
    fn yin_acha_a_fundamental_na_faixa_do_produto() {
        for f in [27.5, 82.41, 261.63, 523.25, 1046.5, 4186.0] {
            let v = senoide(f, 4096);
            let achado = f0_yin(&v, 22_050, 27.5, 4200.0).unwrap();
            assert!(
                (1200.0 * (achado / f).log2()).abs() < 40.0,
                "f={f} achado={achado}"
            );
        }
    }

    #[test]
    fn yin_nao_confunde_o_harmonico_com_a_fundamental() {
        // 220 Hz fraco + 2º harmônico forte: a autocorrelação escolhia 440.
        let v: Vec<f32> = (0..4096)
            .map(|i| {
                let t = i as f32 / 22_050.0;
                let tau = std::f32::consts::TAU;
                0.4 * (tau * 220.0 * t).sin() + 1.0 * (tau * 440.0 * t).sin()
            })
            .collect();
        let achado = f0_yin(&v, 22_050, 27.5, 4200.0).unwrap();
        assert!(
            (1200.0 * (achado / 220.0).log2()).abs() < 15.0,
            "achado={achado}"
        );
    }
}

/// MIDI estimado de uma nota pelo f0 em **sustentação** (30 ms após o onset),
/// por autocorrelação. Baseline do estimador de altura por nota.
#[must_use]
pub fn midi_da_nota(audio: &Audio, inicio_s: f32) -> Option<f32> {
    const TAXA: u32 = 22_050;
    let amostras = if audio.taxa == TAXA {
        audio.amostras.clone()
    } else {
        crate::resample::reamostrar(&audio.amostras, audio.taxa, TAXA)
    };
    midi_do_audio(&amostras, inicio_s)
}

/// MIDI estimado sobre amostras **já em 22 050 Hz** (sem reamostrar).
#[must_use]
pub fn midi_do_audio(amostras: &[f32], inicio_s: f32) -> Option<f32> {
    const TAXA: u32 = 22_050;
    let ini = ((inicio_s + 0.03) * TAXA as f32).max(0.0) as usize;
    let fim = (ini + 4096).min(amostras.len());
    if fim <= ini + 1024 {
        return None;
    }
    // A0 (27,5 Hz) a C8 (4186 Hz): cobre o piano inteiro e, no futuro,
    // violoncelo (C2) e baixo acústico (E1/B0). O piso de E2 do produto é
    // uma regra do descritor, não um limite do estimador.
    let f0 = f0_yin(&amostras[ini..fim], TAXA, 27.5, 4200.0)?;
    Some(69.0 + 12.0 * (f0 / 440.0).log2())
}

/// Excursão de altura de **uma nota** (p5–p95 em cents), a partir do pico.
fn modulacao_da_nota(audio: &Audio, pico: usize) -> Option<f32> {
    let n_quadro = 2048usize;
    let salto = 256usize;
    let fim = (pico + (0.5 * audio.taxa as f32) as usize).min(audio.amostras.len());
    if fim <= pico + n_quadro {
        return None;
    }
    let mut f0s: Vec<f32> = Vec::new();
    let mut posicao = pico;
    while posicao + n_quadro <= fim {
        if let Some(f0) = f0_do_quadro(&audio.amostras[posicao..posicao + n_quadro], audio.taxa) {
            f0s.push(f0);
        }
        posicao += salto;
    }
    if f0s.len() < 10 {
        return None;
    }
    let mut ordenados = f0s.clone();
    ordenados.sort_by(|a, b| a.partial_cmp(b).unwrap_or(std::cmp::Ordering::Equal));
    let centro = ordenados[ordenados.len() / 2];
    if centro < 60.0 {
        return None;
    }
    let mut cents: Vec<f32> = f0s
        .iter()
        .map(|f| 1200.0 * (f / centro).log2())
        .filter(|c| c.abs() < 250.0)
        .collect();
    if cents.len() < 10 {
        return None;
    }
    // Descarta o ataque (30 ms) e mede a excursão p5–p95.
    let descarte = (0.03 * audio.taxa as f32 / salto as f32) as usize;
    if cents.len() > descarte + 5 {
        cents.drain(..descarte);
    }
    cents.sort_by(|a, b| a.partial_cmp(b).unwrap_or(std::cmp::Ordering::Equal));
    let p5 = cents[cents.len() / 20];
    let p95 = cents[cents.len() - 1 - cents.len() / 20];
    Some(p95 - p5)
}
