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

EventoAgenda _evento(String id, String nome, List<String> ids) => EventoAgenda(
  id: id,
  nome: nome,
  data: '2026-12-13',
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
          abrirSetlist: (ids, diretorio) {
            abertos.add(ids.join(','));
            return Scaffold(body: Text('palco: ${ids.join(',')}'));
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    return abertos;
  }

  testWidgets('partir de um evento abre o palco com as músicas dele', (
    tester,
  ) async {
    final abertos = await montar(
      tester,
      eventos: <EventoAgenda>[
        _evento('culto', 'Culto de domingo', <String>['santo', 'hino-3']),
      ],
    );

    await tester.tap(find.byTooltip('Iniciar ensaio'));
    await tester.pumpAndSettle();

    expect(abertos, <String>['santo,hino-3']);
    expect(find.text('palco: santo,hino-3'), findsOneWidget);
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

    expect(find.text('Iniciar ensaio'), findsOneWidget, reason: 'nada marcado');
    await tester.tap(find.text('Santo'));
    await tester.tap(find.text('Outra'));
    await tester.pumpAndSettle();
    expect(find.text('Iniciar ensaio (2)'), findsOneWidget);

    await tester.tap(find.text('Iniciar ensaio (2)'));
    await tester.pumpAndSettle();
    expect(abertos.single.split(',').toSet(), <String>{'santo', 'outra'});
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
