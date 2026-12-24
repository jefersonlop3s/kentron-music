//! A âncora, a autoridade, o condutor e o sucessor, de ponta a ponta e só pela API pública
//! (ADR-0037, emenda 2). Cada teste negativo existe porque a emenda promete aquela recusa.

use band_link::{
    Erro,
    autoridade::{Capacidades, Comando, Controle, Negativa, Resposta},
    banda::Papel,
    host::{Efeito, Executado, Host},
    identidade::ChaveDoAparelho,
    musico::{Filiacao, Musico, Resposta as RespostaDoPareamento},
    sessao::{Cifra, ErroDaSessao, Receptor},
};

const T0: u64 = 1_000_000;

const APROVAR: Capacidades = Capacidades::APROVAR;
const REMOVER: Capacidades = Capacidades::REMOVER;
const CONDUZIR: Capacidades = Capacidades::CONDUZIR;
const NOMEAR: Capacidades = Capacidades::NOMEAR;

/// Um aparelho de músico já pareado: guarda o que o cofre guardaria e o que a sessão usa.
struct P {
    a: ChaveDoAparelho,
    f: Filiacao,
    c: Cifra,
    r: Receptor,
}

impl P {
    fn chave(&self) -> [u8; 32] {
        *self.a.publica()
    }

    fn refazer(&mut self, f: Filiacao) {
        self.c = f.cifra(&self.a).unwrap();
        self.r = f.receptor();
        self.f = f;
    }
}

fn pedir(host: &mut Host, nome: &str) -> (Musico, ChaveDoAparelho, u64) {
    let convite = host.convidar(T0, 600, vec![]).unwrap();
    let a = ChaveDoAparelho::gerar().unwrap();
    let (mut m, msg1) = Musico::iniciar(&convite, &a, nome, T0).unwrap();
    let (cx, msg2) = host.receber_mensagem1(&msg1, T0).unwrap();
    let (msg3, _) = m.receber_mensagem2(&msg2).unwrap();
    let Efeito::Pedido(p) = host.receber_mensagem3(cx, &msg3, T0).unwrap() else {
        panic!("era para ser um pedido")
    };
    (m, a, p.id)
}

fn entrar(host: &mut Host, nome: &str) -> P {
    let (mut m, a, id) = pedir(host, nome);
    let bytes = host.aprovar(id, T0).unwrap();
    let RespostaDoPareamento::Aprovado(f) = m.receber_resposta(&bytes).unwrap() else {
        panic!("era para ser aprovado")
    };
    P {
        c: f.cifra(&a).unwrap(),
        r: f.receptor(),
        a,
        f,
    }
}

/// Uma banda com a âncora e um músico para cada nome.
fn banda(nomes: &[&str]) -> (Host, [u8; 32], Vec<P>) {
    let mut host = Host::novo("Banda do Zé", "Tablet do líder", T0).unwrap();
    let ancora = host.membros()[0].chave;
    assert_eq!(host.membros()[0].papel, Papel::Host);
    let ps = nomes.iter().map(|n| entrar(&mut host, n)).collect();
    (host, ancora, ps)
}

fn renovar(host: &mut Host, p: &mut P) {
    let (mut m, msg1) = Musico::renovar(&p.f, &p.a).unwrap();
    let (cx, msg2) = host.receber_mensagem1(&msg1, T0).unwrap();
    let (msg3, _) = m.receber_mensagem2(&msg2).unwrap();
    let Efeito::Resposta(bytes) = host.receber_mensagem3(cx, &msg3, T0).unwrap() else {
        panic!("renovar não gera pedido")
    };
    let RespostaDoPareamento::Renovado(f) = m.receber_resposta(&bytes).unwrap() else {
        panic!("era para ser renovado")
    };
    p.refazer(f);
}

fn dar(host: &mut Host, ancora: &[u8; 32], a: &P, caps: Capacidades) {
    let x = host
        .executar(
            ancora,
            Comando::Conceder {
                membro: a.chave(),
                capacidades: caps,
            },
            T0,
        )
        .unwrap();
    assert_eq!(x.resposta, Resposta::Feito);
}

/// O comando de um membro como ele vai de verdade: selado com a chave do par, aberto pela âncora,
/// executado, e a resposta selada de volta e aberta pelo membro.
fn comando(host: &mut Host, p: &mut P, c: Comando) -> (Resposta, Option<Vec<u8>>) {
    let dg =
        p.c.selar(&Controle::Comando(c).codificar().unwrap())
            .unwrap();
    let recebido = host.abrir(&dg).unwrap();
    assert_eq!(recebido.membro, p.chave(), "quem manda vem da chave do par");
    let Some(Controle::Comando(cmd)) = Controle::ler(&recebido.aberto.claro).unwrap() else {
        panic!("era para ser um comando")
    };
    let Executado {
        resposta,
        ao_pedinte,
    } = host.tratar(&recebido.membro, cmd, T0);
    let volta = host
        .selar_para(
            &recebido.membro,
            &Controle::Resposta(resposta.clone()).codificar().unwrap(),
        )
        .unwrap();
    let aberta = p.r.abrir(&volta).unwrap();
    assert_eq!(
        Controle::ler(&aberta.claro).unwrap(),
        Some(Controle::Resposta(resposta.clone()))
    );
    (resposta, ao_pedinte)
}

fn negado(r: &Resposta) -> bool {
    matches!(r, Resposta::Negado(_))
}

// ------------------------------------------------------------------ a tabela de autoridade

#[test]
fn a_ancora_tem_tudo_e_o_musico_novo_nao_tem_nada() {
    let (host, ancora, ps) = banda(&["Baixo"]);
    assert_eq!(host.capacidades_de(&ancora), Capacidades::TUDO);
    assert_eq!(host.capacidades_de(&ps[0].chave()), Capacidades::NENHUMA);
    // quem não é membro não tem nada
    assert_eq!(host.capacidades_de(&[1; 32]), Capacidades::NENHUMA);
}

#[test]
fn sem_a_capacidade_nenhum_comando_passa_e_o_estado_nao_muda() {
    let (mut host, ancora, mut ps) = banda(&["Baixo", "Teclado"]);
    let alvo = ps[1].chave();
    let (_m, _a, pedido) = pedir(&mut host, "Violão");
    let antes = host.codificar().unwrap();
    let versao = host.credencial().unwrap().versao;
    let todos = [
        Comando::ListarPedidos,
        Comando::Aprovar { pedido },
        Comando::Recusar { pedido },
        Comando::Remover { membro: alvo },
        Comando::Conceder {
            membro: alvo,
            capacidades: APROVAR,
        },
        Comando::Revogar {
            membro: alvo,
            capacidades: APROVAR,
        },
        Comando::DefinirCondutor { membro: None },
        Comando::DefinirCondutor { membro: Some(alvo) },
        Comando::DesignarSucessor { membro: Some(alvo) },
        Comando::DesignarSucessor { membro: None },
        Comando::Remover { membro: ancora },
    ];
    for c in todos {
        let (r, ao_pedinte) = comando(&mut host, &mut ps[0], c.clone());
        assert!(negado(&r), "{c:?} passou sem capacidade: {r:?}");
        assert!(ao_pedinte.is_none());
    }
    assert_eq!(host.codificar().unwrap(), antes, "o estado não pode mudar");
    assert_eq!(host.credencial().unwrap().versao, versao);
    // o pedido continua à espera
    assert_eq!(host.pedidos(T0).len(), 1);
}

#[test]
fn quem_nao_e_membro_nao_executa_nada() {
    let (mut host, _, _) = banda(&["Baixo"]);
    let intruso = [9; 32];
    assert!(matches!(
        host.executar(&intruso, Comando::ListarPedidos, T0),
        Err(Erro::NaoEMembro)
    ));
    assert!(negado(
        &host.tratar(&intruso, Comando::ListarPedidos, T0).resposta
    ));
}

