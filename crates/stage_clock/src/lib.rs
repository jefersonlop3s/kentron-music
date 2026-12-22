//! Sincronia de tempo da banda (spike S2, E-006 F3.1).
//!
//! Núcleo **puro** (sem rede e sem relógio de sistema): quem chama traz os quatro carimbos de
//! cada troca de mensagens, e o estimador devolve o deslocamento entre os relógios, a deriva e
//! o **limite de erro** honesto daquela estimativa.
//!
//! ```text
//!   cliente        mestre
//!   t1 ──────────▶ t2        t1, t4: relógio do cliente
//!   t4 ◀────────── t3        t2, t3: relógio do mestre
//! ```
//!
//! - deslocamento θ = ((t2 − t1) + (t3 − t4)) / 2 — soma ao relógio do cliente para dar o do
//!   mestre;
//! - atraso δ = (t4 − t1) − (t3 − t2) — o tempo que a troca passou **na rede**.
//!
//! O que a matemática garante, e o que **não** garante, vale a pena dizer antes do código:
//! o erro de θ nunca passa de δ / 2, mas **uma assimetria do caminho de ida e volta é
//! invisível** a qualquer medição feita por um só lado (ida 3 ms e volta 1 ms parecem 2 e 2).
//! Por isso a estimativa carrega `incerteza_us = δ_mín / 2` como teto, e não como "erro típico".
//!
//! Unidade: microssegundos inteiros (`i64`), o que cobre a meta do dono (< 0,5 ms em 30 min)
//! com folga de duas ordens de grandeza.

pub mod analise;
pub mod simulacao;
pub mod sonda;

use std::collections::VecDeque;
use std::fmt;

/// Por que uma troca não vira amostra.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Erro {
    /// `t4 < t1`: o relógio do cliente andou para trás durante a troca.
    ClienteVoltou,
    /// `t3 < t2`: o relógio do mestre andou para trás durante a troca.
    MestreVoltou,
    /// O mestre "demorou" mais do que a troca inteira durou (`δ < 0`): carimbos incoerentes.
    AtrasoNegativo,
}

impl fmt::Display for Erro {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        f.write_str(match self {
            Erro::ClienteVoltou => "o relógio do cliente andou para trás na troca",
            Erro::MestreVoltou => "o relógio do mestre andou para trás na troca",
            Erro::AtrasoNegativo => "o atraso da troca saiu negativo (carimbos incoerentes)",
        })
    }
}

impl std::error::Error for Erro {}

/// Uma troca completa de quatro carimbos, em microssegundos.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct Amostra {
    /// Cliente: instante do envio.
    pub t1: i64,
    /// Mestre: instante da chegada.
    pub t2: i64,
    /// Mestre: instante da resposta.
    pub t3: i64,
    /// Cliente: instante em que a resposta chegou.
    pub t4: i64,
}

impl Amostra {
    /// Valida a coerência dos quatro carimbos.
    pub fn nova(t1: i64, t2: i64, t3: i64, t4: i64) -> Result<Self, Erro> {
        if t4 < t1 {
            return Err(Erro::ClienteVoltou);
        }
        if t3 < t2 {
            return Err(Erro::MestreVoltou);
        }
        let a = Amostra { t1, t2, t3, t4 };
        if a.atraso_us() < 0 {
            return Err(Erro::AtrasoNegativo);
        }
        Ok(a)
    }

    /// O atraso de rede da troca (ida + volta), sem o tempo que o mestre levou para responder.
    pub fn atraso_us(&self) -> i64 {
        (self.t4 - self.t1) - (self.t3 - self.t2)
    }

    /// O deslocamento medido: quanto somar ao relógio do cliente para obter o do mestre.
    /// Arredonda para o inteiro mais próximo de zero na metade (erro < 1 µs).
    pub fn deslocamento_us(&self) -> i64 {
        ((self.t2 - self.t1) + (self.t3 - self.t4)).div_euclid(2)
    }

    /// O instante, no relógio do cliente, a que a medição se refere (o meio da troca).
    pub fn instante_local_us(&self) -> i64 {
        (self.t1 + self.t4).div_euclid(2)
    }
}

