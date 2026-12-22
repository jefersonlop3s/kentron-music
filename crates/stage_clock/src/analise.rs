//! A análise do CSV bruto que a sonda grava na rede física: a pergunta da meta do dono
//! ("< 0,5 ms em 30 min") respondida com **dados medidos**, não simulados.
//!
//! Calibra com os primeiros `calibracao_us` e congela a estimativa. Depois, a cada
//! [`PASSO_US`], compara a **previsão** dela com uma **referência independente**: a estimativa
//! (mesmo filtro de menor atraso) de uma janela de ±[`MEIA_JANELA_US`] em volta do ponto.
//! Comparar com cada troca isolada mediria o ruído da troca (a assimetria de uma amostra só vai
//! a ~δ/2, centenas de µs), não o erro da estimativa — foi o primeiro desenho, e reprovou no
//! próprio teste por isso.

use crate::{Amostra, Estimador, Estimativa};

/// De quanto em quanto tempo a previsão é conferida depois da calibração (µs): 1 min.
pub const PASSO_US: i64 = 60_000_000;
/// Meia janela da referência (µs): 150 s para cada lado, 5 min no total — o mesmo tamanho
/// mínimo que a calibração precisa para a deriva ser confiável.
pub const MEIA_JANELA_US: i64 = 150_000_000;

/// O que a análise devolve.
#[derive(Debug, Clone, Copy, PartialEq)]
pub struct Previsao {
    /// A estimativa congelada ao fim da calibração.
    pub estimativa: Estimativa,
    /// Em quantos pontos a previsão foi conferida.
    pub pontos: usize,
    /// O quanto a previsão se afastou da referência (µs, em módulo).
    pub p50_us: f64,
    pub p99_us: f64,
    pub max_us: f64,
    /// Até onde a conferência chegou depois da calibração (µs): o "silêncio" coberto.
    pub cobertura_us: i64,
}

/// Lê o CSV da sonda (`seq,t1,t2,t3,t4,atraso_us,deslocamento_us`); linhas que não são
/// amostras coerentes são puladas e contadas em `.1`.
pub fn ler_csv(texto: &str) -> (Vec<Amostra>, usize) {
    let mut amostras = Vec::new();
    let mut puladas = 0;
    for linha in texto.lines().skip(1).filter(|l| !l.trim().is_empty()) {
        let campos: Vec<&str> = linha.split(',').collect();
        let numeros: Option<Vec<i64>> = campos
            .iter()
            .take(5)
            .map(|c| c.trim().parse::<i64>().ok())
            .collect();
        match numeros.as_deref() {
            Some([_, t1, t2, t3, t4]) if campos.len() >= 5 => {
                match Amostra::nova(*t1, *t2, *t3, *t4) {
                    Ok(a) => amostras.push(a),
                    Err(_) => puladas += 1,
                }
            }
            _ => puladas += 1,
        }
    }
    (amostras, puladas)
}

/// Calibra com os primeiros `calibracao_us` e confere a previsão a cada [`PASSO_US`] contra
/// a referência da janela em volta. `None` se a calibração tem menos de 2 amostras ou nenhum
/// ponto pôde ser conferido (a medição não passa de calibração + meia janela).
pub fn prever_o_silencio(amostras: &[Amostra], calibracao_us: i64) -> Option<Previsao> {
    prever_o_silencio_com(amostras, calibracao_us, None)
}

/// Como [`prever_o_silencio`], mas com o portão de deriva: o calibrador só adota
/// a inclinação quando `|deriva| >= limiar × erro padrão` da janela; senão fica
/// em deriva zero. A referência independente continua sem portão, para o número
/// medir o efeito do portão na **previsão**, não mudar a régua.
pub fn prever_o_silencio_com_limiar(
    amostras: &[Amostra],
    calibracao_us: i64,
    limiar: f64,
) -> Option<Previsao> {
    prever_o_silencio_com(amostras, calibracao_us, Some(limiar))
}

fn prever_o_silencio_com(
    amostras: &[Amostra],
    calibracao_us: i64,
    limiar_de_deriva: Option<f64>,
) -> Option<Previsao> {
    let primeiro = amostras.iter().map(|a| a.instante_local_us()).min()?;
    let ultimo = amostras.iter().map(|a| a.instante_local_us()).max()?;
    let corte = primeiro + calibracao_us;
    let mut calibrador = Estimador::novo(amostras.len().max(2), 0.25);
    if let Some(limiar) = limiar_de_deriva {
        calibrador = calibrador.com_limiar_de_deriva(limiar);
    }
    for a in amostras.iter().filter(|a| a.instante_local_us() <= corte) {
        calibrador.adicionar(*a);
    }
    let estimativa = calibrador.estimar()?;

    let mut erros: Vec<f64> = Vec::new();
    let mut ponto = corte + PASSO_US;
    let mut alcance = 0;
    while ponto + MEIA_JANELA_US <= ultimo {
        let mut referencia = Estimador::novo(amostras.len().max(2), 0.25);
        for a in amostras.iter().filter(|a| {
            let t = a.instante_local_us();
            t >= ponto - MEIA_JANELA_US && t <= ponto + MEIA_JANELA_US
        }) {
            referencia.adicionar(*a);
        }
        if let Some(r) = referencia.estimar() {
            let verdade = r.para_mestre_us(ponto) - ponto as f64;
            let previsto = estimativa.para_mestre_us(ponto) - ponto as f64;
            erros.push((previsto - verdade).abs());
            alcance = ponto - corte;
        }
        ponto += PASSO_US;
    }
    if erros.is_empty() {
        return None;
    }
    erros.sort_by(|a, b| a.total_cmp(b));
    let em = |p: f64| erros[((erros.len() as f64 - 1.0) * p).round() as usize];
    Some(Previsao {
        estimativa,
        pontos: erros.len(),
        p50_us: em(0.50),
        p99_us: em(0.99),
        max_us: *erros.last()?,
        cobertura_us: alcance,
    })
}

