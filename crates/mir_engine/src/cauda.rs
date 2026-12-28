//! Detecção da **cauda do download**: vinheta do canal + prévia de OUTRA música.
//!
//! Medido em 2026-11-29 no repertório real: os arquivos baixados por `yt-dlp`
//! podem trazer, **depois** do fim da música, a vinheta do canal e uma **prévia
//! de outra música**. Caso medido (`Ao Que É Digno`, 289,7 s = 4m49,7s):
//!
//! | trecho | tempo | o que é |
//! |---|---|---|
//! | música | 0–240 s | fade de saída |
//! | vão | **241,5–242,0 s** | **silêncio digital (-240 dBFS)** |
//! | vinheta | 242–248 s | tema do canal (violino e cordas) |
//! | prévia | 248,5–289,7 s | **outra música**, cortada |
//!
//! Sem isto, o relatório analisa a cauda **como música** e as últimas seções, a
//! estrutura e a **tonalidade** passam a mentir. São **263 arquivos** no
//! repertório, então o default é **cortar** — e o medley é o caso a proteger.
//!
//! ## Por que um nível curto próprio, e não a curva de `dynamics`
//!
//! A curva de `dynamics` tem **janela de 3 s** (R128): um vão de 0,5 s dentro
//! dela **não aparece** — medido no caso acima. O vão precisa de nível curto
//! (blocos de 50 ms), que é DSP trivial e não abre dependência.
//!
//! ## Medley × cauda (a distinção que o dono exigiu)
//!
//! O dono: *"O perigo é confundir com medley, mas aí saberemos pois haverá
//! **canções completas e complementares**; diferente do caso das caudas."*
//! Por isso o corte **não** é decidido só pelo vão: mede-se também a **duração
//! da cauda** — abaixo de `CAUDA_CURTA_S` não cabe música completa (é vinheta
//! e prévia), e acima disso o motor **marca `suspeita_medley` e NÃO corta**.

use serde::Serialize;

use crate::spectrum::Spectrogram;
use crate::wav::Audio;

/// Nível (dBFS) abaixo do qual o bloco é silêncio. O vão medido deu -49,9 dBFS
/// e o silêncio digital -240; a música fica acima de -25.
const PISO_DBFS: f64 = -50.0;
/// Duração mínima do vão. Abaixo disso é respiração da música, não corte.
const VAO_MINIMO_S: f64 = 0.30;
/// Tem de haver música DEPOIS do vão (senão é o fade final da própria música).
const DEPOIS_MINIMO_S: f64 = 3.0;
/// O vão só conta na segunda metade do arquivo.
const FRACAO_MINIMA: f64 = 0.5;
/// Bloco do nível curto, em segundos.
const BLOCO_S: f64 = 0.05;
/// Mudança mínima do croma (0 a 1) entre antes e depois do vão. **Absoluta**:
/// pega o caso de conteúdo muito diferente. Medido: a cauda real deu 0,198.
const DISTANCIA_MINIMA: f32 = 0.25;
/// Fator sobre a variação PRÓPRIA da música (medido: 0,078–0,149 entre músicas
/// sem cauda; a cauda do caso real deu 0,198 contra um máximo próprio de 0,095).
const FATOR_VARIACAO: f32 = 1.4;
/// Piso da regra relativa. **Medido:** a variação MEDIANA das músicas sem cauda
/// ficou em 0,045–0,083 ⇒ 0,10 fica acima do que qualquer música varia
/// tipicamente e abaixo dos 0,198 da cauda real. Sem ele, material uniforme
/// (sintético: própria 0,001) cortava com 0,006 de diferença.
const PISO_RELATIVO: f32 = 0.10;
/// Acima disto a cauda tem tamanho de música completa ⇒ **medley**, não cauda.
const CAUDA_CURTA_S: f64 = 75.0;
/// Abaixo disto o trecho depois do vão pode ser um respiro antes do fim: só é
/// vinheta, e sai, se o croma mudar muito ([`DISTANCIA_MINIMA`]). A vinheta
/// curta escrita na cifra e na partitura estraga o final (medido: 6,7 s,
/// distância 0,416).
const CAUDA_MINIMA_S: f64 = 15.0;
/// Arquivos curtos não têm cauda de download: abaixo disto nem se procura.
/// Medido: a fixture dourada de 22 s — o corte apagava a última linha da cifra.
const DURACAO_MINIMA_S: f64 = 90.0;
/// Janela do croma comparado antes e depois do vão.
const JANELA_CROMA_S: f32 = 20.0;

