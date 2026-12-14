//! Spike S8 (ADR-0037): o pareamento Noise XK e a sessão AEAD, só o necessário para medir.
use chacha20poly1305::{
    Key, XChaCha20Poly1305, XNonce,
    aead::{Aead, KeyInit, Payload},
};
use snow::{Builder, HandshakeState, params::NoiseParams};

pub const PROTOCOLO: &str = "Noise_XK_25519_ChaChaPoly_BLAKE2s";

fn params() -> NoiseParams {
    PROTOCOLO.parse().unwrap()
}

pub struct Chaves {
    pub privada: Vec<u8>,
    pub publica: Vec<u8>,
}

pub fn gerar_chaves() -> Chaves {
    let kp = Builder::new(params()).generate_keypair().unwrap();
    Chaves {
        privada: kp.private,
        publica: kp.public,
    }
}

/// O músico: conhece a chave pública do host (veio no QR) e a sua própria.
pub fn musico(proprias: &Chaves, host_publica: &[u8]) -> HandshakeState {
    Builder::new(params())
        .local_private_key(&proprias.privada)
        .unwrap()
        .remote_public_key(host_publica)
        .unwrap()
        .build_initiator()
        .unwrap()
}

/// O host: só a própria chave; descobre a do músico na mensagem 3.
pub fn host(proprias: &Chaves) -> HandshakeState {
    Builder::new(params())
        .local_private_key(&proprias.privada)
        .unwrap()
        .build_responder()
        .unwrap()
}

/// Código de confirmação de 4 dígitos, derivado do hash do handshake (igual nos dois lados).
pub fn codigo4(hash: &[u8]) -> String {
    let n = u32::from_be_bytes([hash[0], hash[1], hash[2], hash[3]]) % 10_000;
    format!("{n:04}")
}

/// Cabeçalho autenticado da sessão: banda, época, remetente, execução e contador.
pub struct Cabecalho {
    pub banda: [u8; 16],
    pub epoca: u32,
    pub remetente: u64,
    pub execucao: u64,
    pub contador: u64,
}

impl Cabecalho {
    fn aad(&self) -> Vec<u8> {
        let mut v = Vec::with_capacity(16 + 4 + 8 * 3);
        v.extend_from_slice(&self.banda);
        v.extend_from_slice(&self.epoca.to_be_bytes());
        v.extend_from_slice(&self.remetente.to_be_bytes());
        v.extend_from_slice(&self.execucao.to_be_bytes());
        v.extend_from_slice(&self.contador.to_be_bytes());
        v
    }
    /// Nonce de 24 bytes único por (chave, remetente, execução, contador).
    pub fn nonce(&self) -> XNonce {
        let mut n = [0u8; 24];
        n[..8].copy_from_slice(&self.remetente.to_be_bytes());
        n[8..16].copy_from_slice(&self.execucao.to_be_bytes());
        n[16..].copy_from_slice(&self.contador.to_be_bytes());
        XNonce::from(n)
    }
}

pub fn cifrar(chave: &[u8; 32], c: &Cabecalho, claro: &[u8]) -> Vec<u8> {
    XChaCha20Poly1305::new(&Key::from(*chave))
        .encrypt(
            &c.nonce(),
            Payload {
                msg: claro,
                aad: &c.aad(),
            },
        )
        .unwrap()
}

pub fn decifrar(chave: &[u8; 32], c: &Cabecalho, cifrado: &[u8]) -> Option<Vec<u8>> {
    XChaCha20Poly1305::new(&Key::from(*chave))
        .decrypt(
            &c.nonce(),
            Payload {
                msg: cifrado,
                aad: &c.aad(),
            },
        )
        .ok()
}

/// Um handshake completo em memória, devolve o código de 4 dígitos (usado na medida de tamanho).
pub fn handshake_completo(token_e_nome: &[u8]) -> String {
    let h = gerar_chaves();
    let m = gerar_chaves();
    let (mut mi, mut ho) = (musico(&m, &h.publica), host(&h));
    let (mut b1, mut b2, mut b3, mut lido) = ([0u8; 512], [0u8; 512], [0u8; 512], [0u8; 512]);
    let n1 = mi.write_message(token_e_nome, &mut b1).unwrap();
    ho.read_message(&b1[..n1], &mut lido).unwrap();
    let n2 = ho.write_message(&[], &mut b2).unwrap();
    mi.read_message(&b2[..n2], &mut lido).unwrap();
    let n3 = mi.write_message(&[], &mut b3).unwrap();
    ho.read_message(&b3[..n3], &mut lido).unwrap();
    codigo4(mi.get_handshake_hash())
}

#[cfg(test)]
mod testes {
    use super::*;

    const TOKEN_E_NOME: &[u8] = b"0123456789abcdef|Violao do Joao";

