import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/main.dart';
import 'package:kentron_app/src/stage/palhetada_do_estudo.dart';
import 'package:material_ui/material_ui.dart';

Widget _app({
  String? time = '4/4',
  required Duration posicao,
  required bool tocando,
  double bpm = 120,
  String padrao = 'down',
}) => KentronApp(
  locale: const Locale('pt'),
  home: Scaffold(
    body: PalhetadaDoEstudo(
      time: time,
      posicao: posicao,
      tocando: tocando,
      bpm: bpm,
      padrao: padrao,
    ),
  ),
);

void main() {
  test('o numerador do compasso vem do time; fora dele não há compasso', () {
    expect(batidasDePalhetada('4/4'), 4);
    expect(batidasDePalhetada('3/4'), 3);
    expect(batidasDePalhetada('6/8'), 6);
    expect(batidasDePalhetada(null), isNull);
    expect(batidasDePalhetada('compasso?'), isNull);
    expect(batidasDePalhetada('0/4'), isNull);
  });

  test('os padrões têm meios pulsos e o sincopado é só para 3, 4 e 6', () {
    final p4 = padroesDePalhetada(4);
    expect(p4.map((p) => p.id).toList(), <String>[
      'down',
      'alternate',
      'syncopated',
    ]);
    expect(p4.every((p) => p.golpes.length == 8), isTrue);
    expect(p4[0].golpes[1], isNull);
    expect(p4[1].golpes[0], GolpeDePalhetada.paraBaixo);
    expect(p4[1].golpes[1], GolpeDePalhetada.paraCima);
    expect(p4[2].golpes, const <GolpeDePalhetada?>[
      GolpeDePalhetada.paraBaixo,
      null,
      GolpeDePalhetada.paraBaixo,
      GolpeDePalhetada.paraCima,
      null,
      GolpeDePalhetada.paraCima,
      GolpeDePalhetada.paraBaixo,
      GolpeDePalhetada.paraCima,
    ]);

    final p3 = padroesDePalhetada(3);
    expect(p3.map((p) => p.id).toList(), <String>[
      'down',
      'alternate',
      'syncopated',
    ]);
    expect(p3.every((p) => p.golpes.length == 6), isTrue);

    final p6 = padroesDePalhetada(6);
    expect(p6.map((p) => p.id).toList(), <String>[
      'down',
      'alternate',
      'syncopated',
    ]);
    expect(p6.every((p) => p.golpes.length == 12), isTrue);

    final p5 = padroesDePalhetada(5);
    expect(p5.map((p) => p.id).toList(), <String>['down', 'alternate']);
    expect(p5.every((p) => p.golpes.length == 10), isTrue);
  });

  test(
    'o índice do golpe anda em meios pulsos e volta ao começo do padrão',
    () {
      expect(indiceDoGolpe(Duration.zero, 120, 8), 0);
      expect(indiceDoGolpe(const Duration(milliseconds: 250), 120, 8), 1);
      expect(indiceDoGolpe(const Duration(milliseconds: 500), 120, 8), 2);
      expect(indiceDoGolpe(const Duration(seconds: 2), 120, 8), 0);
      expect(indiceDoGolpe(const Duration(milliseconds: 1750), 120, 8), 7);
      expect(indiceDoGolpe(Duration.zero, 0, 8), isNull);
      expect(indiceDoGolpe(Duration.zero, 120, 0), isNull);
    },
  );

  testWidgets('acende o golpe atual no pulso, no padrão escolhido', (tester) async {
    await tester.pumpWidget(
      _app(posicao: const Duration(milliseconds: 250), tocando: true),
    );
    expect(
      find.byKey(const ValueKey<String>('palhetada-slot-7')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('palhetada-slot-8')),
      findsNothing,
    );
    expect(find.byKey(const Key('palhetada-ativa')), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey<String>('palhetada-slot-1')),
        matching: find.byKey(const Key('palhetada-ativa')),
      ),
      findsOneWidget,
      reason: '250 ms a 120 BPM = meio pulso',
    );
    expect(
      find.descendant(
        of: find.byKey(const ValueKey<String>('palhetada-slot-1')),
        matching: find.byIcon(Icons.remove),
      ),
      findsOneWidget,
      reason: 'no padrão só-para-baixo o contratempo é pausa',
    );

    await tester.pumpWidget(
      _app(
        posicao: const Duration(milliseconds: 250),
        tocando: true,
        padrao: 'alternate',
      ),
    );
    expect(find.byIcon(Icons.arrow_downward), findsNWidgets(4));
    expect(find.byIcon(Icons.arrow_upward), findsNWidgets(4));
    expect(
      find.descendant(
        of: find.byKey(const ValueKey<String>('palhetada-slot-1')),
        matching: find.byIcon(Icons.arrow_upward),
      ),
      findsOneWidget,
    );
  });

  testWidgets('a escolha: desligada só mostra a chave; ligada, os padrões', (
    tester,
  ) async {
    var ligada = false;
    var padrao = 'down';
    Widget tela(String? time) => KentronApp(
      locale: const Locale('pt'),
      home: Scaffold(
        body: StatefulBuilder(
          builder: (context, mudar) => EscolhaDaPalhetada(
            time: time,
            ligada: ligada,
            padrao: padrao,
            aoLigar: (v) => mudar(() => ligada = v),
            aoEscolher: (v) => mudar(() => padrao = v),
          ),
        ),
      ),
    );
    await tester.pumpWidget(tela('5/4'));
    expect(find.byType(ChoiceChip), findsNothing);
    await tester.tap(find.text('Mostrar a palhetada'));
    await tester.pumpAndSettle();
    expect(find.byType(ChoiceChip), findsNWidgets(2), reason: '5/4 não tem o 3º');
    await tester.tap(find.text('Alternado'));
    await tester.pumpAndSettle();
    expect(padrao, 'alternate');
    expect(find.textContaining('Sem compasso conhecido'), findsNothing);
    expect(
      tester.getSize(find.byType(ChoiceChip).first).height,
      greaterThanOrEqualTo(48),
    );

    await tester.pumpWidget(tela(null));
    expect(
      find.text('Sem compasso conhecido: padrão em 4 pulsos.'),
      findsOneWidget,
    );
  });

  testWidgets('parado não acende; 3/4 tem 6 espaços e sem compasso, 8', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(posicao: const Duration(milliseconds: 250), tocando: false),
    );
    expect(find.byKey(const Key('palhetada-ativa')), findsNothing);

    await tester.pumpWidget(
      _app(time: '3/4', posicao: Duration.zero, tocando: true),
    );
    expect(
      find.byKey(const ValueKey<String>('palhetada-slot-5')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('palhetada-slot-6')),
      findsNothing,
    );

    await tester.pumpWidget(
      _app(time: null, posicao: Duration.zero, tocando: true),
    );
    expect(
      find.byKey(const ValueKey<String>('palhetada-slot-7')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('palhetada-slot-8')),
      findsNothing,
    );
  });
}
