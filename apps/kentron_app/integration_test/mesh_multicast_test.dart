//! Prova o **transporte real** (ADR-0035): dois sockets UDP multicast no mesmo
//! host, líder publica e o seguidor aplica + responde ACK.
//!
//! Roda em **todas as plataformas, sem pulo** (decisão do dono, 2026-12-14): no
//! emulador Android e no simulador iOS passa (medido no mesmo dia), com os dois
//! soquetes no mesmo aparelho. Isto **não** prova dois aparelhos numa rede real:
//! essa é outra medição, exigida pela ADR-0035 e ainda aberta.
//!
//!   flutter test integration_test/mesh_multicast_test.dart -d <aparelho>
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kentron_app/src/stage/sessao_de_palco.dart';
import 'package:kentron_app/src/stage/sessao_mesh.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  // Já houve `skip` aqui: em 2026-12-11 o ambiente do agente não alcançava a
  // LAN no macOS (rota de rejeição + túnel). O dono mandou tirá-lo de todas as
  // plataformas; se o teste reprovar num ambiente sem rota de multicast, a falha
  // é do ambiente e deve aparecer, não ser escondida. A prova de dois aparelhos
  // é a medição exigida pela ADR-0035 e continua aberta.
  testWidgets('o multicast entrega o estado e o ACK', (tester) async {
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