    /// Roda as 3 mensagens do XK e devolve o que o host leu na 1ª, mais os dois estados.
    fn rodar(h: &Chaves, m: &Chaves, pinada: &[u8]) -> (Vec<u8>, HandshakeState, HandshakeState) {
        let (mut mi, mut ho) = (musico(m, pinada), host(h));
        let (mut b1, mut b2, mut b3, mut lido) = ([0u8; 512], [0u8; 512], [0u8; 512], [0u8; 512]);
        let n1 = mi.write_message(TOKEN_E_NOME, &mut b1).unwrap();
        let l1 = ho.read_message(&b1[..n1], &mut lido).unwrap();
        let payload = lido[..l1].to_vec();
        let n2 = ho.write_message(&[], &mut b2).unwrap();
        mi.read_message(&b2[..n2], &mut lido).unwrap();
        let n3 = mi.write_message(&[], &mut b3).unwrap();
        ho.read_message(&b3[..n3], &mut lido).unwrap();
        (payload, mi, ho)
    }

    #[test]
    fn caminho_feliz_mesmo_codigo_nos_dois_lados() {
        let (h, m) = (gerar_chaves(), gerar_chaves());
        let (payload, mi, ho) = rodar(&h, &m, &h.publica);
        assert_eq!(payload, TOKEN_E_NOME);
        assert_eq!(mi.get_handshake_hash(), ho.get_handshake_hash());
        assert_eq!(
            codigo4(mi.get_handshake_hash()),
            codigo4(ho.get_handshake_hash())
        );
        // o host aprendeu a chave do músico só na mensagem 3
        assert_eq!(ho.get_remote_static().unwrap(), &m.publica[..]);
        // e o músico, nenhuma chave nova do host: usou a do QR
        assert_eq!(mi.get_remote_static().unwrap(), &h.publica[..]);
    }

    #[test]
    fn codigo_muda_a_cada_pareamento() {
        let h = gerar_chaves();
        let codigos: std::collections::HashSet<String> = (0..50)
            .map(|_| {
                let m = gerar_chaves();
                let (_, mi, _) = rodar(&h, &m, &h.publica);
                codigo4(mi.get_handshake_hash())
            })
            .collect();
        assert!(
            codigos.len() > 40,
            "50 pareamentos deram só {} códigos",
            codigos.len()
        );
    }

    #[test]
    fn host_falso_nao_passa() {
        // O músico escaneou o QR do host real, mas quem responde tem OUTRA chave estática.
        let (real, falso, m) = (gerar_chaves(), gerar_chaves(), gerar_chaves());
        let mut mi = musico(&m, &real.publica);
        let mut ho_falso = host(&falso);
        let (mut b1, mut lido) = ([0u8; 512], [0u8; 512]);
        let n1 = mi.write_message(TOKEN_E_NOME, &mut b1).unwrap();
        assert!(
            ho_falso.read_message(&b1[..n1], &mut lido).is_err(),
            "host falso leu a mensagem 1"
        );
    }

    #[test]
    fn mensagem_1_adulterada_e_recusada() {
        let (h, m) = (gerar_chaves(), gerar_chaves());
        let mut mi = musico(&m, &h.publica);
        let mut ho = host(&h);
        let (mut b1, mut lido) = ([0u8; 512], [0u8; 512]);
        let n1 = mi.write_message(TOKEN_E_NOME, &mut b1).unwrap();
        b1[n1 - 1] ^= 1; // vira 1 bit do payload cifrado
        assert!(ho.read_message(&b1[..n1], &mut lido).is_err());
    }

    #[test]
    fn repeticao_da_mensagem_1_entra_mas_nao_conclui() {
        // Propriedade do Noise XK: a mensagem 1 é repetível. Medimos o que o atacante consegue.
        let (h, m) = (gerar_chaves(), gerar_chaves());
        let mut mi = musico(&m, &h.publica);
        let (mut b1, mut lido) = ([0u8; 512], [0u8; 512]);
        let n1 = mi.write_message(TOKEN_E_NOME, &mut b1).unwrap();
        let copia = b1[..n1].to_vec(); // o atacante gravou a mensagem 1
        // 1) o host aceita a cópia (estado novo) ...
        let mut ho2 = host(&h);
        assert!(
            ho2.read_message(&copia, &mut lido).is_ok(),
            "a repetição já falha na mensagem 1"
        );
        let mut b2 = [0u8; 512];
        let _n2 = ho2.write_message(&[], &mut b2).unwrap();
        // 2) ... mas o atacante não tem a efêmera do músico nem a estática: a mensagem 3 que ele
        // consegue forjar (lixo do tamanho certo) não passa.
        let lixo = vec![0x5a; 48 + 16]; // 32 B de estática cifrada + tag, + tag do payload vazio
        assert!(
            ho2.read_message(&lixo, &mut lido).is_err(),
            "o host concluiu o handshake com lixo"
        );
    }

    #[test]
    fn sessao_cifra_e_decifra_com_cabecalho() {
        let chave = [7u8; 32];
        let c = Cabecalho {
            banda: [1; 16],
            epoca: 3,
            remetente: 42,
            execucao: 99,
            contador: 1,
        };
        let claro = br#"{"t":"pos","v":1,"musica":"m1","indice":4,"pausado":false}"#;
        let ct = cifrar(&chave, &c, claro);
        assert_eq!(ct.len(), claro.len() + 16); // só a tag de 16 bytes
        assert_eq!(decifrar(&chave, &c, &ct).as_deref(), Some(&claro[..]));
    }

