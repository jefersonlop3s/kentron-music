//! E-016, F1.2: tocar na metade de baixo, seta ou pedal avança meia página, e a
//! última linha lida continua à vista.
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/stage/sessao_de_palco.dart';
import 'package:kentron_app/src/stage/sessao_mesh.dart';
import 'package:material_ui/material_ui.dart';

import 'suporte/palco_de_teste.dart';

/// As linhas da letra que aparecem inteiras na janela, pelo número.
List<int> _visiveis(WidgetTester tester) {
  final janela = janelaDaCifra(tester);
  final numero = RegExp(r'linha (\d+) da letra');
  return <int>[
    for (final p in tester.renderObjectList<RenderParagraph>(
      find.byType(RichText),
    ))
      if (numero.firstMatch(p.text.toPlainText()) case final achado?)
        if (p.localToGlobal(Offset.zero) & p.size case final caixa
            when caixa.top >= janela.top - .5 &&
                caixa.bottom <= janela.bottom + .5 &&
                caixa.left >= janela.left - .5 &&
                caixa.right <= janela.right + .5)
          int.parse(achado[1]!),
  ]..sort();
}

Future<void> _tocar(WidgetTester tester, double altura) async {
  final janela = janelaDaCifra(tester);
  await tester.tapAt(
    Offset(janela.center.dx, janela.top + janela.height * altura),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(carregarFontesDoPalco);

  for (final (nome, tela) in <(String, Size)>[
    ('celular', celular),
    ('iPhone 8', iphone8),
    ('tablet', tablet),
  ]) {
    testWidgets('$nome: lê a música inteira tocando na metade de baixo, sem '
        'pular linha', (tester) async {
      final cifra = cifraDeTeste(secoes: 24);
      await montarPalco(tester, palcoDeTeste(cifra: cifra), tamanho: tela);
      var antes = _visiveis(tester);
      expect(antes.first, 1);
      final lidas = <int>{...antes};
      var toques = 0;
      while (!lidas.contains(24 * 4)) {
        await _tocar(tester, .75);
        expect(++toques, lessThan(60), reason: 'não chega ao fim');
        final agora = _visiveis(tester);
        expect(agora, contains(antes.last), reason: 'a última lida continua');
        expect(agora.last, greaterThan(antes.last), reason: 'andou');
        lidas.addAll(agora);
        antes = agora;
      }
      expect(lidas.length, 24 * 4, reason: 'nenhuma linha ficou sem aparecer');
      // No fim, mais um toque não muda nada, nem de música.
      await _tocar(tester, .75);
      final fim = _visiveis(tester);
      await _tocar(tester, .75);
      expect(_visiveis(tester), fim);

      await _tocar(tester, .25);
      expect(_visiveis(tester).first, lessThan(fim.first), reason: 'volta');
    });
  }

  testWidgets('setas, Page Down, Page Up e espaço andam sem ninguém tocar na '
      'cifra antes', (tester) async {
    await montarPalco(tester, palcoDeTeste(cifra: cifraDeTeste(secoes: 24)));
    final inicio = _visiveis(tester);
    for (final (vai, volta) in <(LogicalKeyboardKey, LogicalKeyboardKey)>[
      (LogicalKeyboardKey.arrowDown, LogicalKeyboardKey.arrowUp),
      (LogicalKeyboardKey.arrowRight, LogicalKeyboardKey.arrowLeft),
      (LogicalKeyboardKey.pageDown, LogicalKeyboardKey.pageUp),
      (LogicalKeyboardKey.space, LogicalKeyboardKey.arrowUp),
    ]) {
      await tester.sendKeyEvent(vai);
      await tester.pumpAndSettle();
      expect(
        _visiveis(tester).first,
        greaterThan(inicio.first),
        reason: '$vai',
      );
      await tester.sendKeyEvent(volta);
      await tester.pumpAndSettle();
      expect(_visiveis(tester), inicio, reason: '$volta');
    }
    // O pedal continua valendo depois de abrir e fechar uma folha.
    await tester.tap(find.byKey(const Key('leitura-mais')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tamanho da letra'));
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(200, 200));
    await tester.pumpAndSettle();
    expect(_visiveis(tester), inicio, reason: 'fechar a folha não vira');
    await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
    await tester.pumpAndSettle();
    expect(_visiveis(tester).first, greaterThan(inicio.first));
  });

  testWidgets(
    'escrevendo um recado, as setas são do texto; depois de enviar, o '
    'pedal volta a virar',
    (tester) async {
      final (lider, _) = TransporteEmMemoria.par();
      await montarPalco(
        tester,
        palcoDeTeste(
          cifra: cifraDeTeste(secoes: 40),
          sessao: SessaoDePalco(musicas: idsDoPalco),
          rede: lider,
        ),
        tamanho: tablet,
      );
      await entrarNaRede(tester, conduz: true);
      final inicio = _visiveis(tester);
      final campo = find.byKey(const Key('talkback-texto'));
      await tester.tap(campo);
      await tester.enterText(campo, 'oi');
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      expect(_visiveis(tester), inicio);

      await tester.testTextInput.receiveAction(TextInputAction.send);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
      await tester.pumpAndSettle();
      expect(_visiveis(tester).last, greaterThan(inicio.last));
    },
  );

  testWidgets('dois toques seguidos somam, e a próxima música abre do alto', (
    tester,
  ) async {
    await montarPalco(
      tester,
      palcoDeTeste(
        cifra: cifraDeTeste(secoes: 24),
        sessao: SessaoDePalco(musicas: idsDoPalco),
      ),
    );
    double deslocamento() => tester
        .state<ScrollableState>(
          find
              .descendant(
                of: find.byKey(const Key('leitura-janela')),
                matching: find.byType(Scrollable),
              )
              .first,
        )
        .position
        .pixels;
    final altura = janelaDaCifra(tester).height;
    await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
    await tester.pump(const Duration(milliseconds: 40));
    await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
    await tester.pumpAndSettle();
    expect(deslocamento(), closeTo(altura, 1));

    await tester.tap(find.byKey(const Key('palco-proxima')));
    await tester.pumpAndSettle();
    expect(deslocamento(), 0);
  });
}
