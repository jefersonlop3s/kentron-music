import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/main.dart';
import 'package:kentron_app/src/design/kentron_widgets.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/library_page.dart';
import 'package:kentron_app/src/stage/song_reader_page.dart';
import 'package:material_ui/material_ui.dart';

/// A **Biblioteca** é o núcleo do produto: lista as obras e abre a cifra delas.
///
/// O teste é **hermético**: injeta a lista (o disco não é tocado e a ponte não
/// é chamada) — a persistência real é provada no `bridge_test`, que grava e lê
/// com o `cdylib` de verdade. Aqui se prova a tela: o que ela mostra e para onde
/// leva.
SongSummary _obra(
  String id,
  String titulo, {
  String? artista,
  bool audio = false,
  String? cifraEstado,
}) => SongSummary(
  id: id,
  title: titulo,
  titulo: titulo,
  artist: artista,
  core: 'kentron_ffi',
  sections: 0,
  chords: const <String>[],
  temGravacao: audio,
  cifraEstado: cifraEstado,
);

void main() {
  late Directory temp;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('kentron-biblioteca');
    definirBibliotecaDirParaTeste(temp.path);
  });

  tearDown(() async {
    definirBibliotecaDirParaTeste(null);
    if (temp.existsSync()) await temp.delete(recursive: true);
  });

  Future<void> montar(WidgetTester tester, List<SongSummary> obras) async {
    await tester.pumpWidget(
      KentronApp(
        locale: const Locale('pt'),
        home: LibraryPage(listar: ({required String baseDir}) async => obras),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('lista as obras salvas na biblioteca', (tester) async {
    await montar(tester, [
      _obra('alfa', 'Alfa', artista: 'Banda'),
      _obra('beta', 'Beta'),
    ]);

    expect(find.text('Alfa'), findsWidgets);
    expect(find.text('Beta'), findsWidgets);
    expect(find.text('Banda'), findsWidgets);
  });

  testWidgets('no celular a obra em revisão fica marcada no cartão', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await montar(tester, [
      _obra('alfa', 'Alfa', cifraEstado: 'em_revisao'),
      _obra('beta', 'Beta'),
    ]);
    expect(find.textContaining('Cifra em revisão'), findsOneWidget);
  });

  testWidgets('a biblioteca vazia não quebra', (tester) async {
    await montar(tester, const <SongSummary>[]);

    expect(find.byType(LibraryPage), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('tocar a obra abre o leitor de cifra', (tester) async {
    await montar(tester, [_obra('alfa', 'Alfa')]);

    await tester.tap(find.text('Alfa').first);
    await tester.pumpAndSettle();

    expect(find.byType(SongReaderPage), findsOneWidget);
  });

  testWidgets('a obra com gravação mostra o ícone de áudio', (tester) async {
    await montar(tester, [
      _obra('com-audio', 'Com Áudio', audio: true),
      _obra('sem-audio', 'Sem Áudio'),
    ]);

    expect(find.byIcon(Icons.album), findsOneWidget);
    expect(find.byIcon(Icons.music_note), findsOneWidget);
  });

  testWidgets('no celular a biblioteca vira cartões, não tabela', (tester) async {
    // Medido no aparelho (2026-12-06): a tabela de 10 colunas truncava título e
    // cabeçalho. Abaixo de 720 dp, cada obra vira um cartão.
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await montar(tester, [
      _obra('alfa', 'Alfa', artista: 'Banda'),
      _obra('beta', 'Beta'),
    ]);

    expect(find.byType(Table), findsNothing);
    expect(find.byType(ListTile), findsNWidgets(2));
    expect(find.text('Alfa'), findsOneWidget);
    expect(find.textContaining('Banda'), findsOneWidget);
    // Cabeçalho de seção do kit com a contagem de obras.
    expect(find.text('Biblioteca'), findsOneWidget);
    expect(find.text('2 músicas'), findsOneWidget);

    await tester.tap(find.text('Alfa'));
    await tester.pumpAndSettle();
    expect(find.byType(SongReaderPage), findsOneWidget);
  });

  testWidgets('a tabela larga também tem o cabeçalho e a contagem', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await montar(tester, [
      _obra('alfa', 'Alfa'),
      _obra('beta', 'Beta'),
      _obra('gama', 'Gama'),
    ]);
    expect(find.text('3 músicas'), findsOneWidget);
  });

  testWidgets('em tela larga a navegação vira barra inferior', (tester) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await montar(tester, const <SongSummary>[]);

    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.text('Início'), findsOneWidget);
    expect(find.text('Agenda'), findsOneWidget);
  });

  testWidgets('em tela estreita não há barra inferior', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await montar(tester, const <SongSummary>[]);

    expect(find.byType(NavigationBar), findsNothing);
  });

  testWidgets('o "+" abre o importador do export .xlsx', (tester) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      KentronApp(
        locale: const Locale('pt'),
        home: LibraryPage(
          listar: ({required String baseDir}) async => const <SongSummary>[],
          abrirImportarExport: () => Scaffold(
            appBar: AppBar(),
            body: const Text('importar export fake'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(KentronAppBar),
        matching: find.byIcon(Icons.add),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Importar planilha (.xlsx)'), findsOneWidget);
    await tester.tap(find.text('Importar planilha (.xlsx)'));
    await tester.pumpAndSettle();
    expect(find.text('importar export fake'), findsOneWidget);
  });
}
