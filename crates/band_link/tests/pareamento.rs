//! O pareamento de ponta a ponta, só pela API pública: as duas pontas conversam por bytes, como
//! vão conversar por UDP ou por Bluetooth. Cobre a lista de testes que a ADR-0037 exige e os
//! refinamentos do S8.

use band_link::{
    Erro,
    convite::{Convite, Rota},
    host::{
        ANDAMENTO_MAX, Efeito, Host, PENDENTES_MAX, PedidoVisivel, TENTATIVAS_MAX,
        VALIDADE_DO_HANDSHAKE, VALIDADE_DO_PEDIDO, VALIDADE_PADRAO,
    },
    identidade::ChaveDoAparelho,
    musico::{Filiacao, Musico, Resposta},
    sessao::ErroDaSessao,
};

const T0: u64 = 1_000_000;

fn novo_host() -> Host {
    Host::novo("Banda do Zé", "iPhone do líder", T0).unwrap()
}

fn pedido(e: Efeito) -> PedidoVisivel {
    match e {
        Efeito::Pedido(p) => p,
        Efeito::Resposta(_) => panic!("era para ser um pedido"),
    }
}

/// Roda as três mensagens do handshake e devolve o que o host produziu e o código do músico.
fn handshake(
    host: &mut Host,
    musico: &mut Musico,
    msg1: &[u8],
    agora: u64,
) -> Result<(Efeito, String), Erro> {
    let (cx, msg2) = host.receber_mensagem1(msg1, agora)?;
    let (msg3, codigo) = musico.receber_mensagem2(&msg2)?;
    Ok((host.receber_mensagem3(cx, &msg3, agora)?, codigo))
}

struct Entrada {
    musico: Musico,
    aparelho: ChaveDoAparelho,
    pedido: PedidoVisivel,
    codigo_do_musico: String,
}

fn entrar(host: &mut Host, convite: &Convite, nome: &str, agora: u64) -> Entrada {
    let aparelho = ChaveDoAparelho::gerar().unwrap();
    let (mut musico, msg1) = Musico::iniciar(convite, &aparelho, nome, agora).unwrap();
    let (efeito, codigo_do_musico) = handshake(host, &mut musico, &msg1, agora).unwrap();
    Entrada {
        musico,
        aparelho,
        pedido: pedido(efeito),
        codigo_do_musico,
    }
}

fn aprovado(host: &mut Host, e: &mut Entrada, agora: u64) -> Filiacao {
    let bytes = host.aprovar(e.pedido.id, agora).unwrap();
    match e.musico.receber_resposta(&bytes).unwrap() {
        Resposta::Aprovado(f) => f,
        outra => panic!("esperava Aprovado, veio {outra:?}"),
    }
}

fn parear(
    host: &mut Host,
    convite: &Convite,
    nome: &str,
    agora: u64,
) -> (Filiacao, ChaveDoAparelho) {
    let mut e = entrar(host, convite, nome, agora);
    let f = aprovado(host, &mut e, agora);
    (f, e.aparelho)
}

fn renovar(host: &mut Host, f: &Filiacao, a: &ChaveDoAparelho, agora: u64) -> Resposta {
    let (mut m, msg1) = Musico::renovar(f, a).unwrap();
    let (efeito, _) = handshake(host, &mut m, &msg1, agora).unwrap();
    let Efeito::Resposta(bytes) = efeito else {
        panic!("renovar não gera pedido")
    };
    m.receber_resposta(&bytes).unwrap()
}

// ---------------------------------------------------------------- o caminho feliz

#[test]
fn ingresso_renovacao_e_saida_tem_a_mesma_mensagem_1_no_fio() {
    // A-6: quem só observa a rede não distingue as três (nem vê o tamanho do nome)
    let mut host = novo_host();
    let convite = host.convidar(T0, 600, vec![]).unwrap();
    let a = ChaveDoAparelho::gerar().unwrap();
    let (_, curto) = Musico::iniciar(&convite, &a, "Eu", T0).unwrap();
    let (_, longo) = Musico::iniciar(&convite, &a, "Nome comprido de um aparelho", T0).unwrap();
    let (f, ap) = parear(&mut host, &convite, "Baixo", T0);
    let (_, renovacao) = Musico::renovar(&f, &ap).unwrap();
    let (_, saida) = Musico::sair(&f, &ap).unwrap();
    assert_eq!(curto.len(), longo.len(), "o nome não aparece no tamanho");
    assert_eq!(curto.len(), renovacao.len(), "ingresso e renovação");
    assert_eq!(curto.len(), saida.len(), "ingresso e saída");
}

#[test]
fn aprovado_vira_membro_com_credencial_e_chave() {
    let mut host = novo_host();
    let convite = host.convidar(T0, VALIDADE_PADRAO, vec![]).unwrap();
    let mut e = entrar(&mut host, &convite, "Violão do João", T0);

    // os dois aparelhos mostram o mesmo código de 4 dígitos
    assert_eq!(e.pedido.codigo, e.codigo_do_musico);
    assert_eq!(e.pedido.codigo.len(), 4);
    assert_eq!(e.pedido.nome, "Violão do João");
    assert_eq!(host.pedidos(T0), vec![e.pedido.clone()]);
    assert_eq!(
        host.membros().len(),
        1,
        "ainda não é membro: falta o líder aprovar"
    );

    let f = aprovado(&mut host, &mut e, T0 + 5);
    assert_eq!(host.membros().len(), 2);
    assert!(host.pedidos(T0 + 5).is_empty());
    assert_eq!(f.banda_id(), host.banda_id());
    assert_eq!(f.banda_nome(), "Banda do Zé");
    let nomes: Vec<_> = f
        .credencial()
        .membros
        .iter()
        .map(|m| m.nome.as_str())
        .collect();
    assert_eq!(nomes, ["iPhone do líder", "Violão do João"]);
    // a credencial que o músico guarda é a que o host assina agora
    assert_eq!(f.credencial(), &host.credencial().unwrap());

    // a sessão cifrada anda nos dois sentidos, cada lado com a chave do par
    let mut recebe = f.receptor();
    let dg = host.selar_para(e.aparelho.publica(), b"posicao 4").unwrap();
    assert_eq!(recebe.abrir(&dg).unwrap().claro, b"posicao 4");
    let mut musico = f.cifra(&e.aparelho).unwrap();
    let recebido = host.abrir(&musico.selar(b"ack 4").unwrap()).unwrap();
    assert_eq!(recebido.aberto.claro, b"ack 4");
    assert_eq!(
        &recebido.membro,
        e.aparelho.publica(),
        "o host sabe de quem veio"
    );
}

