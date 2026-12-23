import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/main.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/ajustes_page.dart';
import 'package:kentron_app/src/stage/idioma.dart';
import 'package:kentron_app/src/stage/onboarding_page.dart';
import 'package:material_ui/material_ui.dart';

PesosInfo _pesos({required bool instalado}) => PesosInfo(
  url: 'u',
  sha256: 's',
  bytes: BigInt.from(1),
  instalado: instalado,
  caminho: '/x',
);

MemoriaParaSeparar _memoria({BigInt? disponivel}) => MemoriaParaSeparar(
  disponivelBytes: disponivel,
  requisitoBytes: BigInt.from(4 * 1024 * 1024 * 1024),
  pode: true,
);

Future<void> _abrir(
  WidgetTester tester, {
  Future<MemoriaParaSeparar> Function()? memoria,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(800, 4000);
  addTearDown(tester.view.reset);
  final raiz = Directory.systemTemp.createTempSync('kentron-diag-');
  addTearDown(() => raiz.deleteSync(recursive: true));
  await tester.pumpWidget(
    KentronApp(
      idiomas: ControleDeIdioma(const Locale('en'), salvar: (_) async {}),
      home: AjustesPage(
        raiz: raiz.path,
        diagnosticoDeMemoria:
            memoria ??
            () async =>
                _memoria(disponivel: BigInt.from(6 * 1024 * 1024 * 1024)),
        informacoesDoSeparador: () async => _pesos(instalado: true),
        informacoesDaPolifonia: () async => _pesos(instalado: false),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

String _valor(WidgetTester tester, String chave) =>
    tester.widget<Text>(find.byKey(Key(chave))).data!;

void main() {
  testWidgets('o diagnóstico mostra o que o aparelho mede', (tester) async {
    await _abrir(tester);

    expect(_valor(tester, 'diag-memoria'), '6.0 GB free · 4.0 GB recommended');
    expect(_valor(tester, 'diag-separador'), 'Installed');
    expect(_valor(tester, 'diag-polifonia'), 'Not installed');
  });

  testWidgets('sem leitura, o diagnóstico diz que não sabe', (tester) async {
    await _abrir(tester, memoria: () async => throw StateError('sem ponte'));

    expect(_valor(tester, 'diag-memoria'), 'Could not read');
  });

  testWidgets('refazer o primeiro uso abre as telas e volta aos Ajustes', (
    tester,
  ) async {
    await _abrir(tester);

    await tester.tap(find.byKey(const Key('ajustes-refazer-primeiro-uso')));
    await tester.pumpAndSettle();
    expect(find.byType(OnboardingPage), findsOneWidget);

    await tester.runAsync(() async {
      await tester.tap(find.text('Skip'));
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await tester.pumpAndSettle();

    expect(find.byType(OnboardingPage), findsNothing);
    expect(find.byType(AjustesPage), findsOneWidget);
  });
}
