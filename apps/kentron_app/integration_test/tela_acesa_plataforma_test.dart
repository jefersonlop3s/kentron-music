// Prova da tela acesa com o sistema de verdade (E-016 F0.2). Não usa o núcleo
// nem a biblioteca de quem roda.
//
// O teste segura cada estado por alguns segundos para o sistema ser consultado
// de fora:
//   macOS:   pmset -g assertions
//   Android: adb shell dumpsys window | grep KEEP_SCREEN_ON
// Rodar: flutter test integration_test/tela_acesa_plataforma_test.dart -d macos

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kentron_app/src/stage/integracao_do_aparelho.dart';
import 'package:kentron_app/src/stage/tela_acesa.dart';
import 'package:material_ui/material_ui.dart';

class _Tela extends StatefulWidget {
  const _Tela();
  @override
  State<_Tela> createState() => _TelaState();
}

class _TelaState extends State<_Tela> with MantemTelaAcesa<_Tela> {
  @override
  Widget build(BuildContext context) => const Text('tela acesa');
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  const segura = Duration(seconds: 12);

  testWidgets('o sistema aceita o pedido e a devolução', (t) async {
    // Falha alto se o lado nativo não conhecer o pedido.
    await canalNativo.invokeMethod<void>('manterTelaAcesa', false);
    await expectLater(
      canalNativo.invokeMethod<void>('naoExiste'),
      throwsA(isA<MissingPluginException>()),
    );

    await t.pumpWidget(const MaterialApp(home: _Tela()));
    debugPrint('TELA-ACESA: aberta');
    await Future<void>.delayed(segura);
    await t.pumpWidget(const MaterialApp(home: SizedBox()));
    debugPrint('TELA-ACESA: fechada');
    await Future<void>.delayed(segura);
  });
}