#[test]
fn a_filiacao_e_o_host_sobrevivem_ao_cofre_e_o_membro_e_permanente() {
    let mut host = novo_host();
    let convite = host.convidar(T0, VALIDADE_PADRAO, vec![]).unwrap();
    let (f, aparelho) = parear(&mut host, &convite, "Baixo", T0);

    // fechar e reabrir: o que o cofre guarda reconstrói a banda
    let mut host = Host::decodificar(&host.codificar().unwrap()).unwrap();
    let f = Filiacao::decodificar(&f.codificar().unwrap()).unwrap();
    let aparelho = ChaveDoAparelho::decodificar(&aparelho.codificar()).unwrap();
    assert_eq!(host.membros().len(), 2);
    assert_eq!(f.credencial(), &host.credencial().unwrap());

    // a sessão da banda reaberta ainda conversa com o membro reaberto, nos dois sentidos
    let dg = host.selar_para(aparelho.publica(), b"x").unwrap();
    assert!(f.receptor().abrir(&dg).is_ok());
    let ack = f.cifra(&aparelho).unwrap().selar(b"ack").unwrap();
    assert_eq!(host.abrir(&ack).unwrap().membro, *aparelho.publica());

    // sem convite nenhum (o volátil não sobreviveu) e muito depois do prazo: continua membro, e a
    // renovação traz uma chave **nova** de par (emenda 2): a que o cofre tinha deixa de abrir
    assert!(!host.convite_ativo(T0 + 10 * VALIDADE_PADRAO));
    let Resposta::Renovado(nova) = renovar(&mut host, &f, &aparelho, T0 + 10 * VALIDADE_PADRAO)
    else {
        panic!("quem é membro devia renovar")
    };
    let dg = host.selar_para(aparelho.publica(), b"y").unwrap();
    assert!(f.receptor().abrir(&dg).is_err(), "a chave velha não abre");
    assert_eq!(nova.receptor().abrir(&dg).unwrap().claro, b"y");
    let ack = nova.cifra(&aparelho).unwrap().selar(b"ack").unwrap();
    assert_eq!(host.abrir(&ack).unwrap().membro, *aparelho.publica());
}

#[test]
fn estado_adulterado_no_cofre_e_recusado() {
    let mut host = novo_host();
    let convite = host.convidar(T0, VALIDADE_PADRAO, vec![]).unwrap();
    let (f, _) = parear(&mut host, &convite, "Baixo", T0);
    let bytes = f.codificar().unwrap();
    let mut recusadas = 0;
    for i in 0..bytes.len() {
        let mut ruim = bytes.clone();
        ruim[i] ^= 1;
        // um bit virado na chave de sessão (32 bytes) ou na geração da âncora (4 bytes) não muda
        // a credencial: só esses trechos passam; todo o resto precisa ser recusado
        if Filiacao::decodificar(&ruim).is_err() {
            recusadas += 1;
        }
    }
    assert!(
        recusadas >= bytes.len() - 36,
        "só {recusadas} de {} bytes viraram erro",
        bytes.len()
    );
    assert!(Filiacao::decodificar(&bytes[..bytes.len() - 1]).is_err());
    assert!(Host::decodificar(&host.codificar().unwrap()[..20]).is_err());
}

// ---------------------------------------------------------------- o convite

#[test]
fn convite_vencido_encerrado_ou_de_outro_token_e_recusado() {
    let mut host = novo_host();
    let convite = host.convidar(T0, 100, vec![]).unwrap();

    // vencido, do lado do músico (nem sai da mão)
    let a = ChaveDoAparelho::gerar().unwrap();
    assert_eq!(
        Musico::iniciar(&convite, &a, "x", T0 + 101).err(),
        Some(Erro::ConviteVencido)
    );
    // vencido, do lado do host (o músico começou a tempo e demorou a chegar)
    let (_, msg1) = Musico::iniciar(&convite, &a, "x", T0 + 99).unwrap();
    assert_eq!(
        host.receber_mensagem1(&msg1, T0 + 101).err(),
        Some(Erro::ConviteVencido)
    );
    // o instante final ainda vale
    let (_, msg1) = Musico::iniciar(&convite, &a, "x", T0 + 100).unwrap();
    assert!(host.receber_mensagem1(&msg1, T0 + 100).is_ok());

    // encerrado
    let convite = host.convidar(T0, 100, vec![]).unwrap();
    let (_, msg1) = Musico::iniciar(&convite, &a, "y", T0).unwrap();
    host.encerrar_convite();
    assert_eq!(
        host.receber_mensagem1(&msg1, T0).err(),
        Some(Erro::ConviteEncerrado)
    );
    assert!(!host.convite_ativo(T0));

    // token que não é o do convite ativo (a chave do host está certa, o token não)
    let convite = host.convidar(T0, 100, vec![]).unwrap();
    let mut falso = convite.clone();
    falso.token[0] ^= 1;
    let (_, msg1) = Musico::iniciar(&falso, &a, "z", T0).unwrap();
    assert_eq!(
        host.receber_mensagem1(&msg1, T0).err(),
        Some(Erro::TokenInvalido)
    );
}

