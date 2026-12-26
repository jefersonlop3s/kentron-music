import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/main.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/ajuste_local.dart';
import 'package:kentron_app/src/stage/ajustes_page.dart';
import 'package:kentron_app/src/stage/home_page.dart';
import 'package:kentron_app/src/stage/idioma.dart';
import 'package:kentron_app/src/stage/menu_principal.dart';
import 'package:kentron_app/src/stage/troca_de_area.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('guardado no aparelho', () {
    late Directory raiz;
    setUp(() => raiz = Directory.systemTemp.createTempSync('kentron-area'));
    tearDown(() => raiz.deleteSync(recursive: true));

    test('quem nunca escolheu fica com o menu', () {
      expect(carregarTrocaDeArea(raiz: raiz.path), TrocaDeArea.menu);
    });

    test('a escolha continua depois de fechar, e o resto não se perde', () {
      gravarAjuste('idioma', 'es', raiz: raiz.path);
      salvarTrocaDeArea(TrocaDeArea.barra, raiz: raiz.path);
      expect(carregarTrocaDeArea(raiz: raiz.path), TrocaDeArea.barra);
      expect(lerAjuste('idioma', raiz: raiz.path), 'es');
    });

    test('arquivo estragado não impede de abrir nem de escolher', () {
      arquivoDeAjustes(raiz: raiz.path).writeAsStringSync('{quebrado');
      expect(carregarTrocaDeArea(raiz: raiz.path), TrocaDeArea.menu);
      salvarTrocaDeArea(TrocaDeArea.barra, raiz: raiz.path);
      expect(carregarTrocaDeArea(raiz: raiz.path), TrocaDeArea.barra);
    });
  });

  Future<void> montar(
    WidgetTester tester,
    Widget tela, {
    required ControleDaTrocaDeArea areas,
    Size tamanho = const Size(393, 851),
  }) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = tamanho;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      KentronApp(locale: const Locale('pt'), trocaDeArea: areas, home: tela),
    );
    await tester.pumpAndSettle();
  }

  HomePage inicio() => HomePage(
    diretorioBase: '/sem/pasta',
    carregarBiblioteca: ({required String baseDir}) async => <SongSummary>[],
    carregarAgenda: ({required String baseDir}) async => <EventoAgenda>[],
  );

  AjustesPage ajustes(Directory raiz) => AjustesPage(
    raiz: raiz.path,
    diagnosticoDeMemoria: () async => throw StateError('sem núcleo'),
    informacoesDoSeparador: () async => throw StateError('sem núcleo'),
    informacoesDaPolifonia: () async => throw StateError('sem núcleo'),
  );

  testWidgets('no celular, o padrão é o menu', (tester) async {
    await montar(
      tester,
      inicio(),
      areas: ControleDaTrocaDeArea(TrocaDeArea.menu, salvar: (_) {}),
    );
    expect(find.byType(DrawerButton), findsOneWidget);
    expect(find.byType(BarraPrincipal), findsNothing);
  });

  testWidgets('com a barra, um toque troca de área', (tester) async {
    final raiz = Directory.systemTemp.createTempSync('kentron-area');
    addTearDown(() => raiz.deleteSync(recursive: true));
    await montar(
      tester,
      ajustes(raiz),
      areas: ControleDaTrocaDeArea(TrocaDeArea.barra, salvar: (_) {}),
      tamanho: const Size(375, 667),
    );
    expect(find.byType(DrawerButton), findsNothing);
    await tester.tap(find.text('Início'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(HomePage), findsOneWidget);
    expect(find.byType(BarraPrincipal), findsOneWidget);
  });

  testWidgets('escolher em Ajustes troca na hora e guarda', (tester) async {
    final raiz = Directory.systemTemp.createTempSync('kentron-area');
    addTearDown(() => raiz.deleteSync(recursive: true));
    final guardadas = <TrocaDeArea>[];
    await montar(
      tester,
      ajustes(raiz),
      areas: ControleDaTrocaDeArea(TrocaDeArea.menu, salvar: guardadas.add),
    );
    final linha = find.byKey(const Key('ajustes-troca-de-area'));
    await tester.scrollUntilVisible(
      linha,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(linha);
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: linha, matching: find.text('Menu')),
      findsOneWidget,
    );
    await tester.tap(linha);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Barra embaixo'));
    await tester.pumpAndSettle();

    expect(guardadas, <TrocaDeArea>[TrocaDeArea.barra]);
    expect(find.byType(BarraPrincipal), findsOneWidget);
    expect(find.byType(DrawerButton), findsNothing);
  });

  testWidgets('na tela larga é sempre a barra, e Ajustes não pergunta', (
    tester,
  ) async {
    final raiz = Directory.systemTemp.createTempSync('kentron-area');
    addTearDown(() => raiz.deleteSync(recursive: true));
    await montar(
      tester,
      ajustes(raiz),
      areas: ControleDaTrocaDeArea(TrocaDeArea.menu, salvar: (_) {}),
      tamanho: const Size(1440, 2400),
    );
    expect(find.byType(BarraPrincipal), findsOneWidget);
    expect(find.byKey(const Key('ajustes-idioma')), findsOneWidget);
    expect(find.byKey(const Key('ajustes-troca-de-area')), findsNothing);
  });
}
