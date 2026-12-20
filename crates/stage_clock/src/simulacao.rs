//! Um simulador de rede e de relógios, determinístico, para responder no papel o que a rede
//! física vai confirmar: quanto erro sobra com este jitter, esta assimetria, esta deriva e este
//! intervalo entre sondas.
//!
//! O relógio do **cliente** é o tempo verdadeiro. O do **mestre** é
//! `t + deslocamento + deriva · t`. O atraso de cada perna é a base mais uma cauda exponencial
//! (o formato de uma fila): muitas trocas rápidas e algumas lentas, como no Wi-Fi.

use crate::{Amostra, Estimador};

/// Gerador xorshift64*: pequeno, sem dependência e reprodutível pela semente.
#[derive(Debug, Clone)]
pub struct Aleatorio(u64);

impl Aleatorio {
    pub fn novo(semente: u64) -> Self {
        Aleatorio(semente.max(1))
    }

    fn proximo(&mut self) -> u64 {
        let mut x = self.0;
        x ^= x >> 12;
        x ^= x << 25;
        x ^= x >> 27;
        self.0 = x;
        x.wrapping_mul(0x2545_F491_4F6C_DD1D)
    }

    /// Uniforme em (0, 1].
    pub fn uniforme(&mut self) -> f64 {
        ((self.proximo() >> 11) as f64 + 1.0) / (1u64 << 53) as f64
    }

    /// Exponencial de média `media`.
    pub fn exponencial(&mut self, media: f64) -> f64 {
        -media * self.uniforme().ln()
    }
}

/// O mundo simulado.
#[derive(Debug, Clone)]
pub struct Cenario {
    /// Deslocamento verdadeiro do mestre no instante zero (µs).
    pub deslocamento_us: i64,
    /// Deriva verdadeira do mestre em ppm (positiva: anda mais depressa que o cliente).
    pub deriva_ppm: f64,
    /// Atraso mínimo da ida (cliente → mestre), µs.
    pub ida_us: f64,
    /// Atraso mínimo da volta (mestre → cliente), µs. Diferente da ida = assimetria.
    pub volta_us: f64,
    /// Média da cauda exponencial somada a cada perna, µs (o jitter).
    pub jitter_us: f64,
    /// Chance de uma troca pegar um pico de fila, e o tamanho dele (µs). Só na ida.
    pub chance_de_pico: f64,
    pub pico_us: f64,
    /// Tempo que o mestre leva entre receber e responder, µs.
    pub processamento_us: i64,
    pub semente: u64,
}

impl Cenario {
    /// Uma rede local sossegada: 1 ms de ida e volta, jitter de 0,3 ms.
    pub fn lan() -> Self {
        Cenario {
            deslocamento_us: 1_234_567,
            deriva_ppm: 25.0,
            ida_us: 500.0,
            volta_us: 500.0,
            jitter_us: 300.0,
            chance_de_pico: 0.0,
            pico_us: 0.0,
            processamento_us: 30,
            semente: 1,
        }
    }

    /// O deslocamento verdadeiro no instante `t` do relógio do cliente.
    pub fn deslocamento_verdadeiro_us(&self, t: i64) -> f64 {
        self.deslocamento_us as f64 + self.deriva_ppm * 1e-6 * t as f64
    }

    fn mestre(&self, t_verdadeiro: f64) -> i64 {
        (t_verdadeiro + self.deslocamento_verdadeiro_us(t_verdadeiro as i64)).round() as i64
    }

    /// Uma troca iniciada no instante `t1` do cliente.
    pub fn trocar(&self, t1: i64, rng: &mut Aleatorio) -> Amostra {
        let mut ida = self.ida_us + rng.exponencial(self.jitter_us);
        if self.chance_de_pico > 0.0 && rng.uniforme() < self.chance_de_pico {
            ida += self.pico_us;
        }
        let volta = self.volta_us + rng.exponencial(self.jitter_us);
        let chega = t1 as f64 + ida;
        let t2 = self.mestre(chega);
        let t3 = self.mestre(chega + self.processamento_us as f64);
        let t4 = (chega + self.processamento_us as f64 + volta).round() as i64;
        Amostra { t1, t2, t3, t4 }
    }
}

/// Estatística do erro de conversão (µs, em módulo).
#[derive(Debug, Clone, Copy, PartialEq)]
pub struct Erro {
    pub p50_us: f64,
    pub p99_us: f64,
    pub max_us: f64,
}

fn percentil(v: &mut [f64], p: f64) -> f64 {
    v.sort_by(|a, b| a.total_cmp(b));
    let i = ((v.len() as f64 - 1.0) * p).round() as usize;
    v[i]
}

fn resumir(mut erros: Vec<f64>) -> Erro {
    let max_us = erros.iter().cloned().fold(0.0, f64::max);
    Erro {
        p50_us: percentil(&mut erros, 0.50),
        p99_us: percentil(&mut erros, 0.99),
        max_us,
    }
}

/// **Em regime:** sonda a cada `intervalo_s` por `duracao_s`; antes de cada nova amostra, mede
/// quanto a estimativa vigente erraria ao converter o instante atual para o relógio do mestre.
/// As primeiras `aquecimento_s` ficam de fora.
pub fn erro_em_regime(
    cenario: &Cenario,
    estimador: &mut Estimador,
    duracao_s: u32,
    intervalo_s: u32,
    aquecimento_s: u32,
) -> Erro {
    let mut rng = Aleatorio::novo(cenario.semente);
    let mut erros = Vec::new();
    let mut t = 0i64;
    while t < duracao_s as i64 * 1_000_000 {
        if t >= aquecimento_s as i64 * 1_000_000
            && let Some(e) = estimador.estimar()
        {
            let verdade = t as f64 + cenario.deslocamento_verdadeiro_us(t);
            erros.push((e.para_mestre_us(t) - verdade).abs());
        }
        estimador.adicionar(cenario.trocar(t, &mut rng));
        t += intervalo_s as i64 * 1_000_000;
    }
    resumir(erros)
}

/// **Em silêncio:** calibra por `calibracao_s` (sonda a cada `intervalo_s`), para de sondar e
/// mede o erro da última estimativa ao longo de `silencio_s` — é a pergunta da meta do dono
/// ("< 0,5 ms em 30 min"): quanto o relógio sozinho deriva até a próxima sincronização.
pub fn erro_em_silencio(
    cenario: &Cenario,
    estimador: &mut Estimador,
    calibracao_s: u32,
    intervalo_s: u32,
    silencio_s: u32,
) -> Erro {
    let mut rng = Aleatorio::novo(cenario.semente);
    let mut t = 0i64;
    while t < calibracao_s as i64 * 1_000_000 {
        estimador.adicionar(cenario.trocar(t, &mut rng));
        t += intervalo_s as i64 * 1_000_000;
    }
    let e = estimador.estimar().expect("calibração sem amostras");
    let inicio = t;
    let mut erros = Vec::new();
    let mut k = 0i64;
    while k <= silencio_s as i64 {
        let agora = inicio + k * 1_000_000;
        let verdade = agora as f64 + cenario.deslocamento_verdadeiro_us(agora);
        erros.push((e.para_mestre_us(agora) - verdade).abs());
        k += 1;
    }
    resumir(erros)
}