#[test]
fn so_um_convite_ativo_por_banda() {
    let mut host = novo_host();
    let antigo = host.convidar(T0, 600, vec![]).unwrap();
    let a = ChaveDoAparelho::gerar().unwrap();
    // um handshake de ingresso já em curso com o convite antigo ...
    let (mut m_antigo, msg1_antigo) = Musico::iniciar(&antigo, &a, "x", T0).unwrap();
    let (cx, msg2) = host.receber_mensagem1(&msg1_antigo, T0).unwrap();
    let (msg3, _) = m_antigo.receber_mensagem2(&msg2).unwrap();

    // ... o líder gera outro convite: o anterior morre, e o handshake em curso cai junto
    let novo = host.convidar(T0 + 1, 600, vec![]).unwrap();
    assert_ne!(antigo.token, novo.token);
    assert!(matches!(
        host.receber_mensagem3(cx, &msg3, T0 + 1),
        Err(Erro::Protocolo(_))
    ));
    let b = ChaveDoAparelho::gerar().unwrap();
    let (_, msg1) = Musico::iniciar(&antigo, &b, "y", T0 + 1).unwrap();
    assert_eq!(
        host.receber_mensagem1(&msg1, T0 + 1).err(),
        Some(Erro::TokenInvalido)
    );
    let (_, msg1) = Musico::iniciar(&novo, &b, "y", T0 + 1).unwrap();
    assert!(host.receber_mensagem1(&msg1, T0 + 1).is_ok());
}

#[test]
fn a_validade_do_convite_tem_limites() {
    let mut host = novo_host();
    assert!(host.convidar(T0, 0, vec![]).is_err());
    assert!(host.convidar(T0, 86_401, vec![]).is_err());
    assert!(host.convidar(T0, 86_400, vec![]).is_ok());
    // rotas demais ou uma banda de nome impossível não geram convite
    let rotas = vec![Rota::Ble { servico: [1; 16] }; 5];
    assert!(host.convidar(T0, 60, rotas).is_err());
    assert!(Host::novo("   ", "iPhone", T0).is_err());
    assert!(Host::novo("Banda", "a\nb", T0).is_err());
}

#[test]
fn convite_reutilizado_dentro_do_prazo_gera_pedidos_separados() {
    let mut host = novo_host();
    let convite = host.convidar(T0, 600, vec![]).unwrap();
    let mut a = entrar(&mut host, &convite, "Guitarra", T0);
    let b = entrar(&mut host, &convite, "Bateria", T0 + 1);
    let mut c = entrar(&mut host, &convite, "Teclado", T0 + 2);

    let ids: std::collections::HashSet<_> = [a.pedido.id, b.pedido.id, c.pedido.id].into();
    assert_eq!(ids.len(), 3, "cada leitura é um pedido");
    assert_eq!(host.pedidos(T0 + 2).len(), 3);

    // o líder decide um a um: aprova a guitarra, recusa o teclado, deixa a bateria esperando
    aprovado(&mut host, &mut a, T0 + 3);
    let bytes = host.recusar(c.pedido.id, T0 + 3).unwrap();
    assert!(matches!(
        c.musico.receber_resposta(&bytes),
        Ok(Resposta::Recusado)
    ));
    assert_eq!(host.pedidos(T0 + 3), vec![b.pedido.clone()]);
    assert_eq!(host.membros().len(), 2);
}

#[test]
fn convite_com_o_band_id_trocado_nao_conclui() {
    // O prólogo do Noise amarra o handshake à banda: um QR adulterado (ou de outra banda, com a
    // chave do host certa) não conclui nem a mensagem 1.
    let mut host = novo_host();
    let convite = host.convidar(T0, 600, vec![]).unwrap();
    let mut adulterado = convite.clone();
    adulterado.banda_id[0] ^= 1;
    let a = ChaveDoAparelho::gerar().unwrap();
    let (_, msg1) = Musico::iniciar(&adulterado, &a, "Baixo", T0).unwrap();
    assert_eq!(
        host.receber_mensagem1(&msg1, T0).err(),
        Some(Erro::Handshake)
    );
}

// ---------------------------------------------------------------- aprovar, recusar, vencer

#[test]
fn pedido_recusado_nao_grava_nada() {
    let mut host = novo_host();
    let convite = host.convidar(T0, 600, vec![]).unwrap();
    let antes = host.credencial().unwrap();
    let mut e = entrar(&mut host, &convite, "Intruso", T0);
    let bytes = host.recusar(e.pedido.id, T0).unwrap();
    assert!(matches!(
        e.musico.receber_resposta(&bytes),
        Ok(Resposta::Recusado)
    ));

    assert_eq!(host.membros().len(), 1);
    assert_eq!(
        host.credencial().unwrap(),
        antes,
        "nem a versão da lista andou"
    );
    assert!(host.pedidos(T0).is_empty());
    // o pedido não volta a existir
    assert_eq!(
        host.aprovar(e.pedido.id, T0).err(),
        Some(Erro::PedidoInexistente)
    );
    assert_eq!(
        host.recusar(e.pedido.id, T0).err(),
        Some(Erro::PedidoInexistente)
    );
    // a recusa não estraga o convite: o próximo músico entra normalmente
    let (f, _) = parear(&mut host, &convite, "Outro", T0);
    assert_eq!(host.membros().len(), 2);
    assert_eq!(f.credencial().membros.len(), 2);
}

