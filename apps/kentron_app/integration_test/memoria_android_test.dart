//! Prova da leitura de memória no Android real (emulador com RAM variável):
//! o canal `kentron/memoria` usa `ActivityManager.MemoryInfo.availMem` e a
//! política de 4 GiB recomendados continua no motor (ADR-0062: avisa, não
//! bloqueia). Rode em AVD com pouca, média e suficiente RAM e compare os
//! números impressos com a RAM configurada (`-memory`).
//!
//!   flutter test integration_test/memoria_android_test.dart -d emulator-5554

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kentron_app/src/rust/frb_generated.dart';
import 'package:kentron_app/src/stage/pesos_do_separador.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  binding.reportData = {'plataforma': 'android'};

  setUpAll(() async {
    await RustLib.init();
  });

  testWidgets('Android informa a memória oficial e o veredito é coerente', (
    tester,
  ) async {
    expect(Platform.isAndroid, isTrue);
    final d = await diagnosticoDeMemoriaDoAparelho();
    // ignore: avoid_print
    print(
      'ANDROID_MEMORIA disponivel=${d.disponivelBytes} '
      'requisito=${d.requisitoBytes} pode=${d.pode} motivo=${d.motivo}',
    );
    expect(d.requisitoBytes.toInt(), 4 * 1024 * 1024 * 1024);
    expect(
      d.disponivelBytes,
      isNotNull,
      reason: 'ActivityManager.MemoryInfo.availMem devia responder no Android',
    );
    expect(d.disponivelBytes!.toInt(), greaterThan(0));
    expect(
      d.pode,
      d.disponivelBytes!.toInt() >= d.requisitoBytes.toInt(),
      reason: 'pode ⇔ disponível ≥ requisito',
    );
    expect(d.motivo != null, !d.pode);
  });
}
