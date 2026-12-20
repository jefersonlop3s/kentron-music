//! "Enviar à banda" de ponta a ponta (ADR-0039): dois aparelhos com a banda de
//! verdade (ponte real, soquetes no loopback, cofre em memória) e cada um com a
//! sua biblioteca. O que um manda, o outro tem, pela caixa da âncora e pelo
//! canal cifrado do par; a âncora fala com a caixa direto, o músico por TCP.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/rust/revisoes.dart';
import 'package:kentron_app/src/stage/cifras_recebidas.dart';
import 'package:kentron_app/src/stage/banda_no_app.dart';
import 'package:kentron_app/src/stage/cofre_da_banda.dart';

import 'suporte/banda_de_teste.dart';
import 'suporte/ponte_real.dart';

const _santo = '{title: Santo}\n{key: C}\n\n[C]Santo, santo, [G]santo\n';
const _grande = '{title: Quão Grande}\n{key: D}\n\n[D]Quão grande\n';

class _Aparelho {
  _Aparelho(this.banda, this.cofre, this.biblioteca);

  final BandaNoApp banda;
  final CofreEmMemoria cofre;
  final String biblioteca;

  String get chave => banda.minhaChave!;

  /// Salva a obra na biblioteca deste aparelho e devolve o texto normalizado.
  Future<String> guardar(String id, String cho) async {
    await salvarNaBiblioteca(baseDir: biblioteca, id: id, chordpro: cho);
    return carregarDaBiblioteca(baseDir: biblioteca, id: id);
  }

  Future<List<String>> obras() async => (await listarBiblioteca(
    baseDir: biblioteca,
  ).catchError((Object _) => const <SongSummary>[])).map((o) => o.id).toList();
}

