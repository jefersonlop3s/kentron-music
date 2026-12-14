use s8_cripto::*;
use std::time::Instant;
fn main() {
    let (h, m) = (gerar_chaves(), gerar_chaves());
    let n = 2000;
    let t = Instant::now();
    for _ in 0..n {
        handshake_completo(b"0123456789abcdef|Violao do Joao");
    }
    let hs = t.elapsed().as_secs_f64() * 1e6 / n as f64;
    let _ = (&h, &m);
    let chave = [5u8; 32];
    let c = Cabecalho {
        banda: [1; 16],
        epoca: 1,
        remetente: 1,
        execucao: 1,
        contador: 1,
    };
    let claro = [0x41u8; 120];
    let t = Instant::now();
    for i in 0..100_000u64 {
        let c = Cabecalho {
            contador: i,
            ..Cabecalho {
                banda: c.banda,
                epoca: c.epoca,
                remetente: c.remetente,
                execucao: c.execucao,
                contador: 0,
            }
        };
        let ct = cifrar(&chave, &c, &claro);
        assert!(decifrar(&chave, &c, &ct).is_some());
    }
    let ae = t.elapsed().as_secs_f64() * 1e6 / 100_000.0;
    println!(
        "handshake XK completo (os dois lados, 3 mensagens, geração das 2 chaves): {hs:.0} µs; cifrar+decifrar 120 B: {ae:.2} µs"
    );
}
