//! Presença de escuta do teclado (ADR-0033, item 6).
//!
//! O A/B em **nível igual** (mesmo LUFS) mostrou que **+6 dB em 1,2–5 kHz**
//! melhora a leitura do teclado em **3/3** músicas que o têm (05, 11, 15). Isso
//! é **preset de escuta**, não alteração do arquivo do stem: o arquivo entregue
//! continua cru, e quem quiser o realce pede.
//!
//! O filtro é um **peaking** de um estágio (RBJ audio EQ cookbook), centrado na
//! média geométrica da banda e com largura de 2,06 oitavas (de 1,2 k a 5 k), de
//! modo que o ganho no centro é o pedido e as bordas ficam tipicamente entre
//! +2 e +4 dB. Um único estágio é escolha de honestidade: a curva é a mesma que
//! o dono ouviu, descrita por três números (centro, largura, ganho) — não uma
//! soma de bandas que ninguém mediu.
//!
//! O `just_audio` não tem EQ no iOS (`DarwinAudioEffect` é mixin vazio, medido
//! em 2026-12-09), então o realce tem de sair daqui para valer nos três alvos.

use std::path::Path;

use crate::wav::Audio;

/// Centro da banda validada: média geométrica de 1,2 k e 5 k (~2 449 Hz).
pub const PRESENCA_CENTRO_HZ: f32 = 2_449.0;

/// Largura da banda validada, em oitavas: `log2(5000 / 1200) ≈ 2,06`.
pub const PRESENCA_OITAVAS: f32 = 2.06;

/// Ganho validado no A/B de escuta (3/3 com teclado).
pub const PRESENCA_DB: f32 = 6.0;

/// Coeficientes de um biquad (já normalizados por `a0`).
#[derive(Clone, Copy, Debug)]
struct Biquad {
    b0: f32,
    b1: f32,
    b2: f32,
    a1: f32,
    a2: f32,
}

impl Biquad {
    /// Peaking EQ do *audio EQ cookbook* (Robert Bristow-Johnson).
    fn peaking(taxa: f32, centro_hz: f32, oitavas: f32, ganho_db: f32) -> Self {
        let a = 10f32.powf(ganho_db / 40.0);
        let w0 = 2.0 * std::f32::consts::PI * centro_hz / taxa;
        let seno = w0.sin();
        let cosseno = w0.cos();
        // `sinh` não existe em `f32` estável no `core`: `sinh(x) = (e^x - e^-x)/2`.
        let meio = std::f32::consts::LN_2 / 2.0 * oitavas;
        let senh = (meio.exp() - (-meio).exp()) / 2.0;
        let q = 1.0 / (2.0 * senh);
        let alfa = seno / (2.0 * q);
        let a0 = 1.0 + alfa / a;
        Self {
            b0: (1.0 + alfa * a) / a0,
            b1: (-2.0 * cosseno) / a0,
            b2: (1.0 - alfa * a) / a0,
            a1: (-2.0 * cosseno) / a0,
            a2: (1.0 - alfa / a) / a0,
        }
    }

    /// Aplica o filtro a um canal (forma direta I, estado em `f32`).
    fn filtrar(&self, amostras: &[f32]) -> Vec<f32> {
        let mut x1 = 0.0f32;
        let mut x2 = 0.0f32;
        let mut y1 = 0.0f32;
        let mut y2 = 0.0f32;
        let mut saida = Vec::with_capacity(amostras.len());
        for &x in amostras {
            let y = self.b0 * x + self.b1 * x1 + self.b2 * x2 - self.a1 * y1 - self.a2 * y2;
            x2 = x1;
            x1 = x;
            y2 = y1;
            y1 = y;
            saida.push(y);
        }
        saida
    }
}

/// Aplica a presença de escuta, devolvendo um [`Audio`] novo.
///
/// `ganho_db` é o ganho no **centro** da banda ([`PRESENCA_CENTRO_HZ`]). Zero
/// devolve o áudio **intacto** — o preset desligado não pode alterar amostra.
///
/// O estéreo é preservado canal a canal. Se o realce fizer o sinal passar de
/// 1,0, o resultado inteiro é atenuado só o suficiente para o pico ficar em
/// 0,98: **limitar o pico** é melhor que deixar o player clipar, e a curva de
/// presença não muda.
#[must_use]
pub fn aplicar(audio: &Audio, ganho_db: f32) -> Audio {
    if ganho_db.abs() <= f32::EPSILON {
        return audio.clone();
    }
    let filtro = Biquad::peaking(
        audio.taxa as f32,
        PRESENCA_CENTRO_HZ,
        PRESENCA_OITAVAS,
        ganho_db,
    );
    let canais = usize::from(audio.canais.max(1));
    let mut amostras = Vec::with_capacity(audio.amostras.len());
    if canais == 1 {
        amostras = filtro.filtrar(&audio.amostras);
    } else {
        // Intercalado L,R,L,R…: filtra cada canal com o mesmo filtro.
        let mut por_canal: Vec<Vec<f32>> = vec![Vec::new(); canais];
        for (i, &x) in audio.amostras.iter().enumerate() {
            por_canal[i % canais].push(x);
        }
        let filtrados: Vec<Vec<f32>> = por_canal.iter().map(|c| filtro.filtrar(c)).collect();
        for q in 0..filtrados[0].len() {
            for canal in &filtrados {
                amostras.push(canal[q]);
            }
        }
    }
    let pico = amostras.iter().fold(0.0f32, |m, v| m.max(v.abs()));
    if pico > 1.0 {
        let escala = 0.98 / pico;
        for v in &mut amostras {
            *v *= escala;
        }
    }
    Audio {
        metadados: audio.metadados.clone(),
        taxa: audio.taxa,
        canais: audio.canais,
        amostras,
    }
}

