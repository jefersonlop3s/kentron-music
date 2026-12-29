//! Remover com volta (E-016 F0.7): a música some da lista na hora, o aviso traz
//! "Desfazer", e só o fechamento dele apaga a pasta. A anotação pessoal (ADR-0060)
//! mora nela: quem tem confirma antes, sabendo que vai junto.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/main.dart';
import 'package:kentron_app/src/rust/anotacao.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/library_page.dart';
import 'package:material_ui/material_ui.dart';

SongSummary _obra(String id) => SongSummary(
  id: id,
  title: id,
  titulo: id,
  core: 'kentron_ffi',
  sections: 0,
  chords: const <String>[],
  temGravacao: false,
);

/// O que o núcleo faz com a pasta, sem disco: na lista, à espera ou apagada.
class _Nucleo {
  _Nucleo(this.lista);

  List<String> lista;
  final List<String> aEspera = <String>[];
  final List<String> apagadas = <String>[];
  Object? recusaDesfazer;

  /// Ler o disco leva alguns quadros, e a tela é desenhada enquanto isso.
  Future<List<SongSummary>> listar({required String baseDir}) async {
    await Future<void>.delayed(const Duration(milliseconds: 250));
    return lista.map(_obra).toList();
  }

  Future<void> remover({required String baseDir, required String id}) async {
    lista = lista.where((outra) => outra != id).toList();
    aEspera.add(id);
  }

  Future<void> desfazer({required String baseDir, required String id}) async {
    if (recusaDesfazer != null) throw recusaDesfazer!;
    aEspera.remove(id);
    lista = <String>[...lista, id];
  }

  Future<void> apagar({required String baseDir, required String id}) async {
    aEspera.remove(id);
    apagadas.add(id);
  }
}

AnotacaoDaObra _anotacao(String texto) => AnotacaoDaObra(
  texto: texto,
  atualizadoEm: texto.isEmpty ? null : '2026-12-19T20:00:00Z',
  arquivoIlegivel: false,
);

EventoAgenda _evento(String nome, String? data, String musica) => EventoAgenda(
  id: '$nome-$data',
  nome: nome,
  data: data,
  tipo: 'culto',
  execucoes: <ExecucaoAgenda>[
    ExecucaoAgenda(
      songId: musica,
      titulo: musica,
      atribuicoes: const <AtribuicaoAgenda>[],
    ),
  ],
  participantes: const <ParticipanteAgenda>[],
  core: 'falso',
);

