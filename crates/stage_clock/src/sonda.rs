//! A sonda UDP: o formato do pacote e os dois lados (servir e medir), para o spike medir
//! deslocamento, atraso e deriva **na rede física** do dono antes de qualquer decisão de F3.
//!
//! Isto é instrumento de medição, não o protocolo de produção: a F3.1 decide o formato final
//! (e, na banda, o pacote vai cifrado pela sessão da ADR-0037). Sem cifra aqui de propósito —
//! a sonda só carrega carimbos, nunca conteúdo da banda.

use crate::{Amostra, Erro as ErroAmostra};
use std::io;
use std::net::{SocketAddr, UdpSocket};
use std::time::{Duration, Instant};

const MAGIA: [u8; 4] = *b"KS2\x01";
/// O tamanho fixo do pacote: magia, tipo, sequência e três carimbos.
pub const TAMANHO: usize = 4 + 1 + 4 + 8 * 3;

/// O relógio monotônico de um processo, em µs desde a âncora. Aparelhos diferentes têm
/// âncoras diferentes — é exatamente o deslocamento que a sonda mede.
#[derive(Debug, Clone, Copy)]
pub struct Relogio {
    ancora: Instant,
}

impl Relogio {
    pub fn novo() -> Self {
        Relogio {
            ancora: Instant::now(),
        }
    }

    /// Para os testes: dois relógios com a mesma âncora têm deslocamento zero.
    pub fn com_ancora(ancora: Instant) -> Self {
        Relogio { ancora }
    }

    pub fn agora_us(&self) -> i64 {
        self.ancora.elapsed().as_micros() as i64
    }
}

impl Default for Relogio {
    fn default() -> Self {
        Self::novo()
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Tipo {
    Pedido = 1,
    Resposta = 2,
}

/// O pacote da sonda.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct Pacote {
    pub tipo: Tipo,
    pub sequencia: u32,
    pub t1: i64,
    pub t2: i64,
    pub t3: i64,
}

impl Pacote {
    pub fn codificar(&self) -> [u8; TAMANHO] {
        let mut b = [0u8; TAMANHO];
        b[..4].copy_from_slice(&MAGIA);
        b[4] = self.tipo as u8;
        b[5..9].copy_from_slice(&self.sequencia.to_be_bytes());
        b[9..17].copy_from_slice(&self.t1.to_be_bytes());
        b[17..25].copy_from_slice(&self.t2.to_be_bytes());
        b[25..33].copy_from_slice(&self.t3.to_be_bytes());
        b
    }

    /// Recusa tamanho diferente do fixo, magia errada e tipo desconhecido.
    pub fn decodificar(b: &[u8]) -> Option<Self> {
        if b.len() != TAMANHO || b[..4] != MAGIA {
            return None;
        }
        let tipo = match b[4] {
            1 => Tipo::Pedido,
            2 => Tipo::Resposta,
            _ => return None,
        };
        let i64_em = |de: usize| i64::from_be_bytes(b[de..de + 8].try_into().expect("8 bytes"));
        Some(Pacote {
            tipo,
            sequencia: u32::from_be_bytes(b[5..9].try_into().expect("4 bytes")),
            t1: i64_em(9),
            t2: i64_em(17),
            t3: i64_em(25),
        })
    }
}

/// O lado **mestre**: responde `n` pedidos (ou até o tempo `limite` sem pedido) carimbando
/// `t2` na chegada e `t3` logo antes de enviar. Devolve quantos respondeu.
pub fn servir(
    socket: &UdpSocket,
    relogio: &Relogio,
    n: usize,
    limite: Duration,
) -> io::Result<usize> {
    socket.set_read_timeout(Some(limite))?;
    let mut buf = [0u8; 128];
    let mut respondidos = 0;
    while respondidos < n {
        let (len, de) = match socket.recv_from(&mut buf) {
            Ok(v) => v,
            Err(e)
                if matches!(
                    e.kind(),
                    io::ErrorKind::WouldBlock | io::ErrorKind::TimedOut
                ) =>
            {
                break;
            }
            // No Windows: um envio anterior bateu numa porta fechada. Aquele par
            // sumiu; o soquete segue bom.
            Err(e) if e.kind() == io::ErrorKind::ConnectionReset => continue,
            Err(e) => return Err(e),
        };
        let t2 = relogio.agora_us();
        let Some(p) = Pacote::decodificar(&buf[..len]) else {
            continue;
        };
        if p.tipo != Tipo::Pedido {
            continue;
        }
        let resposta = Pacote {
            tipo: Tipo::Resposta,
            t2,
            t3: relogio.agora_us(),
            ..p
        };
        socket.send_to(&resposta.codificar(), de)?;
        respondidos += 1;
    }
    Ok(respondidos)
}

/// Uma troca medida pelo cliente, ou o motivo de não valer.
pub type Medida = Result<Amostra, ErroAmostra>;

/// O lado **cliente**: manda `n` pedidos espaçados de `intervalo`, espera cada resposta por
/// até `espera` e devolve as medidas (uma por resposta). Pedido sem resposta é perda e não
/// entra — quem quiser contá-la compara com `n`.
pub fn medir(
    socket: &UdpSocket,
    mestre: SocketAddr,
    relogio: &Relogio,
    n: u32,
    intervalo: Duration,
    espera: Duration,
) -> io::Result<Vec<Medida>> {
    socket.set_read_timeout(Some(espera))?;
    let mut saida = Vec::new();
    let mut buf = [0u8; 128];
    for sequencia in 0..n {
        let t1 = relogio.agora_us();
        let pedido = Pacote {
            tipo: Tipo::Pedido,
            sequencia,
            t1,
            t2: 0,
            t3: 0,
        };
        socket.send_to(&pedido.codificar(), mestre)?;
        let prazo = Instant::now() + espera;
        loop {
            match socket.recv_from(&mut buf) {
                Ok((len, de)) => {
                    let t4 = relogio.agora_us();
                    if de != mestre {
                        continue;
                    }
                    let Some(p) = Pacote::decodificar(&buf[..len]) else {
                        continue;
                    };
                    // Resposta atrasada de um pedido anterior: descarta e segue esperando.
                    if p.tipo != Tipo::Resposta || p.sequencia != sequencia || p.t1 != t1 {
                        if Instant::now() >= prazo {
                            break;
                        }
                        continue;
                    }
                    saida.push(Amostra::nova(p.t1, p.t2, p.t3, t4));
                    break;
                }
                Err(e)
                    if matches!(
                        e.kind(),
                        io::ErrorKind::WouldBlock
                            | io::ErrorKind::TimedOut
                            // Windows: o mestre fechou a porta; não há resposta.
                            | io::ErrorKind::ConnectionReset
                    ) =>
                {
                    break;
                }
                Err(e) => return Err(e),
            }
        }
        std::thread::sleep(intervalo);
    }
    Ok(saida)
}
