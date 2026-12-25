import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// O texto técnico de uma falha **não** está na tela, e aparece em “Ver
/// detalhe” (E-016 F0.12). Fecha o diálogo ao terminar.
Future<void> esperarDetalheDoErro(WidgetTester tester, String trecho) async {
  expect(
    find.textContaining(trecho),
    findsNothing,
    reason: 'o texto técnico só aparece se pedirem',
  );
  final botao = find.byKey(const Key('erro-ver-detalhe')).last;
  await tester.ensureVisible(botao);
  await tester.pumpAndSettle();
  await tester.tap(botao);
  await tester.pumpAndSettle();
  final dialogo = find.byKey(const Key('erro-detalhe'));
  expect(
    find.descendant(of: dialogo, matching: find.textContaining(trecho)),
    findsOneWidget,
    reason: 'o motivo não se perde: está no detalhe',
  );
  await tester.tapAt(const Offset(2, 2));
  await tester.pumpAndSettle();
  expect(dialogo, findsNothing);
}

/// O mesmo para a área de falha da tela inteira ([AreaDeErro]), que guarda o
/// texto em “Detalhes técnicos”.
Future<void> esperarDetalheDaArea(WidgetTester tester, String trecho) async {
  expect(find.textContaining(trecho), findsNothing);
  await tester.tap(find.byType(ExpansionTile));
  await tester.pumpAndSettle();
  expect(find.textContaining(trecho), findsOneWidget);
}