void main() {
  late Directory temp;
  late _Nucleo nucleo;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('kentron-biblioteca-remocao');
    definirBibliotecaDirParaTeste(temp.path);
    nucleo = _Nucleo(<String>['aurora', 'santo', 'vento']);
  });

  tearDown(() async {
    definirBibliotecaDirParaTeste(null);
    if (temp.existsSync()) await temp.delete(recursive: true);
  });

  Future<void> montar(
    WidgetTester tester, {
    Future<AnotacaoDaObra> Function({
      required String baseDir,
      required String id,
    })?
    ler,
    List<EventoAgenda> agenda = const <EventoAgenda>[],
    DateTime Function()? relogio,
    Size tela = const Size(390, 844),
  }) async {
    tester.view.physicalSize = tela;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      KentronApp(
        locale: const Locale('pt'),
        home: LibraryPage(
          listar: nucleo.listar,
          lerAnotacao:
              ler ??
              ({required String baseDir, required String id}) async =>
                  _anotacao(''),
          carregarAgenda: ({required String baseDir}) async => agenda,
          remover: nucleo.remover,
          desfazer: nucleo.desfazer,
          apagar: nucleo.apagar,
          relogio: relogio ?? () => DateTime(2026, 12, 29, 10),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder cartao(String nome) => find.widgetWithText(ListTile, nome);
  Finder aviso(String nome) => find.text('“$nome” removida');

  Future<void> tocarRemover(WidgetTester tester, String nome) async {
    await tester.tap(
      find.descendant(of: cartao(nome), matching: find.byTooltip('Ações')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remover'));
    await tester.pumpAndSettle();
  }

  Future<void> esperarOAviso(WidgetTester tester) async {
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
  }

  testWidgets('some da lista na hora, e só é apagada quando o aviso fecha', (
    tester,
  ) async {
    await montar(tester);
    await tocarRemover(tester, 'santo');
    expect(cartao('santo'), findsNothing);
    expect(aviso('santo'), findsOneWidget);

    await tester.pump(const Duration(seconds: 9));
    expect(nucleo.aEspera, <String>['santo'], reason: 'o aviso está na tela');
    expect(nucleo.apagadas, isEmpty);

    await esperarOAviso(tester);
    expect(aviso('santo'), findsNothing);
    expect(nucleo.apagadas, <String>['santo']);
  });

  testWidgets('"Desfazer" traz a música de volta e nada é apagado', (
    tester,
  ) async {
    await montar(tester);
    await tocarRemover(tester, 'santo');
    await tester.tap(find.text('Desfazer'));
    await tester.pumpAndSettle();
    expect(cartao('santo'), findsOneWidget);
    await esperarOAviso(tester);
    expect(nucleo.aEspera, isEmpty);
    expect(nucleo.apagadas, isEmpty);
  });

  testWidgets('remover outra fecha o primeiro prazo e abre o da segunda', (
    tester,
  ) async {
    await montar(tester);
    await tocarRemover(tester, 'santo');
    await tocarRemover(tester, 'vento');
    expect(aviso('santo'), findsNothing);
    expect(aviso('vento'), findsOneWidget);
    expect(nucleo.apagadas, <String>['santo']);
    expect(nucleo.aEspera, <String>['vento']);

    await tester.tap(find.text('Desfazer'));
    await tester.pumpAndSettle();
    expect(cartao('vento'), findsOneWidget);
    expect(cartao('santo'), findsNothing);
  });

  testWidgets(
    'sair da Biblioteca não tira a volta nem deixa a pasta para trás',
    (tester) async {
      await montar(tester);
      final navegador = tester.state<NavigatorState>(
        find.byType(Navigator).first,
      );
      await tocarRemover(tester, 'santo');
      navegador.pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => const Scaffold(body: Text('x')),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(LibraryPage), findsNothing);
      await tester.tap(find.text('Desfazer'));
      await tester.pumpAndSettle();
      expect(nucleo.lista, contains('santo'));

      navegador.pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => LibraryPage(
            listar: nucleo.listar,
            lerAnotacao:
                ({required String baseDir, required String id}) async =>
                    _anotacao(''),
            carregarAgenda: ({required String baseDir}) async =>
                const <EventoAgenda>[],
            remover: nucleo.remover,
            desfazer: nucleo.desfazer,
            apagar: nucleo.apagar,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tocarRemover(tester, 'santo');
      navegador.pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => const Scaffold(body: Text('x')),
        ),
      );
      await tester.pumpAndSettle();
      await esperarOAviso(tester);
      expect(nucleo.apagadas, <String>['santo']);
    },
  );

  testWidgets('se não voltar, diz qual música e deixa tentar de novo', (
    tester,
  ) async {
    await montar(tester);
    nucleo.recusaDesfazer = StateError('já existe outra obra com o id santo');
    await tocarRemover(tester, 'santo');
    await tester.tap(find.text('Desfazer'));
    await tester.pumpAndSettle();
    expect(
      find.text('Não foi possível trazer “santo” de volta.'),
      findsOneWidget,
    );
    expect(find.textContaining('Bad state'), findsNothing);

    // O aviso da falha não some sozinho, e a pasta continua guardada.
    await esperarOAviso(tester);
    expect(nucleo.aEspera, <String>['santo']);
    nucleo.recusaDesfazer = null;
    await tester.tap(find.text('Tentar novamente'));
    await tester.pumpAndSettle();
    expect(cartao('santo'), findsOneWidget);
  });

  testWidgets('com leitor de tela, o aviso espera o toque', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(accessibleNavigation: true);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await montar(tester);
    await tocarRemover(tester, 'santo');
    await tester.pump(const Duration(minutes: 2));
    await tester.pumpAndSettle();
    expect(aviso('santo'), findsOneWidget);
    expect(nucleo.apagadas, isEmpty);
  });

  testWidgets('a lista fica onde o dedo estava', (tester) async {
    nucleo = _Nucleo(<String>[for (var i = 10; i < 34; i++) 'música $i']);
    await montar(tester);
    await tester.drag(find.byType(ListView), const Offset(0, -500));
    await tester.pumpAndSettle();
    double topo() => tester.getTopLeft(cartao('música 19')).dy;
    final antes = topo();
    await tocarRemover(tester, 'música 20');
    expect(topo(), antes);
    await tester.tap(find.text('Desfazer'));
    await tester.pumpAndSettle();
    expect(topo(), antes);
    expect(cartao('música 20'), findsOneWidget);
  });

  group('música que está em evento', () {
    testWidgets('não sai: o aviso diz qual evento e leva à agenda', (
      tester,
    ) async {
      await montar(
        tester,
        // Nem pergunta da anotação: não há o que remover.
        ler: ({required String baseDir, required String id}) async =>
            _anotacao('Entrada suave'),
        agenda: <EventoAgenda>[
          _evento('Culto da manhã', '2999-01-04', 'santo'),
          _evento('Ensaio', null, 'vento'),
        ],
      );
      await tocarRemover(tester, 'santo');
      expect(
        find.text(
          '“santo” está em Culto da manhã (4 de jan.). '
          'Tire a música do evento antes de remover.',
        ),
        findsOneWidget,
      );
      expect(cartao('santo'), findsOneWidget);
      expect(
        find.byKey(const Key('biblioteca-remover-com-anotacao')),
        findsNothing,
      );
      expect(nucleo.aEspera, isEmpty);
      expect(find.text('Abrir agenda'), findsOneWidget);
    });

    testWidgets('em mais de um, nomeia o mais próximo e conta os outros', (
      tester,
    ) async {
      await montar(
        tester,
        agenda: <EventoAgenda>[
          _evento('Culto', '2999-01-04', 'santo'),
          _evento('Ensaio', '2999-02-04', 'santo'),
          _evento('Sem data', null, 'santo'),
        ],
      );
      await tocarRemover(tester, 'santo');
      expect(
        find.text(
          '“santo” está em Culto (4 de jan.) e em mais 2 eventos. '
          'Tire a música deles antes de remover.',
        ),
        findsOneWidget,
      );
      expect(nucleo.aEspera, isEmpty);
    });

    testWidgets('evento passado não bloqueia: remove e deixa o histórico', (
      tester,
    ) async {
      await montar(
        tester,
        agenda: <EventoAgenda>[_evento('Culto passado', '2026-01-04', 'santo')],
      );
      await tocarRemover(tester, 'santo');
      expect(find.byKey(const Key('biblioteca-em-evento')), findsNothing);
      expect(nucleo.aEspera, <String>['santo']);
      expect(aviso('santo'), findsOneWidget);
    });

    testWidgets('evento de hoje ainda bloqueia', (tester) async {
      await montar(
        tester,
        agenda: <EventoAgenda>[_evento('Culto de hoje', '2026-12-29', 'santo')],
      );
      await tocarRemover(tester, 'santo');
      expect(find.byKey(const Key('biblioteca-em-evento')), findsOneWidget);
      expect(find.textContaining('Culto de hoje'), findsOneWidget);
      expect(nucleo.aEspera, isEmpty);
    });
  });

  group('anotação pessoal (ADR-0060)', () {
    Future<AnotacaoDaObra> comAnotacao({
      required String baseDir,
      required String id,
    }) async => _anotacao('Entrada suave');

    testWidgets('sem anotação, não pergunta', (tester) async {
      await montar(tester);
      await tocarRemover(tester, 'santo');
      expect(
        find.byKey(const Key('biblioteca-remover-com-anotacao')),
        findsNothing,
      );
      expect(nucleo.aEspera, <String>['santo']);
    });

    testWidgets('com anotação, diz que ela vai junto; cancelar não remove', (
      tester,
    ) async {
      await montar(tester, ler: comAnotacao);
      await tocarRemover(tester, 'santo');
      expect(
        find.byKey(const Key('biblioteca-remover-com-anotacao')),
        findsOneWidget,
      );
      expect(
        find.textContaining('anotação sua, que vai junto'),
        findsOneWidget,
      );
      expect(
        find.textContaining('não pode ser desfeito'),
        findsNothing,
        reason: 'agora pode',
      );
      expect(nucleo.aEspera, isEmpty, reason: 'nada some antes da confirmação');

      await tester.tap(find.byKey(const Key('biblioteca-remover-cancelar')));
      await tester.pumpAndSettle();
      expect(nucleo.aEspera, isEmpty);
      expect(cartao('santo'), findsOneWidget);
    });

    testWidgets('com anotação, confirmar remove com volta', (tester) async {
      await montar(tester, ler: comAnotacao);
      await tocarRemover(tester, 'santo');
      await tester.tap(find.byKey(const Key('biblioteca-remover-confirmar')));
      await tester.pumpAndSettle();
      expect(nucleo.aEspera, <String>['santo']);
      expect(find.text('Desfazer'), findsOneWidget);
    });

    testWidgets('leitura que falha também confirma', (tester) async {
      await montar(
        tester,
        ler: ({required String baseDir, required String id}) async =>
            throw Exception('versão mais nova'),
      );
      await tocarRemover(tester, 'santo');
      expect(
        find.byKey(const Key('biblioteca-remover-com-anotacao')),
        findsOneWidget,
      );
      expect(nucleo.aEspera, isEmpty, reason: 'sem ler, não some em silêncio');
    });
  });
}
