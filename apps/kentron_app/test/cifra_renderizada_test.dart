import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/cifra_renderizada.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('a cifra não quebra: acorde e sílaba na mesma régua', (
    tester,
  ) async {
    const cifra = SongDetail(
      title: 'Teste',
      sections: <SongSection>[
        SongSection(
          name: 'Refrão',
          lines: <SongLine>[
            SongLine(
              text: 'quando nada tem razao',
              chords: <ChordMark>[
                ChordMark(position: 0, chord: 'G'),
                ChordMark(position: 7, chord: 'C'),
                ChordMark(position: 11, chord: 'D'),
              ],
            ),
          ],
        ),
      ],
      core: 'teste',
    );

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: CifraRenderizada(cifra: cifra)),
      ),
    );

    // A cifra inteira rola na horizontal; não é a linha de acordes que quebra
    // sozinha (o que desalinharia o acorde da sílaba).
    final rolagem = tester.widget<SingleChildScrollView>(
      find.byType(SingleChildScrollView).first,
    );
    expect(rolagem.scrollDirection, Axis.horizontal);

    final textos = tester.widgetList<Text>(find.byType(Text));
    expect(
      textos.where((t) => t.softWrap == false).length,
      greaterThanOrEqualTo(2),
      reason: 'acordes e letra sem quebra própria',
    );
  });

  testWidgets(
    'destaca o acorde ativo na coluna certa e aceita chave de linha',
    (tester) async {
      const cifra = SongDetail(
        title: 'Teste',
        sections: <SongSection>[
          SongSection(
            name: 'Refrão',
            lines: <SongLine>[
              SongLine(
                text: 'quando nada tem razao',
                chords: <ChordMark>[
                  ChordMark(position: 0, chord: 'G'),
                  ChordMark(position: 7, chord: 'C'),
                  ChordMark(position: 11, chord: 'D'),
                ],
              ),
            ],
          ),
        ],
        core: 'teste',
      );
      final chaves = <GlobalKey>[GlobalKey()];
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: CifraRenderizada(
              cifra: cifra,
              indiceAtivo: 1,
              chavesDeLinha: chaves,
            ),
          ),
        ),
      );
      final texto = tester
          .widgetList<Text>(find.byType(Text))
          .firstWhere((t) => t.textSpan?.toPlainText() == 'G      C   D');
      final destaque = (texto.textSpan! as TextSpan).children!
          .whereType<TextSpan>()
          .where((s) => s.text == 'C')
          .single;
      expect(destaque.style?.backgroundColor, isNotNull);
      expect(destaque.style?.fontWeight, FontWeight.bold);
      expect(chaves.single.currentContext, isNotNull);
    },
  );
}
