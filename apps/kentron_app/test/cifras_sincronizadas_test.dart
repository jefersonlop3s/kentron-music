//! O que o aparelho faz, de tempos em tempos, com a caixa da âncora (ADR-0039
//! §4 e §5): busca o que há de novo, aplica **sem sobrescrever nada**, não
//! aplica o que ele mesmo mandou, espera as obras de um evento e recomeça
//! quando a âncora (e com ela a caixa) muda. Sobre a ponte e a biblioteca de
//! verdade; a caixa é a própria `CaixaDeCifras`, sem rede.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/cifras_da_banda.dart';
import 'package:kentron_app/src/stage/cifras_recebidas.dart';
import 'package:kentron_app/src/stage/cifras_sincronizadas.dart';
import 'package:kentron_app/src/stage/revisoes_do_evento.dart';

import 'suporte/banda_de_teste.dart' show esperar;
import 'suporte/ponte_real.dart';

const _santo = '{title: Santo}\n{key: C}\n\n[C]Santo, santo, [G]santo\n';
const _outro = '{title: Santo}\n{key: D}\n\n[D]Santo, santo\n';
const _grande = '{title: Quão Grande}\n{key: D}\n\n[D]Quão grande\n';

/// Uma caixa que o teste conversa **como um membro**: cada chamada anota o que
/// pediu, e a fonte pode falhar.
class _Conversa implements FonteDeCifras, DestinoDeCifras {
  _Conversa(this.caixa);

  CaixaDeCifras caixa;
  final String autor = 'k-eu';
  final List<String> pedidos = <String>[];
  Object? falhar;

  /// O `hash` e o `pai` do último envio, como a fonte os recebeu.
  String? ultimoHash;
  String? ultimoPai;

  String _ir(String pedido) {
    pedidos.add(pedido);
    final erro = falhar;
    if (erro != null) throw erro;
    return caixa.responder(autor: autor, pedido: pedido);
  }

  @override
  Future<RespostaDaLista> listar({required int desde}) async =>
      RespostaDaLista.ler(_ir(PedidoDaCaixa.listar(desde: desde)))!;

  @override
  Future<EnvioDeCifra?> pedir(int n) async =>
      RespostaDoItem.ler(_ir(PedidoDaCaixa.pedir(n: n)))!.item;

  @override
  Future<RespostaDoEnvio> enviar({
    required TipoDeEnvio tipo,
    required String id,
    required String conteudo,
    String? hash,
    String? pai,
  }) async {
    ultimoHash = hash;
    ultimoPai = pai;
    return RespostaDoEnvio.ler(
      _ir(
        PedidoDaCaixa.enviar(
          tipo: tipo,
          id: id,
          conteudo: conteudo,
          hash: hash,
          pai: pai,
        ),
      ),
    )!;
  }
}