/// Veredito sobre a cauda.
#[derive(Debug, Clone, Serialize)]
pub struct Cauda {
    /// Onde a cauda começa (fim do vão), em segundos. `None` = não há cauda.
    pub inicio_s: Option<f64>,
    /// Duração da cauda, em segundos (0 quando não há).
    pub duracao_s: f64,
    /// Distância de croma entre antes e depois do vão (0 a 1).
    pub distancia_croma: f32,
    /// Vão medido, em segundos (0 quando não há).
    pub vao_s: f64,
    /// A análise **cortou** a cauda (vinheta + prévia curtas).
    pub cortada: bool,
    /// O trecho depois do vão tem tamanho de música completa: **medley**, e o
    /// motor **não** corta — marca para conferência humana.
    pub suspeita_medley: bool,
    /// Evidências medidas, em texto, para o relatório e a conferência.
    pub evidencias: Vec<String>,
}

impl Cauda {
    /// Onde a música acaba quando a cauda foi cortada: no começo do vão.
    #[must_use]
    pub fn fim_da_musica(&self) -> Option<f64> {
        self.inicio_s
            .filter(|_| self.cortada)
            .map(|inicio| inicio - self.vao_s)
    }

    /// Sem cauda nenhuma.
    #[must_use]
    pub fn nenhuma() -> Self {
        Self {
            inicio_s: None,
            duracao_s: 0.0,
            distancia_croma: 0.0,
            vao_s: 0.0,
            cortada: false,
            suspeita_medley: false,
            evidencias: vec!["sem vão com retorno a nível cheio depois da metade".into()],
        }
    }
}

/// Nível curto (dBFS) por bloco de [`BLOCO_S`], com o instante do bloco.
fn nivel_curto(amostras: &[f32], taxa: u32) -> Vec<(f64, f64)> {
    let por_bloco = ((BLOCO_S * f64::from(taxa)).round() as usize).max(1);
    let mut saida = Vec::with_capacity(amostras.len() / por_bloco + 1);
    let mut inicio = 0usize;
    while inicio < amostras.len() {
        let fim = (inicio + por_bloco).min(amostras.len());
        let soma: f64 = amostras[inicio..fim]
            .iter()
            .map(|x| f64::from(*x) * f64::from(*x))
            .sum();
        let rms = (soma / (fim - inicio).max(1) as f64).sqrt();
        saida.push((
            inicio as f64 / f64::from(taxa),
            20.0 * rms.max(1e-12).log10(),
        ));
        inicio = fim;
    }
    saida
}

/// Distância normalizada entre dois histogramas de classe de altura (0 a 1).
fn distancia_croma(a: &[f32; 12], b: &[f32; 12]) -> f32 {
    let (sa, sb): (f32, f32) = (a.iter().sum(), b.iter().sum());
    if sa <= 1e-9 || sb <= 1e-9 {
        return 0.0;
    }
    let l1: f32 = a
        .iter()
        .zip(b.iter())
        .map(|(x, y)| (x / sa - y / sb).abs())
        .sum();
    l1 / 2.0
}

/// O quanto ESTA música varia sozinha: a maior distância de croma entre janelas
/// consecutivas dentro dela.
///
/// **Medido em 2026-11-29:** o limiar **não pode** ser um número escolhido. No
/// caso real (`Ao Que É Digno`) a distância através do vão deu **0,198**, abaixo
/// dos 0,25 que eu tinha arbitrado — e a cauda não era cortada. O limiar tem de
/// sair da própria música: o que a cauda faz é **variar mais do que a música
/// varia**.
fn variacao_propria(chroma: &crate::spectrum::Chroma, fim_s: f32) -> f32 {
    let janela = JANELA_CROMA_S;
    let passo = janela / 2.0;
    let mut janelas = Vec::new();
    let mut t = 0.0f32;
    while t + janela <= fim_s {
        janelas.push(chroma.media(t, t + janela));
        t += passo;
    }
    janelas
        .windows(2)
        .map(|par| distancia_croma(&par[0], &par[1]))
        .fold(0.0f32, f32::max)
}