#[test]
fn o_pedido_so_aparece_ao_lider_depois_da_mensagem_3() {
    let mut host = novo_host();
    let convite = host.convidar(T0, 600, vec![]).unwrap();
    let a = ChaveDoAparelho::gerar().unwrap();
    let (mut m, msg1) = Musico::iniciar(&convite, &a, "Baixo", T0).unwrap();
    let (cx, msg2) = host.receber_mensagem1(&msg1, T0).unwrap();
    assert!(
        host.pedidos(T0).is_empty(),
        "depois da mensagem 1 o líder não vê nada"
    );
    let (msg3, _) = m.receber_mensagem2(&msg2).unwrap();
    assert!(
        host.pedidos(T0).is_empty(),
        "depois da mensagem 2 também não"
    );
    host.receber_mensagem3(cx, &msg3, T0).unwrap();
    assert_eq!(host.pedidos(T0).len(), 1);
}

#[test]
fn a_mensagem_1_repetida_e_descartada() {
    // A mensagem 1 do Noise XK é repetível; o host lembra a chave efêmera e recusa a cópia.
    let mut host = novo_host();
    let convite = host.convidar(T0, 600, vec![]).unwrap();
    let a = ChaveDoAparelho::gerar().unwrap();
    let (_, msg1) = Musico::iniciar(&convite, &a, "Baixo", T0).unwrap();
    assert!(host.receber_mensagem1(&msg1, T0).is_ok());
    assert!(matches!(
        host.receber_mensagem1(&msg1, T0).err(),
        Some(Erro::Protocolo(_))
    ));
}

#[test]
fn mensagem_3_adulterada_ou_atrasada_nao_gera_pedido() {
    let mut host = novo_host();
    let convite = host.convidar(T0, 600, vec![]).unwrap();
    let a = ChaveDoAparelho::gerar().unwrap();

    // adulterada: o handshake falha e a conexão é consumida (não há segunda tentativa)
    let (mut m, msg1) = Musico::iniciar(&convite, &a, "Baixo", T0).unwrap();
    let (cx, msg2) = host.receber_mensagem1(&msg1, T0).unwrap();
    let (mut msg3, _) = m.receber_mensagem2(&msg2).unwrap();
    let boa = msg3.clone();
    msg3[10] ^= 1;
    assert_eq!(
        host.receber_mensagem3(cx, &msg3, T0).err(),
        Some(Erro::Handshake)
    );
    assert!(matches!(
        host.receber_mensagem3(cx, &boa, T0),
        Err(Erro::Protocolo(_))
    ));
    assert!(host.pedidos(T0).is_empty());

    // atrasada: passou de um minuto desde a mensagem 1
    let b = ChaveDoAparelho::gerar().unwrap();
    let (mut m, msg1) = Musico::iniciar(&convite, &b, "Teclado", T0).unwrap();
    let (cx, msg2) = host.receber_mensagem1(&msg1, T0).unwrap();
    let (msg3, _) = m.receber_mensagem2(&msg2).unwrap();
    assert!(matches!(
        host.receber_mensagem3(cx, &msg3, T0 + VALIDADE_DO_HANDSHAKE + 1),
        Err(Erro::Protocolo(_))
    ));
    // e uma conexão que nunca existiu
    assert!(host.receber_mensagem3(42, &msg3, T0).is_err());
}

#[test]
fn pedido_que_o_lider_deixou_vencer_nao_e_aprovado() {
    let mut host = novo_host();
    let convite = host.convidar(T0, 600, vec![]).unwrap();
    let e = entrar(&mut host, &convite, "Baixo", T0);
    assert_eq!(
        host.aprovar(e.pedido.id, T0 + VALIDADE_DO_PEDIDO + 1).err(),
        Some(Erro::PedidoInexistente)
    );
    assert_eq!(host.membros().len(), 1);
}

// ---------------------------------------------------------------- quem fala com quem

#[test]
fn host_de_outra_banda_nao_conclui() {
    let mut a = novo_host();
    let mut b = Host::novo("Outra banda", "Android do outro líder", T0).unwrap();
    let convite_a = a.convidar(T0, 600, vec![]).unwrap();
    let _ = b.convidar(T0, 600, vec![]).unwrap();
    let ap = ChaveDoAparelho::gerar().unwrap();
    // o músico escaneou o QR da banda A, mas a mensagem 1 chega ao host da banda B
    let (_, msg1) = Musico::iniciar(&convite_a, &ap, "Baixo", T0).unwrap();
    assert_eq!(b.receber_mensagem1(&msg1, T0).err(), Some(Erro::Handshake));
}

#[test]
fn host_falso_nao_passa_para_o_musico() {
    let mut real = novo_host();
    let mut falso = novo_host();
    let convite = real.convidar(T0, 600, vec![]).unwrap();
    let _ = falso.convidar(T0, 600, vec![]).unwrap();
    let ap = ChaveDoAparelho::gerar().unwrap();

    // 1) o impostor recebe a mensagem 1 e não consegue ler (não tem a chave do host real)
    let (mut m, msg1) = Musico::iniciar(&convite, &ap, "Baixo", T0).unwrap();
    assert!(falso.receber_mensagem1(&msg1, T0).is_err());

    // 2) a mensagem 2 de OUTRO handshake (o host real falando com outro músico) não serve
    let outro = ChaveDoAparelho::gerar().unwrap();
    let (_, msg1_outro) = Musico::iniciar(&convite, &outro, "Teclado", T0).unwrap();
    let (_, msg2_alheia) = real.receber_mensagem1(&msg1_outro, T0).unwrap();
    assert_eq!(
        m.receber_mensagem2(&msg2_alheia).err(),
        Some(Erro::Handshake)
    );
    // 3) lixo também não
    assert!(m.receber_mensagem2(&[7u8; 48]).is_err());
}

