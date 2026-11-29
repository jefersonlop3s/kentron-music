//! Atribuição automática da **fonte** (F2c): mix × stem vocal.
//!
//! O dono: *“esta surpresa declara a atribuição automática da fonte.”* Ela está
//! **medida** (2026-11-29): a energia da banda **40–250 Hz** — a **mesma faixa
//! que o motor já usa para o baixo** — separa o mix do stem vocal **no PAR**:
//! nas **17 músicas** do repertório a razão `energia(mix) / energia(voz)` deu
//! **min 2,1× · mediana 6,7× · máx 24,6×**, com **17 de 17 acima de 2×**; no
//! *Incondicional*, **9,7×**.
//!
//! **E NÃO separa no arquivo ISOLADO** (as faixas se sobrepõem: o mix da música
//! 01 = 4,59 × a voz da 09 = 12,79) — por isso a assinatura exige **os dois** e
//! **abstém** quando só há um: sem o par, o motor **pergunta** (a CLI declara
//! com `--fonte`), como já faz com a inversão do baixo e o compasso.
//!
//! ## Por que isto importa (medido)
//!
//! Ler a fonte errada **não muda o número, muda a leitura**: no mix, a repetição
//! pode ser do **contra-canto instrumental** (música, não palavra), e a métrica
//! piora — *O Verbo* (ao vivo): **mix 6,8% × voz 86,3%** (**12×**); *Incondicional*:
//! 77,7% × 95,4%; e a cobertura mediana no **ao vivo**: 46,7% × 64,8% (**+18
//! pontos**). A fonte é a alavanca.

use crate::aderencia::Fonte;
use crate::spectrum::Spectrogram;
use crate::wav::Audio;

/// A faixa grave que carrega bumbo e baixo — a mesma do baixo no motor.
const GRAVE_DE_HZ: f32 = 40.0;
const GRAVE_ATE_HZ: f32 = 250.0;

/// Razão mínima entre as energias graves para atribuir a fonte.
///
/// **Medido:** 17 de 17 pares acima de **2×**; a mediana foi **6,7×** e o menor
/// caso **2,1×**. O corte fica **no chão** da distribuição — e é declarado como
/// o primeiro, a ajustar com mais material.
pub const RAZAO_MINIMA: f32 = 2.0;

/// Energia grave **mediana** do arquivo (a mediana, e não a média: a música tem
/// silêncio e a média dependeria de quanto silêncio há).
fn energia_grave(audio: &Audio) -> f32 {
    let spectro = Spectrogram::new(audio, 4096, 1024);
    let mut valores = spectro.energia_banda(audio.taxa, GRAVE_DE_HZ, GRAVE_ATE_HZ);
    if valores.is_empty() {
        return 0.0;
    }
    valores.sort_by(f32::total_cmp);
    valores[valores.len() / 2]
}

/// **Atribui a fonte** comparando dois arquivos da mesma gravação.
///
/// `mix` e `voz` são as duas entradas do **par** (o mix e o stem vocal). Devolve
/// `Some(Fonte::Voz)` quando o segundo é o stem vocal (a energia grave dele é
/// menor pela razão mínima) e **`None` quando não dá para decidir** — o motor
/// abstém e pergunta, em vez de adivinhar.
#[must_use]
pub fn atribuir(mix: &Audio, voz: &Audio) -> Option<Fonte> {
    let grave_mix = energia_grave(mix);
    let grave_voz = energia_grave(voz);
    if grave_voz <= f32::EPSILON {
        return None;
    }
    if grave_mix / grave_voz >= RAZAO_MINIMA {
        Some(Fonte::Voz)
    } else {
        None
    }
}

/// A razão medida entre os dois arquivos (para o relatório dizer **por que**
/// atribuiu, ou por que não).
#[must_use]
pub fn razao(mix: &Audio, voz: &Audio) -> f32 {
    let grave_voz = energia_grave(voz);
    if grave_voz <= f32::EPSILON {
        return 0.0;
    }
    energia_grave(mix) / grave_voz
}

#[cfg(test)]
mod tests {
    use super::*;

    const TAXA: u32 = 8000;

    /// Tom com harmônicos, para sintetizar os dois "arquivos" do par.
    fn tom(segundos: f32, fundamental: f32, amplitude: f32) -> Vec<f32> {
        let n = (segundos * TAXA as f32) as usize;
        (0..n)
            .map(|i| {
                let t = i as f32 / TAXA as f32;
                let s: f32 = [1.0f32, 0.5, 0.25]
                    .iter()
                    .enumerate()
                    .map(|(k, a)| {
                        a * (2.0 * std::f32::consts::PI * fundamental * (k as f32 + 1.0) * t).sin()
                    })
                    .sum();
                amplitude * s
            })
            .collect()
    }

    fn mistura(a: &[f32], b: &[f32]) -> Vec<f32> {
        a.iter().zip(b).map(|(x, y)| x + y).collect()
    }

    fn audio(amostras: Vec<f32>) -> Audio {
        Audio {
            taxa: TAXA,
            canais: 1,
            amostras,
            metadados: std::collections::HashMap::new(),
        }
    }

    /// **O caso real:** o mix carrega a banda grave (bumbo/baixo), o stem vocal
    /// não ⇒ a fonte é **atribuída** como voz.
    #[test]
    fn par_com_grave_no_mix_atribui_voz() {
        let mix = audio(mistura(&tom(3.0, 60.0, 1.0), &tom(3.0, 500.0, 0.5)));
        let voz = audio(tom(3.0, 500.0, 0.5));
        assert_eq!(atribuir(&mix, &voz), Some(Fonte::Voz));
        let r = razao(&mix, &voz);
        assert!(r >= RAZAO_MINIMA, "razão {r:.1}× abaixo do corte");
    }

    /// **A abstenção:** sem diferença na banda grave, o motor **não decide** —
    /// ele pergunta, em vez de adivinhar (o mesmo desenho da inversão do baixo e
    /// do compasso).
    #[test]
    fn par_sem_diferenca_nao_decide() {
        let a = audio(mistura(&tom(3.0, 60.0, 1.0), &tom(3.0, 500.0, 0.5)));
        let b = audio(mistura(&tom(3.0, 60.0, 1.0), &tom(3.0, 500.0, 0.5)));
        assert_eq!(atribuir(&a, &b), None);
    }

    /// E quando o "voz" é silêncio, também **não decide** (não se divide por
    /// quase zero para dizer que o mix é o mix).
    #[test]
    fn par_com_voz_vazia_nao_decide() {
        let mix = audio(mistura(&tom(3.0, 60.0, 1.0), &tom(3.0, 500.0, 0.5)));
        let vazio = audio(vec![0.0; (3.0 * TAXA as f32) as usize]);
        assert_eq!(atribuir(&mix, &vazio), None);
    }
}