/// Aplica a presença e **grava** `saida` a partir de `entrada`.
///
/// É o caminho que o app usa: o arquivo do stem fica **cru**, e o realce vai
/// para um arquivo ao lado (`<stem>_presenca.wav`), que o player abre no lugar
/// do cru quando o toggle está ligado.
///
/// # Errors
///
/// Erro de decodificação (formato não suportado) ou de escrita no disco.
pub fn aplicar_em_arquivo(entrada: &Path, saida: &Path, ganho_db: f32) -> Result<(), String> {
    let (mono, estereo) = crate::decode::abrir_estereo(entrada)?;
    let processado = match estereo {
        Some(intercalado) => {
            let audio = Audio {
                metadados: mono.metadados.clone(),
                taxa: mono.taxa,
                canais: 2,
                amostras: intercalado,
            };
            aplicar(&audio, ganho_db)
        }
        // Sem o segundo canal, `mono.amostras` é **mono por definição**, mas
        // `mono.canais` carrega o número do arquivo (5.1 entra como 6). Filtrar
        // com esse número intercalaria um vetor mono e escreveria o arquivo
        // errado — então o canal é fixado em 1 aqui.
        None => {
            let so_mono = Audio { canais: 1, ..mono };
            aplicar(&so_mono, ganho_db)
        }
    };
    crate::wav::escrever(&processado, saida)
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::collections::HashMap;

    const TAXA: f32 = 44_100.0;

    fn senoide(hz: f32, dur: f32) -> Audio {
        let n = (TAXA * dur) as usize;
        Audio {
            metadados: HashMap::new(),
            taxa: TAXA as u32,
            canais: 1,
            amostras: (0..n)
                .map(|i| 0.2 * (2.0 * std::f32::consts::PI * hz * i as f32 / TAXA).sin())
                .collect(),
        }
    }

    fn rms(x: &[f32]) -> f32 {
        // Ignora os primeiros 50 ms: o transiente do filtro não é resposta.
        let pular = (TAXA * 0.05) as usize;
        let corpo = &x[pular.min(x.len())..];
        (corpo.iter().map(|v| v * v).sum::<f32>() / corpo.len().max(1) as f32).sqrt()
    }

    fn ganho_em_db(hz: f32, db: f32) -> f32 {
        let antes = senoide(hz, 0.5);
        let depois = aplicar(&antes, db);
        20.0 * (rms(&depois.amostras) / rms(&antes.amostras)).log10()
    }

    #[test]
    fn ganho_no_centro_e_o_pedido() {
        let medido = ganho_em_db(PRESENCA_CENTRO_HZ, 6.0);
        assert!(
            (medido - 6.0).abs() < 0.5,
            "+6 dB no centro, medido {medido:.2} dB"
        );
    }

    #[test]
    fn a_banda_sobe_e_o_grave_nao() {
        let grave = ganho_em_db(200.0, 6.0);
        assert!(
            grave.abs() < 0.5,
            "200 Hz devia ficar intacto: {grave:.2} dB"
        );
        for hz in [1_200.0, 5_000.0] {
            let borda = ganho_em_db(hz, 6.0);
            assert!(
                (2.0..5.5).contains(&borda),
                "{hz} Hz devia subir entre +2 e +5,5 dB: {borda:.2} dB"
            );
        }
    }

    #[test]
    fn ganho_zero_nao_altera_amostra() {
        let antes = senoide(1_000.0, 0.2);
        let depois = aplicar(&antes, 0.0);
        assert_eq!(antes.amostras, depois.amostras);
    }

    #[test]
    fn estereo_continua_estereo_e_com_canais_diferentes() {
        let n = 4_410;
        let mut intercalado = Vec::with_capacity(n * 2);
        for i in 0..n {
            let t = i as f32 / TAXA;
            intercalado.push(0.3 * (2.0 * std::f32::consts::PI * 3_000.0 * t).sin());
            intercalado.push(0.3 * (2.0 * std::f32::consts::PI * 300.0 * t).sin());
        }
        let audio = Audio {
            metadados: HashMap::new(),
            taxa: TAXA as u32,
            canais: 2,
            amostras: intercalado,
        };
        let depois = aplicar(&audio, 6.0);
        assert_eq!(depois.canais, 2);
        assert_eq!(depois.amostras.len(), audio.amostras.len());
        // O canal esquerdo (3 kHz, dentro da banda) sobe; o direito (300 Hz,
        // fora) fica no lugar — se os canais tivessem sido somados, os dois
        // teriam o mesmo ganho.
        let esq: Vec<f32> = depois.amostras.iter().step_by(2).copied().collect();
        let dir: Vec<f32> = depois.amostras.iter().skip(1).step_by(2).copied().collect();
        let rms_esq_antes = 0.3 / std::f32::consts::SQRT_2;
        assert!(rms(&esq) > rms_esq_antes * 1.3, "esquerdo devia subir");
        assert!(
            (rms(&dir) - rms_esq_antes).abs() < rms_esq_antes * 0.15,
            "direito devia ficar perto do original"
        );
    }

    #[test]
    fn pico_acima_de_um_e_limitado_sem_mudar_a_curva() {
        let alto = Audio {
            metadados: HashMap::new(),
            taxa: TAXA as u32,
            canais: 1,
            amostras: (0..(TAXA * 0.3) as usize)
                .map(|i| {
                    0.99 * (2.0 * std::f32::consts::PI * PRESENCA_CENTRO_HZ * i as f32 / TAXA).sin()
                })
                .collect(),
        };
        let depois = aplicar(&alto, 6.0);
        let pico = depois.amostras.iter().fold(0.0f32, |m, v| m.max(v.abs()));
        assert!(pico <= 1.0, "pico ficou em {pico}");
    }
}
