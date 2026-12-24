//! Sonda de **LAN real** da votação de emergência (ADR-0069): cada nó é um
//! processo, com a própria chave X25519, descobre os outros por UDP, fala Noise
//! XX com cada par e troca o voto selado; a `Eleicao` do núcleo apura.
//!
//! Uso (mesma porta nos três computadores; peers com ip:porta separados por vírgula):
//!   votacao_lan <porta> <votar_indice> <lider_indice|-> <ip:porta,ip:porta,...>
//! O índice é sobre as chaves públicas ordenadas. Ex.: votar no índice 1,
//! líder 0, entre três máquinas da LAN.
use std::{
    collections::{BTreeSet, HashMap, HashSet},
    env,
    error::Error,
    net::{SocketAddr, UdpSocket},
    thread,
    time::{Duration, Instant, SystemTime, UNIX_EPOCH},
};

use band_link::{
    Erro,
    identidade::ChaveDoAparelho,
    votacao::{Eleicao, ResultadoDaVotacao, SessaoDeVoto, VotoDeEmergencia},
};

const MAGIA: u8 = 0xB7;
const TIPO_OI: u8 = 1;
const TIPO_HS: u8 = 2;
const TIPO_VOTO: u8 = 3;

#[derive(Clone, Copy, PartialEq, Eq)]
enum Estado {
    EsperaMsg1,
    EsperaMsg2,
    EsperaMsg3,
    Pronta,
}

struct Par {
    chave: [u8; 32],
    sessao: Option<SessaoDeVoto>,
    estado: Estado,
}

fn hex(bytes: &[u8]) -> String {
    let mut s = String::with_capacity(bytes.len() * 2);
    for b in bytes {
        use std::fmt::Write as _;
        let _ = write!(s, "{b:02x}");
    }
    s
}

fn agora() -> u64 {
    SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .map(|d| d.as_secs())
        .unwrap_or_default()
}

fn descricao(resultado: &ResultadoDaVotacao) -> String {
    match resultado {
        ResultadoDaVotacao::Eleito { candidato, votos } => {
            format!("eleito={} votos={votos}", hex(candidato))
        }
        ResultadoDaVotacao::SemQuorum { votos, quorum } => {
            format!("sem_quorum votos={votos} quorum={quorum}")
        }
        ResultadoDaVotacao::PrazoEsgotado { votos, quorum } => {
            format!("prazo_esgotado votos={votos} quorum={quorum}")
        }
        ResultadoDaVotacao::Empate { candidatos, votos } => {
            let nomes: Vec<String> = candidatos.iter().map(|c| hex(c)).collect();
            format!("empate votos={votos} candidatos={}", nomes.join(","))
        }
    }
}

fn enviar(socket: &UdpSocket, destino: SocketAddr, tipo: u8, payload: &[u8]) -> Result<(), Erro> {
    let mut bytes = Vec::with_capacity(2 + payload.len());
    bytes.push(MAGIA);
    bytes.push(tipo);
    bytes.extend_from_slice(payload);
    socket
        .send_to(&bytes, destino)
        .map_err(|_| Erro::Protocolo("envio UDP falhou"))?;
    Ok(())
}

fn votar_selado(
    socket: &UdpSocket,
    destino: SocketAddr,
    sessao: &mut SessaoDeVoto,
    voto: &VotoDeEmergencia,
) -> Result<(), Erro> {
    let selado = sessao.selar(voto)?;
    enviar(socket, destino, TIPO_VOTO, &selado)
}