#[test]
fn respostas_fora_de_ordem_ou_adulteradas_sao_recusadas() {
    let mut host = novo_host();
    let convite = host.convidar(T0, 600, vec![]).unwrap();
    let mut e = entrar(&mut host, &convite, "Baixo", T0);
    let bytes = host.aprovar(e.pedido.id, T0).unwrap();
    let mut ruim = bytes.clone();
    let meio = ruim.len() / 2;
    ruim[meio] ^= 1;
    assert!(e.musico.receber_resposta(&ruim).is_err());
    // a resposta boa ainda é a primeira que o canal vê: o Noise não avançou com a ruim
    let (f, _) = match e.musico.receber_resposta(&bytes) {
        Ok(Resposta::Aprovado(f)) => (f, ()),
        outro => panic!("{outro:?}"),
    };
    assert_eq!(f.banda_id(), host.banda_id());
    // depois de concluído, nada mais é aceito
    assert!(e.musico.receber_resposta(&bytes).is_err());
    assert!(e.musico.receber_mensagem2(&bytes).is_err());
}

// ---------------------------------------------------------------- limites de proteção

#[test]
fn limite_de_pedidos_pendentes() {
    let mut host = novo_host();
    let convite = host.convidar(T0, 600, vec![]).unwrap();
    for i in 0..PENDENTES_MAX {
        entrar(&mut host, &convite, &format!("Aparelho {i}"), T0);
    }
    let a = ChaveDoAparelho::gerar().unwrap();
    let (_, msg1) = Musico::iniciar(&convite, &a, "Mais um", T0).unwrap();
    assert!(matches!(
        host.receber_mensagem1(&msg1, T0).err(),
        Some(Erro::Limite(_))
    ));
    // o líder esvazia a fila e a porta reabre
    for p in host.pedidos(T0) {
        host.recusar(p.id, T0).unwrap();
    }
    let (_, msg1) = Musico::iniciar(&convite, &a, "Mais um", T0).unwrap();
    assert!(host.receber_mensagem1(&msg1, T0).is_ok());
}

#[test]
fn limite_de_tentativas_por_convite() {
    let mut host = novo_host();
    let convite = host.convidar(T0, 600, vec![]).unwrap();
    for i in 0..TENTATIVAS_MAX {
        let e = entrar(&mut host, &convite, &format!("A{i}"), T0);
        host.recusar(e.pedido.id, T0).unwrap(); // a fila nunca enche; só o total conta
    }
    let a = ChaveDoAparelho::gerar().unwrap();
    let (_, msg1) = Musico::iniciar(&convite, &a, "A mais", T0).unwrap();
    assert!(matches!(
        host.receber_mensagem1(&msg1, T0).err(),
        Some(Erro::Limite(_))
    ));
    // um convite novo zera a conta
    let novo = host.convidar(T0, 600, vec![]).unwrap();
    let (_, msg1) = Musico::iniciar(&novo, &a, "A mais", T0).unwrap();
    assert!(host.receber_mensagem1(&msg1, T0).is_ok());
}

#[test]
fn limite_de_handshakes_em_curso() {
    let mut host = novo_host();
    let convite = host.convidar(T0, 600, vec![]).unwrap();
    let (f, ap) = parear(&mut host, &convite, "Baixo", T0);
    for _ in 0..ANDAMENTO_MAX {
        let (_, msg1) = Musico::renovar(&f, &ap).unwrap();
        host.receber_mensagem1(&msg1, T0).unwrap();
    }
    let (_, msg1) = Musico::renovar(&f, &ap).unwrap();
    assert!(matches!(
        host.receber_mensagem1(&msg1, T0).err(),
        Some(Erro::Limite(_))
    ));
    // os handshakes que ninguém terminou vencem sozinhos
    let (_, msg1) = Musico::renovar(&f, &ap).unwrap();
    assert!(
        host.receber_mensagem1(&msg1, T0 + VALIDADE_DO_HANDSHAKE + 1)
            .is_ok()
    );
}

#[test]
fn handshake_abandonado_devolve_o_lugar_antes_de_vencer() {
    let mut host = novo_host();
    let convite = host.convidar(T0, 600, vec![]).unwrap();
    let (f, ap) = parear(&mut host, &convite, "Baixo", T0);
    let mut conexoes = Vec::new();
    for _ in 0..ANDAMENTO_MAX {
        let (_, msg1) = Musico::renovar(&f, &ap).unwrap();
        conexoes.push(host.receber_mensagem1(&msg1, T0).unwrap().0);
    }
    let cheio = |host: &mut Host| {
        let (_, msg1) = Musico::renovar(&f, &ap).unwrap();
        matches!(
            host.receber_mensagem1(&msg1, T0).err(),
            Some(Erro::Limite(_))
        )
    };
    assert!(cheio(&mut host), "a tabela está cheia");

    // As conexões caíram antes da mensagem 3: o líder devolve os lugares na hora, sem esperar
    // `VALIDADE_DO_HANDSHAKE`, e quem chega agora entra.
    assert!(host.abandonar(conexoes[0]));
    assert!(!cheio(&mut host), "um lugar voltou");
    assert!(host.abandonar(conexoes[1]));
    assert!(
        !host.abandonar(conexoes[1]),
        "abandonar duas vezes não faz nada"
    );
    assert!(!host.abandonar(0xDEAD_BEEF), "conexão que nunca existiu");
}

#[test]
fn handshake_abandonado_nao_termina_e_o_concluido_nao_se_abandona() {
    let mut host = novo_host();
    let convite = host.convidar(T0, 600, vec![]).unwrap();
    let (f, ap) = parear(&mut host, &convite, "Baixo", T0);

    // abandonado: a mensagem 3 que chega depois não encontra o handshake
    let (mut m, msg1) = Musico::renovar(&f, &ap).unwrap();
    let (cx, msg2) = host.receber_mensagem1(&msg1, T0).unwrap();
    let (msg3, _) = m.receber_mensagem2(&msg2).unwrap();
    assert!(host.abandonar(cx));
    assert!(host.receber_mensagem3(cx, &msg3, T0).is_err());

    // concluído: já saiu da tabela, não há o que abandonar
    let (mut m, msg1) = Musico::renovar(&f, &ap).unwrap();
    let (cx, msg2) = host.receber_mensagem1(&msg1, T0).unwrap();
    let (msg3, _) = m.receber_mensagem2(&msg2).unwrap();
    host.receber_mensagem3(cx, &msg3, T0).unwrap();
    assert!(!host.abandonar(cx));
}

