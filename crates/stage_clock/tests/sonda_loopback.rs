//! A sonda de verdade, sobre UDP em `127.0.0.1` (soquetes reais, porta sorteada pelo sistema).

use stage_clock::sonda::{Pacote, Relogio, TAMANHO, Tipo, medir, servir};
use std::net::UdpSocket;
use std::thread;
use std::time::{Duration, Instant};

#[test]
fn o_pacote_vai_e_volta_igual() {
    let p = Pacote {
        tipo: Tipo::Resposta,
        sequencia: 4_000_000_001,
        t1: -5,
        t2: i64::MAX,
        t3: 42,
    };
    assert_eq!(Pacote::decodificar(&p.codificar()), Some(p));
}

#[test]
fn o_pacote_recusa_tamanho_magia_e_tipo_errados() {
    let ok = Pacote {
        tipo: Tipo::Pedido,
        sequencia: 1,
        t1: 1,
        t2: 0,
        t3: 0,
    }
    .codificar();
    assert!(Pacote::decodificar(&ok[..TAMANHO - 1]).is_none());
    let mut longo = ok.to_vec();
    longo.push(0);
    assert!(Pacote::decodificar(&longo).is_none());
    let mut magia = ok;
    magia[0] ^= 0xFF;
    assert!(Pacote::decodificar(&magia).is_none());
    let mut tipo = ok;
    tipo[4] = 9;
    assert!(Pacote::decodificar(&tipo).is_none());
}

#[test]
fn medir_em_loopback_acha_deslocamento_zero_dentro_da_incerteza() {
    let ancora = Instant::now(); // mesma âncora nos dois lados: o deslocamento verdadeiro é 0
    let mestre = UdpSocket::bind("127.0.0.1:0").expect("bind mestre");
    let destino = mestre.local_addr().expect("addr");
    let servidor = thread::spawn(move || {
        servir(
            &mestre,
            &Relogio::com_ancora(ancora),
            40,
            Duration::from_secs(3),
        )
        .expect("servir")
    });

    let cliente = UdpSocket::bind("127.0.0.1:0").expect("bind cliente");
    let medidas = medir(
        &cliente,
        destino,
        &Relogio::com_ancora(ancora),
        40,
        Duration::from_millis(2),
        Duration::from_millis(500),
    )
    .expect("medir");
    assert_eq!(
        servidor.join().expect("thread"),
        40,
        "o mestre respondeu os 40"
    );
    assert_eq!(medidas.len(), 40, "nenhuma perda em loopback");
    for m in medidas {
        let a = m.expect("amostra coerente");
        // A garantia da troca: o erro (verdade = 0) não passa de δ/2 (+1 µs de arredondamento).
        assert!(
            (a.deslocamento_us().abs() as f64) <= a.atraso_us() as f64 / 2.0 + 1.0,
            "θ {} µs, δ {} µs",
            a.deslocamento_us(),
            a.atraso_us()
        );
    }
}

#[test]
fn sem_mestre_a_medida_volta_vazia_e_nao_trava() {
    // Uma porta que acabou de ser liberada: ninguém responde.
    let porta_morta = UdpSocket::bind("127.0.0.1:0")
        .expect("bind")
        .local_addr()
        .expect("addr");
    let cliente = UdpSocket::bind("127.0.0.1:0").expect("bind cliente");
    let inicio = Instant::now();
    let medidas = medir(
        &cliente,
        porta_morta,
        &Relogio::novo(),
        3,
        Duration::from_millis(1),
        Duration::from_millis(40),
    )
    .expect("medir");
    assert!(medidas.is_empty());
    assert!(inicio.elapsed() < Duration::from_secs(2));
}

#[test]
fn resposta_atrasada_ou_de_outro_remetente_nao_vira_amostra() {
    const ISCA: i64 = 1_000_000_000_000;
    let ancora = Instant::now();
    let mestre = UdpSocket::bind("127.0.0.1:0").expect("bind mestre");
    let intruso = UdpSocket::bind("127.0.0.1:0").expect("bind intruso");
    let destino = mestre.local_addr().expect("addr");
    let relogio = Relogio::com_ancora(ancora);
    mestre
        .set_read_timeout(Some(Duration::from_secs(3)))
        .expect("timeout");
    let servidor = thread::spawn(move || {
        let mut buf = [0u8; 128];
        for _ in 0..5 {
            let (len, de) = mestre.recv_from(&mut buf).expect("recv");
            let t2 = relogio.agora_us();
            let p = Pacote::decodificar(&buf[..len]).expect("pedido");
            // 1) o intruso (outra porta) responde com carimbos-isca;
            let isca = Pacote {
                tipo: Tipo::Resposta,
                t2: ISCA,
                t3: ISCA,
                ..p
            };
            intruso.send_to(&isca.codificar(), de).expect("intruso");
            // 2) o mestre manda uma resposta de sequência errada;
            let velha = Pacote {
                sequencia: p.sequencia.wrapping_add(7),
                ..isca
            };
            mestre.send_to(&velha.codificar(), de).expect("velha");
            // 3) e só então a certa.
            let certa = Pacote {
                tipo: Tipo::Resposta,
                t2,
                t3: relogio.agora_us(),
                ..p
            };
            mestre.send_to(&certa.codificar(), de).expect("certa");
        }
    });
    let cliente = UdpSocket::bind("127.0.0.1:0").expect("bind cliente");
    let medidas = medir(
        &cliente,
        destino,
        &Relogio::com_ancora(ancora),
        5,
        Duration::from_millis(2),
        Duration::from_millis(500),
    )
    .expect("medir");
    servidor.join().expect("thread");
    assert_eq!(medidas.len(), 5);
    for m in medidas {
        let a = m.expect("coerente");
        assert!(a.t2 < ISCA && a.t3 < ISCA, "uma isca virou amostra: {a:?}");
    }
}
