#[cfg(feature = "cripto")]
#[unsafe(no_mangle)]
pub extern "C" fn s8_demo(x: u32) -> u32 {
    use s8_cripto::*;
    let codigo = handshake_completo(b"token|nome");
    let c = Cabecalho {
        banda: [1; 16],
        epoca: x,
        remetente: 1,
        execucao: 2,
        contador: 3,
    };
    let ct = cifrar(&[9; 32], &c, codigo.as_bytes());
    decifrar(&[9; 32], &c, &ct)
        .map(|v| v.len() as u32)
        .unwrap_or(0)
}

#[cfg(not(feature = "cripto"))]
#[unsafe(no_mangle)]
pub extern "C" fn s8_demo(x: u32) -> u32 {
    // baseline que já usa o std (fmt, alloc, pânico), como o núcleo real
    let v: Vec<u32> = (0..x % 7).collect();
    format!("{x}-{v:?}").len() as u32
}
