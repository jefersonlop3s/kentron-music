//! Sonda do spike S2: mede deslocamento, atraso e deriva entre dois computadores na rede
//! física, e roda o simulador para comparar.
//!
//! ```text
//! sonda_s2 servir <porta>                         # no aparelho que será o mestre
//! sonda_s2 medir <ip:porta> <n> <intervalo_ms>    # no outro; imprime CSV bruto + resumo
//! sonda_s2 analisar <csv> [calibracao_s]         # calibra nos primeiros s (padrão 300) e mede o erro no resto
//! sonda_s2 simular                                # tabela do simulador (sem rede)
//! ```
//!
//! O CSV bruto (stdout) tem uma linha por troca: `seq,t1,t2,t3,t4,atraso_us,deslocamento_us`.
//! O resumo vai para stderr, para o CSV poder ser redirecionado sem ruído.

use stage_clock::analise::{ler_csv, prever_o_silencio, prever_o_silencio_com_limiar};
use stage_clock::simulacao::{Cenario, erro_em_regime, erro_em_silencio};
use stage_clock::sonda::{Relogio, medir, servir};
use stage_clock::{Estimador, JANELA_MINIMA_DERIVA_US};
use std::net::{SocketAddr, ToSocketAddrs, UdpSocket};
use std::process::ExitCode;
use std::time::Duration;

fn main() -> ExitCode {
    let args: Vec<String> = std::env::args().skip(1).collect();
    match args
        .iter()
        .map(String::as_str)
        .collect::<Vec<_>>()
        .as_slice()
    {
        ["servir", porta] => match porta.parse::<u16>() {
            Ok(porta) => servir_ate_parar(porta),
            Err(_) => uso(),
        },
        ["medir", destino, n, intervalo_ms] => {
            let (Ok(n), Ok(ms)) = (n.parse::<u32>(), intervalo_ms.parse::<u64>()) else {
                return uso();
            };
            let Some(mestre) = destino.to_socket_addrs().ok().and_then(|mut i| i.next()) else {
                eprintln!("endereço inválido: {destino}");
                return ExitCode::from(2);
            };
            medir_e_resumir(mestre, n, Duration::from_millis(ms))
        }
        ["analisar", arquivo] => analisar(arquivo, 300, None),
        ["analisar", arquivo, calibracao_s] => match calibracao_s.parse::<u32>() {
            Ok(c) => analisar(arquivo, c, None),
            Err(_) => uso(),
        },
        ["analisar", arquivo, calibracao_s, limiar] => {
            match (calibracao_s.parse::<u32>(), limiar.parse::<f64>()) {
                (Ok(c), Ok(l)) => analisar(arquivo, c, Some(l)),
                _ => uso(),
            }
        }
        ["simular"] => {
            simular();
            ExitCode::SUCCESS
        }
        _ => uso(),
    }
}

fn uso() -> ExitCode {
    eprintln!(
        "uso: sonda_s2 servir <porta> | medir <ip:porta> <n> <intervalo_ms> | analisar <csv> [calibracao_s] [limiar_deriva] | simular"
    );
    ExitCode::from(2)
}

fn servir_ate_parar(porta: u16) -> ExitCode {
    let socket = match UdpSocket::bind(("0.0.0.0", porta)) {
        Ok(s) => s,
        Err(e) => {
            eprintln!("não abriu a porta {porta}: {e}");
            return ExitCode::FAILURE;
        }
    };
    let relogio = Relogio::novo();
    eprintln!("mestre na porta {porta} (Ctrl+C encerra)");
    loop {
        // Fatias de 60 s: sem pedido por 60 s o laço só recomeça, não encerra.
        if let Err(e) = servir(&socket, &relogio, usize::MAX, Duration::from_secs(60)) {
            eprintln!("erro de rede: {e}");
            return ExitCode::FAILURE;
        }
    }
}

