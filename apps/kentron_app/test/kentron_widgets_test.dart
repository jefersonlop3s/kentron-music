//! O kit: a barra mostra **voltar** quando a rota pode voltar — e o toque volta.
import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/main.dart';
import 'package:kentron_app/src/design/kentron_widgets.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('rota empilhada: a barra volta (bug do desktop, 2026-12-11)', (
    tester,
  ) async {
    await tester.pumpWidget(
      KentronApp(
        locale: const Locale('pt'),
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: FilledButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const Scaffold(
                      appBar: KentronAppBar(subtitle: 'Importar áudio'),
                      body: Text('pagina empilhada'),
                    ),
                  ),
                ),
                child: const Text('abrir'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();
    expect(find.text('pagina empilhada'), findsOneWidget);
    expect(find.byTooltip('Voltar'), findsOneWidget, reason: 'há saída');

    await tester.tap(find.byTooltip('Voltar'));
    await tester.pumpAndSettle();
    expect(find.text('abrir'), findsOneWidget);
    expect(find.text('pagina empilhada'), findsNothing);
  });
}