#[test]
fn sem_convite_ativo_o_pedido_de_entrada_nao_ocupa_lugar_nenhum() {
    let mut host = novo_host();
    let convite = host.convidar(T0, 600, vec![]).unwrap();
    let (f, ap) = parear(&mut host, &convite, "Baixo", T0);
    host.encerrar_convite();
    // Muito mais tentativas do que a tabela de handshakes comporta: todas caem na mensagem 1,
    // sem guardar nada.
    for i in 0..(ANDAMENTO_MAX * 3) {
        let a = ChaveDoAparelho::gerar().unwrap();
        let (_, msg1) = Musico::iniciar(&convite, &a, &format!("Intruso {i}"), T0).unwrap();
        assert!(matches!(
            host.receber_mensagem1(&msg1, T0).err(),
            Some(Erro::ConviteEncerrado)
        ));
    }
    // A tabela continua vazia: o membro renova no máximo de handshakes em curso.
    for _ in 0..ANDAMENTO_MAX {
        let (_, msg1) = Musico::renovar(&f, &ap).unwrap();
        assert!(host.receber_mensagem1(&msg1, T0).is_ok());
    }
}

#[test]
fn nome_que_disfarca_nao_entra_pelo_pareamento() {
    let mut host = novo_host();
    let convite = host.convidar(T0, 600, vec![]).unwrap();
    let a = ChaveDoAparelho::gerar().unwrap();
    // o músico não consegue nem montar o pedido com um nome assim
    for nome in ["Jo\u{202E}ao", "Zé\u{200B}", "\u{2066}Ana"] {
        assert!(
            Musico::iniciar(&convite, &a, nome, T0).is_err(),
            "{nome:?} montou um pedido"
        );
    }
    assert!(host.pedidos(T0).is_empty());
    let (_, msg1) = Musico::iniciar(&convite, &a, "João 🎸", T0).unwrap();
    assert!(host.receber_mensagem1(&msg1, T0).is_ok());
}

#[test]
fn banda_cheia_nao_aprova_e_o_pedido_continua() {
    let mut host = novo_host();
    let convite = host.convidar(T0, 600, vec![]).unwrap();
    for i in 1..band_link::banda::MEMBROS_MAX {
        let mut e = entrar(&mut host, &convite, &format!("M{i}"), T0);
        aprovado(&mut host, &mut e, T0);
        // o convite aceita no máximo 64 inícios, e cada rodada gasta um
    }
    assert_eq!(host.membros().len(), band_link::banda::MEMBROS_MAX);
    let e = entrar(&mut host, &convite, "O 33º", T0);
    assert!(matches!(
        host.aprovar(e.pedido.id, T0).err(),
        Some(Erro::Limite(_))
    ));
    assert_eq!(host.pedidos(T0).len(), 1, "o pedido segue à espera");
}

#[test]
fn o_mesmo_aparelho_pedindo_de_novo_nao_duplica_o_membro_e_ganha_chave_nova() {
    let mut host = novo_host();
    let convite = host.convidar(T0, 600, vec![]).unwrap();
    let ap = ChaveDoAparelho::gerar().unwrap();
    let mut filiacoes = Vec::new();
    for nome in ["Baixo", "Baixo do João"] {
        let (mut m, msg1) = Musico::iniciar(&convite, &ap, nome, T0).unwrap();
        let (efeito, _) = handshake(&mut host, &mut m, &msg1, T0).unwrap();
        let bytes = host.aprovar(pedido(efeito).id, T0).unwrap();
        let Ok(Resposta::Aprovado(f)) = m.receber_resposta(&bytes) else {
            panic!("devia ter sido aprovado")
        };
        // a sessão anda nos dois sentidos com a chave desta aprovação (e enche o estado volátil
        // do host, que a aprovação seguinte tem de esquecer)
        let dg = host.selar_para(ap.publica(), b"x").unwrap();
        assert!(f.receptor().abrir(&dg).is_ok());
        let ack = f.cifra(&ap).unwrap().selar(b"ack").unwrap();
        assert_eq!(host.abrir(&ack).unwrap().membro, *ap.publica());
        filiacoes.push(f);
    }
    assert_eq!(host.membros().len(), 2);
    assert_eq!(host.membros()[1].nome, "Baixo do João");

    // a chave da segunda aprovação é outra: o que o host manda agora só abre com a filiação nova,
    // e o que a filiação velha sela o host já não aceita
    let dg = host.selar_para(ap.publica(), b"depois").unwrap();
    assert!(filiacoes[1].receptor().abrir(&dg).is_ok());
    assert_eq!(
        filiacoes[0].receptor().abrir(&dg).err(),
        Some(ErroDaSessao::NaoDecifra)
    );
    let velho = filiacoes[0].cifra(&ap).unwrap().selar(b"velho").unwrap();
    assert_eq!(host.abrir(&velho).err(), Some(ErroDaSessao::NaoDecifra));
}

// ---------------------------------------------------------------- sair e remover