/// Detecta a cauda. Não corta nada: só mede e decide (o corte é do chamador).
#[must_use]
pub fn detectar(audio: &Audio, spectro: &Spectrogram) -> Cauda {
    let dur = f64::from(audio.duracao());
    if dur <= 0.0 {
        return Cauda::nenhuma();
    }
    if dur < DURACAO_MINIMA_S {
        return Cauda {
            evidencias: vec![format!(
                "arquivo de {dur:.0} s: abaixo de {DURACAO_MINIMA_S:.0} s não se procura cauda"
            )],
            ..Cauda::nenhuma()
        };
    }
    let nivel = nivel_curto(&audio.amostras, audio.taxa);
    if nivel.is_empty() {
        return Cauda::nenhuma();
    }
    // Último vão: corrida maximal de blocos no piso, na segunda metade, com
    // música cheia depois.
    let mut achado: Option<(f64, f64)> = None;
    let mut atual: Option<f64> = None;
    for &(t, db) in &nivel {
        if db <= PISO_DBFS {
            atual.get_or_insert(t);
        } else if let Some(ini) = atual.take() {
            let fim = t;
            let cabe = ini >= FRACAO_MINIMA * dur
                && (fim - ini) >= VAO_MINIMO_S
                && (dur - fim) >= DEPOIS_MINIMO_S;
            if cabe {
                achado = Some((ini, fim));
            }
        }
    }
    let Some((vao_ini, vao_fim)) = achado else {
        return Cauda::nenhuma();
    };
    // Retorno a nível cheio depois do vão.
    let cheio = nivel
        .iter()
        .any(|&(t, db)| t >= vao_fim && t <= vao_fim + DEPOIS_MINIMO_S && db >= -25.0);
    if !cheio {
        return Cauda::nenhuma();
    }
    // Mudança de conteúdo (croma) entre antes e depois do vão.
    let chroma = spectro.chroma(audio.taxa);
    let antes = chroma.media(
        (vao_ini - f64::from(JANELA_CROMA_S)).max(0.0) as f32,
        vao_ini as f32,
    );
    let depois = chroma.media(vao_fim as f32, (vao_fim + f64::from(JANELA_CROMA_S)) as f32);
    let distancia = distancia_croma(&antes, &depois);
    let propria = variacao_propria(&chroma, vao_ini as f32);
    let duracao_cauda = dur - vao_fim;
    // DUAS alternativas medidas: variar mais do que a própria música varia (com
    // piso, senão material uniforme corta com diferença de 0,006), ou variar
    // muito em absoluto.
    let limiar = (FATOR_VARIACAO * propria).max(PISO_RELATIVO);
    let muda = distancia > limiar || distancia >= DISTANCIA_MINIMA;
    let vinheta_curta = duracao_cauda < CAUDA_MINIMA_S && distancia >= DISTANCIA_MINIMA;
    let corta = vinheta_curta || (muda && (CAUDA_MINIMA_S..CAUDA_CURTA_S).contains(&duracao_cauda));
    let medley = muda && duracao_cauda >= CAUDA_CURTA_S;
    let mut evidencias = vec![
        format!(
            "vão em {vao_ini:.1}–{vao_fim:.1} s ({:.2} s)",
            vao_fim - vao_ini
        ),
        format!(
            "croma antes×depois = {distancia:.3} · limiar {limiar:.3} (música varia até {propria:.3})"
        ),
        format!("cauda de {duracao_cauda:.1} s"),
    ];
    if !muda {
        evidencias.push("conteúdo NÃO mudou depois do vão: é pausa da própria música".into());
    } else if corta {
        evidencias.push("cauda curta (< 75 s) ⇒ vinheta de canal e/ou prévia: CORTAR".into());
    } else if duracao_cauda < CAUDA_MINIMA_S {
        evidencias.push(format!(
            "depois do vão há menos de {CAUDA_MINIMA_S:.0} s e a harmonia muda pouco: fica"
        ));
    } else {
        evidencias.push(
            "cauda longa (≥ 75 s) ⇒ pode ser MEDLEY: marcar e NÃO cortar (conferência humana)"
                .into(),
        );
    }
    Cauda {
        inicio_s: Some(vao_fim),
        duracao_s: duracao_cauda,
        distancia_croma: distancia,
        vao_s: vao_fim - vao_ini,
        cortada: corta,
        suspeita_medley: medley,
        evidencias,
    }
}

/// Áudio cortado em `fim_s` — o que a análise deve ver quando há cauda.
#[must_use]
pub fn cortar(audio: &Audio, fim_s: f64) -> Audio {
    let n = ((fim_s.max(0.0) * f64::from(audio.taxa)).round() as usize).min(audio.amostras.len());
    let mut novo = audio.clone();
    novo.amostras.truncate(n);
    novo
}

#[cfg(test)]
mod tests {
    use super::*;

    const TAXA: u32 = 8000;

