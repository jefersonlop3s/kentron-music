//! A tela de ensaio: parte de um evento ou é avulsa (decisão do dono, 2026-12-11).
import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/main.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/ensaio_page.dart';
import 'package:material_ui/material_ui.dart';

SongSummary _musica(String id, String titulo, {String? artista}) => SongSummary(
  id: id,
  title: titulo,
  titulo: titulo,
  artist: artista,
  core: 'falso',
  sections: 0,
  chords: const <String>[],
  temGravacao: false,
);

EventoAgenda _evento(
  String id,
  String nome,
  List<String> ids, {
  String data = '2026-12-13',
}) => EventoAgenda(
  id: id,
  nome: nome,
  data: data,
  tipo: 'culto',
  execucoes: <ExecucaoAgenda>[
    for (final songId in ids)
      ExecucaoAgenda(
        songId: songId,
        titulo: songId,
        atribuicoes: const <AtribuicaoAgenda>[],
      ),
  ],
  core: 'falso',

  participantes: <ParticipanteAgenda>[],
);

/// Evento cujo segundo item declarou tom, capotraste, BPM e compasso.
EventoAgenda _eventoComTom() => const EventoAgenda(
  id: 'culto',
  nome: 'Culto de domingo',
  data: '2026-12-13',
  tipo: 'culto',
  execucoes: <ExecucaoAgenda>[
    ExecucaoAgenda(
      songId: 'santo',
      titulo: 'santo',
      atribuicoes: <AtribuicaoAgenda>[],
    ),
    ExecucaoAgenda(
      songId: 'hino-3',
      titulo: 'hino-3',
      tom: 'D',
      capo: 2,
      bpm: 92,
      compasso: '3/4',
      atribuicoes: <AtribuicaoAgenda>[],
    ),
  ],
  core: 'falso',
  participantes: <ParticipanteAgenda>[],
);