void main() {
  setUpAll(abrirPonteReal);
  group('a função da banda no app', _funcaoDaBanda);

  late Directory raiz;
  late String remetente;
  late String receptor;
  late CaixaDeCifras caixa;
  late _Conversa conversa;
  late SincronizadorDeCifras sync;

  setUp(() async {
    raiz = await Directory.systemTemp.createTemp('cifras-sync-');
    remetente = (await Directory('${raiz.path}/remetente').create()).path;
    receptor = (await Directory('${raiz.path}/receptor').create()).path;
    caixa = CaixaDeCifras();
    conversa = _Conversa(caixa);
    sync = SincronizadorDeCifras(
      fonte: conversa,
      aplicador: AplicadorDeCifras(diretorioBase: receptor),
      minhaChave: 'k-eu',
    );
  });

  tearDown(() async {
    sync.dispose();
    await raiz.delete(recursive: true);
  });

  /// Um outro membro manda para a caixa o que a biblioteca dele devolve.
  Future<String> mandarObra(
    String id,
    String cho, {
    String autor = 'k-ana',
  }) async {
    await salvarNaBiblioteca(baseDir: remetente, id: id, chordpro: cho);
    final texto = await carregarDaBiblioteca(baseDir: remetente, id: id);
    final r = caixa.responder(
      autor: autor,
      pedido: PedidoDaCaixa.enviar(
        tipo: TipoDeEnvio.obra,
        id: id,
        conteudo: texto,
      ),
    );
    expect(RespostaDoEnvio.ler(r)!.ok, isTrue, reason: r);
    return texto;
  }

  Future<String> mandarEvento(
    List<String> obras, {
    String autor = 'k-ana',
  }) async {
    final salvo = await salvarEventoAgenda(
      baseDir: remetente,
      id: 'domingo',
      nome: 'Culto de domingo',
      data: '2026-12-20',
      tipo: 'culto',
      execucoes: <EntradaAgenda>[
        for (final o in obras)
          EntradaAgenda(songId: o, tom: 'D', atribuicoes: const []),
      ],
      participantes: const <ParticipanteAgenda>[],
    );
    final texto = eventoParaTexto(salvo);
    final r = caixa.responder(
      autor: autor,
      pedido: PedidoDaCaixa.enviar(
        tipo: TipoDeEnvio.evento,
        id: 'domingo',
        conteudo: texto,
      ),
    );
    expect(RespostaDoEnvio.ler(r)!.ok, isTrue, reason: r);
    return texto;
  }

  Future<List<String>> ids() async => (await listarBiblioteca(
    baseDir: receptor,
  )).map((SongSummary o) => o.id).toList();

  test('o que a banda mandou entra na biblioteca, como veio', () async {
    final texto = await mandarObra('santo', _santo);
    await sync.sincronizar();
    expect(await ids(), <String>['santo']);
    expect(await carregarDaBiblioteca(baseDir: receptor, id: 'santo'), texto);
    expect(sync.novas.single.destino, DestinoDoRecebido.nova);
  });

  test('a rodada seguinte pede só o que veio depois', () async {
    await mandarObra('santo', _santo);
    await sync.sincronizar();
    conversa.pedidos.clear();
    await sync.sincronizar();
    expect(conversa.pedidos, <String>[
      PedidoDaCaixa.listar(desde: 1),
    ], reason: 'sem nada novo: uma lista a partir do cursor e nenhum pedido');
    await mandarObra('quao-grande', _grande);
    await sync.sincronizar();
    expect(await ids(), unorderedEquals(<String>['santo', 'quao-grande']));
    expect(sync.novas.length, 2);
  });

  test('o que o próprio aparelho mandou não volta para ele', () async {
    await mandarObra('santo', _santo, autor: 'k-eu');
    await sync.sincronizar();
    expect(
      await listarBiblioteca(
        baseDir: receptor,
      ).catchError((Object _) => const <SongSummary>[]),
      isEmpty,
    );
    expect(sync.novas, isEmpty);
  });

  test(
    'uma obra diferente da que o aparelho tem fica retida, sem tocar nela',
    () async {
      await salvarNaBiblioteca(
        baseDir: receptor,
        id: 'santo',
        chordpro: _outro,
      );
      final dele = await carregarDaBiblioteca(baseDir: receptor, id: 'santo');
      await mandarObra('santo', _santo);
      await sync.sincronizar();
      expect(sync.retidas.single.destino, DestinoDoRecebido.retida);
      expect(await carregarDaBiblioteca(baseDir: receptor, id: 'santo'), dele);
      expect(sync.novas, isEmpty);

      // A mesma retida, vista de novo, não se acumula.
      await sync.sincronizar();
      expect(sync.retidas.length, 1);
    },
  );

  test(
    'quando a banda manda a versão que o aparelho já tem, a retida some',
    () async {
      await salvarNaBiblioteca(
        baseDir: receptor,
        id: 'santo',
        chordpro: _outro,
      );
      await mandarObra('santo', _santo);
      await sync.sincronizar();
      expect(sync.retidas.length, 1);

      // A mesma pessoa manda uma nova versão: agora igual à do aparelho.
      final dele = await carregarDaBiblioteca(baseDir: receptor, id: 'santo');
      final r = caixa.guardar(
        autor: 'k-ana',
        tipo: TipoDeEnvio.obra,
        id: 'santo',
        conteudo: dele,
      );
      expect(r.ok, isTrue);
      await sync.sincronizar();
      expect(sync.retidas, isEmpty);
      expect(sync.novas, isEmpty, reason: 'igual não é novidade');
    },
  );

  test('o evento mandado antes das obras dele entra na mesma rodada', () async {
    await mandarObra('santo', _santo);
    await mandarObra('quao-grande', _grande);
    await mandarEvento(<String>['santo', 'quao-grande']);
    // Recria a caixa na ordem inversa: o evento primeiro.
    final cheia = caixa;
    final inversa = CaixaDeCifras();
    for (final e in cheia.desde(0).reversed) {
      inversa.guardar(
        autor: e.autor,
        tipo: e.tipo,
        id: e.id,
        conteudo: e.conteudo,
      );
    }
    conversa.caixa = inversa;
    await sync.sincronizar();
    expect(
      (await listarAgenda(baseDir: receptor)).single.nome,
      'Culto de domingo',
    );
    expect(sync.aguardando, 0);
  });

  test(
    'um evento sem as obras espera por elas, e entra quando chegam',
    () async {
      await salvarNaBiblioteca(
        baseDir: remetente,
        id: 'santo',
        chordpro: _santo,
      );
      await mandarEvento(<String>['santo']);
      await sync.sincronizar();
      expect(sync.aguardando, 1);
      expect(
        await listarAgenda(
          baseDir: receptor,
        ).catchError((Object _) => const <EventoAgenda>[]),
        isEmpty,
      );

      await mandarObra('santo', _santo);
      await sync.sincronizar();
      expect(sync.aguardando, 0);
      expect((await listarAgenda(baseDir: receptor)).single.id, 'domingo');
    },
  );

  test('uma falha na rodada não adianta o cursor; a seguinte refaz', () async {
    await mandarObra('santo', _santo);
    conversa.falhar = const SocketException('sem rede');
    await expectLater(sync.sincronizar(), throwsA(isA<SocketException>()));
    expect(
      await listarBiblioteca(
        baseDir: receptor,
      ).catchError((Object _) => const <SongSummary>[]),
      isEmpty,
    );
    conversa.falhar = null;
    await sync.sincronizar();
    expect(await ids(), <String>['santo']);
  });

  test('uma âncora nova é uma caixa nova: o cursor recomeça do zero', () async {
    await mandarObra('santo', _santo);
    await sync.sincronizar();

    // O sucessor assumiu: a caixa dele é outra, com a numeração recomeçada.
    final nova = CaixaDeCifras();
    nova.guardar(
      autor: 'k-ana',
      tipo: TipoDeEnvio.obra,
      id: 'quao-grande',
      conteudo: await (() async {
        await salvarNaBiblioteca(
          baseDir: remetente,
          id: 'quao-grande',
          chordpro: _grande,
        );
        return carregarDaBiblioteca(baseDir: remetente, id: 'quao-grande');
      })(),
    );
    conversa.caixa = nova;
    await sync.sincronizar();
    expect(await ids(), unorderedEquals(<String>['santo', 'quao-grande']));
  });

  test('duas rodadas ao mesmo tempo viram uma só', () async {
    await mandarObra('santo', _santo);
    await Future.wait(<Future<void>>[sync.sincronizar(), sync.sincronizar()]);
    expect(sync.novas.length, 1);
    expect(
      conversa.pedidos.where((p) => p.contains('"listar"')).length,
      1,
      reason: 'a segunda chamada viu a primeira em curso e saiu',
    );
  });

  test('uma entrada que o aparelho não quer conta como recusada', () async {
    // A âncora de um aparelho adulterado mandaria o que a caixa de verdade
    // recusaria: o aparelho confere por conta própria.
    final adulterada = _FonteAdulterada();
    final adulterado = SincronizadorDeCifras(
      fonte: adulterada,
      aplicador: AplicadorDeCifras(diretorioBase: receptor),
      minhaChave: 'k-eu',
    );
    addTearDown(adulterado.dispose);
    await adulterado.sincronizar();
    expect(adulterado.recusadas, 1);
    expect(adulterado.novas, isEmpty);
    expect(
      Directory('$receptor/../fora').existsSync(),
      isFalse,
      reason: 'o id estranho não chegou ao disco',
    );
  });
}