    /// Música sintética: tom com harmônicos numa classe de altura, a nível cheio.
    fn musica(segundos: f32, fundamental: f32) -> Vec<f32> {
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
                0.2 * s
            })
            .collect()
    }

    fn silencio(segundos: f32) -> Vec<f32> {
        vec![0.0; (segundos * TAXA as f32) as usize]
    }

    fn audio(partes: Vec<Vec<f32>>) -> Audio {
        let mut amostras = Vec::new();
        for parte in partes {
            amostras.extend(parte);
        }
        Audio {
            taxa: TAXA,
            canais: 1,
            amostras,
            metadados: std::collections::HashMap::new(),
        }
    }

    fn detecta(a: &Audio) -> Cauda {
        let spectro = Spectrogram::new(a, 2048, 512);
        detectar(a, &spectro)
    }

    /// CONTROLE NEGATIVO: música contínua não tem cauda.
    #[test]
    fn sem_cauda_nao_detecta() {
        let a = audio(vec![musica(120.0, 110.0)]);
        let c = detecta(&a);
        assert!(c.inicio_s.is_none(), "não deveria achar cauda: {c:?}");
        assert!(!c.cortada);
        assert!(!c.suspeita_medley);
    }

    /// CONTROLE NEGATIVO: o fade de entrada no começo (falso positivo medido no
    /// material real, `Alto Preço`) **não** pode virar cauda.
    #[test]
    fn silencio_no_inicio_nao_e_cauda() {
        let a = audio(vec![silencio(0.5), musica(120.0, 110.0)]);
        let c = detecta(&a);
        assert!(c.inicio_s.is_none(), "fade inicial virou cauda: {c:?}");
    }

    /// CONTROLE POSITIVO: vão + trecho curto de OUTRA música ⇒ cauda, CORTAR.
    #[test]
    fn cauda_curta_detecta_e_corta() {
        let a = audio(vec![
            musica(100.0, 110.0), // Lá (música longa: a cauda é fenômeno de música longa)
            silencio(0.5),        // vão digital
            musica(20.0, 155.56), // Ré#: outra música (croma diferente)
        ]);
        let c = detecta(&a);
        let inicio = c.inicio_s.expect("deveria achar a cauda");
        assert!((inicio - 100.5).abs() < 0.3, "início em {inicio}");
        assert!(c.cortada, "cauda curta deveria ser cortada: {c:?}");
        assert!(!c.suspeita_medley);
        assert!(c.distancia_croma >= 0.25, "croma {:.3}", c.distancia_croma);
    }

    /// O MEDLEY que o dono alertou: vão + trecho LONGO ⇒ marca e NÃO corta.
    /// O vão fica na segunda metade (canção 1 de 100 s, canção 2 de 90 s).
    #[test]
    fn cauda_longa_e_marcada_como_medley_e_nao_cortada() {
        let a = audio(vec![
            musica(100.0, 110.0),
            silencio(0.5),
            musica(90.0, 155.56), // música completa (≥ 75 s)
        ]);
        let c = detecta(&a);
        assert!(c.inicio_s.is_some(), "deveria achar o vão: {c:?}");
        assert!(c.suspeita_medley, "deveria marcar medley: {c:?}");
        assert!(!c.cortada, "medley NÃO se corta: {c:?}");
    }

    /// Vão dentro da música, com o MESMO conteúdo depois ⇒ é pausa, não cauda.
    #[test]
    fn pausa_musical_nao_e_cauda() {
        let a = audio(vec![
            musica(100.0, 110.0),
            silencio(0.5),
            musica(30.0, 110.0), // a mesma música continua
        ]);
        let c = detecta(&a);
        assert!(c.inicio_s.is_some(), "o vão existe: {c:?}");
        assert!(!c.cortada, "sem mudança de conteúdo não se corta: {c:?}");
        assert!(c.evidencias.iter().any(|e| e.contains("NÃO mudou")));
    }

    /// A vinheta de poucos segundos também sai: ela entraria na cifra e na
    /// partitura como se fosse o fim da música.
    #[test]
    fn vinheta_de_poucos_segundos_tambem_e_cortada() {
        let a = audio(vec![
            musica(100.0, 110.0),
            silencio(0.6),
            musica(7.0, 155.56),
        ]);
        let c = detecta(&a);
        assert!(c.cortada, "{c:?}");
        let fim = c.fim_da_musica().expect("há fim");
        assert!((fim - 100.0).abs() < 0.3, "fim em {fim}");
    }

    /// O último acorde depois de uma parada, no mesmo tom, é a música.
    #[test]
    fn final_depois_de_uma_parada_fica() {
        let a = audio(vec![
            musica(100.0, 110.0),
            silencio(0.6),
            musica(7.0, 110.0),
        ]);
        let c = detecta(&a);
        assert!(!c.cortada, "{c:?}");
        assert_eq!(c.fim_da_musica(), None);
    }

    /// O corte de verdade: o áudio devolvido termina onde a cauda começa.
    #[test]
    fn cortar_trunca_no_inicio_da_cauda() {
        let a = audio(vec![
            musica(100.0, 110.0),
            silencio(0.5),
            musica(20.0, 155.56),
        ]);
        let c = detecta(&a);
        let cortado = cortar(&a, c.inicio_s.unwrap());
        assert!(
            (cortado.duracao() - 100.5).abs() < 0.3,
            "{:.2}",
            cortado.duracao()
        );
        assert!(cortado.amostras.len() < a.amostras.len());
    }
}
