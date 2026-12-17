//! Os transportes UDP que o Dart derruba depois de um envio que falha
//! (GAP do PENDING, medido em 2026-12-14 no macOS): o broadcast e o multicast
//! precisam reabrir o soquete na mesma porta, como o `TransporteUnicast`, em
//! vez de ficarem mudos.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/stage/sessao_mesh.dart';

String _estado(int seq) => MensagemDeSessao.estado(
  sessao: 's1',
  lider: 'lider',
  seq: seq,
  musica: 'a',
  indice: 0,
).codificar();

Future<void> _esperar(
  bool Function() condicao, {
  Duration limite = const Duration(seconds: 3),
}) async {
  final fim = DateTime.now().add(limite);
  while (!condicao() && DateTime.now().isBefore(fim)) {
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }
}

void main() {
  test(
    'Broadcast: o envio que falha derruba o soquete e ele se reabre',
    () async {
      // Destino IPv6 num soquete IPv4 devolve 0 e derruba o soquete no turno
      // seguinte; o loopback na própria porta mostra que o envio e a recepção
      // voltaram depois da reabertura.
      final transporte = await TransporteBroadcast.abrir(
        porta: 0,
        destinos: <InternetAddress>[
          InternetAddress.loopbackIPv6,
          InternetAddress.loopbackIPv4,
        ],
      );
      final recebidas = <String>[];
      final assinatura = transporte.recebidas.listen(recebidas.add);
      addTearDown(() async {
        await assinatura.cancel();
        await transporte.fechar();
      });

      transporte.enviar(_estado(1));
      await Future<void>.delayed(const Duration(milliseconds: 300));
      recebidas.clear();

      transporte.enviar(_estado(2));
      await _esperar(() => recebidas.contains(_estado(2)));
      expect(
        recebidas,
        contains(_estado(2)),
        reason: 'depois de reabrir, o soquete volta a enviar e a receber',
      );
    },
  );

  test(
    'Multicast: o envio que falha derruba o soquete e ele se reabre',
    () async {
      // A porta de envio 0 faz o `send` falhar e derrubar o soquete; depois da
      // reabertura na mesma porta local, um datagrama externo volta a chegar.
      final transporte = await TransporteMulticast.abrir(
        porta: 0,
        portaDeEnvio: 0,
      );
      final recebidas = <String>[];
      final assinatura = transporte.recebidas.listen(recebidas.add);
      final externo = await RawDatagramSocket.bind(
        InternetAddress.loopbackIPv4,
        0,
      );
      addTearDown(() async {
        externo.close();
        await assinatura.cancel();
        await transporte.fechar();
      });

      transporte.enviar(_estado(1));
      await Future<void>.delayed(const Duration(milliseconds: 300));

      final mensagem = _estado(2);
      final fim = DateTime.now().add(const Duration(seconds: 3));
      while (!recebidas.contains(mensagem) && DateTime.now().isBefore(fim)) {
        externo.send(
          utf8.encode(mensagem),
          InternetAddress.loopbackIPv4,
          transporte.portaLocal,
        );
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
      expect(
        recebidas,
        contains(mensagem),
        reason: 'depois de reabrir, o soquete volta a receber na mesma porta',
      );
    },
  );
}