/// O resultado do estimador.
#[derive(Debug, Clone, Copy, PartialEq)]
pub struct Estimativa {
    /// O deslocamento no instante `referencia_us` (relógio do cliente).
    pub deslocamento_us: f64,
    /// A deriva do relógio do cliente em relação ao mestre, em partes por milhão. Positiva:
    /// o mestre anda mais depressa. Zero quando a janela é curta demais para medir.
    pub deriva_ppm: f64,
    /// O instante (relógio do cliente) a que `deslocamento_us` se refere.
    pub referencia_us: i64,
    /// O teto do erro **por assimetria de caminho**: metade do menor atraso usado. Não inclui
    /// ruído de medição (ver `residuo_us`).
    pub incerteza_us: f64,
    /// A raiz do erro quadrático médio do ajuste sobre as amostras usadas.
    pub residuo_us: f64,
    /// O erro padrão da inclinação, em ppm (0 quando a janela não mediu deriva).
    /// É o ruído da janela: a inclinação só é adotada quando vence este erro
    /// (ver [`Estimador::com_limiar_de_deriva`]).
    pub erro_padrao_deriva_ppm: f64,
    /// `true` quando havia janela para a deriva, mas a inclinação não venceu o
    /// limiar e ficou em zero.
    pub deriva_descartada: bool,
    /// Quantas amostras entraram no ajuste.
    pub usadas: usize,
    /// Quantas havia na janela.
    pub na_janela: usize,
}

impl Estimativa {
    /// Converte um instante do relógio do cliente para o do mestre, compensando a deriva.
    pub fn para_mestre_us(&self, local_us: i64) -> f64 {
        let dt = (local_us - self.referencia_us) as f64;
        local_us as f64 + self.deslocamento_us + self.deriva_ppm * 1e-6 * dt
    }
}

/// A janela mínima (µs) para ajustar deriva: abaixo disso o ruído domina e a inclinação seria
/// pura invenção. 10 s: com jitter de 1 ms a inclinação teria ±100 ppm.
pub const JANELA_MINIMA_DERIVA_US: i64 = 10_000_000;

/// O estimador: guarda as últimas `capacidade` amostras e ajusta, entre as de **menor atraso**,
/// uma reta (deslocamento × tempo). Atraso baixo é a pista de que a fila da rede estava vazia,
/// que é quando ida e volta mais se parecem — o filtro clássico do NTP.
#[derive(Debug, Clone)]
pub struct Estimador {
    capacidade: usize,
    fracao_melhores: f64,
    limiar_de_deriva: Option<f64>,
    janela: VecDeque<Amostra>,
}

impl Estimador {
    /// `capacidade`: quantas amostras recentes guardar (mín. 2).
    /// `fracao_melhores`: que parte delas, as de menor atraso, entra no ajuste (0,05 – 1,0).
    pub fn novo(capacidade: usize, fracao_melhores: f64) -> Self {
        Estimador {
            capacidade: capacidade.max(2),
            fracao_melhores: fracao_melhores.clamp(0.05, 1.0),
            limiar_de_deriva: None,
            janela: VecDeque::new(),
        }
    }

    /// A configuração que a sonda e o simulador usam por padrão: 60 amostras, as 25 % melhores.
    pub fn padrao() -> Self {
        Self::novo(60, 0.25)
    }

    /// Só adota a inclinação (deriva) quando `|inclinação| >= limiar × erro padrão`
    /// da própria janela; senão fica em deriva zero.
    ///
    /// `limiar` é o número de erros padrão (ex.: 2.0 ≈ 95 %). `0.0` desliga o
    /// portão. Sem o portão (padrão), uma janela curta em rede ruidosa inventa
    /// deriva a partir do ruído (medido no CSV do S2 em 2026-12-20/21).
    #[must_use]
    pub fn com_limiar_de_deriva(mut self, limiar: f64) -> Self {
        self.limiar_de_deriva = Some(limiar.max(0.0));
        self
    }

    pub fn adicionar(&mut self, a: Amostra) {
        if self.janela.len() == self.capacidade {
            self.janela.pop_front();
        }
        self.janela.push_back(a);
    }

    pub fn len(&self) -> usize {
        self.janela.len()
    }

    pub fn is_empty(&self) -> bool {
        self.janela.is_empty()
    }

