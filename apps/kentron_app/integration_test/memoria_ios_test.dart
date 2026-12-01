//! Prova da **guarda de memória no iOS** — o caminho `os_proc_available_memory`
//! é código de plataforma e nunca tinha rodado (só Android foi medido até aqui).
//!
//! Não baixa modelo nem separa: verifica que a leitura devolve um valor e que o
//! veredito é coerente com o requisito. Roda em qualquer simulador/aparelho.

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kentron_app/src/rust/frb_generated.dart';
import 'package:kentron_app/src/stage/pesos_do_separador.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  binding.reportData = {'plataforma': 'ios'};

  setUpAll(() async {
    await RustLib.init();
  });

  testWidgets('o iOS informa a memória disponível e o veredito é coerente', (
    tester,
  ) async {
    final d = await diagnosticoDeMemoriaDoAparelho();
    // ignore: avoid_print
    print(
      'IOS_MEMORIA disponivel=${d.disponivelBytes} requisito=${d.requisitoBytes} '
      'pode=${d.pode} motivo=${d.motivo}',
    );

    // O caminho do iOS devolve um número (não `null`, que é o do desktop).
    expect(d.disponivelBytes, isNotNull,
        reason: 'os_proc_available_memory devia responder no iOS');
    expect(d.disponivelBytes!.toInt(), greaterThan(0));
    expect(d.requisitoBytes.toInt(), 4 * 1024 * 1024 * 1024);
    // Veredito coerente: pode ⇔ disponível ≥ requisito, e o motivo aparece só
    // quando não pode.
    expect(
      d.pode,
      d.disponivelBytes!.toInt() >= d.requisitoBytes.toInt(),
    );
    expect(d.motivo != null, !d.pode);
  });
}