/// A função da banda no app: manda o que o músico escolheu e busca o que veio.
void _funcaoDaBanda() {
  late Directory raiz;
  late String meu;
  late CaixaDeCifras caixa;
  late _Conversa conversa;
  late CifrasDaBandaNoApp cifras;

  setUp(() async {
    raiz = await Directory.systemTemp.createTemp('cifras-app-');
    meu = (await Directory('${raiz.path}/meu').create()).path;
    caixa = CaixaDeCifras();
    conversa = _Conversa(caixa);
    cifras = CifrasDaBandaNoApp(
      fonte: conversa,
      destino: conversa,
      minhaChave: 'k-eu',
      diretorioBase: meu,
      intervalo: const Duration(milliseconds: 50),
    );
  });

  tearDown(() async {
    cifras.dispose();
    await raiz.delete(recursive: true);
  });

  Future<String> guardada(String id, String cho) async {
    await salvarNaBiblioteca(baseDir: meu, id: id, chordpro: cho);
    return carregarDaBiblioteca(baseDir: meu, id: id);
  }

  group('enviar à banda', () {
    test('a obra vai como a biblioteca a devolve', () async {
      final texto = await guardada('santo', _santo);
      final r = await cifras.enviarObra('santo');
      expect(r.ok, isTrue);
      final item = caixa.desde(0).single;
      expect(item.id, 'santo');
      expect(item.conteudo, texto);
    });

    test('uma obra que o aparelho não tem não vai, e o erro sobe', () async {
      await guardada('santo', _santo);
      await expectLater(cifras.enviarObra('nao-existe'), throwsA(anything));
      expect(caixa.desde(0), isEmpty);
    });

    test('o evento leva as obras dele antes, na ordem da lista', () async {
      await guardada('santo', _santo);
      await guardada('quao-grande', _grande);
      await salvarEventoAgenda(
        baseDir: meu,
        id: 'domingo',
        nome: 'Culto de domingo',
        execucoes: const <EntradaAgenda>[
          EntradaAgenda(songId: 'santo', atribuicoes: []),
          EntradaAgenda(songId: 'quao-grande', atribuicoes: []),
        ],
        participantes: const <ParticipanteAgenda>[],
      );
      final r = await cifras.enviarEvento('domingo');
      expect(r.completo, isTrue);
      expect(r.obrasEnviadas, 2);
      expect(
        caixa.desde(0).map((e) => '${e.tipo.codigo}:${e.id}').toList(),
        <String>['obra:santo', 'obra:quao-grande', 'evento:domingo'],
        reason: 'as obras primeiro, o evento por último',
      );
      final evento = caixa.desde(0).last;
      expect(
        evento.hash,
        revDoConteudoDoEvento(evento.conteudo),
        reason: 'a identidade do evento viaja como hash do texto',
      );
      expect(evento.pai, isNull, reason: 'sem histórico anterior, sem pai');
    });

    test(
      'uma obra grande demais não impede o resto, mas o resultado diz',
      () async {
        await guardada('santo', _santo);
        final enorme = '{title: Enorme}\n\n${'[C]aaaa bbbb cccc\n' * 900}';
        await guardada('enorme', enorme);
        await salvarEventoAgenda(
          baseDir: meu,
          id: 'domingo',
          nome: 'Culto',
          execucoes: const <EntradaAgenda>[
            EntradaAgenda(songId: 'santo', atribuicoes: []),
            EntradaAgenda(songId: 'enorme', atribuicoes: []),
          ],
          participantes: const <ParticipanteAgenda>[],
        );
        final r = await cifras.enviarEvento('domingo');
        expect(r.completo, isFalse);
        expect(r.obrasEnviadas, 1);
        expect(r.obrasRecusadas, <String, MotivoDaRecusa>{
          'enorme': MotivoDaRecusa.grandeDemais,
        });
        expect(
          r.evento.ok,
          isTrue,
          reason: 'o evento vai; quem não tem a obra espera',
        );
      },
    );

    test('um evento que não existe volta como inexistente', () async {
      await guardada('santo', _santo);
      final r = await cifras.enviarEvento('fantasma');
      expect(r.completo, isFalse);
      expect(r.evento.motivo, MotivoDaRecusa.inexistente);
      expect(caixa.desde(0), isEmpty);
    });
  });

  group('buscar o que a banda mandou', () {
    test(
      'a falha fica em erro, sem lançar, e some quando a banda volta',
      () async {
        conversa.falhar = const SocketException('sem rede');
        await cifras.buscarAgora();
        expect(cifras.erro, contains('sem rede'));
        conversa.falhar = null;
        await cifras.buscarAgora();
        expect(cifras.erro, isNull);
      },
    );

    test('quem escuta é avisado do que chegou', () async {
      var avisos = 0;
      cifras.addListener(() => avisos += 1);
      final outro = (await Directory('${raiz.path}/outro').create()).path;
      await salvarNaBiblioteca(baseDir: outro, id: 'santo', chordpro: _santo);
      caixa.guardar(
        autor: 'k-ana',
        tipo: TipoDeEnvio.obra,
        id: 'santo',
        conteudo: await carregarDaBiblioteca(baseDir: outro, id: 'santo'),
      );
      await cifras.buscarAgora();
      expect(avisos, greaterThan(0));
      expect(cifras.novas.single.envio.id, 'santo');
    });

    test('iniciar busca já e de tempos em tempos; fechar para', () async {
      cifras.iniciar();
      expect(
        await esperar(() => conversa.pedidos.length >= 3),
        isTrue,
        reason: 'busca de tempos em tempos',
      );
      cifras.dispose();
      final visto = conversa.pedidos.length;
      await Future<void>.delayed(const Duration(milliseconds: 250));
      expect(conversa.pedidos.length, visto, reason: 'fechada, não busca mais');
    });
  });
}

/// Uma fonte que lista e entrega uma obra de id que escaparia da pasta.
class _FonteAdulterada implements FonteDeCifras {
  static const EnvioDeCifra _item = EnvioDeCifra(
    n: 1,
    tipo: TipoDeEnvio.obra,
    id: '../fora',
    conteudo: '{title: X}\n[C]x\n',
    autor: 'k-ana',
    emMs: 0,
    bytes: 10,
  );

  @override
  Future<RespostaDaLista> listar({required int desde}) async => RespostaDaLista(
    ultimo: 1,
    itens: <ResumoDeEnvio>[
      ResumoDeEnvio(
        n: 1,
        tipo: _item.tipo,
        id: _item.id,
        autor: _item.autor,
        bytes: _item.bytes,
        emMs: 0,
      ),
    ],
  );

  @override
  Future<EnvioDeCifra?> pedir(int n) async => _item;
}
