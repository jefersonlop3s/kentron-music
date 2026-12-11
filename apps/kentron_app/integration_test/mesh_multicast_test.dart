//! Prova o **transporte real** (ADR-0035): dois sockets UDP multicast no mesmo
//! host, líder publica e o seguidor aplica + responde ACK.
//!
//! Roda no macOS e no simulador iOS; o emulador Android pode bloquear multicast
//! no host — a prova de dois **aparelhos** numa rede real é outra medição.
//!
//!   flutter test integration_test/mesh_multicast_test.dart -d macos
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kentron_app/src/stage/sessao_de_palco.dart';
import 'package:kentron_app/src/stage/sessao_mesh.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  // Exige uma **LAN real** (duas interfaces/rotas). O ambiente do agente não
  // alcança a LAN (medido em 2026-12-11: rota de rejeição + túnel); o dono roda
  // este teste no Terminal dele. A prova de dois aparelhos é a medição exigida
  // pela ADR-0035 e continua aberta.
  testWidgets('o multicast entrega o estado e o ACK', skip: true, (tester) async {
    final lider = await TransporteMulticast.abrir();
    final seguidor = await TransporteMulticast.abrir();
    final sessao = SessaoDePalco(musicas: const <String>['a', 'b', 'c']);
    final seguidorDeSessao = SeguidorDeSessao(
      transporte: seguidor,
      device: 'seguidor',
    );
    final publicador = PublicadorDeSessao(
      transporte: lider,
      sessao: sessao,
      device: 'lider',
      sessaoId: 's1',
      intervalo: const Duration(seconds: 60),
    );

    await Future<void>.delayed(const Duration(milliseconds: 400));
    expect(seguidorDeSessao.ultima?.sessao, 's1');
    expect(seguidorDeSessao.ultima?.indice, 0);
    expect(publicador.emSync, greaterThanOrEqualTo(1), reason: 'ACK voltou');

    sessao.proxima();
    await Future<void>.delayed(const Duration(milliseconds: 400));
    expect(seguidorDeSessao.ultima?.indice, 1, reason: 'posição andou');
    debugPrint(
      'MEDICAO multicast: sessao=${seguidorDeSessao.ultima?.sessao} '
      'indice=${seguidorDeSessao.ultima?.indice} emSync=${publicador.emSync}',
    );

    publicador.dispose();
    seguidorDeSessao.dispose();
    await lider.fechar();
    await seguidor.fechar();
  });
}
