//! O **dicionário de acordes** na plataforma: o braço e o teclado desenhados
//! pelo **motor real** (ponte Rust), com as notas do acorde.
//!
//!   flutter drive --driver=test_driver/integration_test.dart \
//!     --target=integration_test/dicionario_plataforma_test.dart -d <device>
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kentron_app/main.dart';
import 'package:kentron_app/src/rust/frb_generated.dart';
import 'package:kentron_app/src/stage/chord_dictionary_page.dart';
import 'package:kentron_app/src/stage/teclado_do_acorde.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await RustLib.init();
  });

  Future<void> esperar(WidgetTester tester, Finder procurado) async {
    for (var i = 0; i < 500; i++) {
      await tester.pump();
      if (procurado.evaluate().isNotEmpty) return;
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 25)),
      );
    }
    final textos = find
        .byType(Text)
        .evaluate()
        .map((e) => (e.widget as Text).data)
        .join(' | ');
    fail('não apareceu: $procurado; textos: $textos');
  }

  testWidgets('o braço e o teclado vêm do motor real', (tester) async {
    final binding = IntegrationTestWidgetsFlutterBinding.instance;
    await tester.pumpWidget(
      const KentronApp(
        locale: Locale('pt'),
        home: ChordDictionaryPage(acordes: <String>['C', 'G', 'Am']),
      ),
    );
    await esperar(tester, find.byKey(const Key('dicionario-posicoes')));
    // A `ListView` só monta os cartões visíveis: na tela do aparelho nem
    // sempre os três cabem — o teste hermético cobre os três.
    expect(find.byKey(const Key('dicionario-posicoes')), findsWidgets);
    expect(find.text('Dicionário de acordes'), findsOneWidget);
    if (Platform.isAndroid) {
      await binding.convertFlutterSurfaceToImage();
      await tester.pumpAndSettle();
    }
    await binding.takeScreenshot('dicionario-01-braco');

    await tester.tap(find.byKey(const Key('dicionario-visao')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Teclado').last);
    await tester.pumpAndSettle();
    expect(find.byType(TecladoDoAcorde), findsWidgets);
    expect(find.byKey(const Key('dicionario-posicoes')), findsNothing);
    expect(find.byKey(const Key('dicionario-afinacao')), findsNothing);
    expect(find.byKey(const ValueKey<String>('teclado-nota-C')), findsWidgets);
    await binding.takeScreenshot('dicionario-02-teclado');
  });
}