    /// A estimativa atual; `None` com menos de 2 amostras.
    pub fn estimar(&self) -> Option<Estimativa> {
        let n = self.janela.len();
        if n < 2 {
            return None;
        }
        let mut por_atraso: Vec<&Amostra> = self.janela.iter().collect();
        por_atraso.sort_by_key(|a| (a.atraso_us(), a.instante_local_us()));
        let usar = ((n as f64 * self.fracao_melhores).ceil() as usize).clamp(2, n);
        let escolhidas = &por_atraso[..usar];

        let menor_atraso = escolhidas[0].atraso_us();
        let t_min = escolhidas.iter().map(|a| a.instante_local_us()).min()?;
        let t_max = escolhidas.iter().map(|a| a.instante_local_us()).max()?;
        let referencia_us = t_max;

        // Eixo x em microssegundos relativos à referência (≤ 0); y é o deslocamento em µs.
        let pontos: Vec<(f64, f64)> = escolhidas
            .iter()
            .map(|a| {
                (
                    (a.instante_local_us() - referencia_us) as f64,
                    a.deslocamento_us() as f64,
                )
            })
            .collect();
        let m = pontos.len() as f64;
        let media_y = pontos.iter().map(|p| p.1).sum::<f64>() / m;

        let (inclinacao, intercepto, erro_padrao_deriva_ppm, deriva_descartada) =
            if t_max - t_min >= JANELA_MINIMA_DERIVA_US {
                let media_x = pontos.iter().map(|p| p.0).sum::<f64>() / m;
                let sxx: f64 = pontos.iter().map(|p| (p.0 - media_x).powi(2)).sum();
                let sxy: f64 = pontos
                    .iter()
                    .map(|p| (p.0 - media_x) * (p.1 - media_y))
                    .sum();
                let b = if sxx > 0.0 { sxy / sxx } else { 0.0 };
                let intercepto = media_y - b * media_x;
                let sse: f64 = pontos
                    .iter()
                    .map(|p| (p.1 - (intercepto + b * p.0)).powi(2))
                    .sum();
                let erro_padrao = if m > 2.0 && sxx > 0.0 {
                    (sse / (m - 2.0)).sqrt() / sxx.sqrt()
                } else {
                    f64::INFINITY
                };
                let erro_padrao_ppm = erro_padrao * 1e6;
                let descartada = self
                    .limiar_de_deriva
                    .is_some_and(|limiar| b.abs() < limiar * erro_padrao);
                if descartada {
                    (0.0, media_y, erro_padrao_ppm, true)
                } else {
                    (b, intercepto, erro_padrao_ppm, false)
                }
            } else {
                (0.0, media_y, 0.0, false)
            };

        let residuo_us = (pontos
            .iter()
            .map(|p| (p.1 - (intercepto + inclinacao * p.0)).powi(2))
            .sum::<f64>()
            / m)
            .sqrt();

        Some(Estimativa {
            deslocamento_us: intercepto,
            deriva_ppm: inclinacao * 1e6, // µs de deslocamento por µs de tempo → ppm
            referencia_us,
            incerteza_us: menor_atraso as f64 / 2.0,
            residuo_us,
            erro_padrao_deriva_ppm,
            deriva_descartada,
            usadas: usar,
            na_janela: n,
        })
    }
}

#[cfg(test)]
mod testes {
    use super::*;
    use crate::simulacao::{Aleatorio, Cenario, erro_em_regime, erro_em_silencio};

    fn sem_jitter(ida: f64, volta: f64) -> Cenario {
        Cenario {
            ida_us: ida,
            volta_us: volta,
            jitter_us: 0.0,
            ..Cenario::lan()
        }
    }

    #[test]
    fn troca_simetrica_sem_jitter_recupera_o_deslocamento_exato() {
        let c = Cenario {
            deriva_ppm: 0.0,
            ..sem_jitter(500.0, 500.0)
        };
        let a = c.trocar(2_000_000, &mut Aleatorio::novo(7));
        assert_eq!(a.atraso_us(), 1_000);
        assert!((a.deslocamento_us() - c.deslocamento_us).abs() <= 1);
    }

    #[test]
    fn amostra_incoerente_e_recusada_pelo_motivo_certo() {
        assert_eq!(Amostra::nova(100, 0, 0, 50), Err(Erro::ClienteVoltou));
        assert_eq!(Amostra::nova(0, 100, 50, 200), Err(Erro::MestreVoltou));
        // O mestre "demorou" 100 µs numa troca que durou 50: impossível.
        assert_eq!(Amostra::nova(0, 0, 100, 50), Err(Erro::AtrasoNegativo));
        assert!(Amostra::nova(0, 10, 20, 40).is_ok());
    }

