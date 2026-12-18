import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/teclado_do_acorde.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('classeDeNota entende sustenido, bemol e recusa o que não é nota', () {
    expect(classeDeNota('C'), 0);
    expect(classeDeNota('C#'), 1);
    expect(classeDeNota('Db'), 1);
    expect(classeDeNota('Bb'), 10);
    expect(classeDeNota('A#'), 10);
    expect(classeDeNota('B#'), 0);
    expect(classeDeNota('Cb'), 11);
    expect(classeDeNota('F♯'), 6);
    expect(classeDeNota('B♭'), 10);
    expect(classeDeNota('H'), isNull);
    expect(classeDeNota(''), isNull);
    expect(classeDeNota('C##'), isNull);
  });

  testWidgets('acende a fundamental e as notas do acorde na oitava certa', (
    tester,
  ) async {
    const notas = <NotaDoAcorde>[
      NotaDoAcorde(nota: 'C', grau: '1'),
      NotaDoAcorde(nota: 'E', grau: '3'),
      NotaDoAcorde(nota: 'G', grau: '5'),
    ];
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Center(
            child: TecladoDoAcorde(notas: notas, raiz: 'C'),
          ),
        ),
      ),
    );
    final cores = Theme.of(
      tester.element(find.byType(TecladoDoAcorde)),
    ).colorScheme;
    Color? cor(String nome) {
      final tecla = tester.widget<Container>(
        find.byKey(ValueKey<String>('teclado-nota-$nome')),
      );
      return (tecla.decoration! as BoxDecoration).color;
    }

    expect(cor('C'), cores.secondary, reason: 'a fundamental tem destaque');
    expect(cor('E'), cores.primary);
    expect(cor('G'), cores.primary);
    expect(cor('D'), isNot(cores.primary));
    expect(cor('C'), isNot(cor('D')));
    expect(
      find.byKey(const ValueKey<String>('teclado-nota-C#')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('teclado-nota-B')),
      findsOneWidget,
    );
  });

  testWidgets('nota preta mostra a grafia do motor (bemol do acorde)', (
    tester,
  ) async {
    const notas = <NotaDoAcorde>[
      NotaDoAcorde(nota: 'Db', grau: '1'),
      NotaDoAcorde(nota: 'F', grau: '3'),
      NotaDoAcorde(nota: 'Ab', grau: '5'),
    ];
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: TecladoDoAcorde(notas: notas, raiz: 'Db'),
        ),
      ),
    );
    final cores = Theme.of(
      tester.element(find.byType(TecladoDoAcorde)),
    ).colorScheme;
    final preta = tester.widget<Container>(
      find.byKey(const ValueKey<String>('teclado-nota-C#')),
    );
    expect((preta.decoration! as BoxDecoration).color, cores.secondary);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey<String>('teclado-nota-C#')),
        matching: find.text('Db'),
      ),
      findsOneWidget,
    );
  });
}
