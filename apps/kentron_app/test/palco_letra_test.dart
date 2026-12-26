//! E-016, F1.1: cinco tamanhos de letra, lembrados por aparelho.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/main.dart';
import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:kentron_app/src/stage/ajustes_page.dart';
import 'package:kentron_app/src/stage/preferencias_do_palco.dart';
import 'package:material_ui/material_ui.dart';

import 'suporte/palco_de_teste.dart';

/// O tamanho e a fonte com que a linha 1 da letra e o primeiro acorde saem.
({double letra, String? fonte, double acorde, String? fonteDoAcorde}) _naTela(
  WidgetTester tester,
) {
  TextStyle estilo(String texto) => tester
      .renderObjectList<RenderParagraph>(find.byType(RichText))
      .firstWhere((p) => p.text.toPlainText() == texto)
      .text
      .style!;
  final letra = tester
      .renderObjectList<RenderParagraph>(find.byType(RichText))
      .firstWhere((p) => p.text.toPlainText().contains('linha 1 da letra'))
      .text
      .style!;
  final acorde = estilo('E');
  return (
    letra: letra.fontSize!,
    fonte: letra.fontFamily,
    acorde: acorde.fontSize!,
    fonteDoAcorde: acorde.fontFamily,
  );
}

/// No celular a escolha está no menu do topo: o nome da música vem antes.
Future<void> _abrirFolha(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('leitura-mais')));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Tamanho da letra'));
  await tester.pumpAndSettle();
}

Directory _pasta() {
  final raiz = Directory.systemTemp.createTempSync('kentron-letra-');
  addTearDown(() => raiz.deleteSync(recursive: true));
  return raiz;
}

void main() {
  setUpAll(carregarFontesDoPalco);

  testWidgets('os cinco tamanhos valem na hora, com as fontes do app, e o '
      'último escolhido volta ao reabrir', (tester) async {
    final raiz = _pasta().path;
    Widget palco() => palcoDeTeste(
      carregarPreferencias: () => carregarPreferenciasDoPalco(raiz: raiz),
      salvarPreferencias: (p) => salvarPreferenciasDoPalco(p, raiz: raiz),
    );
    await montarPalco(tester, palco());
    expect(_naTela(tester).letra, 18, reason: 'o tamanho de sempre');

    await _abrirFolha(tester);
    final vistos = <double>[];
    for (final tamanho in TamanhoDaLetra.values) {
      final botao = find.byKey(Key('letra-${tamanho.name}'));
      expect(tester.getSize(botao).height, greaterThanOrEqualTo(48));
      expect(tester.getSize(botao).width, greaterThanOrEqualTo(48));
      await tester.tap(botao);
      await tester.pumpAndSettle();
      final visto = _naTela(tester);
      vistos.add(visto.letra);
      expect(visto.fonte, KentronType.sans);
      expect(visto.fonteDoAcorde, KentronType.mono);
      expect(visto.acorde, closeTo(visto.letra * .9, .01));
    }
    expect(vistos, <double>[16, 18, 21, 25, 30]);
    // A folha deixa a cifra à vista: é nela que se escolhe.
    expect(
      tester.getSize(find.byType(BottomSheet)).height,
      lessThanOrEqualTo(celular.height * .4),
    );

    // Fecha o app e abre de novo.
    await tester.pumpWidget(const SizedBox.shrink());
    await montarPalco(tester, palco());
    expect(_naTela(tester).letra, 30);
  });

  testWidgets('Ajustes tem a seção “No palco”, e a escolha chega à cifra', (
    tester,
  ) async {
    final raiz = _pasta().path;
    File('$raiz/ajustes.json').writeAsStringSync('{"idioma":"pt","outra":1}');
    await tester.pumpWidget(
      KentronApp(
        locale: const Locale('pt'),
        home: AjustesPage(raiz: raiz),
      ),
    );
    await tester.pumpAndSettle();
    final linha = find.byKey(const Key('ajustes-letra-do-palco'));
    await tester.scrollUntilVisible(
      find.text('No palco'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.text('No palco'), findsOneWidget);
    await tester.tap(linha);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('letra-grande')));
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: linha, matching: find.text('Grande')),
      findsOneWidget,
      reason: 'a linha diz o que está valendo',
    );
    expect(
      (await carregarPreferenciasDoPalco(raiz: raiz)).letra,
      TamanhoDaLetra.grande,
    );
    final guardado =
        jsonDecode(File('$raiz/ajustes.json').readAsStringSync()) as Map;
    expect(guardado['idioma'], 'pt');
    expect(guardado['outra'], 1, reason: 'as outras escolhas ficam');

    final anotacao = find.byKey(const Key('ajustes-anotacao-no-palco'));
    await tester.scrollUntilVisible(
      anotacao,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(tester.widget<SwitchListTile>(anotacao).value, isFalse);
    await tester.tap(anotacao);
    await tester.pumpAndSettle();
    final lida = await carregarPreferenciasDoPalco(raiz: raiz);
    expect(lida.anotacao, isTrue);
    expect(lida.letra, TamanhoDaLetra.grande);
  });

  testWidgets('quando não dá para guardar, vale na tela e o app diz', (
    tester,
  ) async {
    await montarPalco(
      tester,
      palcoDeTeste(
        salvarPreferencias: (_) async => throw const FileSystemException('x'),
      ),
    );
    await _abrirFolha(tester);
    await tester.tap(find.byKey(const Key('letra-grande')));
    await tester.pumpAndSettle();
    expect(_naTela(tester).letra, 21);
    await tester.tapAt(const Offset(200, 200));
    await tester.pumpAndSettle();
    expect(find.textContaining('Não foi possível guardar'), findsOneWidget);
  });

  test('arquivo estragado ou valor desconhecido dá o tamanho normal', () async {
    final raiz = _pasta().path;
    final arquivo = File('$raiz/ajustes.json');
    for (final conteudo in <String>[
      '{quebrado', '[]', '{"palco_letra":"gigante"}', '{"palco_letra":3}', //
    ]) {
      arquivo.writeAsStringSync(conteudo);
      expect(
        (await carregarPreferenciasDoPalco(raiz: raiz)).letra,
        TamanhoDaLetra.normal,
        reason: conteudo,
      );
    }
    await salvarPreferenciasDoPalco(
      const PreferenciasDoPalco(letra: TamanhoDaLetra.enorme),
      raiz: raiz,
    );
    expect(
      (await carregarPreferenciasDoPalco(raiz: raiz)).letra,
      TamanhoDaLetra.enorme,
    );
  });
}
