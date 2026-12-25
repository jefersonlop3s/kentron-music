// O aviso de baixo (SnackBar) aparece em quase toda tela e quem decide o jeito
// dele é o tema: a letra é a do app, e o texto e a ação se leem.
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:material_ui/material_ui.dart';

/// Razão de contraste da WCAG 2.2.
double _contraste(Color a, Color b) {
  final luzes = <double>[a.computeLuminance(), b.computeLuminance()]..sort();
  return (luzes.last + 0.05) / (luzes.first + 0.05);
}

void main() {
  testWidgets('o aviso usa a letra do app e a ação dele se lê', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: KentronTheme.dark(),
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: const Text('removida'),
                  action: SnackBarAction(label: 'Desfazer', onPressed: () {}),
                ),
              ),
              child: const Text('remover'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('remover'));
    await tester.pumpAndSettle();

    final fundo = tester
        .widget<Material>(
          find
              .descendant(
                of: find.byType(SnackBar),
                matching: find.byType(Material),
              )
              .first,
        )
        .color!;
    for (final texto in <String>['removida', 'Desfazer']) {
      final estilo = tester
          .renderObject<RenderParagraph>(
            find.descendant(
              of: find.text(texto),
              matching: find.byType(RichText),
            ),
          )
          .text
          .style!;
      expect(estilo.fontFamily, KentronType.sans, reason: texto);
      expect(
        _contraste(estilo.color!, fundo),
        greaterThanOrEqualTo(4.5),
        reason: texto,
      );
    }
  });
}
