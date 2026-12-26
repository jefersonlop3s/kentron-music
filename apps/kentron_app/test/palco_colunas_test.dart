//! E-016, F1.6: na tela larga a cifra se divide em colunas, e a música cabe
//! inteira sem rolar.
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/preferencias_do_palco.dart';
import 'package:material_ui/material_ui.dart';

import 'suporte/palco_de_teste.dart';

ScrollPosition _posicao(WidgetTester tester) => tester
    .state<ScrollableState>(
      find
          .descendant(
            of: find.byKey(const Key('leitura-janela')),
            matching: find.byType(Scrollable),
          )
          .first,
    )
    .position;

/// Onde está cada linha numerada da letra.
Map<int, Rect> _linhas(WidgetTester tester) {
  final numero = RegExp(r'linha (\d+) da letra');
  return <int, Rect>{
    for (final p in tester.renderObjectList<RenderParagraph>(
      find.byType(RichText),
    ))
      if (numero.firstMatch(p.text.toPlainText()) case final achado?)
        int.parse(achado[1]!): p.localToGlobal(Offset.zero) & p.size,
  };
}

void main() {
  setUpAll(carregarFontesDoPalco);

  testWidgets('a música do tamanho da da foto cabe inteira no tablet e no '
      'notebook, em colunas lidas de cima para baixo', (tester) async {
    // 24 linhas em seis partes: numa coluna só passavam 436 px da tela.
    for (final tela in const <Size>[tablet, notebook]) {
      await montarPalco(tester, palcoDeTeste(), tamanho: tela);
      expect(_posicao(tester).maxScrollExtent, 0, reason: '$tela');
      final janela = janelaDaCifra(tester);
      final linhas = _linhas(tester);
      expect(linhas, hasLength(24));
      expect(
        <double>{for (final l in linhas.values) l.left}.length,
        inInclusiveRange(2, 3),
      );
      for (var n = 1; n <= 24; n++) {
        final esta = linhas[n]!;
        expect(janela.contains(esta.topLeft), isTrue, reason: 'linha $n');
        expect(esta.bottom, lessThanOrEqualTo(janela.bottom));
        if (n == 1) continue;
        final antes = linhas[n - 1]!;
        expect(
          esta.left > antes.left || esta.top > antes.bottom,
          isTrue,
          reason: 'a linha $n vem embaixo da ${n - 1} ou na coluna seguinte',
        );
      }
      // O nome da parte fica na mesma coluna da primeira linha dela.
      for (var parte = 1; parte <= 6; parte++) {
        final nome = tester.getRect(find.text('Parte $parte'));
        final primeira = linhas[(parte - 1) * 4 + 1]!;
        expect(nome.left, primeira.left);
        expect(nome.bottom, lessThan(primeira.top));
      }
      await tester.pumpWidget(const SizedBox.shrink());
    }
  });

  testWidgets('música curta usa a largura toda, e o celular rola para baixo', (
    tester,
  ) async {
    await montarPalco(
      tester,
      palcoDeTeste(cifra: cifraDeTeste(secoes: 2)),
      tamanho: tablet,
    );
    expect(<double>{
      for (final l in _linhas(tester).values) l.left,
    }, hasLength(1));
    await tester.pumpWidget(const SizedBox.shrink());
    for (final tela in <Size>[celular, iphone8, celular.flipped]) {
      await montarPalco(tester, palcoDeTeste(), tamanho: tela);
      expect(_posicao(tester).axis, Axis.vertical, reason: '$tela');
      await tester.pumpWidget(const SizedBox.shrink());
    }
  });

  testWidgets('música comprida: a roda e o arrastar para cima levam adiante', (
    tester,
  ) async {
    await montarPalco(
      tester,
      palcoDeTeste(cifra: cifraDeTeste(secoes: 40)),
      tamanho: tablet,
    );
    final posicao = _posicao(tester);
    expect(posicao.axis, Axis.horizontal);
    expect(posicao.maxScrollExtent, greaterThan(0));
    final meio = janelaDaCifra(tester).center;

    await tester.dragFrom(meio, const Offset(0, -200));
    await tester.pumpAndSettle();
    final umaColuna = posicao.pixels;
    expect(umaColuna, greaterThan(300));
    // Andou uma coluna certa: a primeira linha à vista começa na margem.
    expect(
      _linhas(tester).values.map((l) => l.left).where((x) => x >= 0),
      contains(closeTo(16, 1)),
    );
    await tester.dragFrom(meio, const Offset(0, 200));
    await tester.pumpAndSettle();
    expect(posicao.pixels, 0);

    final roda = TestPointer(1, PointerDeviceKind.mouse)..hover(meio);
    await tester.sendEventToBinding(roda.scroll(const Offset(0, 120)));
    await tester.pumpAndSettle();
    expect(posicao.pixels, 120);
  });

  testWidgets('nenhuma linha sai cortada, em cinco letras, três telas e letra '
      'do aparelho de até 200%', (tester) async {
    final comprida = SongDetail(
      title: 'Longa',
      key: 'A',
      sections: <SongSection>[
        for (var s = 0; s < 4; s++)
          SongSection(
            name: 'Parte ${s + 1}',
            lines: <SongLine>[
              for (var l = 0; l < 3; l++)
                SongLine(
                  text:
                      'linha ${s * 3 + l + 1} da letra, que segue por muitas '
                      'palavras até passar da largura de uma coluna',
                  chords: const <ChordMark>[
                    ChordMark(chord: 'A', position: 0),
                    ChordMark(chord: 'F#m7', position: 30),
                  ],
                ),
              // Tablatura de uma página inteira, sem nenhuma linha em branco.
              if (s == 1)
                for (var l = 0; l < 40; l++)
                  const SongLine(text: 'e|---0---2---3---|', chords: []),
            ],
          ),
      ],
      core: 'teste',
    );
    for (final tela in <Size>[tablet, notebook, tablet.flipped]) {
      for (final letra in TamanhoDaLetra.values) {
        for (final texto in <double>[1, 2]) {
          await montarPalco(
            tester,
            palcoDeTeste(
              cifra: comprida,
              preferencias: PreferenciasDoPalco(letra: letra),
            ),
            tamanho: tela,
            texto: texto,
          );
          final onde = '$tela ${letra.name} ×$texto';
          expect(tester.takeException(), isNull, reason: onde);
          expect(_linhas(tester), hasLength(12), reason: onde);
          if (_posicao(tester).axis == Axis.horizontal) {
            final janela = janelaDaCifra(tester);
            for (final p in tester.renderObjectList<RenderParagraph>(
              find.descendant(
                of: find.byKey(const Key('leitura-janela')),
                matching: find.byType(RichText),
              ),
            )) {
              final caixa = p.localToGlobal(Offset.zero) & p.size;
              expect(
                caixa.bottom,
                lessThanOrEqualTo(janela.bottom + .5),
                reason: '$onde: ${p.text.toPlainText()}',
              );
            }
          }
          await tester.pumpWidget(const SizedBox.shrink());
        }
      }
    }
  });
}
