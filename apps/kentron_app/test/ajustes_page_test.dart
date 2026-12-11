import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/main.dart';
import 'package:kentron_app/src/stage/ajustes_page.dart';
import 'package:kentron_app/src/stage/idioma.dart';
import 'package:kentron_app/src/stage/sistemas_de_notacao.dart';
import 'package:material_ui/material_ui.dart';

/// O seletor de idioma (pedido do dono, 2026-12-01): a escolha vale na hora e
/// sobrevive a fechar o app. O arquivo de ajustes é dublado — nenhum teste toca a
/// pasta real do usuário.
void main() {
  testWidgets('trocar para português muda a interface na hora e grava', (
    tester,
  ) async {
    final gravados = <Locale?>[];
    final controle = ControleDeIdioma(
      const Locale('en'),
      salvar: (idioma) async => gravados.add(idioma),
    );

    await tester.pumpWidget(
      KentronApp(idiomas: controle, home: const AjustesPage()),
    );
    await tester.pumpAndSettle();

    expect(find.text('Settings'), findsOneWidget);
    expect(find.text('Follow the system'), findsOneWidget);

    await tester.tap(find.text('Português'));
    await tester.pumpAndSettle();

    expect(find.text('Ajustes'), findsOneWidget, reason: 'o título traduziu');
    expect(find.text('Idioma da interface'), findsOneWidget);
    expect(gravados, <Locale?>[const Locale('pt')], reason: 'gravou a escolha');
    expect(controle.value, const Locale('pt'));
  });

  testWidgets('"seguir o sistema" volta a escolha para nula', (tester) async {
    final gravados = <Locale?>[];
    final controle = ControleDeIdioma(
      const Locale('pt'),
      salvar: (idioma) async => gravados.add(idioma),
    );

    await tester.pumpWidget(
      KentronApp(idiomas: controle, home: const AjustesPage()),
    );
    await tester.pumpAndSettle();
    expect(find.text('Ajustes'), findsOneWidget);

    await tester.tap(find.text('Seguir o sistema'));
    await tester.pumpAndSettle();

    expect(controle.value, isNull);
    expect(gravados, <Locale?>[null], reason: 'grava a ausência da chave');
  });

  testWidgets('se a gravação falhar, a tela diz — não finge que salvou', (
    tester,
  ) async {
    final controle = ControleDeIdioma(
      const Locale('en'),
      salvar: (_) async => throw Exception('disco cheio'),
    );

    await tester.pumpWidget(
      KentronApp(idiomas: controle, home: const AjustesPage()),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Português'));
    await tester.pumpAndSettle();

    expect(
      find.textContaining('Could not save the language choice'),
      findsOneWidget,
    );
    expect(find.textContaining('disco cheio'), findsOneWidget);
  });

  test('a escolha sobrevive: grava e lê no mesmo diretório', () async {
    final raiz = Directory.systemTemp.createTempSync('kentron-idioma-');
    addTearDown(() => raiz.deleteSync(recursive: true));

    expect(await carregarIdioma(raiz: raiz.path), isNull, reason: 'sem arquivo');

    await salvarIdioma(const Locale('es'), raiz: raiz.path);
    expect(await carregarIdioma(raiz: raiz.path), const Locale('es'));

    await salvarIdioma(null, raiz: raiz.path);
    expect(
      await carregarIdioma(raiz: raiz.path),
      isNull,
      reason: 'seguir o sistema',
    );

    // Ajuste corrompido não pode impedir o app de abrir: volta ao sistema.
    File('${raiz.path}/ajustes.json').writeAsStringSync('{ isto não é json');
    expect(await carregarIdioma(raiz: raiz.path), isNull);
  });

  testWidgets('Importar e Backup moram em Ajustes, não na navegação de topo', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final controle = ControleDeIdioma(
      const Locale('pt'),
      salvar: (_) async {},
    );
    await tester.pumpWidget(
      KentronApp(idiomas: controle, home: const AjustesPage()),
    );
    await tester.pumpAndSettle();

    expect(find.text('Acesso rápido'), findsOneWidget);
    expect(find.text('Importar áudio'), findsOneWidget);
    expect(find.text('Backup'), findsOneWidget);
  });

  testWidgets('escolher o sistema de notação grava a escolha', (tester) async {
    final salvos = <SistemaDeNotacao>[];
    final controle = ControleDeIdioma(
      const Locale('pt'),
      salvar: (_) async {},
    );
    await tester.pumpWidget(
      KentronApp(
        idiomas: controle,
        home: AjustesPage(
          carregarSistemaDeNotacao: () async => SistemaDeNotacao.common,
          salvarSistemaDeNotacao: (valor) async => salvos.add(valor),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Latino'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Latino'));
    await tester.pumpAndSettle();

    expect(salvos, <SistemaDeNotacao>[SistemaDeNotacao.latin]);
    expect(find.text('Sistema de notação salvo.'), findsOneWidget);
  });
}