#[cfg(test)]
mod testes {
    use super::*;
    use crate::simulacao::{Aleatorio, Cenario};

    fn csv_simulado(c: &Cenario, n: i64, passo_us: i64) -> String {
        let mut rng = Aleatorio::novo(c.semente);
        let mut s = String::from("seq,t1,t2,t3,t4,atraso_us,deslocamento_us\n");
        for k in 0..n {
            let a = c.trocar(k * passo_us, &mut rng);
            s += &format!(
                "{k},{},{},{},{},{},{}\n",
                a.t1,
                a.t2,
                a.t3,
                a.t4,
                a.atraso_us(),
                a.deslocamento_us()
            );
        }
        s
    }

    #[test]
    fn le_o_csv_e_pula_o_que_nao_e_amostra() {
        let texto = "seq,t1,t2,t3,t4,atraso_us,deslocamento_us\n\
                     0,10,100,101,30,19,76\n\
                     lixo\n\
                     1,50,0,0,40,0,0\n\
                     2,10,x,101,30,19,76\n\
                     3,0,10,20,40,0,0\n";
        let (a, puladas) = ler_csv(texto);
        assert_eq!(a.len(), 2, "só a 0 e a 3 são coerentes");
        assert_eq!(puladas, 3, "lixo, relógio voltou e campo não numérico");
    }

    #[test]
    fn sobre_dados_simulados_a_analise_acha_a_meta_em_lan_sossegada() {
        // 5 s de intervalo, 45 min: 5 de calibração, 30 de silêncio e 2,5 de meia janela
        // da referência, mais a folga do último ponto.
        let c = Cenario::lan();
        let (a, puladas) = ler_csv(&csv_simulado(&c, 540, 5_000_000));
        assert_eq!(puladas, 0);
        let p = prever_o_silencio(&a, 300_000_000).expect("previsão");
        assert!(p.cobertura_us >= 1_800_000_000, "cobre 30 min: {p:?}");
        assert!(p.max_us < 500.0, "{p:?}");
        assert!(p.pontos >= 30);
    }

    #[test]
    fn sem_calibracao_suficiente_ou_sem_o_que_avaliar_nao_ha_previsao() {
        let c = Cenario::lan();
        let (a, _) = ler_csv(&csv_simulado(&c, 10, 5_000_000));
        // Calibração maior que a medição inteira: nada sobra para avaliar.
        assert!(prever_o_silencio(&a, 600_000_000).is_none());
        assert!(prever_o_silencio(&[], 1).is_none());
    }

    #[test]
    fn rede_ruim_aparece_na_previsao_em_vez_de_ser_escondida() {
        let c = Cenario {
            jitter_us: 3_000.0,
            ..Cenario::lan()
        };
        let (a, _) = ler_csv(&csv_simulado(&c, 540, 5_000_000));
        let p = prever_o_silencio(&a, 300_000_000).expect("previsão");
        assert!(p.max_us > 500.0, "{p:?}");
    }

    #[test]
    fn o_limiar_de_deriva_ajuda_o_csv_real_em_janela_curta_e_nao_em_longa() {
        // Dados reais do S2 (Mac × workspace Linux, 2026-12-21): deriva ~0 e
        // ruído de rede. Com 150 s o portão 3× descarta a inclinação inventada
        // (16,5 ms → 2,1 ms); com 600 s a inclinação de −2,31 ppm vence o erro
        // padrão (0,27 ppm) e o portão não a segura — hipótese parcialmente
        // refutada, registrada no insight do S2.
        let texto = include_str!(
            "../../../docs/insights/2026-12-20-s2-medicoes/\
             s2-mac-mestre-workspace-linux-cliente-45min.csv"
        );
        let (amostras, _) = ler_csv(texto);
        let curto_sem = prever_o_silencio(&amostras, 150_000_000).expect("150 s");
        let curto_com =
            prever_o_silencio_com_limiar(&amostras, 150_000_000, 3.0).expect("150 s com limiar");
        assert!(curto_sem.estimativa.deriva_ppm.abs() > 1.0, "{curto_sem:?}");
        assert_eq!(curto_com.estimativa.deriva_ppm, 0.0, "{curto_com:?}");
        assert!(curto_com.estimativa.deriva_descartada);
        assert!(curto_com.max_us < curto_sem.max_us / 4.0, "{curto_com:?}");

        let longo_sem = prever_o_silencio(&amostras, 600_000_000).expect("600 s");
        let longo_com =
            prever_o_silencio_com_limiar(&amostras, 600_000_000, 3.0).expect("600 s com limiar");
        assert!(!longo_com.estimativa.deriva_descartada, "{longo_com:?}");
        assert_eq!(longo_com.max_us, longo_sem.max_us);
    }
}