fn medir_e_resumir(mestre: SocketAddr, n: u32, intervalo: Duration) -> ExitCode {
    let socket = match UdpSocket::bind("0.0.0.0:0") {
        Ok(s) => s,
        Err(e) => {
            eprintln!("não abriu o soquete: {e}");
            return ExitCode::FAILURE;
        }
    };
    let relogio = Relogio::novo();
    let medidas = match medir(
        &socket,
        mestre,
        &relogio,
        n,
        intervalo,
        Duration::from_millis(500),
    ) {
        Ok(m) => m,
        Err(e) => {
            eprintln!("erro de rede: {e}");
            return ExitCode::FAILURE;
        }
    };
    println!("seq,t1,t2,t3,t4,atraso_us,deslocamento_us");
    let mut estimador = Estimador::novo(n.max(2) as usize, 0.25);
    let mut invalidas = 0;
    for (i, m) in medidas.iter().enumerate() {
        match m {
            Ok(a) => {
                println!(
                    "{i},{},{},{},{},{},{}",
                    a.t1,
                    a.t2,
                    a.t3,
                    a.t4,
                    a.atraso_us(),
                    a.deslocamento_us()
                );
                estimador.adicionar(*a);
            }
            Err(_) => invalidas += 1,
        }
    }
    eprintln!(
        "pedidos {n} · respostas {} · perdidas {} · inválidas {invalidas}",
        medidas.len(),
        n as usize - medidas.len()
    );
    match estimador.estimar() {
        Some(e) => {
            eprintln!(
                "deslocamento {:.0} µs (±{:.0} por assimetria; resíduo {:.0}) · deriva {:.2} ppm · {} de {} amostras",
                e.deslocamento_us,
                e.incerteza_us,
                e.residuo_us,
                e.deriva_ppm,
                e.usadas,
                e.na_janela
            );
            if e.deriva_ppm == 0.0 {
                eprintln!(
                    "(deriva não medida: a janela precisa de ≥ {} s)",
                    JANELA_MINIMA_DERIVA_US / 1_000_000
                );
            }
            ExitCode::SUCCESS
        }
        None => {
            eprintln!("amostras insuficientes");
            ExitCode::FAILURE
        }
    }
}

fn simular() {
    println!("jitter_us,intervalo_s,regime_p99_us,regime_max_us,silencio_30min_max_us");
    for jitter in [100.0, 300.0, 1_000.0, 3_000.0, 10_000.0] {
        for intervalo in [1u32, 5, 30] {
            let cenario = Cenario {
                jitter_us: jitter,
                ..Cenario::lan()
            };
            let regime = erro_em_regime(&cenario, &mut Estimador::padrao(), 1_800, intervalo, 120);
            // Calibra por 5 min (a janela de 60 amostras cobre 60 × intervalo) e silencia 30 min.
            let silencio =
                erro_em_silencio(&cenario, &mut Estimador::padrao(), 300, intervalo, 1_800);
            println!(
                "{jitter:.0},{intervalo},{:.0},{:.0},{:.0}",
                regime.p99_us, regime.max_us, silencio.max_us
            );
        }
    }
}

fn analisar(arquivo: &str, calibracao_s: u32, limiar: Option<f64>) -> ExitCode {
    let texto = match std::fs::read_to_string(arquivo) {
        Ok(t) => t,
        Err(e) => {
            eprintln!("não leu {arquivo}: {e}");
            return ExitCode::FAILURE;
        }
    };
    let (amostras, puladas) = ler_csv(&texto);
    println!("amostras {} · puladas {puladas}", amostras.len());
    let previsao = match limiar {
        Some(l) => prever_o_silencio_com_limiar(&amostras, calibracao_s as i64 * 1_000_000, l),
        None => prever_o_silencio(&amostras, calibracao_s as i64 * 1_000_000),
    };
    match previsao {
        Some(p) => {
            println!(
                "calibração {calibracao_s} s{}: deslocamento {:.0} µs, deriva {:.2} ppm (erro padrão {:.2} ppm{}), {} de {} amostras, ±{:.0} µs de assimetria",
                limiar.map_or(String::new(), |l| format!(" · limiar {l}×")),
                p.estimativa.deslocamento_us,
                p.estimativa.deriva_ppm,
                p.estimativa.erro_padrao_deriva_ppm,
                if p.estimativa.deriva_descartada {
                    ", descartada pelo limiar"
                } else {
                    ""
                },
                p.estimativa.usadas,
                p.estimativa.na_janela,
                p.estimativa.incerteza_us
            );
            println!(
                "previsão conferida em {} pontos até {:.0} s depois da calibração: p50 {:.0} µs · p99 {:.0} µs · máx {:.0} µs → {}",
                p.pontos,
                p.cobertura_us as f64 / 1e6,
                p.p50_us,
                p.p99_us,
                p.max_us,
                if p.cobertura_us < 1_800_000_000 {
                    "cobertura menor que 30 min: não conclui a meta"
                } else if p.max_us < 500.0 {
                    "meta (< 0,5 ms em 30 min) ATENDIDA"
                } else {
                    "meta NÃO atendida"
                }
            );
            ExitCode::SUCCESS
        }
        None => {
            eprintln!("sem previsão: calibração com menos de 2 amostras ou nada depois dela");
            ExitCode::FAILURE
        }
    }
}