void main() {
  setUpAll(abrirPonteReal);

  late Directory raiz;
  final abertos = <_Aparelho>[];

  setUp(() async {
    raiz = await Directory.systemTemp.createTemp('cifras-na-banda-');
  });

  tearDown(() async {
    for (final a in abertos) {
      await a.banda.fechar();
    }
    abertos.clear();
    await raiz.delete(recursive: true);
  });

  Future<_Aparelho> aparelho(
    String nome, {
    bool comBiblioteca = true,
    Future<bool> Function()? aceitaSozinha,
  }) async {
    final dir = (await Directory('${raiz.path}/$nome').create()).path;
    final cofre = CofreEmMemoria();
    final porta = await portaUdpLivre();
    final banda = BandaNoApp(
      cofre: cofre,
      enderecosLocais: () async => <InternetAddress>[
        InternetAddress.loopbackIPv4,
      ],
      portaDaAncora: 0,
      enderecoDoPareamento: InternetAddress.loopbackIPv4,
      portaDoFarol: porta,
      intervaloDoPainel: const Duration(milliseconds: 40),
      intervaloDaCopia: const Duration(milliseconds: 200),
      intervaloDeOla: const Duration(milliseconds: 100),
      esperaDaAprovacao: const Duration(seconds: 8),
      intervaloDoFarol: const Duration(milliseconds: 100),
      duracaoDoFarol: const Duration(seconds: 3),
      diretorioDaBiblioteca: comBiblioteca ? () => dir : null,
      intervaloDasCifras: const Duration(hours: 1),
      aceitarAtualizacaoDaBanda: aceitaSozinha ?? () async => false,
    );
    final a = _Aparelho(banda, cofre, dir);
    abertos.add(a);
    return a;
  }

  Future<_Aparelho> lider({bool comBiblioteca = true}) async {
    final a = await aparelho('lider', comBiblioteca: comBiblioteca);
    await a.banda.criar(nomeDaBanda: 'Louvor', nomeDoAparelho: 'iPhone');
    return a;
  }

  Future<_Aparelho> entrar(
    _Aparelho l,
    String nome, {
    Future<bool> Function()? aceitaSozinha,
  }) async {
    final m = await aparelho(nome, aceitaSozinha: aceitaSozinha);
    final convite = await l.banda.convidar();
    final antes = l.banda.pedidos.length;
    final entrada = m.banda.entrar(
      convite: convite.texto,
      nomeDoAparelho: nome,
    );
    expect(await esperar(() => l.banda.pedidos.length > antes), isTrue);
    await l.banda.aprovar(l.banda.pedidos.last.id);
    await entrada;
    return m;
  }

  /// Busca até a condição valer (uma busca em curso faz a outra sair já).
  Future<bool> buscarAte(_Aparelho a, Future<bool> Function() condicao) async {
    final fim = DateTime.now().add(const Duration(seconds: 8));
    while (DateTime.now().isBefore(fim)) {
      await a.banda.cifras!.buscarAgora();
      if (await condicao()) return true;
      await Future<void>.delayed(const Duration(milliseconds: 30));
    }
    return condicao();
  }

  test(
    'sem banda, ou sem saber onde fica a biblioteca, não há função de cifras',
    () async {
      final solto = await aparelho('solto');
      expect(solto.banda.cifras, isNull);
      final semBiblioteca = await lider(comBiblioteca: false);
      expect(semBiblioteca.banda.papel, PapelNaBanda.ancora);
      expect(semBiblioteca.banda.cifras, isNull);
    },
  );

  test('a âncora e o músico têm a função, e ela some com a banda', () async {
    final l = await lider();
    expect(l.banda.cifras, isNotNull);
    final m = await entrar(l, 'Teclado');
    expect(m.banda.cifras, isNotNull);
    await m.banda.sair();
    expect(m.banda.cifras, isNull);
    await l.banda.encerrarBanda();
    expect(l.banda.cifras, isNull);
  });

  test('o líder manda uma obra e o músico a tem, como veio', () async {
    final l = await lider();
    final m = await entrar(l, 'Teclado');
    final texto = await l.guardar('santo', _santo);

    final r = await l.banda.cifras!.enviarObra('santo');
    expect(r.ok, isTrue);

    expect(
      await buscarAte(m, () async => (await m.obras()).isNotEmpty),
      isTrue,
    );
    expect(
      await carregarDaBiblioteca(baseDir: m.biblioteca, id: 'santo'),
      texto,
    );
    expect(m.banda.cifras!.novas.single.envio.autor, l.chave);
  });

  test(
    'o músico manda uma obra e o líder a tem (pelo canal cifrado do par)',
    () async {
      final l = await lider();
      final m = await entrar(l, 'Teclado');
      final texto = await m.guardar('quao-grande', _grande);

      final r = await m.banda.cifras!.enviarObra('quao-grande');
      expect(r.ok, isTrue);

      expect(
        await buscarAte(l, () async => (await l.obras()).isNotEmpty),
        isTrue,
      );
      expect(
        await carregarDaBiblioteca(baseDir: l.biblioteca, id: 'quao-grande'),
        texto,
      );
      expect(
        l.banda.cifras!.novas.single.envio.autor,
        m.chave,
        reason: 'o autor é a chave autenticada do par, não o que o pedido diz',
      );
    },
  );

  test(
    'o evento viaja com as obras dele e chega com o tom e a escala',
    () async {
      final l = await lider();
      final m = await entrar(l, 'Teclado');
      await l.guardar('santo', _santo);
      await l.guardar('quao-grande', _grande);
      await salvarEventoAgenda(
        baseDir: l.biblioteca,
        id: 'domingo',
        nome: 'Culto de domingo',
        data: '2026-12-20',
        execucoes: const <EntradaAgenda>[
          EntradaAgenda(songId: 'santo', tom: 'D', atribuicoes: []),
          EntradaAgenda(songId: 'quao-grande', atribuicoes: []),
        ],
        participantes: const <ParticipanteAgenda>[],
      );

      final r = await l.banda.cifras!.enviarEvento('domingo');
      expect(r.completo, isTrue);

      expect(
        await buscarAte(
          m,
          () async => (await listarAgenda(
            baseDir: m.biblioteca,
          ).catchError((Object _) => const <EventoAgenda>[])).isNotEmpty,
        ),
        isTrue,
      );
      final agenda = await listarAgenda(baseDir: m.biblioteca);
      expect(agenda.single.nome, 'Culto de domingo');
      expect(agenda.single.execucoes.first.tom, 'D');
      expect(
        await m.obras(),
        unorderedEquals(<String>['santo', 'quao-grande']),
      );
    },
  );

  test(
    'o que o músico já tem de diferente não é trocado: fica retido',
    () async {
      final l = await lider();
      final m = await entrar(l, 'Teclado');
      final dele = await m.guardar(
        'santo',
        '{title: Santo}\n{key: D}\n\n[D]Santo\n',
      );
      await l.guardar('santo', _santo);
      await l.banda.cifras!.enviarObra('santo');

      expect(
        await buscarAte(m, () async => m.banda.cifras!.retidas.isNotEmpty),
        isTrue,
      );
      expect(
        await carregarDaBiblioteca(baseDir: m.biblioteca, id: 'santo'),
        dele,
      );
    },
  );

  test('o músico removido não busca mais, e não derruba nada', () async {
    final l = await lider();
    final m = await entrar(l, 'Teclado');
    final cifrasDoMusico = m.banda.cifras!;
    await l.banda.remover(m.chave);
    await l.guardar('santo', _santo);
    await l.banda.cifras!.enviarObra('santo');

    await cifrasDoMusico.buscarAgora();
    expect(m.banda.cifras, anyOf(isNull, same(cifrasDoMusico)));
    expect(await m.obras(), isEmpty, reason: 'quem saiu não recebe');
  });

  test('o sucessor que assume passa a ter a caixa da banda', () async {
    final l = await lider();
    final m = await entrar(l, 'Teclado');
    await l.banda.designarSucessor(m.chave);
    expect(
      await esperar(
        () => m.banda.souSucessor,
        limite: const Duration(seconds: 10),
      ),
      isTrue,
    );
    final antes = m.banda.cifras;
    await m.banda.assumir();
    expect(m.banda.papel, PapelNaBanda.ancora);
    expect(m.banda.cifras, isNotNull);
    expect(
      m.banda.cifras,
      isNot(same(antes)),
      reason: 'a caixa é a da âncora nova',
    );

    // E funciona: a nova âncora manda uma obra para a própria caixa, que
    // também grava o retrato em disco (F5.1).
    final texto = await m.guardar('santo', _santo);
    final r = await m.banda.cifras!.enviarObra('santo');
    expect(r.ok, isTrue);
    final arquivo = File('${m.biblioteca}/.banda_caixa.json');
    expect(arquivo.existsSync(), isTrue);
    final gravado = jsonDecode(arquivo.readAsStringSync()) as Map;
    expect((gravado['itens'] as List).single['cho'], texto);
  });

  group('a cifra da banda decidida pela ascendência (ADR-0040, fatia 4)', () {
    const v1 = '{title: Santo}\n{key: C}\n\n[C]Santo um\n';
    const v2 = '{title: Santo}\n{key: D}\n\n[D]Santo dois\n';

    /// O líder e o músico partem da mesma cifra (v1); o líder a evolui para v2
    /// e manda: é uma **atualização** da cifra que o músico usa.
    Future<({_Aparelho l, _Aparelho m})> partirDaMesma({
      Future<bool> Function()? aceitaSozinha,
    }) async {
      final l = await lider();
      final m = await entrar(l, 'Teclado', aceitaSozinha: aceitaSozinha);
      await l.guardar('santo', v1);
      await m.guardar('santo', v1);
      await l.guardar('santo', v2);
      expect((await l.banda.cifras!.enviarObra('santo')).ok, isTrue);
      return (l: l, m: m);
    }

    Future<HistoricoDaCifra> historico(_Aparelho a) =>
        listarRevisoesDaCifra(baseDir: a.biblioteca, id: 'santo');

    test('chega com a identidade e o pai, pelo canal cifrado: é uma '
        'atualização, fica retida e a do músico segue em uso', () async {
      final (:l, :m) = await partirDaMesma();
      final dele = await carregarDaBiblioteca(
        baseDir: m.biblioteca,
        id: 'santo',
      );

      expect(
        await buscarAte(m, () async => m.banda.cifras!.retidas.isNotEmpty),
        isTrue,
      );

      final r = m.banda.cifras!.retidas.single;
      expect(r.classe, ClasseDaRecebida.atualizacao);
      expect(
        await carregarDaBiblioteca(baseDir: m.biblioteca, id: 'santo'),
        dele,
        reason: 'receber não troca a que o músico usa',
      );
      final h = await historico(m);
      expect(h.revisoes, hasLength(2));
      final daBanda = h.revisoes.firstWhere((x) => x.rev == r.rev);
      expect(daBanda.origem, OrigemDaCifra.banda);
      expect(daBanda.autor, l.chave, reason: 'a chave autenticada do par');
      expect(daBanda.pendente, isTrue);
    });

    test('o músico também manda a atualização ao líder, pelo canal cifrado: '
        'chega com o pai e com a chave dele', () async {
      final l = await lider();
      final m = await entrar(l, 'Teclado');
      final dele = await l.guardar('santo', v1);
      await m.guardar('santo', v1);
      await m.guardar('santo', v2);

      expect((await m.banda.cifras!.enviarObra('santo')).ok, isTrue);

      expect(
        await buscarAte(l, () async => l.banda.cifras!.retidas.isNotEmpty),
        isTrue,
      );
      final r = l.banda.cifras!.retidas.single;
      expect(r.classe, ClasseDaRecebida.atualizacao);
      expect(
        await carregarDaBiblioteca(baseDir: l.biblioteca, id: 'santo'),
        dele,
        reason: 'receber não troca a que o líder usa',
      );
      final h = await historico(l);
      expect(
        h.revisoes.firstWhere((x) => x.rev == r.rev).autor,
        m.chave,
        reason: 'a chave autenticada do músico que mandou',
      );
    });

    test(
      'usar a da banda a põe em uso, e a do músico segue no histórico',
      () async {
        final (:l, :m) = await partirDaMesma();
        await buscarAte(m, () async => m.banda.cifras!.retidas.isNotEmpty);

        final d = await m.banda.cifras!.usarDaBanda(
          m.banda.cifras!.retidas.single,
          sufixoDaCopia: '(a minha)',
        );

        expect(d.resultado, ResultadoDaTroca.trocada);
        expect(
          await carregarDaBiblioteca(baseDir: m.biblioteca, id: 'santo'),
          await carregarDaBiblioteca(baseDir: l.biblioteca, id: 'santo'),
        );
        expect((await historico(m)).revisoes, hasLength(2));
        expect(await m.obras(), <String>[
          'santo',
        ], reason: 'sem cópia "-minha"');
      },
    );

    test('manter a minha grava a decisão: a pergunta não volta na rodada '
        'seguinte', () async {
      final (:l, :m) = await partirDaMesma();
      await buscarAte(m, () async => m.banda.cifras!.retidas.isNotEmpty);

      await m.banda.cifras!.manterMinha(m.banda.cifras!.retidas.single);
      await m.banda.cifras!.buscarAgora();
      await m.banda.cifras!.buscarAgora();

      expect(m.banda.cifras!.retidas, isEmpty);
      expect((await historico(m)).revisoes.where((x) => x.pendente), isEmpty);
    });

    test('com a opção ligada, a atualização entra em uso sozinha', () async {
      final (:l, :m) = await partirDaMesma(aceitaSozinha: () async => true);

      expect(
        await buscarAte(
          m,
          () async => (await carregarDaBiblioteca(
            baseDir: m.biblioteca,
            id: 'santo',
          )).contains('dois'),
        ),
        isTrue,
      );
      expect(m.banda.cifras!.retidas, isEmpty);
      expect((await historico(m)).revisoes, hasLength(2), reason: 'a v1 fica');
    });

    test('mesmo com a opção ligada, o que não parte da cifra do músico '
        'pergunta', () async {
      final l = await lider();
      final m = await entrar(l, 'Teclado', aceitaSozinha: () async => true);
      await l.guardar('santo', v1);
      await l.guardar('santo', v2);
      await m.guardar(
        'santo',
        '{title: Santo}\n{key: E}\n\n[E]Santo do músico\n',
      );
      await l.banda.cifras!.enviarObra('santo');

      expect(
        await buscarAte(m, () async => m.banda.cifras!.retidas.isNotEmpty),
        isTrue,
      );

      expect(
        m.banda.cifras!.retidas.single.classe,
        ClasseDaRecebida.outroCaminho,
      );
      expect(
        await carregarDaBiblioteca(baseDir: m.biblioteca, id: 'santo'),
        contains('do músico'),
      );
    });
  });

  test(
    'F5.1: a caixa de cifras da âncora persiste em disco e sobrevive ao reinício',
    () async {
      final l = await lider();
      final texto = await l.guardar('santo', _santo);
      expect((await l.banda.cifras!.enviarObra('santo')).ok, isTrue);

      final antes = l.banda.caixaDaAncoraParaTeste!;
      final idAntes = antes.id;
      final ultimoAntes = antes.ultimo;
      final jsonAntes = jsonEncode(antes.paraJson());
      final arquivo = File('${l.biblioteca}/.banda_caixa.json');
      expect(arquivo.existsSync(), isTrue);
      final gravado = jsonDecode(arquivo.readAsStringSync()) as Map;
      expect(gravado['id'], idAntes);
      expect((gravado['itens'] as List).single['cho'], texto);

      await l.banda.fechar();
      final porta = await portaUdpLivre();
      final reaberta = BandaNoApp(
        cofre: l.cofre,
        enderecosLocais: () async => <InternetAddress>[
          InternetAddress.loopbackIPv4,
        ],
        portaDaAncora: 0,
        enderecoDoPareamento: InternetAddress.loopbackIPv4,
        portaDoFarol: porta,
        intervaloDoPainel: const Duration(milliseconds: 40),
        intervaloDaCopia: const Duration(milliseconds: 200),
        intervaloDeOla: const Duration(milliseconds: 100),
        esperaDaAprovacao: const Duration(seconds: 8),
        intervaloDoFarol: const Duration(milliseconds: 100),
        duracaoDoFarol: const Duration(seconds: 3),
        diretorioDaBiblioteca: () => l.biblioteca,
        intervaloDasCifras: const Duration(hours: 1),
        aceitarAtualizacaoDaBanda: () async => false,
      );
      abertos.add(_Aparelho(reaberta, l.cofre, l.biblioteca));
      await reaberta.restaurar();

      expect(reaberta.papel, PapelNaBanda.ancora);
      final depois = reaberta.caixaDaAncoraParaTeste!;
      expect(depois.id, idAntes);
      expect(depois.ultimo, ultimoAntes);
      expect(jsonEncode(depois.paraJson()), jsonAntes);
      final resposta =
          jsonDecode(
                depois.responder(
                  autor: l.chave,
                  pedido: jsonEncode(<String, Object?>{
                    'v': 1,
                    'op': 'pedir',
                    'n': ultimoAntes,
                  }),
                ),
              )
              as Map;
      expect(resposta['ok'], isTrue);
      expect((resposta['item'] as Map)['cho'], texto);
    },
  );
}