#[test]
fn remover_apaga_a_chave_do_par_e_o_removido_nao_fala_nem_ouve_mais() {
    let mut host = novo_host();
    let convite = host.convidar(T0, 600, vec![]).unwrap();
    let (f_ficou, a_ficou) = parear(&mut host, &convite, "Fica", T0);
    let (f_saiu, a_saiu) = parear(&mut host, &convite, "Sai", T0);
    let versao_antes = host.credencial().unwrap().versao;

    host.remover(a_saiu.publica()).unwrap();
    assert_eq!(host.membros().len(), 2);
    assert_eq!(host.credencial().unwrap().versao, versao_antes + 1);

    // quem ficou continua com a MESMA chave: a remoção de um membro comum não gira a dos outros
    let dg = host
        .selar_para(a_ficou.publica(), b"depois da remocao")
        .unwrap();
    assert_eq!(
        f_ficou.receptor().abrir(&dg).unwrap().claro,
        b"depois da remocao"
    );
    let ack = f_ficou.cifra(&a_ficou).unwrap().selar(b"ack").unwrap();
    assert_eq!(host.abrir(&ack).unwrap().membro, *a_ficou.publica());

    // o removido: o host não sela mais para ele e não aceita o que ele manda, mesmo com a chave
    assert_eq!(
        host.selar_para(a_saiu.publica(), b"x").err(),
        Some(Erro::NaoEMembro)
    );
    let velho = f_saiu
        .cifra(&a_saiu)
        .unwrap()
        .selar(b"sou eu de novo")
        .unwrap();
    assert_eq!(host.abrir(&velho).err(), Some(ErroDaSessao::Desconhecido));
    // e a chave do par dele não abre o que o host manda a quem ficou
    assert_eq!(
        f_saiu.receptor().abrir(&dg).err(),
        Some(ErroDaSessao::NaoDecifra)
    );
    // o removido não renova: o host não o reconhece
    assert!(matches!(
        renovar(&mut host, &f_saiu, &a_saiu, T0 + 1),
        Resposta::NaoMembro
    ));
    // quem ficou renova a lista (sem o removido) e ganha uma chave de par **nova** (emenda 2):
    // a antiga, que o sucessor poderia guardar numa cópia, deixa de abrir
    let Resposta::Renovado(nova) = renovar(&mut host, &f_ficou, &a_ficou, T0 + 1) else {
        panic!("quem ficou devia renovar")
    };
    assert_eq!(nova.credencial().membros.len(), 2);
    assert_eq!(
        nova.receptor().abrir(&dg).err(),
        Some(ErroDaSessao::NaoDecifra),
        "o que foi selado com a chave velha não abre com a nova"
    );
    let depois = host
        .selar_para(a_ficou.publica(), b"com a chave nova")
        .unwrap();
    assert_eq!(
        nova.receptor().abrir(&depois).unwrap().claro,
        b"com a chave nova"
    );
    assert_eq!(
        f_ficou.receptor().abrir(&depois).err(),
        Some(ErroDaSessao::NaoDecifra)
    );
}

#[test]
fn remover_leva_junto_o_pedido_pendente_do_mesmo_aparelho() {
    let mut host = novo_host();
    let convite = host.convidar(T0, 600, vec![]).unwrap();
    let ap = ChaveDoAparelho::gerar().unwrap();
    // o aparelho entra e aprova; depois escaneia de novo e deixa um pedido pendente
    let (mut m, msg1) = Musico::iniciar(&convite, &ap, "Baixo", T0).unwrap();
    let (efeito, _) = handshake(&mut host, &mut m, &msg1, T0).unwrap();
    let bytes = host.aprovar(pedido(efeito).id, T0).unwrap();
    assert!(matches!(
        m.receber_resposta(&bytes),
        Ok(Resposta::Aprovado(_))
    ));
    let (mut m2, msg1) = Musico::iniciar(&convite, &ap, "Baixo", T0).unwrap();
    let (efeito, _) = handshake(&mut host, &mut m2, &msg1, T0).unwrap();
    let p = pedido(efeito);
    assert_eq!(host.pedidos(T0).len(), 1);

    host.remover(ap.publica()).unwrap();
    assert!(
        host.pedidos(T0).is_empty(),
        "o pedido do removido não pode sobrar"
    );
    assert_eq!(host.aprovar(p.id, T0).err(), Some(Erro::PedidoInexistente));
    assert_eq!(host.membros().len(), 1);
}

#[test]
fn o_host_nao_se_remove_e_quem_nao_e_membro_nao_sai_da_lista() {
    let mut host = novo_host();
    let propria = host.membros()[0].chave;
    assert_eq!(host.remover(&propria).err(), Some(Erro::HostNaoSai));
    assert_eq!(host.remover(&[9; 32]).err(), Some(Erro::NaoEMembro));
    assert_eq!(
        host.credencial().unwrap().versao,
        1,
        "recusas não mexem na lista"
    );
}

#[test]
fn sair_apaga_o_membro_e_a_chave_do_par() {
    let mut host = novo_host();
    let convite = host.convidar(T0, 600, vec![]).unwrap();
    let (f, ap) = parear(&mut host, &convite, "Baixo", T0);
    let versao_antes = host.credencial().unwrap().versao;

    let (mut m, msg1) = Musico::sair(&f, &ap).unwrap();
    let (efeito, _) = handshake(&mut host, &mut m, &msg1, T0 + 1).unwrap();
    let Efeito::Resposta(bytes) = efeito else {
        panic!("sair não gera pedido")
    };
    assert!(matches!(m.receber_resposta(&bytes), Ok(Resposta::Saiu)));
    assert_eq!(host.membros().len(), 1);
    assert_eq!(host.credencial().unwrap().versao, versao_antes + 1);
    // a chave do par some: o host não sela mais para ele nem aceita o que ele manda
    assert_eq!(
        host.selar_para(ap.publica(), b"x").err(),
        Some(Erro::NaoEMembro)
    );
    let ack = f.cifra(&ap).unwrap().selar(b"ack").unwrap();
    assert_eq!(host.abrir(&ack).err(), Some(ErroDaSessao::Desconhecido));
    assert!(matches!(
        renovar(&mut host, &f, &ap, T0 + 2),
        Resposta::NaoMembro
    ));
}