#[test]
fn comando_selado_por_um_membro_nao_se_passa_por_outro() {
    let (mut host, ancora, mut ps) = banda(&["Baixo", "Teclado"]);
    let (a, b) = (ps[0].chave(), ps[1].chave());
    dar(&mut host, &ancora, &ps[0], Capacidades::TUDO.sem(NOMEAR));
    let antes = host.codificar().unwrap();

    // B tenta falar com o cabeçalho de A: o id do remetente é dado autenticado e a chave é a do par.
    let dg = ps[1]
        .c
        .selar(
            &Controle::Comando(Comando::Remover { membro: b })
                .codificar()
                .unwrap(),
        )
        .unwrap();
    let mut forjado = dg.clone();
    let id_de_a = band_link::identidade::id_do_aparelho(&a);
    forjado[17..25].copy_from_slice(&id_de_a.to_be_bytes());
    assert_eq!(
        host.abrir(&forjado).unwrap_err(),
        ErroDaSessao::NaoDecifra,
        "B não fala como A"
    );
    // e o datagrama de B, sem forjar, é de B: sem capacidade, o comando dele é negado
    let r = host.abrir(&dg).unwrap();
    assert_eq!(r.membro, b);
    assert_eq!(host.codificar().unwrap(), antes);
}

#[test]
fn a_aprovacao_delegada_leva_o_pedido_do_comando_ate_quem_pediu() {
    let (mut host, ancora, mut ps) = banda(&["Baixo"]);
    dar(&mut host, &ancora, &ps[0], APROVAR);
    let (mut novo, a_novo, pedido) = pedir(&mut host, "Violão");

    // o líder delegado vê o pedido (com o código) e aprova pelo comando selado
    let (r, _) = comando(&mut host, &mut ps[0], Comando::ListarPedidos);
    let Resposta::Pedidos(lista) = r else {
        panic!("esperava a lista, veio {r:?}")
    };
    assert_eq!(lista.len(), 1);
    assert_eq!(lista[0].id, pedido);
    assert_eq!(lista[0].nome, "Violão");
    assert_eq!(lista[0].chave, *a_novo.publica());

    let (r, ao_pedinte) = comando(&mut host, &mut ps[0], Comando::Aprovar { pedido });
    assert_eq!(r, Resposta::Feito);
    let resposta = ao_pedinte.expect("a resposta de quem pediu volta pela âncora");
    let RespostaDoPareamento::Aprovado(f) = novo.receber_resposta(&resposta).unwrap() else {
        panic!("era para ser aprovado")
    };
    assert_eq!(f.banda_id(), host.banda_id());
    assert_eq!(host.membros().len(), 3);
}

#[test]
fn a_recusa_delegada_tambem_chega_a_quem_pediu() {
    let (mut host, ancora, mut ps) = banda(&["Baixo"]);
    dar(&mut host, &ancora, &ps[0], APROVAR);
    let (mut novo, _, pedido) = pedir(&mut host, "Violão");
    let (r, ao_pedinte) = comando(&mut host, &mut ps[0], Comando::Recusar { pedido });
    assert_eq!(r, Resposta::Feito);
    assert!(matches!(
        novo.receber_resposta(&ao_pedinte.unwrap()).unwrap(),
        RespostaDoPareamento::Recusado
    ));
    assert_eq!(host.membros().len(), 2, "recusar não grava nada");
}

#[test]
fn pedido_que_nao_existe_e_negado_como_inexistente() {
    let (mut host, ancora, mut ps) = banda(&["Baixo"]);
    dar(&mut host, &ancora, &ps[0], APROVAR);
    let (r, _) = comando(&mut host, &mut ps[0], Comando::Aprovar { pedido: 42 });
    assert_eq!(r, Resposta::Negado(Negativa::Inexistente));
}

#[test]
fn a_delegacao_nao_escala_privilegio() {
    let (mut host, ancora, mut ps) = banda(&["Líder", "Vice", "Baixo"]);
    let (lider, vice, baixo) = (ps[0].chave(), ps[1].chave(), ps[2].chave());
    let chefe = APROVAR.uniao(REMOVER).uniao(NOMEAR);
    dar(&mut host, &ancora, &ps[0], chefe);
    dar(&mut host, &ancora, &ps[1], chefe);
    let antes = host.codificar().unwrap();

    // 1. ninguém se concede o que não tem nem se promove
    let (r, _) = comando(
        &mut host,
        &mut ps[0],
        Comando::Conceder {
            membro: lider,
            capacidades: CONDUZIR,
        },
    );
    assert!(negado(&r), "auto-concessão");
    // 2. não se concede o que não se tem
    let (r, _) = comando(
        &mut host,
        &mut ps[0],
        Comando::Conceder {
            membro: baixo,
            capacidades: CONDUZIR,
        },
    );
    assert!(negado(&r), "concedeu o que não tinha");
    // 3. dois líderes iguais não mexem um no outro
    for c in [
        Comando::Remover { membro: vice },
        Comando::Revogar {
            membro: vice,
            capacidades: NOMEAR,
        },
        Comando::Conceder {
            membro: vice,
            capacidades: APROVAR,
        },
    ] {
        let (r, _) = comando(&mut host, &mut ps[0], c.clone());
        assert!(negado(&r), "{c:?} entre pares");
    }
    // 4. ninguém mexe na âncora
    for c in [
        Comando::Remover { membro: ancora },
        Comando::Revogar {
            membro: ancora,
            capacidades: NOMEAR,
        },
        Comando::Conceder {
            membro: ancora,
            capacidades: APROVAR,
        },
    ] {
        let (r, _) = comando(&mut host, &mut ps[0], c.clone());
        assert!(negado(&r), "{c:?} sobre a âncora");
    }
    assert_eq!(
        host.codificar().unwrap(),
        antes,
        "nada disso pode ter valido"
    );

    // 5. o que pode: conceder a quem tem menos, só o que se tem
    let (r, _) = comando(
        &mut host,
        &mut ps[0],
        Comando::Conceder {
            membro: baixo,
            capacidades: APROVAR,
        },
    );
    assert_eq!(r, Resposta::Feito);
    assert_eq!(host.capacidades_de(&baixo), APROVAR);
    // 6. quem recebeu APROVAR não nomeia (não tem NOMEAR) nem escala
    let (r, _) = comando(
        &mut host,
        &mut ps[2],
        Comando::Conceder {
            membro: baixo,
            capacidades: NOMEAR,
        },
    );
    assert!(negado(&r));
    assert_eq!(host.capacidades_de(&baixo), APROVAR);
    // 7. o líder tira do que está abaixo dele
    let (r, _) = comando(
        &mut host,
        &mut ps[0],
        Comando::Revogar {
            membro: baixo,
            capacidades: APROVAR,
        },
    );
    assert_eq!(r, Resposta::Feito);
    assert_eq!(host.capacidades_de(&baixo), Capacidades::NENHUMA);
}

#[test]
fn qualquer_um_abdica_do_que_tem_sem_pedir_licenca() {
    let (mut host, ancora, mut ps) = banda(&["Líder"]);
    let lider = ps[0].chave();
    dar(&mut host, &ancora, &ps[0], APROVAR.uniao(NOMEAR));
    let (r, _) = comando(
        &mut host,
        &mut ps[0],
        Comando::Revogar {
            membro: lider,
            capacidades: NOMEAR,
        },
    );
    assert_eq!(r, Resposta::Feito);
    assert_eq!(host.capacidades_de(&lider), APROVAR);
    // sem NOMEAR, não volta a conceder
    let (r, _) = comando(
        &mut host,
        &mut ps[0],
        Comando::Conceder {
            membro: lider,
            capacidades: NOMEAR,
        },
    );
    assert!(negado(&r));
}

