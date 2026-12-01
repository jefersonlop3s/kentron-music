//! Prova E2E/uso em **dispositivo** (E-005): o app roda de verdade no emulador
//! e as telas reais navegam sem crash, com o **núcleo Rust** respondendo pela
//! ponte. As capturas saem pelo driver (`test_driver/integration_test.dart`).
//!
//! Locale fixo em pt-BR (o app de produção segue o sistema): assim o teste casa
//! texto de interface de forma determinística. O que se prova aqui é o caminho
//! real — nada de dublê de núcleo.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kentron_app/main.dart' show KentronApp;
import 'package:kentron_app/src/rust/frb_generated.dart';
import 'package:kentron_app/src/stage/biblioteca_dir.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await RustLib.init();
    await inicializarBibliotecaDir();
  });

  testWidgets('E2E: o app abre e as telas reais navegam sem crash', (
    tester,
  ) async {
    await tester.pumpWidget(const KentronApp(locale: Locale('pt')));
    await tester.pumpAndSettle();
    // No Android a captura exige converter a superfície do Flutter em imagem
    // (no iOS a conversão é feita de outra forma — o binding cuida sozinho).
    if (Platform.isAndroid) {
      await binding.convertFlutterSurfaceToImage();
      await tester.pumpAndSettle();
    }

    // 1) Tela inicial: o núcleo respondeu pelo exemplo.
    expect(find.text('Kentron'), findsWidgets);
    expect(find.textContaining('núcleo: kentron_ffi'), findsOneWidget);
    await binding.takeScreenshot('01-home');

    // 2) Importação de áudio (o motor MIR).
    await tester.tap(find.text('Importar áudio'));
    await tester.pumpAndSettle();
    expect(find.text('Escolher arquivo de áudio'), findsOneWidget);
    await binding.takeScreenshot('02-importar-audio');
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();

    // 3) Biblioteca.
    await tester.tap(find.text('Biblioteca'));
    await tester.pumpAndSettle();
    await binding.takeScreenshot('03-biblioteca');
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();

    // 4) Agenda.
    await tester.tap(find.text('Agenda do culto'));
    await tester.pumpAndSettle();
    await binding.takeScreenshot('04-agenda');
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();

    // 5) Prévia de telas (mock, ADR-0024).
    await tester.tap(find.text('Prévia de telas (mock)'));
    await tester.pumpAndSettle();
    await binding.takeScreenshot('05-previa');
  });
}