#[test]
fn quem_nunca_foi_membro_nao_sai_nem_renova_com_a_chave_de_outro() {
    let mut host = novo_host();
    let convite = host.convidar(T0, 600, vec![]).unwrap();
    let (f, _) = parear(&mut host, &convite, "Baixo", T0);
    // outro aparelho tenta usar a filiação roubada: a chave estática dele não está na lista
    let ladrao = ChaveDoAparelho::gerar().unwrap();
    assert!(matches!(
        renovar(&mut host, &f, &ladrao, T0),
        Resposta::NaoMembro
    ));
    let (mut m, msg1) = Musico::sair(&f, &ladrao).unwrap();
    let (efeito, _) = handshake(&mut host, &mut m, &msg1, T0).unwrap();
    let Efeito::Resposta(bytes) = efeito else {
        panic!()
    };
    assert!(matches!(
        m.receber_resposta(&bytes),
        Ok(Resposta::NaoMembro)
    ));
    assert_eq!(
        host.membros().len(),
        2,
        "o ladrão não tirou ninguém da banda"
    );
    assert_eq!(host.credencial().unwrap().versao, 2, "a lista não mexeu");
    // a filiação roubada não vira cifra para o aparelho do ladrão: a chave e a identidade andam juntas
    assert!(f.cifra(&ladrao).is_err());
}

// ---------------------------------------------------------------- a sessão entre bandas

#[test]
fn duas_bandas_na_mesma_rede_nao_se_misturam() {
    let mut a = Host::novo("Banda A", "Líder A", T0).unwrap();
    let mut b = Host::novo("Banda B", "Líder B", T0).unwrap();
    let ca = a.convidar(T0, 600, vec![]).unwrap();
    let cb = b.convidar(T0, 600, vec![]).unwrap();
    let (fa, aparelho_a) = parear(&mut a, &ca, "Baixo A", T0);
    let (fb, aparelho_b) = parear(&mut b, &cb, "Baixo B", T0);

    let dg_a = a
        .selar_para(aparelho_a.publica(), b"posicao da banda A")
        .unwrap();
    let dg_b = b
        .selar_para(aparelho_b.publica(), b"posicao da banda B")
        .unwrap();
    assert!(fa.receptor().abrir(&dg_a).is_ok());
    assert!(fb.receptor().abrir(&dg_b).is_ok());
    assert_eq!(
        fa.receptor().abrir(&dg_b).err(),
        Some(ErroDaSessao::OutraBanda)
    );
    assert_eq!(
        fb.receptor().abrir(&dg_a).err(),
        Some(ErroDaSessao::OutraBanda)
    );
}

#[test]
fn a_sessao_descarta_repeticao_e_a_execucao_nova_continua_sendo_ouvida() {
    let mut host = novo_host();
    let convite = host.convidar(T0, 600, vec![]).unwrap();
    let (f, ap) = parear(&mut host, &convite, "Baixo", T0);
    let mut recebe = f.receptor();
    let dg = host.selar_para(ap.publica(), b"1").unwrap();
    assert!(recebe.abrir(&dg).is_ok());
    assert_eq!(recebe.abrir(&dg).err(), Some(ErroDaSessao::Repetido));
    for _ in 0..100 {
        recebe
            .abrir(&host.selar_para(ap.publica(), b"x").unwrap())
            .unwrap();
    }
    // o músico reabre o app (outra execução, contador de volta a 1): continua sendo ouvido
    let aberto = host
        .abrir(&f.cifra(&ap).unwrap().selar(b"voltei").unwrap())
        .unwrap();
    assert_eq!(aberto.aberto.contador, 1);
    let outra = host
        .abrir(&f.cifra(&ap).unwrap().selar(b"de novo").unwrap())
        .unwrap();
    assert_eq!(outra.aberto.contador, 1, "cada execução tem o seu contador");
}

#[test]
fn cada_membro_so_ouve_e_so_fala_com_a_chave_do_proprio_par() {
    // A-1 da auditoria, fechado pela emenda 1: a chave de cada par é só dele.
    let mut host = novo_host();
    let convite = host.convidar(T0, 600, vec![]).unwrap();
    let (f_a, ap_a) = parear(&mut host, &convite, "A", T0);
    let (f_b, ap_b) = parear(&mut host, &convite, "B", T0);

    // o que o host manda a A não abre no receptor de B (e vice-versa)
    let para_a = host.selar_para(ap_a.publica(), b"so para A").unwrap();
    let para_b = host.selar_para(ap_b.publica(), b"so para B").unwrap();
    assert!(f_a.receptor().abrir(&para_a).is_ok());
    assert!(f_b.receptor().abrir(&para_b).is_ok());
    assert_eq!(
        f_b.receptor().abrir(&para_a).err(),
        Some(ErroDaSessao::NaoDecifra)
    );
    assert_eq!(
        f_a.receptor().abrir(&para_b).err(),
        Some(ErroDaSessao::NaoDecifra)
    );
    // o que A manda, o host atribui a A (não é uma alegação do cabeçalho)
    let de_a = host
        .abrir(&f_a.cifra(&ap_a).unwrap().selar(b"ack de A").unwrap())
        .unwrap();
    assert_eq!(&de_a.membro, ap_a.publica());
    let de_b = host
        .abrir(&f_b.cifra(&ap_b).unwrap().selar(b"ack de B").unwrap())
        .unwrap();
    assert_eq!(&de_b.membro, ap_b.publica());
    // a filiação de A não vira cifra para o aparelho de B (a chave e a identidade andam juntas)
    assert!(f_a.cifra(&ap_b).is_err());
}