    #[test]
    fn sessao_rejeita_cabecalho_chave_e_corte() {
        let chave = [7u8; 32];
        let c = Cabecalho {
            banda: [1; 16],
            epoca: 3,
            remetente: 42,
            execucao: 99,
            contador: 1,
        };
        let ct = cifrar(&chave, &c, b"posicao");
        // outra banda
        assert!(
            decifrar(
                &chave,
                &Cabecalho {
                    banda: [2; 16],
                    ..c_clone(&c)
                },
                &ct
            )
            .is_none()
        );
        // outra época no cabeçalho
        assert!(
            decifrar(
                &chave,
                &Cabecalho {
                    epoca: 4,
                    ..c_clone(&c)
                },
                &ct
            )
            .is_none()
        );
        // outro remetente / contador
        assert!(
            decifrar(
                &chave,
                &Cabecalho {
                    remetente: 43,
                    ..c_clone(&c)
                },
                &ct
            )
            .is_none()
        );
        assert!(
            decifrar(
                &chave,
                &Cabecalho {
                    contador: 2,
                    ..c_clone(&c)
                },
                &ct
            )
            .is_none()
        );
        // bit virado e pacote cortado
        let mut ruim = ct.clone();
        ruim[0] ^= 1;
        assert!(decifrar(&chave, &c, &ruim).is_none());
        assert!(decifrar(&chave, &c, &ct[..ct.len() - 1]).is_none());
        assert!(decifrar(&chave, &c, &[]).is_none());
    }

    fn c_clone(c: &Cabecalho) -> Cabecalho {
        Cabecalho {
            banda: c.banda,
            epoca: c.epoca,
            remetente: c.remetente,
            execucao: c.execucao,
            contador: c.contador,
        }
    }

    #[test]
    fn removido_nao_decifra_a_epoca_nova() {
        let (chave_e1, chave_e2) = ([1u8; 32], [2u8; 32]);
        let banda = [9u8; 16];
        let e1 = Cabecalho {
            banda,
            epoca: 1,
            remetente: 1,
            execucao: 5,
            contador: 10,
        };
        let e2 = Cabecalho {
            banda,
            epoca: 2,
            remetente: 1,
            execucao: 5,
            contador: 11,
        };
        let (p1, p2) = (
            cifrar(&chave_e1, &e1, b"antes"),
            cifrar(&chave_e2, &e2, b"depois"),
        );
        assert!(decifrar(&chave_e1, &e1, &p1).is_some());
        // o removido só tem a época 1: lê o passado, não o futuro
        assert!(decifrar(&chave_e1, &e2, &p2).is_none());
        // nem trocando o cabeçalho para fingir que é a época 1
        assert!(
            decifrar(
                &chave_e1,
                &Cabecalho {
                    epoca: 1,
                    ..c_clone(&e2)
                },
                &p2
            )
            .is_none()
        );
        assert!(decifrar(&chave_e2, &e2, &p2).is_some());
    }

    #[test]
    fn nonce_nao_repete_entre_contadores_e_execucoes() {
        let chave = [3u8; 32];
        let claro = [0xAAu8; 32];
        let base = Cabecalho {
            banda: [0; 16],
            epoca: 1,
            remetente: 1,
            execucao: 1,
            contador: 1,
        };
        let outros = [
            Cabecalho {
                contador: 2,
                ..c_clone(&base)
            },
            Cabecalho {
                execucao: 2,
                ..c_clone(&base)
            },
            Cabecalho {
                remetente: 2,
                ..c_clone(&base)
            },
        ];
        let a = cifrar(&chave, &base, &claro);
        for o in &outros {
            assert!(
                base.nonce() != o.nonce(),
                "nonce igual para cabeçalhos diferentes"
            );
            // o fluxo de cifra (os 32 primeiros bytes, sem a tag) muda junto com o nonce
            assert!(
                a[..32] != cifrar(&chave, o, &claro)[..32],
                "mesmo fluxo de cifra com nonce diferente"
            );
        }
    }

    #[test]
    fn tamanhos_na_rede() {
        // mensagem 1 (token + nome), 2 e 3 do XK, em bytes — para caber num datagrama e num GATT fragmentado
        let (h, m) = (gerar_chaves(), gerar_chaves());
        let (mut mi, mut ho) = (musico(&m, &h.publica), host(&h));
        let (mut b, mut lido) = ([0u8; 512], [0u8; 512]);
        let n1 = mi.write_message(TOKEN_E_NOME, &mut b).unwrap();
        ho.read_message(&b[..n1], &mut lido).unwrap();
        let n2 = ho.write_message(&[], &mut b).unwrap();
        mi.read_message(&b[..n2], &mut lido).unwrap();
        let n3 = mi.write_message(&[], &mut b).unwrap();
        println!(
            "XK: mensagem 1 = {n1} B (payload {} B), mensagem 2 = {n2} B, mensagem 3 = {n3} B",
            TOKEN_E_NOME.len()
        );
        assert!(n1 + n2 + n3 < 400);
    }
}