    #[test]
    fn o_erro_de_uma_troca_nunca_passa_de_meio_atraso() {
        // A garantia da matemática, sobre milhares de trocas com assimetria e jitter sortidos.
        let mut rng = Aleatorio::novo(99);
        for i in 0..4_000u64 {
            let c = Cenario {
                ida_us: 100.0 + rng.uniforme() * 4_000.0,
                volta_us: 100.0 + rng.uniforme() * 4_000.0,
                jitter_us: rng.uniforme() * 2_000.0,
                semente: i + 1,
                ..Cenario::lan()
            };
            let a = c.trocar(1_000_000 + i as i64 * 5_000_000, &mut rng);
            let verdade = c.deslocamento_verdadeiro_us(a.instante_local_us());
            let erro = (a.deslocamento_us() as f64 - verdade).abs();
            // +2 µs: arredondamento dos carimbos inteiros e a deriva dentro da troca.
            assert!(
                erro <= a.atraso_us() as f64 / 2.0 + 2.0,
                "troca {i}: erro {erro} µs > δ/2 = {}",
                a.atraso_us() as f64 / 2.0
            );
        }
    }

    #[test]
    fn a_assimetria_do_caminho_e_invisivel_e_a_incerteza_a_cobre() {
        // Ida 3 ms, volta 1 ms: o cliente enxerga "2 ms e 2 ms" e erra exatamente 1 ms.
        let c = Cenario {
            deriva_ppm: 0.0,
            ..sem_jitter(3_000.0, 1_000.0)
        };
        let mut rng = Aleatorio::novo(3);
        let mut e = Estimador::padrao();
        for k in 0..20 {
            e.adicionar(c.trocar(k * 1_000_000, &mut rng));
        }
        let est = e.estimar().expect("estimativa");
        let erro = (est.deslocamento_us - c.deslocamento_us as f64).abs();
        assert!(
            (erro - 1_000.0).abs() < 5.0,
            "o viés esperado é (ida−volta)/2, veio {erro}"
        );
        assert!(
            est.incerteza_us >= erro - 1.0,
            "a incerteza tem de cobrir o viés"
        );
    }

    #[test]
    fn a_deriva_de_25_ppm_e_medida_com_janela_longa() {
        let c = Cenario::lan();
        let mut rng = Aleatorio::novo(c.semente);
        let mut e = Estimador::padrao();
        for k in 0..60 {
            e.adicionar(c.trocar(k * 5_000_000, &mut rng)); // 5 min, uma troca a cada 5 s
        }
        let est = e.estimar().expect("estimativa");
        assert!(
            (est.deriva_ppm - 25.0).abs() < 1.0,
            "deriva medida {} ppm, verdadeira 25",
            est.deriva_ppm
        );
    }

    #[test]
    fn janela_curta_nao_inventa_deriva() {
        let c = Cenario::lan();
        let mut rng = Aleatorio::novo(5);
        let mut e = Estimador::padrao();
        for k in 0..5 {
            e.adicionar(c.trocar(k * 1_000_000, &mut rng)); // 4 s de janela < 10 s
        }
        assert_eq!(e.estimar().expect("estimativa").deriva_ppm, 0.0);
    }

    #[test]
    fn com_menos_de_duas_amostras_nao_ha_estimativa() {
        let mut e = Estimador::padrao();
        assert!(e.estimar().is_none());
        e.adicionar(Amostra::nova(0, 10, 20, 40).unwrap());
        assert!(e.estimar().is_none());
    }

    #[test]
    fn o_filtro_de_menor_atraso_vence_o_pico_de_fila() {
        // 10 % das idas pegam +50 ms de fila: média simples é arrastada, o filtro não.
        let c = Cenario {
            chance_de_pico: 0.10,
            pico_us: 50_000.0,
            ..Cenario::lan()
        };
        let com_filtro = erro_em_regime(&c, &mut Estimador::novo(60, 0.25), 1_800, 5, 120);
        let sem_filtro = erro_em_regime(&c, &mut Estimador::novo(60, 1.0), 1_800, 5, 120);
        assert!(com_filtro.p99_us < 500.0, "com filtro: {com_filtro:?}");
        assert!(
            sem_filtro.p99_us > 3.0 * com_filtro.p99_us,
            "o filtro tem de importar: com {com_filtro:?} × sem {sem_filtro:?}"
        );
    }