fn executar() -> Result<(), Box<dyn Error>> {
    let args: Vec<String> = env::args().collect();
    if args.len() != 5 {
        return Err(
            "uso: votacao_lan <porta> <votar_indice> <lider_indice|-> <ip:porta,...>".into(),
        );
    }
    let porta: u16 = args[1].parse()?;
    let votar_indice: usize = args[2].parse()?;
    let lider_indice: Option<usize> = if args[3] == "-" {
        None
    } else {
        Some(args[3].parse()?)
    };
    let mut peers: Vec<SocketAddr> = Vec::new();
    for parte in args[4].split(',') {
        if !parte.trim().is_empty() {
            peers.push(parte.trim().parse()?);
        }
    }
    let socket = UdpSocket::bind(("0.0.0.0", porta))?;
    socket.set_nonblocking(true)?;
    let aparelho = ChaveDoAparelho::gerar()?;
    let minha: [u8; 32] = *aparelho.publica();
    // ignore: avoid_print
    println!("CHAVE {}", hex(&minha));

    // Descoberta: anuncia a chave pública a todos os peers até conhecer todas.
    let mut chaves: HashMap<SocketAddr, [u8; 32]> = HashMap::new();
    let mut buf = [0u8; 4096];
    let inicio = Instant::now();
    let mut ultimo_oi = Instant::now() - Duration::from_secs(1);
    while chaves.len() < peers.len() && inicio.elapsed() < Duration::from_secs(6) {
        if ultimo_oi.elapsed() >= Duration::from_millis(150) {
            for peer in &peers {
                let _ = enviar(&socket, *peer, TIPO_OI, &minha);
            }
            ultimo_oi = Instant::now();
        }
        match socket.recv_from(&mut buf) {
            Ok((n, origem)) if n > 2 && buf[0] == MAGIA && buf[1] == TIPO_OI && n == 2 + 32 => {
                let mut k = [0u8; 32];
                k.copy_from_slice(&buf[2..34]);
                if k != minha && chaves.insert(origem, k).is_none() {
                    // Responde uma vez a quem se apresentou: quem já tem a
                    // nossa chave não responde de novo (nunca vira laço).
                    let _ = enviar(&socket, origem, TIPO_OI, &minha);
                }
            }
            Ok(_) => {}
            Err(e) if e.kind() == std::io::ErrorKind::WouldBlock => {
                thread::sleep(Duration::from_millis(5));
            }
            Err(e) => return Err(e.into()),
        }
    }
    if chaves.len() < peers.len() {
        return Err(format!(
            "descoberta incompleta: {} de {} peers",
            chaves.len(),
            peers.len()
        )
        .into());
    }
    // Janela curta para todos saírem da descoberta antes dos handshakes: um
    // msg1 que chegasse durante a descoberta seria descartado pelo nó novo.
    thread::sleep(Duration::from_millis(500));
    let mut todos: Vec<[u8; 32]> =
        BTreeSet::from_iter(std::iter::once(minha).chain(chaves.values().copied()))
            .into_iter()
            .collect();
    todos.sort();
    // ignore: avoid_print
    println!(
        "PRESENTES {}",
        todos.iter().map(|k| hex(k)).collect::<Vec<_>>().join(",")
    );
    if votar_indice >= todos.len() {
        return Err("votar_indice fora dos presentes".into());
    }
    if let Some(i) = lider_indice
        && i >= todos.len()
    {
        return Err("lider_indice fora dos presentes".into());
    }
    let banda_id = [0x24u8; 16];
    let eleicao_id = [0x42u8; 16];
    let lider = lider_indice.map(|i| todos[i]);
    let candidato = todos[votar_indice];
    let voto = VotoDeEmergencia {
        eleicao: eleicao_id,
        candidato,
    };
    let mut eleicao =
        Eleicao::nova(eleicao_id, todos.clone(), todos.clone(), lider)?.com_prazo(agora(), 30)?;
    eleicao.votar(&minha, &voto)?;
    let mut votantes: HashSet<[u8; 32]> = HashSet::from([minha]);

    // Um Noise XX por par: a chave menor inicia; o outro responde.
    let mut pares: HashMap<SocketAddr, Par> = HashMap::new();
    for peer in &peers {
        let chave = chaves[peer];
        if minha < chave {
            let (sessao, msg1) = SessaoDeVoto::iniciar(&aparelho, banda_id, eleicao_id)?;
            enviar(&socket, *peer, TIPO_HS, &msg1)?;
            pares.insert(
                *peer,
                Par {
                    chave,
                    sessao: Some(sessao),
                    estado: Estado::EsperaMsg2,
                },
            );
        } else {
            pares.insert(
                *peer,
                Par {
                    chave,
                    sessao: None,
                    estado: Estado::EsperaMsg1,
                },
            );
        }
    }

    let limite = Instant::now() + Duration::from_secs(25);
    while votantes.len() < todos.len() && Instant::now() < limite {
        match socket.recv_from(&mut buf) {
            Ok((n, origem)) if n > 2 && buf[0] == MAGIA => {
                let tipo = buf[1];
                let payload = &buf[2..n];
                let Some(par) = pares.get_mut(&origem) else {
                    continue;
                };
                match tipo {
                    TIPO_HS => match par.estado {
                        Estado::EsperaMsg1 => {
                            let (sessao, msg2) =
                                SessaoDeVoto::responder(&aparelho, banda_id, eleicao_id, payload)?;
                            enviar(&socket, origem, TIPO_HS, &msg2)?;
                            par.sessao = Some(sessao);
                            par.estado = Estado::EsperaMsg3;
                        }
                        Estado::EsperaMsg2 => {
                            if let Some(sessao) = par.sessao.as_mut() {
                                let msg3 = sessao.receber_mensagem2(payload)?;
                                enviar(&socket, origem, TIPO_HS, &msg3)?;
                                if sessao.remoto() != Some(par.chave) {
                                    return Err("Noise autenticou outra chave".into());
                                }
                                par.estado = Estado::Pronta;
                                votar_selado(&socket, origem, sessao, &voto)?;
                            }
                        }
                        Estado::EsperaMsg3 => {
                            if let Some(sessao) = par.sessao.as_mut() {
                                let remoto = sessao.receber_mensagem3(payload)?;
                                if remoto != par.chave {
                                    return Err("Noise autenticou outra chave".into());
                                }
                                par.estado = Estado::Pronta;
                                votar_selado(&socket, origem, sessao, &voto)?;
                            }
                        }
                        Estado::Pronta => {}
                    },
                    TIPO_VOTO if par.estado == Estado::Pronta => {
                        if let Some(sessao) = par.sessao.as_mut() {
                            let recebido = sessao.abrir(payload)?;
                            let eleitor = sessao.remoto().ok_or(Erro::Handshake)?;
                            if eleitor != par.chave {
                                return Err("voto de chave que não é a do par".into());
                            }
                            match eleicao.votar_em(&eleitor, &recebido, agora()) {
                                Ok(()) => {
                                    if votantes.insert(eleitor) {
                                        // ignore: avoid_print
                                        println!(
                                            "VOTO {} de {}",
                                            hex(&recebido.candidato),
                                            hex(&eleitor)
                                        );
                                    }
                                }
                                Err(e) => {
                                    // ignore: avoid_print
                                    println!("VOTO_RECUSADO {} erro={e:?}", hex(&eleitor));
                                }
                            }
                        }
                    }
                    _ => {}
                }
            }
            Ok(_) => {}
            Err(e) if e.kind() == std::io::ErrorKind::WouldBlock => {
                thread::sleep(Duration::from_millis(5));
            }
            Err(e) => return Err(e.into()),
        }
    }
    let resultado = eleicao.apurar_em(agora())?;
    // ignore: avoid_print
    println!(
        "RESULTADO {} presentes={} votantes={}",
        descricao(&resultado),
        todos.len(),
        votantes.len()
    );
    thread::sleep(Duration::from_millis(300));
    Ok(())
}

fn main() {
    if let Err(erro) = executar() {
        eprintln!("ERRO: {erro}");
        std::process::exit(1);
    }
}