void main() {
  Future<List<String>> montar(
    WidgetTester tester, {
    List<EventoAgenda> eventos = const <EventoAgenda>[],
    List<SongSummary> musicas = const <SongSummary>[],
  }) async {
    final abertos = <String>[];
    await tester.pumpWidget(
      KentronApp(
        locale: const Locale('pt'),
        home: EnsaioPage(
          diretorioBase: '/tmp/biblioteca',
          carregarAgenda: (_) async => eventos,
          carregarBiblioteca: ({required String baseDir}) async => musicas,
          relogio: () => DateTime(2026, 12, 12, 9),
          abrirSetlist: (ids, diretorio, tons, {List<int?>? capos, List<int?>? bpms, List<String?>? compassos}) {
            abertos.add(ids.join(','));
            return Scaffold(body: Text('palco: ${ids.join(',')}'));
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    return abertos;
  }

  testWidgets('o próximo evento é o primeiro da lista', (tester) async {
    await montar(
      tester,
      eventos: <EventoAgenda>[
        _evento('a', 'Casamento', <String>['santo'], data: '2027-02-20'),
        _evento('b', 'Culto passado', <String>['santo'], data: '2026-12-06'),
        _evento('c', 'Culto de amanhã', <String>['santo']),
      ],
    );
    // Só o próximo à vista; os outros a um toque.
    expect(find.text('Casamento'), findsNothing);
    await tester.tap(find.text('Ver todos os 3 eventos'));
    await tester.pumpAndSettle();
    double topo(String nome) => tester.getTopLeft(find.text(nome)).dy;
    expect(topo('Culto de amanhã'), lessThan(topo('Casamento')));
    expect(topo('Casamento'), lessThan(topo('Culto passado')));
  });

  testWidgets('partir de um evento abre o palco com as músicas dele', (
    tester,
  ) async {
    final abertos = await montar(
      tester,
      eventos: <EventoAgenda>[
        _evento('culto', 'Culto de domingo', <String>['santo', 'hino-3']),
      ],
    );

    await tester.tap(find.text('Ensaiar'));
    await tester.pumpAndSettle();

    expect(abertos, <String>['santo,hino-3']);
    expect(find.text('palco: santo,hino-3'), findsOneWidget);
  });

  testWidgets('partir de um evento leva o tom, o capotraste, o BPM e o '
      'compasso que ele declarou para cada música; o ensaio avulso não leva '
      'nada (F5.2, ENS-1)', (tester) async {
    final tonsPedidos = <List<String?>>[];
    final pedidos = <(List<int?>?, List<int?>?, List<String?>?)>[];
    await tester.pumpWidget(
      KentronApp(
        locale: const Locale('pt'),
        home: EnsaioPage(
          diretorioBase: '/tmp/biblioteca',
          carregarAgenda: (_) async => <EventoAgenda>[_eventoComTom()],
          carregarBiblioteca: ({required String baseDir}) async =>
              <SongSummary>[_musica('outra', 'Outra')],
          abrirSetlist: (ids, diretorio, tons, {List<int?>? capos, List<int?>? bpms, List<String?>? compassos}) {
            tonsPedidos.add(tons);
            pedidos.add((capos, bpms, compassos));
            return const Scaffold(body: Text('palco'));
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Ensaiar'));
    await tester.pumpAndSettle();
    expect(tonsPedidos.single, <String?>[null, 'D']);
    final (capos, bpms, compassos) = pedidos.single;
    expect(capos, <int?>[null, 2]);
    expect(bpms, <int?>[null, 92]);
    expect(compassos, <String?>[null, '3/4']);

    // De volta ao ensaio, marca uma música avulsa: nada vai junto.
    Navigator.of(tester.element(find.text('palco'))).pop();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Outra'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Iniciar ensaio'));
    await tester.pumpAndSettle();
    expect(tonsPedidos.last, isEmpty);
    expect(pedidos.last, (null, null, null));
  });

  testWidgets('ensaio avulso usa só as músicas marcadas', (tester) async {
    final abertos = await montar(
      tester,
      musicas: <SongSummary>[
        _musica('santo', 'Santo'),
        _musica('hino-3', 'Hino 3'),
        _musica('outra', 'Outra'),
      ],
    );

    expect(find.text('Marque as músicas do ensaio'), findsOneWidget);
    await tester.tap(find.text('Santo'));
    await tester.tap(find.text('Outra'));
    await tester.pumpAndSettle();
    expect(find.textContaining('2 músicas'), findsOneWidget);

    await tester.tap(find.text('Iniciar ensaio'));
    await tester.pumpAndSettle();
    expect(abertos.single, 'santo,outra', reason: 'na ordem em que marcou');
  });

  testWidgets('em 313 músicas, Iniciar fica à vista e a busca acha sem acento', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(375, 667);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final abertos = await montar(
      tester,
      eventos: <EventoAgenda>[
        _evento('c', 'Culto', <String>['santo']),
      ],
      musicas: <SongSummary>[
        for (var i = 0; i < 312; i++) _musica('m$i', 'Canção $i'),
        _musica('ultima', 'Última Estação'),
      ],
    );
    final iniciar = find.byKey(const Key('ensaio-iniciar'));
    expect(iniciar.hitTestable(), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'ESTACAO');
    // Com o teclado aberto o botão e o resultado continuam à vista.
    tester.view.viewInsets = const FakeViewPadding(bottom: 260);
    await tester.pumpAndSettle();
    expect(find.byType(CheckboxListTile), findsOneWidget);
    await tester.tap(find.text('Última Estação'));
    await tester.pumpAndSettle();
    expect(iniciar.hitTestable(), findsOneWidget);
    // O nome seguinte entra no lugar do anterior.
    final campo = tester.widget<TextField>(find.byType(TextField));
    expect(campo.controller!.selection.textInside('ESTACAO'), 'ESTACAO');

    await tester.enterText(find.byType(TextField), 'nada disso');
    await tester.pumpAndSettle();
    expect(find.textContaining('Nenhuma música com'), findsOneWidget);
    await tester.tap(find.byKey(const Key('busca-limpar')));
    await tester.pumpAndSettle();
    expect(find.text('Canção 0'), findsOneWidget);

    await tester.tap(iniciar);
    await tester.pumpAndSettle();
    expect(abertos, <String>['ultima']);
  });

  testWidgets('sem evento e sem música, a tela diz o que fazer', (
    tester,
  ) async {
    await montar(tester);

    expect(find.textContaining('Nenhum evento na agenda'), findsOneWidget);
    expect(find.textContaining('A biblioteca está vazia'), findsOneWidget);
    final botao = tester.widget<FilledButton>(find.byType(FilledButton));
    expect(botao.onPressed, isNull, reason: 'sem música não há ensaio');
  });
}