#[test]
fn quem_remove_precisa_de_remover_e_o_removido_perde_tudo() {
    let (mut host, ancora, mut ps) = banda(&["Líder", "Baixo"]);
    let (lider, baixo) = (ps[0].chave(), ps[1].chave());
    // quem só aprova não remove
    dar(&mut host, &ancora, &ps[0], APROVAR);
    let (r, _) = comando(&mut host, &mut ps[0], Comando::Remover { membro: baixo });
    assert!(negado(&r));
    // a regra é conservadora: quem remove precisa ter **tudo** o que o removido tem, e mais
    dar(&mut host, &ancora, &ps[0], REMOVER.uniao(CONDUZIR));
    dar(&mut host, &ancora, &ps[1], CONDUZIR);
    host.definir_condutor(Some(baixo)).unwrap();

    let versao = host.credencial().unwrap().versao;
    let (r, _) = comando(&mut host, &mut ps[0], Comando::Remover { membro: baixo });
    assert_eq!(r, Resposta::Feito);
    assert_eq!(host.credencial().unwrap().versao, versao + 1);
    assert_eq!(host.capacidades_de(&baixo), Capacidades::NENHUMA);
    assert_eq!(
        host.condutor(),
        None,
        "o condutor removido devolve a condução à âncora"
    );
    // o removido não fala mais
    let dg = ps[1].c.selar(b"{}").unwrap();
    assert_eq!(host.abrir(&dg).unwrap_err(), ErroDaSessao::Desconhecido);
    // e quem fica continua com o que tinha
    assert_eq!(
        host.capacidades_de(&lider),
        APROVAR.uniao(REMOVER).uniao(CONDUZIR)
    );
}

#[test]
fn quem_remove_nao_alcanca_quem_tem_o_que_ele_nao_tem() {
    let (mut host, ancora, mut ps) = banda(&["Líder", "Baixo"]);
    let baixo = ps[1].chave();
    dar(&mut host, &ancora, &ps[0], REMOVER);
    dar(&mut host, &ancora, &ps[1], CONDUZIR);
    let (r, _) = comando(&mut host, &mut ps[0], Comando::Remover { membro: baixo });
    assert!(
        negado(&r),
        "o líder não tem CONDUZIR: não está acima do baixo"
    );
    assert!(host.membros().iter().any(|m| m.chave == baixo));
}

#[test]
fn o_aparelho_que_sai_e_volta_nao_herda_as_capacidades() {
    let (mut host, ancora, ps) = banda(&["Baixo"]);
    let baixo = ps[0].chave();
    dar(&mut host, &ancora, &ps[0], APROVAR.uniao(CONDUZIR));
    host.remover(&baixo).unwrap();
    // o mesmo aparelho pede de novo e é aprovado
    let convite = host.convidar(T0, 600, vec![]).unwrap();
    let (mut m, msg1) = Musico::iniciar(&convite, &ps[0].a, "Baixo", T0).unwrap();
    let (cx, msg2) = host.receber_mensagem1(&msg1, T0).unwrap();
    let (msg3, _) = m.receber_mensagem2(&msg2).unwrap();
    let Efeito::Pedido(p) = host.receber_mensagem3(cx, &msg3, T0).unwrap() else {
        panic!("era para ser um pedido")
    };
    host.aprovar(p.id, T0).unwrap();
    assert_eq!(host.capacidades_de(&baixo), Capacidades::NENHUMA);
}

// ------------------------------------------------------------------ o condutor

