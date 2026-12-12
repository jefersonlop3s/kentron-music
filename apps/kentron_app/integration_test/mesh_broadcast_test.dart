//! Prova **na LAN real** (ADR-0035, emenda aceita): o app (líder) publica em
//! broadcast e um segundo nó responde ACK. O segundo nó é o probe PowerShell na
//! VM Windows 11 (`probe_loop.ps1`), que fala o mesmo protocolo.
//!
//!   flutter test integration_test/mesh_broadcast_test.dart -d macos
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kentron_app/src/stage/sessao_de_palco.dart';
import 'package:kentron_app/src/stage/sessao_mesh.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('o broadcast do app encontra o segundo nó e conta o ACK', (
    tester,
  ) async {
    final transporte = await TransporteBroadcast.abrir();
    final sessao = SessaoDePalco(musicas: const <String>['a', 'b']);
    final publicador = PublicadorDeSessao(
      transporte: transporte,
      sessao: sessao,
      device: 'mac',
      sessaoId: 'lan',
      intervalo: const Duration(seconds: 1),
    );

    final limite = DateTime.now().add(const Duration(seconds: 25));
    while (DateTime.now().isBefore(limite) && publicador.emSync < 1) {
      await Future<void>.delayed(const Duration(milliseconds: 250));
    }
    debugPrint(
      'MEDICAO broadcast: emSync=${publicador.emSync} seq=${publicador.seq}',
    );
    expect(
      publicador.emSync,
      greaterThanOrEqualTo(1),
      reason: 'o segundo nó tinha de responder o ACK',
    );

    publicador.dispose();
    await transporte.fechar();
  });
}
