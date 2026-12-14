//! Prova da **guarda de memória no iOS** — o caminho `os_proc_available_memory`
//! é código de plataforma e nunca tinha rodado (só Android foi medido até aqui).
//!
//! Não baixa modelo nem separa: verifica a leitura e o veredito.
//!
//! **No simulador a API não responde** (medido em 2026-12-14, iOS 27.2: um
//! processo C puro que chama `os_proc_available_memory()` recebe `0`), então a
//! ponte devolve `None` e o veredito é "permitido, sem leitura". Esta prova, no
//! simulador, só cobre esse ramo. **Que a API devolve um número só se prova em
//! aparelho físico**: lá o teste exige um valor positivo.
//!
//! O app de teste no simulador **não enxerga variáveis de ambiente** (medido:
//! `Platform.environment` vem vazio), então o ramo do simulador é pedido por
//! `--dart-define`; sem ele, o teste é o estrito, o do aparelho:
//!
//!   flutter test integration_test/memoria_ios_test.dart -d <simulador> \
//!     --dart-define=IOS_SIMULADOR=true
//!   flutter test integration_test/memoria_ios_test.dart -d <iPhone>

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

    expect(d.requisitoBytes.toInt(), 4 * 1024 * 1024 * 1024);
    if (const bool.fromEnvironment('IOS_SIMULADOR')) {
      // Simulador: sem leitura, a guarda permite e não inventa motivo.
      expect(d.disponivelBytes, isNull);
      expect(d.pode, isTrue);
      expect(d.motivo, isNull);
      return;
    }
    // Aparelho: o caminho do iOS devolve um número (não `null`, que é o do
    // desktop).
    expect(d.disponivelBytes, isNotNull,
        reason: 'os_proc_available_memory devia responder no aparelho iOS');
    expect(d.disponivelBytes!.toInt(), greaterThan(0));
    // Veredito coerente: pode ⇔ disponível ≥ requisito, e o motivo aparece só
    // quando não pode.
    expect(
      d.pode,
      d.disponivelBytes!.toInt() >= d.requisitoBytes.toInt(),
    );
    expect(d.motivo != null, !d.pode);
  });
}