#[test]
fn a_ancora_conduz_por_padrao_e_publica_para_todos() {
    let (mut host, _, mut ps) = banda(&["Baixo", "Teclado"]);
    assert_eq!(host.condutor(), None);
    let saida = host.publicar(br#"{"t":"pos","i":4}"#).unwrap();
    assert_eq!(saida.len(), 2);
    for s in saida {
        let p = ps.iter_mut().find(|p| p.chave() == s.membro).unwrap();
        assert_eq!(
            p.r.abrir(&s.datagrama).unwrap().claro,
            br#"{"t":"pos","i":4}"#
        );
    }
}

#[test]
fn o_condutor_publica_a_ancora_reemite_e_so_ele_pode() {
    let (mut host, ancora, mut ps) = banda(&["Baixo", "Teclado", "Violão"]);
    let (a, b) = (ps[0].chave(), ps[1].chave());
    dar(&mut host, &ancora, &ps[0], CONDUZIR);
    host.definir_condutor(Some(a)).unwrap();
    assert_eq!(host.condutor(), Some(a));

    // a âncora não publica enquanto outro conduz
    assert!(matches!(host.publicar(b"x"), Err(Erro::SemPermissao(_))));
    // quem não é o condutor não publica: nem a mensagem selada por ele vira publicação
    let dg = ps[1].c.selar(b"{\"t\":\"pos\"}").unwrap();
    let r = host.abrir(&dg).unwrap();
    assert_eq!(r.membro, b);
    assert!(matches!(
        host.reemitir(&r.membro, &r.aberto.claro),
        Err(Erro::SemPermissao(_))
    ));

    // o condutor publica; a âncora refaz o selo para os outros dois, não para ele
    let dg = ps[0].c.selar(br#"{"t":"pos","i":9}"#).unwrap();
    let r = host.abrir(&dg).unwrap();
    assert_eq!(r.membro, a);
    let saida = host.reemitir(&r.membro, &r.aberto.claro).unwrap();
    assert_eq!(saida.len(), 2);
    assert!(saida.iter().all(|s| s.membro != a));
    for s in saida {
        let p = ps.iter_mut().find(|p| p.chave() == s.membro).unwrap();
        assert_eq!(
            p.r.abrir(&s.datagrama).unwrap().claro,
            br#"{"t":"pos","i":9}"#
        );
    }
}

#[test]
fn o_condutor_que_some_passa_a_batuta_ao_proximo_que_pode_conduzir() {
    let (mut host, ancora, mut ps) = banda(&["Baixo", "Teclado", "Violão", "Bateria"]);
    let (a, b, c, d) = (ps[0].chave(), ps[1].chave(), ps[2].chave(), ps[3].chave());
    for i in [0, 1, 3] {
        dar(&mut host, &ancora, &ps[i], CONDUZIR); // o Violão não pode conduzir
    }
    host.definir_condutor(Some(a)).unwrap();

    // o Baixo some: quem vem na lista e pode conduzir é o Teclado
    assert_eq!(host.falhar_condutor(&[a]).unwrap(), Some(b));
    assert_eq!(host.condutor(), Some(b));
    // o Teclado some também: o Violão não pode conduzir, então é a Bateria
    assert_eq!(host.falhar_condutor(&[a, b]).unwrap(), Some(d));
    // só o Violão está de pé e não conduz: a condução volta à âncora, que publica de novo
    assert_eq!(host.falhar_condutor(&[a, b, d]).unwrap(), None);
    assert_eq!(host.condutor(), None);
    assert_eq!(host.publicar(b"x").unwrap().len(), 4);
    // sem condutor membro não há o que falhar
    assert!(matches!(host.falhar_condutor(&[a]), Err(Erro::Condutor(_))));

    // as chaves não mudaram: o Violão ainda abre o que a âncora sela para ele
    let dg = host.selar_para(&c, b"{}").unwrap();
    assert!(ps[2].r.abrir(&dg).is_ok());
}

#[test]
fn o_condutor_so_falha_se_estiver_entre_os_ausentes() {
    let (mut host, ancora, ps) = banda(&["Baixo", "Teclado"]);
    let (a, b) = (ps[0].chave(), ps[1].chave());
    dar(&mut host, &ancora, &ps[0], CONDUZIR);
    dar(&mut host, &ancora, &ps[1], CONDUZIR);
    host.definir_condutor(Some(a)).unwrap();
    let antes = host.codificar().unwrap();
    // o transporte viu o Teclado calar, mas quem conduz é o Baixo: nada muda
    assert!(matches!(host.falhar_condutor(&[b]), Err(Erro::Condutor(_))));
    assert!(matches!(host.falhar_condutor(&[]), Err(Erro::Condutor(_))));
    assert_eq!(host.condutor(), Some(a));
    assert_eq!(host.codificar().unwrap(), antes, "o estado não muda");
}

#[test]
fn o_aviso_do_condutor_chega_a_cada_musico_selado_com_a_chave_dele() {
    let (mut host, ancora, mut ps) = banda(&["Baixo", "Teclado", "Violão"]);
    let (a, b) = (ps[0].chave(), ps[1].chave());
    dar(&mut host, &ancora, &ps[0], CONDUZIR);
    dar(&mut host, &ancora, &ps[1], CONDUZIR);
    host.definir_condutor(Some(a)).unwrap();

    let avisos = host.avisar_condutor().unwrap();
    assert_eq!(avisos.len(), 3, "um por músico, o condutor inclusive");
    for aviso in &avisos {
        let p = ps.iter_mut().find(|p| p.chave() == aviso.membro).unwrap();
        let claro = p.r.abrir(&aviso.datagrama).unwrap().claro;
        assert_eq!(
            Controle::ler(&claro).unwrap(),
            Some(Controle::Condutor(Some(a)))
        );
    }
    // o aviso selado para um não abre para outro
    let para_o_baixo = avisos.iter().find(|s| s.membro == a).unwrap();
    assert!(ps[1].r.abrir(&para_o_baixo.datagrama).is_err());

    // depois do failover o aviso leva o condutor novo
    host.falhar_condutor(&[a]).unwrap();
    for aviso in host.avisar_condutor().unwrap() {
        let p = ps.iter_mut().find(|p| p.chave() == aviso.membro).unwrap();
        let claro = p.r.abrir(&aviso.datagrama).unwrap().claro;
        assert_eq!(
            Controle::ler(&claro).unwrap(),
            Some(Controle::Condutor(Some(b)))
        );
    }
}

#[test]
fn trocar_o_condutor_nao_mexe_nas_chaves() {
    let (mut host, ancora, mut ps) = banda(&["Baixo", "Teclado"]);
    let (a, b) = (ps[0].chave(), ps[1].chave());
    dar(&mut host, &ancora, &ps[0], CONDUZIR);
    dar(&mut host, &ancora, &ps[1], CONDUZIR);
    host.definir_condutor(Some(a)).unwrap();
    // a mensagem de B, selada **antes** da troca, ainda abre depois dela: a chave é a mesma
    let antes = ps[1].c.selar(b"antes").unwrap();
    host.definir_condutor(Some(b)).unwrap();
    assert_eq!(host.abrir(&antes).unwrap().aberto.claro, b"antes");
    assert_eq!(host.condutor(), Some(b));
    // a falha do condutor: a âncora retoma, e a quem sobra a batuta é decisão de quem nomeia
    host.definir_condutor(None).unwrap();
    assert!(host.publicar(b"x").is_ok());
    assert!(matches!(
        host.reemitir(&b, b"x"),
        Err(Erro::SemPermissao(_))
    ));
}

#[test]
fn so_quem_pode_conduzir_vira_condutor() {
    let (mut host, ancora, ps) = banda(&["Baixo"]);
    let a = ps[0].chave();
    assert!(matches!(
        host.definir_condutor(Some(a)),
        Err(Erro::SemPermissao(_))
    ));
    assert!(matches!(
        host.definir_condutor(Some([5; 32])),
        Err(Erro::NaoEMembro)
    ));
    // a âncora não é "membro" para conduzir: devolver a condução é `None`
    assert!(matches!(
        host.definir_condutor(Some(ancora)),
        Err(Erro::NaoEMembro)
    ));
    assert_eq!(host.condutor(), None);
}

#[test]
fn o_condutor_passa_a_batuta_sem_ter_nomear_mas_so_para_quem_pode_conduzir() {
    let (mut host, ancora, mut ps) = banda(&["Baixo", "Teclado", "Violão"]);
    let (a, b, c) = (ps[0].chave(), ps[1].chave(), ps[2].chave());
    for p in &ps[..2] {
        dar(&mut host, &ancora, p, CONDUZIR);
    }
    host.definir_condutor(Some(a)).unwrap();

    // C não é condutor nem nomeia
    let (r, _) = comando(
        &mut host,
        &mut ps[2],
        Comando::DefinirCondutor { membro: Some(b) },
    );
    assert!(negado(&r));
    assert_eq!(host.condutor(), Some(a));
    // A passa para quem não pode conduzir: negado
    let (r, _) = comando(
        &mut host,
        &mut ps[0],
        Comando::DefinirCondutor { membro: Some(c) },
    );
    assert!(negado(&r));
    assert_eq!(host.condutor(), Some(a));
    // A passa para B: feito
    let (r, _) = comando(
        &mut host,
        &mut ps[0],
        Comando::DefinirCondutor { membro: Some(b) },
    );
    assert_eq!(r, Resposta::Feito);
    assert_eq!(host.condutor(), Some(b));
    // A já não é o condutor: não passa mais nada
    let (r, _) = comando(
        &mut host,
        &mut ps[0],
        Comando::DefinirCondutor { membro: None },
    );
    assert!(negado(&r));
}

#[test]
fn tirar_a_capacidade_de_conduzir_devolve_a_conducao() {
    let (mut host, ancora, ps) = banda(&["Baixo"]);
    let a = ps[0].chave();
    dar(&mut host, &ancora, &ps[0], CONDUZIR.uniao(APROVAR));
    host.definir_condutor(Some(a)).unwrap();
    host.executar(
        &ancora,
        Comando::Revogar {
            membro: a,
            capacidades: CONDUZIR,
        },
        T0,
    )
    .unwrap();
    assert_eq!(host.condutor(), None);
    assert_eq!(host.capacidades_de(&a), APROVAR);
}

// ------------------------------------------------------------------ a rotação da chave do par

#[test]
fn cada_renovacao_troca_a_chave_do_par_e_a_velha_deixa_de_abrir() {
    let (mut host, _, mut ps) = banda(&["Baixo", "Teclado"]);
    let mut velha_cifra = ps[0].f.cifra(&ps[0].a).unwrap();
    let mut velho_receptor = ps[0].f.receptor();

    renovar(&mut host, &mut ps[0]);

    // o que a chave velha selava não abre mais na âncora
    let dg = velha_cifra.selar(b"{}").unwrap();
    assert_eq!(host.abrir(&dg).unwrap_err(), ErroDaSessao::NaoDecifra);
    // o que a âncora sela agora não abre com a chave velha
    let dg = host.selar_para(&ps[0].chave(), b"{}").unwrap();
    assert_eq!(
        velho_receptor.abrir(&dg).unwrap_err(),
        ErroDaSessao::NaoDecifra
    );
    // a chave nova funciona nos dois sentidos
    let ida = ps[0].c.selar(b"ida").unwrap();
    assert_eq!(host.abrir(&ida).unwrap().aberto.claro, b"ida");
    let volta = host.selar_para(&ps[0].chave(), b"volta").unwrap();
    assert_eq!(ps[0].r.abrir(&volta).unwrap().claro, b"volta");
    // a renovação de A não tocou na chave de B
    let dg = ps[1].c.selar(b"b").unwrap();
    assert_eq!(host.abrir(&dg).unwrap().aberto.claro, b"b");
}

#[test]
fn girar_todas_as_chaves_invalida_todas_e_cada_um_busca_a_sua_renovando() {
    let (mut host, _, mut ps) = banda(&["Baixo", "Teclado"]);
    host.girar_chaves().unwrap();
    for p in &mut ps {
        let dg = p.c.selar(b"{}").unwrap();
        assert_eq!(host.abrir(&dg).unwrap_err(), ErroDaSessao::NaoDecifra);
        renovar(&mut host, p);
        let dg = p.c.selar(b"ok").unwrap();
        assert_eq!(host.abrir(&dg).unwrap().aberto.claro, b"ok");
    }
}

#[test]
fn girar_a_chave_de_um_so_nao_mexe_nas_outras() {
    let (mut host, ancora, mut ps) = banda(&["Baixo", "Teclado"]);
    host.girar_chave(&ps[0].chave()).unwrap();
    let dg = ps[0].c.selar(b"{}").unwrap();
    assert_eq!(host.abrir(&dg).unwrap_err(), ErroDaSessao::NaoDecifra);
    let dg = ps[1].c.selar(b"b").unwrap();
    assert_eq!(host.abrir(&dg).unwrap().aberto.claro, b"b");
    // a âncora e quem não é membro não têm chave de par para girar
    assert!(host.girar_chave(&ancora).is_err());
    assert!(matches!(host.girar_chave(&[3; 32]), Err(Erro::NaoEMembro)));
}

#[test]
fn quem_foi_removido_nao_renova() {
    let (mut host, _, ps) = banda(&["Baixo"]);
    host.remover(&ps[0].chave()).unwrap();
    let (mut m, msg1) = Musico::renovar(&ps[0].f, &ps[0].a).unwrap();
    let (cx, msg2) = host.receber_mensagem1(&msg1, T0).unwrap();
    let (msg3, _) = m.receber_mensagem2(&msg2).unwrap();
    let Efeito::Resposta(bytes) = host.receber_mensagem3(cx, &msg3, T0).unwrap() else {
        panic!("renovar não gera pedido")
    };
    assert!(matches!(
        m.receber_resposta(&bytes).unwrap(),
        RespostaDoPareamento::NaoMembro
    ));
}

// ------------------------------------------------------------------ o sucessor

/// A banda com o sucessor designado (o último músico), a cópia entregue e conferida.
struct ComSucessor {
    host: Host,
    ancora: [u8; 32],
    ps: Vec<P>,
    copia: Vec<u8>,
}

fn com_sucessor() -> ComSucessor {
    let (mut host, ancora, mut ps) = banda(&["Baixo", "Teclado", "Sucessora"]);
    dar(&mut host, &ancora, &ps[0], APROVAR.uniao(CONDUZIR));
    host.designar_sucessor(Some(ps[2].chave())).unwrap();
    assert!(host.precisa_de_copia());
    let dg = host.copia_para_sucessor().unwrap();
    assert!(!host.precisa_de_copia());
    let aberto = ps[2].r.abrir(&dg).unwrap();
    let Some(Controle::Copia(copia)) = Controle::ler(&aberto.claro).unwrap() else {
        panic!("era para ser a cópia")
    };
    Host::conferir_copia(&copia, &ps[2].a, &ps[2].f).unwrap();
    ComSucessor {
        host,
        ancora,
        ps,
        copia,
    }
}

#[test]
fn a_copia_e_segredo_so_o_sucessor_abre_e_so_ele_assume() {
    let ComSucessor {
        mut host,
        ps,
        copia,
        ..
    } = com_sucessor();
    // a cópia selada para a sucessora não abre com a chave de outro músico
    let dg = host.copia_para_sucessor().unwrap();
    let mut de_outro = ps[0].f.receptor();
    assert_eq!(de_outro.abrir(&dg).unwrap_err(), ErroDaSessao::NaoDecifra);
    // o fio não deixa o conteúdo à vista (a semente da banda e as chaves vão cifradas)
    assert!(!dg.windows(16).any(|w| w == &copia[24..40]));

    // quem tem os bytes mas não é o sucessor não assume
    for p in &ps[..2] {
        assert!(matches!(
            Host::assumir(&copia, &p.a, &p.f),
            Err(Erro::Sucessao(_))
        ));
        assert!(matches!(
            Host::conferir_copia(&copia, &p.a, &p.f),
            Err(Erro::Sucessao(_))
        ));
    }
    // cópia cortada ou adulterada não vira âncora
    for n in [0, 1, copia.len() / 2, copia.len() - 1] {
        assert!(
            Host::assumir(&copia[..n], &ps[2].a, &ps[2].f).is_err(),
            "cortada em {n}"
        );
    }
    let mut ruim = copia.clone();
    ruim.push(0);
    assert!(
        Host::assumir(&ruim, &ps[2].a, &ps[2].f).is_err(),
        "com sobra"
    );
    let mut ruim = copia.clone();
    ruim[0] ^= 0xFF; // versão do estado
    assert!(Host::assumir(&ruim, &ps[2].a, &ps[2].f).is_err());
}

#[test]
fn a_copia_de_outra_banda_nao_serve() {
    let ComSucessor { ps, .. } = com_sucessor();
    let outra = com_sucessor();
    // a cópia da outra banda, com a filiação desta
    assert!(matches!(
        Host::assumir(&outra.copia, &ps[2].a, &ps[2].f),
        Err(Erro::Sucessao(_))
    ));
}

#[test]
fn o_sucessor_assume_a_mesma_banda_com_a_geracao_acima() {
    let ComSucessor {
        host, ps, copia, ..
    } = com_sucessor();
    let mut ps = ps;
    let nova = Host::assumir(&copia, &ps[2].a, &ps[2].f).unwrap();
    assert_eq!(host.geracao(), 1);
    assert_eq!(nova.geracao(), 2);
    assert_eq!(nova.banda_id(), host.banda_id());
    assert!(!nova.rebaixado());
    assert_eq!(nova.sucessor(), None, "a nova âncora designa o próximo");

    // a lista: a âncora é a sucessora (com o nome dela); a antiga âncora e a sucessora não são
    // mais músicos; os outros continuam
    let membros = nova.membros();
    assert_eq!(membros.len(), 3);
    let ancora_na_lista = membros.iter().find(|m| m.papel == Papel::Host).unwrap();
    assert_eq!(ancora_na_lista.nome, "Sucessora");
    assert!(membros.iter().all(|m| m.chave != ps[2].chave()));
    // a nova credencial tem versão maior e assinatura da mesma banda
    let cred = nova.credencial().unwrap();
    assert!(cred.versao > host.credencial().unwrap().versao);
    assert_eq!(cred.banda_id, host.banda_id());

    // as capacidades vão na cópia: quem aprovava continua aprovando e conduzindo
    assert_eq!(nova.capacidades_de(&ps[0].chave()), APROVAR.uniao(CONDUZIR));

    // os membros seguem com as chaves que têm: falam com a nova âncora sem renovar nada
    let mut nova = nova;
    for p in &mut ps[..2] {
        let dg = nova.selar_para(&p.chave(), b"{\"t\":\"ola\"}").unwrap();
        let aberto = p.r.abrir(&dg).unwrap();
        assert_eq!(aberto.geracao, 2);
        assert_eq!(p.f.geracao(), 2, "o membro aprendeu a geração nova");
        // e o que ele manda agora leva a geração nova
        let ida = p.c.selar(b"ack").unwrap();
        let r = nova.abrir(&ida).unwrap();
        assert_eq!(r.membro, p.chave());
        assert_eq!(r.aberto.geracao, 2);
    }
}

#[test]
fn o_membro_descarta_a_ancora_antiga_depois_de_ouvir_a_nova() {
    let ComSucessor {
        mut host,
        ps,
        copia,
        ..
    } = com_sucessor();
    let mut ps = ps;
    let mut nova = Host::assumir(&copia, &ps[2].a, &ps[2].f).unwrap();
    let a = ps[0].chave();

    // antes de ouvir a nova, o membro ainda aceita a âncora de geração 1
    let velha_1 = host.selar_para(&a, b"{\"t\":\"velha\"}").unwrap();
    let nova_1 = nova.selar_para(&a, b"{\"t\":\"nova\"}").unwrap();
    // ouve a nova primeiro: a geração sobe para 2
    ps[0].r.abrir(&nova_1).unwrap();
    // agora a antiga, que ainda fala, é descartada — mesmo sendo um datagrama autêntico
    assert_eq!(
        ps[0].r.abrir(&velha_1).unwrap_err(),
        ErroDaSessao::GeracaoAntiga
    );
    let velha_2 = host.selar_para(&a, b"{\"t\":\"velha\"}").unwrap();
    assert_eq!(
        ps[0].r.abrir(&velha_2).unwrap_err(),
        ErroDaSessao::GeracaoAntiga
    );
    // quem ainda não ouviu a nova segue aceitando a velha: não há relógio em comum
    let b = ps[1].chave();
    let velha_b = host.selar_para(&b, b"{\"t\":\"velha\"}").unwrap();
    assert!(ps[1].r.abrir(&velha_b).is_ok());
}

#[test]
fn a_ancora_rebaixada_sem_musicos_ainda_recusa_o_aviso_do_condutor() {
    // a sucessora leva uma cópia que ficou velha: a âncora a removeu depois e não tem mais músico
    let (mut host, _ancora, mut ps) = banda(&["Sucessora"]);
    let s = ps[0].chave();
    host.designar_sucessor(Some(s)).unwrap();
    let dg = host.copia_para_sucessor().unwrap();
    let aberto = ps[0].r.abrir(&dg).unwrap();
    let Some(Controle::Copia(copia)) = Controle::ler(&aberto.claro).unwrap() else {
        panic!("era para ser a cópia")
    };
    host.remover(&s).unwrap();
    assert!(host.membros().iter().all(|m| m.papel != Papel::Musico));

    let nova = Host::assumir(&copia, &ps[0].a, &ps[0].f).unwrap();
    host.observar_geracao(&nova.prova_de_geracao()).unwrap();
    assert!(host.rebaixado());
    // sem músico para selar, só a guarda da própria operação recusa
    assert!(matches!(host.avisar_condutor(), Err(Erro::Superado)));
    assert!(matches!(host.falhar_condutor(&[s]), Err(Erro::Superado)));
}

#[test]
fn a_ancora_antiga_se_rebaixa_quando_um_membro_traz_a_geracao_nova() {
    let ComSucessor {
        mut host,
        ps,
        copia,
        ..
    } = com_sucessor();
    let mut ps = ps;
    let mut nova = Host::assumir(&copia, &ps[2].a, &ps[2].f).unwrap();
    let (a, b) = (ps[0].chave(), ps[1].chave());

    // A ouve a âncora nova e depois fala com a antiga: o cabeçalho traz a geração 2, que é só dica
    let dg = nova.selar_para(&a, b"{}").unwrap();
    ps[0].r.abrir(&dg).unwrap();
    let ida = ps[0].c.selar(b"{\"t\":\"ack\"}").unwrap();
    let recebido = host.abrir(&ida).unwrap();
    assert_eq!(recebido.aberto.geracao, 2);
    assert!(!host.rebaixado(), "o cabeçalho sozinho não rebaixa");
    // o que rebaixa é a prova que só a âncora nova (com a chave da banda) sabe fazer
    host.observar_geracao(&nova.prova_de_geracao()).unwrap();
    assert!(host.rebaixado());

    // rebaixada, a antiga não opera mais: nada sai, nada entra, nada se decide
    assert_eq!(
        host.abrir(&ps[1].c.selar(b"{}").unwrap()).unwrap_err(),
        ErroDaSessao::Superado
    );
    assert!(matches!(host.selar_para(&b, b"x"), Err(Erro::Superado)));
    assert!(matches!(host.publicar(b"x"), Err(Erro::Superado)));
    assert!(matches!(host.reemitir(&a, b"x"), Err(Erro::Superado)));
    assert!(matches!(
        host.convidar(T0, 600, vec![]),
        Err(Erro::Superado)
    ));
    assert!(matches!(host.remover(&b), Err(Erro::Superado)));
    assert!(matches!(host.girar_chaves(), Err(Erro::Superado)));
    assert!(matches!(host.copia_para_sucessor(), Err(Erro::Superado)));
    assert!(matches!(host.designar_sucessor(None), Err(Erro::Superado)));
    assert!(matches!(host.definir_condutor(None), Err(Erro::Superado)));
    assert!(matches!(host.falhar_condutor(&[a]), Err(Erro::Superado)));
    assert!(matches!(host.avisar_condutor(), Err(Erro::Superado)));
    assert!(matches!(
        host.executar(&a, Comando::ListarPedidos, T0),
        Err(Erro::Superado)
    ));
    assert_eq!(
        host.tratar(&a, Comando::ListarPedidos, T0).resposta,
        Resposta::Negado(Negativa::Superado)
    );
}

#[test]
fn um_membro_com_a_geracao_inventada_nao_derruba_a_ancora() {
    use std::sync::{Arc, atomic::AtomicU32};
    let (mut host, _, mut ps) = banda(&["Baixo", "Teclado"]);
    // o app de um membro alterado sela com a chave do PRÓPRIO par e a geração que quiser
    let mut inventada = ps[0]
        .f
        .cifra(&ps[0].a)
        .unwrap()
        .com_geracao(Arc::new(AtomicU32::new(u32::MAX)));
    let dg = inventada.selar(b"{}").unwrap();
    // a geração do cabeçalho é só dica para o transporte: o datagrama autêntico é aberto...
    let recebido = host.abrir(&dg).unwrap();
    assert_eq!(recebido.aberto.geracao, u32::MAX);
    // ...e a âncora segue operando para todos (quem não tem capacidade não a desliga)
    assert!(!host.rebaixado());
    assert!(host.selar_para(&ps[1].chave(), b"x").is_ok());
    assert!(host.abrir(&ps[1].c.selar(b"{}").unwrap()).is_ok());
    assert!(host.convidar(T0, 600, vec![]).is_ok());
}

#[test]
fn so_a_prova_assinada_pela_banda_rebaixa_a_ancora() {
    let ComSucessor {
        mut host,
        ps,
        copia,
        ..
    } = com_sucessor();
    let mut ps = ps;
    let nova = Host::assumir(&copia, &ps[2].a, &ps[2].f).unwrap();
    let boa = nova.prova_de_geracao();
    assert_eq!(boa.len(), 4 + 64);

    // a mesma geração, e uma que não supera a minha, não rebaixam (prova verdadeira da geração 1)
    host.observar_geracao(&host.prova_de_geracao()).unwrap();
    assert!(!host.rebaixado(), "a mesma geração não rebaixa");

    // um membro não tem a chave da banda: a geração que ele escreve vem com uma assinatura que não é
    // da banda, e não vale
    let mut de_membro = boa.clone();
    de_membro[4..].copy_from_slice(&[7; 64]);
    assert!(matches!(
        host.observar_geracao(&de_membro),
        Err(Erro::Sucessao(_))
    ));
    // a geração trocada depois de assinada não confere
    let mut trocada = boa.clone();
    trocada[3] = 99;
    assert!(matches!(
        host.observar_geracao(&trocada),
        Err(Erro::Sucessao(_))
    ));
    // a prova de OUTRA banda, de geração maior e bem assinada pela chave dela, não vale aqui
    let outra = com_sucessor();
    let nova_da_outra = Host::assumir(&outra.copia, &outra.ps[2].a, &outra.ps[2].f).unwrap();
    assert_eq!(nova_da_outra.geracao(), 2);
    assert!(matches!(
        host.observar_geracao(&nova_da_outra.prova_de_geracao()),
        Err(Erro::Sucessao(_))
    ));
    assert!(!host.rebaixado());
    // malformada: curta, com sobra
    assert!(host.observar_geracao(&boa[..10]).is_err());
    let mut longa = boa.clone();
    longa.push(0);
    assert!(host.observar_geracao(&longa).is_err());
    assert!(!host.rebaixado(), "nenhuma delas mudou nada");

    // a verdadeira rebaixa, e a antiga deixa de operar
    host.observar_geracao(&boa).unwrap();
    assert!(host.rebaixado());
    assert!(
        host.abrir(&ps[0].c.selar(b"{}").unwrap()).is_err(),
        "rebaixada, a âncora não abre mais nada"
    );
}

#[test]
fn a_geracao_no_cabecalho_e_autenticada() {
    let ComSucessor { ps, copia, .. } = com_sucessor();
    let mut nova = Host::assumir(&copia, &ps[2].a, &ps[2].f).unwrap();
    let a = ps[0].chave();
    let dg = nova.selar_para(&a, b"{}").unwrap();
    // gerações 2 → 3 no cabeçalho: um atacante não consegue subir a geração de um membro
    // adulterando um datagrama (nem rebaixar a âncora fazendo o membro mandar o que não mandou)
    let mut p = ps;
    let mut forjado = dg.clone();
    let fim_da_geracao = 17 + 8 + 8 + 8 + 4;
    forjado[fim_da_geracao - 1] ^= 1;
    assert_eq!(
        p[0].r.abrir(&forjado).unwrap_err(),
        ErroDaSessao::NaoDecifra
    );
    assert_eq!(p[0].f.geracao(), 1, "o forjado não ensinou geração nenhuma");
    assert!(p[0].r.abrir(&dg).is_ok());
    assert_eq!(p[0].f.geracao(), 2);
}

#[test]
fn quem_entra_depois_da_tomada_ja_nasce_sabendo_a_geracao() {
    let ComSucessor { ps, copia, .. } = com_sucessor();
    let mut nova = Host::assumir(&copia, &ps[2].a, &ps[2].f).unwrap();
    assert_eq!(nova.geracao(), 2);
    // um QR novo da âncora nova: a identidade da âncora é a mesma, o QR é de agora
    let mut novo = entrar(&mut nova, "Violão");
    assert_eq!(
        novo.f.geracao(),
        2,
        "a filiação nasce com a geração da âncora que aprovou"
    );
    assert_eq!(novo.f.banda_id(), nova.banda_id());
    let dg = novo.c.selar(b"{}").unwrap();
    assert_eq!(nova.abrir(&dg).unwrap().aberto.geracao, 2);
}

#[test]
fn quem_saiu_da_lista_depois_da_copia_nao_volta_se_o_sucessor_ja_viu_a_credencial_nova() {
    let ComSucessor {
        mut host,
        ps,
        copia,
        ..
    } = com_sucessor();
    let mut ps = ps;
    let b = ps[1].chave();
    // B sai depois da cópia: a cópia ainda tem B (e a chave dele)
    host.remover(&b).unwrap();
    assert!(host.precisa_de_copia());
    // a sucessora renova e passa a ter a credencial nova (sem B)
    renovar(&mut host, &mut ps[2]);
    assert!(ps[2].f.credencial().membro(&b).is_none());

    let mut nova = Host::assumir(&copia, &ps[2].a, &ps[2].f).unwrap();
    assert!(nova.membros().iter().all(|m| m.chave != b), "B não volta");
    // e a chave que B tinha não abre nada na âncora nova
    let dg = ps[1].c.selar(b"{}").unwrap();
    assert_eq!(nova.abrir(&dg).unwrap_err(), ErroDaSessao::Desconhecido);
}

#[test]
fn quem_entrou_depois_da_copia_nao_e_conhecido_pela_ancora_nova() {
    let ComSucessor {
        mut host,
        ps,
        copia,
        ..
    } = com_sucessor();
    let mut novo = entrar(&mut host, "Violão");
    let mut nova = Host::assumir(&copia, &ps[2].a, &ps[2].f).unwrap();
    // o novo membro não está na cópia: a âncora nova não o conhece (precisa de outro QR)
    let dg = novo.c.selar(b"{}").unwrap();
    assert_eq!(nova.abrir(&dg).unwrap_err(), ErroDaSessao::Desconhecido);
    assert!(matches!(
        nova.selar_para(&novo.chave(), b"x"),
        Err(Erro::NaoEMembro)
    ));
}

#[test]
fn trocar_ou_desfazer_o_sucessor_gira_as_chaves_mas_o_primeiro_nao() {
    let (mut host, _, mut ps) = banda(&["Baixo", "Teclado", "Violão"]);
    let (a, b) = (ps[0].chave(), ps[1].chave());

    // a primeira designação não troca nada: ninguém tinha cópia
    host.designar_sucessor(Some(a)).unwrap();
    let dg = ps[2].c.selar(b"{}").unwrap();
    assert!(
        host.abrir(&dg).is_ok(),
        "primeira designação não gira chave"
    );
    // designar o mesmo de novo não faz nada
    host.designar_sucessor(Some(a)).unwrap();
    assert!(host.abrir(&ps[2].c.selar(b"{}").unwrap()).is_ok());

    // trocar: quem era sucessor guarda uma cópia que abre tudo, então todas as chaves giram
    host.designar_sucessor(Some(b)).unwrap();
    assert_eq!(host.sucessor(), Some(b));
    for p in &mut ps {
        let dg = p.c.selar(b"{}").unwrap();
        assert_eq!(host.abrir(&dg).unwrap_err(), ErroDaSessao::NaoDecifra);
        renovar(&mut host, p);
    }
    // desfazer também gira
    host.designar_sucessor(None).unwrap();
    assert_eq!(host.sucessor(), None);
    let dg = ps[0].c.selar(b"{}").unwrap();
    assert_eq!(host.abrir(&dg).unwrap_err(), ErroDaSessao::NaoDecifra);
}

#[test]
fn o_sucessor_so_pode_ser_membro_e_nunca_a_ancora() {
    let (mut host, ancora, _) = banda(&["Baixo"]);
    // cada recusa tem a sua razão: a âncora não é "membro" para suceder a si mesma
    assert!(matches!(
        host.designar_sucessor(Some(ancora)),
        Err(Erro::Sucessao("a âncora não é o próprio sucessor"))
    ));
    assert!(matches!(
        host.designar_sucessor(Some([4; 32])),
        Err(Erro::Sucessao("o sucessor precisa ser membro da banda"))
    ));
    assert_eq!(host.sucessor(), None);
    assert!(matches!(host.copia_para_sucessor(), Err(Erro::Sucessao(_))));
}

#[test]
fn remover_o_sucessor_exige_nomear_e_gira_as_chaves_dos_demais() {
    let (mut host, ancora, mut ps) = banda(&["Líder", "Baixo", "Sucessor"]);
    let (lider, suc) = (ps[0].chave(), ps[2].chave());
    dar(&mut host, &ancora, &ps[0], REMOVER);
    host.designar_sucessor(Some(suc)).unwrap();

    // quem só remove não remove o sucessor: ele guarda a chave de todo mundo
    let (r, _) = comando(&mut host, &mut ps[0], Comando::Remover { membro: suc });
    assert!(negado(&r));
    assert_eq!(host.sucessor(), Some(suc));
    assert!(host.membros().iter().any(|m| m.chave == suc));

    // com NOMEAR (acima do sucessor, que não tem nada), remove; o selo da resposta já usa a chave
    // **nova** do líder, então o comando vai à mão em vez de pelo auxiliar
    dar(&mut host, &ancora, &ps[0], NOMEAR);
    let dg = ps[0]
        .c
        .selar(
            &Controle::Comando(Comando::Remover { membro: suc })
                .codificar()
                .unwrap(),
        )
        .unwrap();
    let recebido = host.abrir(&dg).unwrap();
    assert_eq!(recebido.membro, lider);
    let Some(Controle::Comando(cmd)) = Controle::ler(&recebido.aberto.claro).unwrap() else {
        panic!("era para ser um comando")
    };
    assert_eq!(host.tratar(&lider, cmd, T0).resposta, Resposta::Feito);
    assert_eq!(host.sucessor(), None);
    assert!(host.membros().iter().all(|m| m.chave != suc));
    // as chaves dos que ficaram giraram
    for p in &mut ps[..2] {
        let dg = p.c.selar(b"{}").unwrap();
        assert_eq!(host.abrir(&dg).unwrap_err(), ErroDaSessao::NaoDecifra);
    }
    // e o ex-sucessor não fala mais
    let dg = ps[2].c.selar(b"{}").unwrap();
    assert_eq!(host.abrir(&dg).unwrap_err(), ErroDaSessao::Desconhecido);
}

#[test]
fn a_copia_do_ex_sucessor_nao_fala_com_quem_ja_renovou() {
    let ComSucessor {
        mut host,
        ancora,
        ps,
        copia,
    } = com_sucessor();
    let mut ps = ps;
    let suc = ps[2].chave();
    let x = host
        .executar(&ancora, Comando::Remover { membro: suc }, T0)
        .unwrap();
    assert_eq!(x.resposta, Resposta::Feito);
    for p in &mut ps[..2] {
        renovar(&mut host, p);
        assert!(host.abrir(&p.c.selar(b"ok").unwrap()).is_ok());
    }
    // O ex-sucessor, hostil, ainda tem os bytes da cópia e assume uma âncora a partir deles: ela
    // fala com as chaves **velhas**, que quem renovou já não tem.
    let mut falsa = Host::assumir(&copia, &ps[2].a, &ps[2].f).unwrap();
    for p in &mut ps[..2] {
        let dg = falsa.selar_para(&p.chave(), b"{}").unwrap();
        assert_eq!(p.r.abrir(&dg).unwrap_err(), ErroDaSessao::NaoDecifra);
        let ida = p.c.selar(b"{}").unwrap();
        assert_eq!(falsa.abrir(&ida).unwrap_err(), ErroDaSessao::NaoDecifra);
    }
}

// ------------------------------------------------------------------ dois substitutos (ADR-0069)

#[test]
fn dois_substitutos_tem_copia_propria_e_o_segundo_pode_assumir() {
    let (mut host, _ancora, mut ps) = banda(&["Baixo", "Substituto 1", "Substituto 2"]);
    let s1 = ps[1].chave();
    let s2 = ps[2].chave();
    host.designar_sucessores(&[s1, s2]).unwrap();
    assert_eq!(host.sucessores(), vec![s1, s2]);
    assert_eq!(host.sucessor(), Some(s1));
    assert!(host.precisa_de_copia());
    assert!(host.precisa_de_copia_para(&s1));
    assert!(host.precisa_de_copia_para(&s2));
    // mais de dois substitutos, repetido ou a âncora são recusados sem mudar nada
    let (mut h2, _a2, ps2) = banda(&["A", "B", "C"]);
    assert!(
        h2.designar_sucessores(&[ps2[0].chave(), ps2[1].chave(), ps2[2].chave()])
            .is_err()
    );
    assert!(
        h2.designar_sucessores(&[ps2[0].chave(), ps2[0].chave()])
            .is_err()
    );
    assert!(!h2.precisa_de_copia());

    // a cópia selada para um substituto não abre com o outro nem com um membro comum
    let dg1 = host.copia_para_sucessor_para(&s1).unwrap();
    assert!(!host.precisa_de_copia_para(&s1));
    assert!(host.precisa_de_copia_para(&s2), "o outro ainda não recebeu");
    assert!(host.precisa_de_copia());
    let dg2 = host.copia_para_sucessor_para(&s2).unwrap();
    assert!(!host.precisa_de_copia());
    assert_eq!(
        ps[2].r.abrir(&dg1).unwrap_err(),
        ErroDaSessao::NaoDecifra,
        "a cópia do Substituto 1 não abre no Substituto 2"
    );
    let Some(Controle::Copia(copia1)) = Controle::ler(&ps[1].r.abrir(&dg1).unwrap().claro).unwrap()
    else {
        panic!("era para ser a cópia do Substituto 1");
    };
    let Some(Controle::Copia(copia2)) = Controle::ler(&ps[2].r.abrir(&dg2).unwrap().claro).unwrap()
    else {
        panic!("era para ser a cópia do Substituto 2");
    };
    // quem não é substituto não recebe cópia nem assume com os bytes de outro
    assert!(!host.eh_sucessor(&ps[0].chave()));
    assert!(host.copia_para_sucessor_para(&ps[0].chave()).is_err());
    assert!(!host.precisa_de_copia_para(&ps[0].chave()));
    assert!(Host::assumir(&copia2, &ps[0].a, &ps[0].f).is_err());
    Host::conferir_copia(&copia1, &ps[1].a, &ps[1].f).unwrap();
    Host::conferir_copia(&copia2, &ps[2].a, &ps[2].f).unwrap();

    // o segundo substituto assume; a nova âncora não deixa substituto designado
    let mut nova = Host::assumir(&copia2, &ps[2].a, &ps[2].f).unwrap();
    assert_eq!(nova.geracao(), 2);
    assert!(nova.sucessores().is_empty());

    // depois de o Substituto 1 ouvir a geração 2, a cópia dele fica desatualizada e não assume
    let dg = nova.selar_para(&s1, b"{\"t\":\"ola\"}").unwrap();
    assert_eq!(ps[1].r.abrir(&dg).unwrap().geracao, 2);
    assert_eq!(ps[1].f.geracao(), 2);
    assert!(matches!(
        Host::assumir(&copia1, &ps[1].a, &ps[1].f),
        Err(Erro::Sucessao(
            "a cópia é de uma geração anterior à que já vimos"
        ))
    ));
}

// ------------------------------------------------------------------ o estado no cofre

#[test]
fn o_estado_com_capacidades_condutor_sucessor_e_geracao_sobrevive_ao_cofre() {
    let (mut host, ancora, ps) = banda(&["Baixo", "Teclado"]);
    dar(&mut host, &ancora, &ps[0], APROVAR.uniao(CONDUZIR));
    host.definir_condutor(Some(ps[0].chave())).unwrap();
    host.designar_sucessor(Some(ps[1].chave())).unwrap();

    let bytes = host.codificar().unwrap();
    let volta = Host::decodificar(&bytes).unwrap();
    assert_eq!(volta.geracao(), host.geracao());
    assert_eq!(volta.condutor(), Some(ps[0].chave()));
    assert_eq!(volta.sucessor(), Some(ps[1].chave()));
    assert_eq!(
        volta.capacidades_de(&ps[0].chave()),
        APROVAR.uniao(CONDUZIR)
    );
    assert_eq!(volta.capacidades_de(&ps[1].chave()), Capacidades::NENHUMA);
    assert_eq!(volta.codificar().unwrap(), bytes);
    assert!(
        volta.precisa_de_copia(),
        "depois do cofre a cópia do sucessor é suspeita"
    );
    // a âncora que volta do cofre fala com os mesmos membros
    let mut volta = volta;
    let dg = volta.selar_para(&ps[0].chave(), b"{}").unwrap();
    let mut p0 = ps;
    assert!(p0[0].r.abrir(&dg).is_ok());
}

#[test]
fn estado_cortado_em_qualquer_ponto_ou_com_sobra_nao_decodifica() {
    let (mut host, ancora, ps) = banda(&["Baixo"]);
    dar(&mut host, &ancora, &ps[0], APROVAR);
    host.designar_sucessor(Some(ps[0].chave())).unwrap();
    let bytes = host.codificar().unwrap();
    for n in 0..bytes.len() {
        assert!(Host::decodificar(&bytes[..n]).is_err(), "cortado em {n}");
    }
    let mut mais = bytes.clone();
    mais.push(0);
    assert!(Host::decodificar(&mais).is_err());
    // a versão antiga do estado (2) não é lida como se fosse a nova
    let mut velha = bytes.clone();
    velha[0] = 2;
    assert!(Host::decodificar(&velha).is_err());
}
