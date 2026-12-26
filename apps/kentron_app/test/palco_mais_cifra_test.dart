//! E-016, F1.3: mais cifra na tela.
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/stage/sessao_de_palco.dart';
import 'package:kentron_app/src/stage/sessao_mesh.dart';
import 'package:material_ui/material_ui.dart';

import 'suporte/palco_de_teste.dart';

void main() {
  setUpAll(carregarFontesDoPalco);

  for (final (tamanho, minimo) in const <(Size, double)>[
    (celular, .70),
    (iphone8, .65),
  ]) {
    testWidgets('a cifra ocupa ${(minimo * 100).round()}% da altura em '
        '${tamanho.width.toInt()}×${tamanho.height.toInt()}', (tester) async {
      await montarPalco(
        tester,
        palcoDeTeste(sessao: SessaoDePalco(musicas: idsDoPalco)),
        tamanho: tamanho,
      );
      final parte = janelaDaCifra(tester).height / tamanho.height;
      expect(parte, greaterThanOrEqualTo(minimo));
      // Nada que o palco mostrava saiu para isso.
      for (final chave in <String>[
        'leitura-capo', 'leitura-bpm', 'leitura-compasso', //
        'leitura-proxima', 'palco-anterior', 'palco-proxima', 'sessao-rede',
      ]) {
        expect(find.byKey(Key(chave)), findsOneWidget, reason: chave);
      }
      for (final botao in <String>['palco-anterior', 'palco-proxima']) {
        expect(tester.getSize(find.byKey(Key(botao))).height, 56);
      }
    });
  }

  testWidgets('a posição e a próxima aparecem uma vez só', (tester) async {
    await montarPalco(tester, palcoDeTeste());
    expect(find.textContaining('1 de 6'), findsOneWidget);
    expect(find.textContaining('1 / 6'), findsNothing);
    expect(find.text('Música b'), findsOneWidget);
    expect(find.text('A seguir'), findsOneWidget);

    for (var i = 0; i < 5; i++) {
      await tester.tap(find.byKey(const Key('palco-proxima')));
      await tester.pumpAndSettle();
    }
    expect(find.textContaining('6 de 6'), findsOneWidget);
    expect(find.text('Última música'), findsOneWidget);
    expect(find.text('A seguir'), findsNothing);
  });

  testWidgets('trocar o tom deixa a marca do original e o caminho de volta', (
    tester,
  ) async {
    await montarPalco(tester, palcoDeTeste());
    final marca = find.byKey(const Key('leitura-tom-original'));
    expect(marca, findsNothing);

    await tester.tap(find.byType(DropdownButton<String>));
    await tester.pumpAndSettle();
    expect(find.textContaining('Voltar ao original'), findsNothing);
    await tester.tap(find.text('D').last);
    await tester.pumpAndSettle();
    expect(tester.widget<Text>(marca).data, 'orig. A');

    await tester.tap(find.byType(DropdownButton<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Voltar ao original (A)').last);
    await tester.pumpAndSettle();
    expect(marca, findsNothing);
  });

  testWidgets('no celular os comandos da banda estão numa folha, e voltar a '
      'ela fica a um toque', (tester) async {
    final (meu, _) = TransporteEmMemoria.par();
    final sessao = SessaoDePalco(musicas: idsDoPalco);
    await montarPalco(tester, palcoDeTeste(sessao: sessao, rede: meu));
    await tester.tap(find.byTooltip('Rede'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Publicar esta sessão'));
    await tester.pumpAndSettle();
    expect(find.text('Pausar'), findsNothing);

    await tester.tap(find.byKey(const Key('palco-banda')));
    await tester.pumpAndSettle();
    for (final comando in <String>['Rede', 'Pausar', 'Desligar sync']) {
      final linha = find.widgetWithText(ListTile, comando);
      expect(linha, findsOneWidget, reason: comando);
      expect(tester.getSize(linha).height, greaterThanOrEqualTo(48));
    }
    await tester.tap(find.text('Desligar sync'));
    await tester.pumpAndSettle();
    expect(sessao.livre, isTrue);

    await tester.tap(find.text('ReSync com a banda'));
    await tester.pumpAndSettle();
    expect(sessao.sincronizado, isTrue);
  });

  testWidgets(
    'nada corta nem estoura, em três línguas e com letra de até 200%',
    (tester) async {
      for (final tamanho in const <Size>[
        Size(360, 740), iphone8, celular, Size(851, 393), Size(800, 1280), //
        tablet, notebook,
      ]) {
        for (final idioma in <String>['pt', 'en', 'es']) {
          for (final texto in <double>[1, 2]) {
            await montarPalco(
              tester,
              palcoDeTeste(sessao: SessaoDePalco(musicas: idsDoPalco)),
              tamanho: tamanho,
              texto: texto,
              idioma: idioma,
            );
            final onde = '$tamanho $idioma ${texto}x';
            expect(tester.takeException(), isNull, reason: onde);
            final titulo = tester.renderObject<RenderParagraph>(
              find.descendant(
                of: find.byKey(const Key('leitura-proxima')),
                matching: find.byType(RichText),
              ),
            );
            expect(titulo.didExceedMaxLines, isFalse, reason: onde);
            await tester.pumpWidget(const SizedBox.shrink());
          }
        }
      }
    },
  );
}
