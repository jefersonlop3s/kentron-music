import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/cifra_renderizada.dart';
import 'package:material_ui/material_ui.dart';

import 'suporte/cifra_na_tela.dart';

const _cifra = SongDetail(
  title: 'Teste',
  sections: <SongSection>[
    SongSection(
      name: 'Verso',
      lines: <SongLine>[
        SongLine(
          text: 'quando a estação ficar vazia e o último trem já tiver passado',
          chords: <ChordMark>[
            ChordMark(position: 0, chord: 'G'),
            ChordMark(position: 48, chord: 'D'),
          ],
        ),
      ],
    ),
    SongSection(
      name: 'Refrão',
      lines: <SongLine>[
        SongLine(
          text: 'quando nada tem razão',
          chords: <ChordMark>[
            ChordMark(position: 0, chord: 'Em'),
            ChordMark(position: 7, chord: 'C'),
          ],
        ),
      ],
    ),
  ],
  core: 'teste',
);

Future<void> _montar(
  WidgetTester tester, {
  int? indiceAtivo,
  List<GlobalKey>? chaves,
}) => tester.pumpWidget(
  MaterialApp(
    home: Scaffold(
      body: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(
          width: 320,
          child: CifraRenderizada(
            cifra: _cifra,
            indiceAtivo: indiceAtivo,
            chavesDeLinha: chaves,
          ),
        ),
      ),
    ),
  ),
);

void main() {
  testWidgets(
    'a frase comprida quebra: a cifra inteira se lê sem rolar de lado',
    (tester) async {
      await _montar(tester);
      expect(
        find.byWidgetPredicate(
          (w) => w is Scrollable && w.axisDirection == AxisDirection.right,
        ),
        findsNothing,
      );
      final frase = _cifra.sections.first.lines.first.text;
      expect(tester.getSize(find.text(frase)).width, lessThanOrEqualTo(320));
      expect(acordesSobre(tester, frase), <String>['G', 'D']);
      // O segundo acorde desceu junto com a sílaba dele.
      expect(
        tester.getTopLeft(find.text('D')).dy,
        greaterThan(tester.getTopLeft(find.text('G')).dy),
      );
    },
  );

  testWidgets(
    'o acorde aceso é contado na música inteira, e a linha tem chave',
    (tester) async {
      final chaves = <GlobalKey>[GlobalKey(), GlobalKey()];
      await _montar(tester, indiceAtivo: 3, chaves: chaves);
      for (final (nome, aceso) in <(String, bool)>[
        ('G', false),
        ('D', false),
        ('Em', false),
        ('C', true),
      ]) {
        final estilo = tester.widget<Text>(find.text(nome)).style!;
        expect(estilo.backgroundColor != null, aceso, reason: nome);
      }
      expect(
        find.descendant(of: find.byKey(chaves[1]), matching: find.text('C')),
        findsOneWidget,
      );
    },
  );
}
