//! Os filtros avançados da Biblioteca na tela (E-004 F8.2, delta (a)): tom,
//! compasso e faixa de BPM, sem desalinhar o que o músico abre.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/main.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/library_page.dart';
import 'package:kentron_app/src/stage/song_reader_page.dart';
import 'package:material_ui/material_ui.dart';

SongSummary _obra(String id, {String? tom, double? bpm, String? compasso}) =>
    SongSummary(
      id: id,
      title: id,
      titulo: id,
      key: tom,
      bpm: bpm,
      time: compasso,
      core: 'kentron_ffi',
      sections: 0,
      chords: const <String>[],
      temGravacao: false,
    );

void main() {
  late Directory temp;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('kentron-biblioteca-filtros');
    definirBibliotecaDirParaTeste(temp.path);
  });

  tearDown(() async {
    definirBibliotecaDirParaTeste(null);
    if (temp.existsSync()) await temp.delete(recursive: true);
  });

  final obras = <SongSummary>[
    _obra('Alfa', tom: 'G', bpm: 72, compasso: '4/4'),
    _obra('Beta', tom: 'C', bpm: 120, compasso: '3/4'),
    _obra('Gama', tom: 'G', bpm: 90, compasso: '3/4'),
    _obra('Sem dados'),
  ];

  Future<void> montar(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      KentronApp(
        locale: const Locale('pt'),
        home: LibraryPage(listar: ({required String baseDir}) async => obras),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> escolher(WidgetTester tester, String chave, String texto) async {
    await tester.tap(find.byKey(Key(chave)));
    await tester.pumpAndSettle();
    await tester.tap(find.text(texto).last);
    await tester.pumpAndSettle();
  }

  Future<void> abrir(WidgetTester tester) async {
    await tester.tap(find.byKey(const Key('biblioteca-filtrar')));
    await tester.pumpAndSettle();
  }

  Future<void> aplicar(WidgetTester tester) async {
    await tester.tap(find.byKey(const Key('biblioteca-filtro-aplicar')));
    await tester.pumpAndSettle();
  }

  testWidgets('sem filtro, todas as obras aparecem e não há indicador', (
    tester,
  ) async {
    await montar(tester);
    for (final n in <String>['Alfa', 'Beta', 'Gama', 'Sem dados']) {
      expect(find.text(n), findsWidgets);
    }
    expect(find.widgetWithText(FilterChip, 'Filtrar'), findsOneWidget);
  });

  testWidgets('filtrar por tom esconde o resto e mostra "N de M"', (
    tester,
  ) async {
    await montar(tester);
    await abrir(tester);
    await escolher(tester, 'biblioteca-filtro-tom', 'G');
    await aplicar(tester);

    expect(find.text('Alfa'), findsWidgets);
    expect(find.text('Gama'), findsWidgets);
    expect(find.text('Beta'), findsNothing);
    expect(find.text('Sem dados'), findsNothing, reason: 'sem tom não passa');
    expect(find.text('2 de 4'), findsOneWidget);
    // A etiqueta diz qual filtro está valendo, não só quantos.
    expect(find.widgetWithText(FilterChip, 'G'), findsOneWidget);
  });

  testWidgets('tom, compasso e faixa de BPM se combinam', (tester) async {
    await montar(tester);
    await abrir(tester);
    await escolher(tester, 'biblioteca-filtro-compasso', '3/4');
    await tester.enterText(
      find.byKey(const Key('biblioteca-filtro-bpm-max')),
      '100',
    );
    await aplicar(tester);

    expect(find.text('Gama'), findsWidgets, reason: '3/4 e 90 BPM');
    expect(find.text('Beta'), findsNothing, reason: '3/4 mas 120 BPM');
    expect(find.text('Alfa'), findsNothing, reason: '72 BPM mas 4/4');
    expect(find.text('1 de 4'), findsOneWidget);
  });

  testWidgets('a vírgula decimal vale no BPM', (tester) async {
    await montar(tester);
    await abrir(tester);
    await tester.enterText(
      find.byKey(const Key('biblioteca-filtro-bpm-min')),
      '119,5',
    );
    await aplicar(tester);
    expect(find.text('Beta'), findsWidgets);
    expect(find.text('Gama'), findsNothing);
  });

  testWidgets(
    'filtro que zera a lista diz por quê e limpar traz tudo de volta',
    (tester) async {
      await montar(tester);
      await abrir(tester);
      await escolher(tester, 'biblioteca-filtro-tom', 'C');
      await escolher(tester, 'biblioteca-filtro-compasso', '4/4');
      await aplicar(tester);

      expect(find.byKey(const Key('biblioteca-filtro-vazio')), findsOneWidget);
      expect(
        find.textContaining('Nenhuma cifra na biblioteca'),
        findsNothing,
        reason: 'a biblioteca existe; é o filtro que esconde',
      );

      await tester.tap(find.byKey(const Key('biblioteca-filtro-limpar')));
      await tester.pumpAndSettle();
      for (final n in <String>['Alfa', 'Beta', 'Gama', 'Sem dados']) {
        expect(find.text(n), findsWidgets);
      }
    },
  );

  testWidgets('o diálogo reabre com o filtro vigente e "Limpar filtros" zera', (
    tester,
  ) async {
    await montar(tester);
    await abrir(tester);
    await tester.enterText(
      find.byKey(const Key('biblioteca-filtro-bpm-min')),
      '100',
    );
    await aplicar(tester);
    expect(find.text('Alfa'), findsNothing);

    await abrir(tester);
    expect(find.widgetWithText(TextField, '100'), findsOneWidget);
    await tester.tap(find.byKey(const Key('biblioteca-filtro-zerar')));
    await tester.pumpAndSettle();
    expect(find.text('Alfa'), findsWidgets);
    expect(find.widgetWithText(FilterChip, 'Filtrar'), findsOneWidget);
  });

  testWidgets(
    'filtrada, a obra tocada é a certa e o Palco recebe a lista filtrada',
    (tester) async {
      await montar(tester);
      await abrir(tester);
      await escolher(tester, 'biblioteca-filtro-tom', 'G');
      await aplicar(tester);

      await tester.tap(find.text('Gama').first);
      await tester.pumpAndSettle();

      final leitor = tester.widget<SongReaderPage>(find.byType(SongReaderPage));
      final lista = leitor.biblioteca!;
      expect(lista.map((o) => o.id), <String>['Alfa', 'Gama']);
      expect(
        lista[leitor.indiceNaBiblioteca].id,
        'Gama',
        reason:
            'o índice aponta para a obra tocada, não para a posição na lista inteira',
      );
    },
  );

  testWidgets('mudar a ordem com filtro ativo mantém o filtro', (tester) async {
    await montar(tester);
    await abrir(tester);
    await escolher(tester, 'biblioteca-filtro-tom', 'G');
    await aplicar(tester);

    expect(find.text('Por artista'), findsOneWidget);
    await tester.tap(find.byTooltip('Ordenar por'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Música').last);
    await tester.pumpAndSettle();

    expect(find.text('Por música'), findsOneWidget);
    expect(find.text('2 de 4'), findsOneWidget);
    expect(
      find.text('Beta'),
      findsNothing,
      reason: 'o filtro sobrevive à ordem',
    );
    expect(find.text('Sem dados'), findsNothing);
  });

  testWidgets('recarregar com filtro ativo mantém o filtro', (tester) async {
    await montar(tester);
    await abrir(tester);
    await escolher(tester, 'biblioteca-filtro-tom', 'G');
    await aplicar(tester);

    // Puxar a lista para baixo relê; não há mais botão para isso.
    await tester.fling(find.text('Alfa'), const Offset(0, 400), 1000);
    await tester.pumpAndSettle();

    expect(find.text('2 de 4'), findsOneWidget);
    expect(
      find.text('Beta'),
      findsNothing,
      reason: 'o filtro sobrevive ao recarregar',
    );
  });
}