    #[test]
    fn meta_do_dono_vale_em_lan_sossegada_com_sonda_a_cada_5_s() {
        // < 0,5 ms em 30 min de silêncio, depois de 5 min de calibração (simulado).
        let c = Cenario::lan(); // jitter 0,3 ms
        let e = erro_em_silencio(&c, &mut Estimador::padrao(), 300, 5, 1_800);
        assert!(e.max_us < 500.0, "{e:?}");
    }

    #[test]
    fn meta_do_dono_nao_vale_com_jitter_de_3_ms_sem_ressincronizar() {
        // O achado que o spike existe para dar: em rede ruim, 30 min sem sondar estouram a meta.
        let c = Cenario {
            jitter_us: 3_000.0,
            ..Cenario::lan()
        };
        let e = erro_em_silencio(&c, &mut Estimador::padrao(), 300, 5, 1_800);
        assert!(e.max_us > 500.0, "{e:?}");
    }

    #[test]
    fn a_simulacao_e_reprodutivel_pela_semente() {
        let c = Cenario::lan();
        let a = erro_em_regime(&c, &mut Estimador::padrao(), 600, 5, 60);
        let b = erro_em_regime(&c, &mut Estimador::padrao(), 600, 5, 60);
        assert_eq!(a, b);
    }

    #[test]
    fn a_conversao_para_o_relogio_do_mestre_compensa_a_deriva() {
        let c = Cenario::lan();
        let mut rng = Aleatorio::novo(c.semente);
        let mut e = Estimador::padrao();
        for k in 0..60 {
            e.adicionar(c.trocar(k * 5_000_000, &mut rng));
        }
        let est = e.estimar().expect("estimativa");
        let t = 400_000_000i64; // 100 s depois da última troca
        let verdade = t as f64 + c.deslocamento_verdadeiro_us(t);
        assert!((est.para_mestre_us(t) - verdade).abs() < 300.0);
        // Sem compensar a deriva (25 ppm × 100 s = 2,5 ms) o erro seria dez vezes maior.
        let sem = Estimativa {
            deriva_ppm: 0.0,
            ..est
        };
        assert!((sem.para_mestre_us(t) - verdade).abs() > 1_000.0);
    }

    /// Amostra com atraso constante e deslocamento pedido (µs).
    fn amostra(instante: i64, deslocamento: i64) -> Amostra {
        let t1 = instante;
        let t2 = t1 + 1_000 + deslocamento;
        let t3 = t2 + 100;
        let t4 = t1 + 2_100;
        Amostra::nova(t1, t2, t3, t4).expect("amostra coerente")
    }

    #[test]
    fn o_limiar_de_deriva_descarta_inclinacao_que_nao_vence_o_ruido() {
        // Deslocamento sem tendência real: só ruído alternado.
        let ruido = [0i64, 40, -30, 50, -20, 30, -40, 10];
        let mut sem_portao = Estimador::novo(8, 1.0);
        let mut com_portao = Estimador::novo(8, 1.0).com_limiar_de_deriva(2.0);
        for (k, ruido) in ruido.into_iter().enumerate() {
            let a = amostra(k as i64 * 5_000_000, ruido);
            sem_portao.adicionar(a);
            com_portao.adicionar(a);
        }
        let e_sem = sem_portao.estimar().expect("estimativa");
        let e_com = com_portao.estimar().expect("estimativa");
        assert!(e_sem.deriva_ppm.abs() > 0.0, "sem portão a reta inclina");
        assert_eq!(e_com.deriva_ppm, 0.0, "portão zera a deriva ruidosa");
        assert!(e_com.deriva_descartada);
        assert!(e_com.erro_padrao_deriva_ppm > 0.0);
    }

    #[test]
    fn o_limiar_de_deriva_deixa_passar_a_deriva_real() {
        // 25 ppm: 125 µs a cada 5 s, muito acima do ruído.
        let mut com_portao = Estimador::novo(8, 1.0).com_limiar_de_deriva(2.0);
        for k in 0..8i64 {
            let a = amostra(k * 5_000_000, k * 125);
            com_portao.adicionar(a);
        }
        let e = com_portao.estimar().expect("estimativa");
        assert!(!e.deriva_descartada);
        assert!((e.deriva_ppm - 25.0).abs() < 0.01, "{}", e.deriva_ppm);
    }
}
