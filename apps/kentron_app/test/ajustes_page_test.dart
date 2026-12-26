import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/main.dart';
import 'package:kentron_app/src/stage/ajustes_page.dart';
import 'package:kentron_app/src/stage/licencas.dart';
import 'package:kentron_app/src/stage/grafia.dart';
import 'package:kentron_app/src/stage/idioma.dart';
import 'package:kentron_app/src/stage/sistemas_de_notacao.dart';
import 'package:material_ui/material_ui.dart';

import 'apoio_de_erro.dart';

/// O seletor de idioma (pedido do dono, 2026-12-01): a escolha vale na hora e
/// sobrevive a fechar o app. O arquivo de ajustes é dublado — nenhum teste toca a
/// pasta real do usuário.
void main() {
  Directory raizTemporaria() {
    final raiz = Directory.systemTemp.createTempSync('kentron-ajustes-');
    addTearDown(() => raiz.deleteSync(recursive: true));
    return raiz;
  }

  /// Abre a linha [chave] de Ajustes, onde quer que ela esteja na lista.
  Future<void> abrirLinha(WidgetTester tester, String chave) async {
    final linha = find.byKey(Key(chave));
    await tester.scrollUntilVisible(
      linha,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(linha);
    await tester.pumpAndSettle();
    await tester.tap(linha);
    await tester.pumpAndSettle();
  }

  testWidgets('o que mais se usa está na primeira tela, com o valor em uso', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(393, 851);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      KentronApp(
        idiomas: ControleDeIdioma(const Locale('pt'), salvar: (_) async {}),
        home: AjustesPage(raiz: raizTemporaria().path),
      ),
    );
    await tester.pumpAndSettle();
    for (final nome in <String>[
      'Importar áudio',
      'Backup',
      'Pessoas e formações',
    ]) {
      expect(find.text(nome).hitTestable(), findsOneWidget, reason: nome);
    }

    // As alternativas só aparecem quando se toca na linha.
    await tester.scrollUntilVisible(
      find.byKey(const Key('ajustes-idioma')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Português'), findsOneWidget);
    expect(find.text('English'), findsNothing);
  });

  testWidgets('trocar para português muda a interface na hora e grava', (
    tester,
  ) async {
    final gravados = <Locale?>[];
    final controle = ControleDeIdioma(
      const Locale('en'),
      salvar: (idioma) async => gravados.add(idioma),
    );

    final raiz = raizTemporaria();
    await tester.pumpWidget(
      KentronApp(
        idiomas: controle,
        home: AjustesPage(raiz: raiz.path),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Settings'), findsOneWidget);
    await abrirLinha(tester, 'ajustes-idioma');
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

    final raiz = raizTemporaria();
    await tester.pumpWidget(
      KentronApp(
        idiomas: controle,
        home: AjustesPage(raiz: raiz.path),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Ajustes'), findsOneWidget);

    await abrirLinha(tester, 'ajustes-idioma');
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

    final raiz = raizTemporaria();
    await tester.pumpWidget(
      KentronApp(
        idiomas: controle,
        home: AjustesPage(raiz: raiz.path),
      ),
    );
    await tester.pumpAndSettle();

    await abrirLinha(tester, 'ajustes-idioma');
    await tester.tap(find.text('Português'));
    await tester.pumpAndSettle();

    expect(
      find.textContaining('Could not save the language choice'),
      findsOneWidget,
    );
    await esperarDetalheDoErro(tester, 'disco cheio');
  });

  test('a escolha sobrevive: grava e lê no mesmo diretório', () async {
    final raiz = Directory.systemTemp.createTempSync('kentron-idioma-');
    addTearDown(() => raiz.deleteSync(recursive: true));

    expect(
      await carregarIdioma(raiz: raiz.path),
      isNull,
      reason: 'sem arquivo',
    );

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
    tester.view.physicalSize = const Size(800, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final controle = ControleDeIdioma(const Locale('pt'), salvar: (_) async {});
    final raiz = raizTemporaria();
    await tester.pumpWidget(
      KentronApp(
        idiomas: controle,
        home: AjustesPage(raiz: raiz.path),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Músicas e dados'), findsOneWidget);
    expect(find.text('Importar áudio'), findsOneWidget);
    expect(find.text('Backup'), findsOneWidget);
    expect(find.text('Restaurar backup'), findsOneWidget);
    expect(find.byKey(const Key('ajustes-restaurar-backup')), findsOneWidget);
    expect(find.byKey(const Key('ajustes-stems')), findsOneWidget);
    expect(find.text('Stems guardados'), findsOneWidget);
  });

  testWidgets('escolher o sistema de notação grava a escolha', (tester) async {
    final salvos = <SistemaDeNotacao>[];
    final controle = ControleDeIdioma(const Locale('pt'), salvar: (_) async {});
    await tester.pumpWidget(
      KentronApp(
        idiomas: controle,
        home: AjustesPage(
          raiz: raizTemporaria().path,
          carregarSistemaDeNotacao: () async => SistemaDeNotacao.common,
          salvarSistemaDeNotacao: (valor) async => salvos.add(valor),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await abrirLinha(tester, 'ajustes-notacao');
    await tester.tap(find.text('Latino'));
    await tester.pumpAndSettle();

    expect(salvos, <SistemaDeNotacao>[SistemaDeNotacao.latin]);
    expect(find.text('Sistema de notação salvo.'), findsOneWidget);
  });

  testWidgets(
    'a raiz injetada isola leitura e gravação de todas as preferências',
    (tester) async {
      tester.view.physicalSize = const Size(800, 3000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final raiz = raizTemporaria();
      final arquivo = File('${raiz.path}/ajustes.json');
      arquivo.writeAsStringSync(
        jsonEncode(<String, Object?>{
          'acidentes': 'sustenidos',
          'sistema': 'latin',
          'banda_aceita_atualizacao': true,
          'banda_contagem_cue': true,
        }),
      );
      final controle = ControleDeIdioma(
        const Locale('pt'),
        salvar: (_) async {},
      );
      await tester.pumpWidget(
        KentronApp(
          idiomas: controle,
          home: AjustesPage(raiz: raiz.path),
        ),
      );
      // A leitura real do arquivo roda fora do relógio falso do teste de widget.
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pumpAndSettle();

      expect(
        find.text('sustenidos (D#, G#, A#)'),
        findsOneWidget,
        reason: 'leu o arquivo da raiz injetada, não o do usuário',
      );
      expect(find.text('Latino'), findsOneWidget);
      expect(
        tester
            .widget<SwitchListTile>(
              find.byKey(const Key('ajustes-banda-aceita-atualizacao')),
            )
            .value,
        isTrue,
      );
      expect(
        tester
            .widget<SwitchListTile>(
              find.byKey(const Key('ajustes-banda-contagem-cue')),
            )
            .value,
        isTrue,
      );

      await abrirLinha(tester, 'ajustes-acidentes');
      await tester.tap(find.text('bemóis (Eb, Ab, Bb)'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pumpAndSettle();
      final gravado =
          jsonDecode(arquivo.readAsStringSync()) as Map<String, dynamic>;
      expect(gravado['acidentes'], Acidentes.bemoides.chave);
      expect(gravado['sistema'], 'latin', reason: 'preserva as outras chaves');
      expect(gravado['banda_aceita_atualizacao'], isTrue);
      expect(gravado['banda_contagem_cue'], isTrue);
    },
  );

  testWidgets('Sobre mostra os valores da ficha em letra menor (labelMd)', (
    tester,
  ) async {
    final raiz = raizTemporaria();
    await tester.pumpWidget(
      KentronApp(
        locale: const Locale('pt'),
        home: AjustesPage(raiz: raiz.path),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('0.1.0-alpha.2'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    for (final valor in <String>[
      '0.1.0-alpha.2',
      'kentron_ffi',
      Platform.operatingSystem,
      'Apache 2.0',
      'Próprios e de terceiros',
    ]) {
      final texto = tester.widget<Text>(find.text(valor));
      expect(texto.style?.fontSize, 14, reason: valor);
    }
  });

  testWidgets('Licenças de terceiros abre a página com a OFL das fontes', (
    tester,
  ) async {
    registrarLicencasDoApp();
    final raiz = raizTemporaria();
    await tester.pumpWidget(
      KentronApp(
        locale: const Locale('pt'),
        home: AjustesPage(raiz: raiz.path),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const Key('ajustes-licencas')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.text('Licenças de terceiros'), findsOneWidget);
    await tester.tap(find.byKey(const Key('ajustes-licencas')));
    await tester.pumpAndSettle();
    expect(find.byType(LicensePage), findsOneWidget);
    expect(find.textContaining('IBM Plex Sans'), findsWidgets);
  });

}
