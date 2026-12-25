import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/stage/linha_da_cifra.dart';
import 'package:material_ui/material_ui.dart';

/// Os acordes desenhados em cima da linha com esta [letra], na ordem da tela.
List<String> acordesSobre(WidgetTester tester, String letra) {
  final linha = find.ancestor(
    of: find.text(letra),
    matching: find.byType(LinhaDaCifra),
  );
  return <String>[
    for (final t in tester.widgetList<Text>(
      find.descendant(of: linha, matching: find.byType(Text)),
    ))
      if (t.data case final nome?) nome,
  ];
}
