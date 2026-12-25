//! A porta do pareamento que outro processo já escuta em 127.0.0.1.
//!
//! Flake de 2026-12-19: o executor do `flutter test` (um servidor HTTP em
//! `127.0.0.1:P`) e a âncora de teste (`0.0.0.0:P`, com o número de uma porta UDP
//! efêmera) conviviam no macOS, porque ligar no curinga com `SO_REUSEADDR` não
//! colide com quem escuta num endereço específico. O cliente conectava em
//! `127.0.0.1:P`, caía no servidor HTTP e lia `HTTP/1.1 400 Bad Request` como um
//! quadro de 1,2 GB ("quadro maior que o permitido"). Ligada em `127.0.0.1`, a
//! âncora recusa o número e o retry troca o par.
import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/rust/banda.dart';
import 'package:kentron_app/src/stage/ancora_da_banda.dart';
import 'package:kentron_app/src/stage/pareamento_da_banda.dart';

import 'suporte/ponte_real.dart';

/// Um "servidor HTTP" qualquer em `127.0.0.1:porta`, de outro dono.
class _Alheio {
  _Alheio._(this.servidor);
  final ServerSocket servidor;
  int get porta => servidor.port;

  static Future<_Alheio> abrir() async {
    final s = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    s.listen((c) {
      c.add('HTTP/1.1 400 Bad Request\r\n\r\n'.codeUnits);
      unawaited(c.flush().then((_) => c.destroy(), onError: (Object _) {}));
    });
    return _Alheio._(s);
  }

  Future<void> fechar() => servidor.close().then((_) {});
}

HostDaBanda _host() => HostDaBanda.criar(
  bandaNome: 'Banda do Zé',
  nomeDoAparelho: 'iPhone do líder',
  agora: agoraEmSegundos(),
);

void main() {
  setUpAll(abrirPonteReal);

  test(
    'o servidor de pareamento em 127.0.0.1 recusa a porta que outro já escuta',
    () async {
      final alheio = await _Alheio.abrir();
      addTearDown(alheio.fechar);
      await expectLater(
        ServidorDePareamento.abrir(
          host: _host(),
          porta: alheio.porta,
          endereco: InternetAddress.loopbackIPv4,
        ),
        throwsA(isA<SocketException>()),
      );
    },
  );

  test(
    'a âncora de teste em porta fixa ocupada falha alto, sem deixar o UDP aberto',
    () async {
      final alheio = await _Alheio.abrir();
      addTearDown(alheio.fechar);
      await expectLater(
        AncoraDaBanda.abrir(
          host: _host(),
          porta: alheio.porta,
          enderecoDoPareamento: InternetAddress.loopbackIPv4,
        ),
        throwsA(isA<SocketException>()),
      );
      // O UDP do transporte foi fechado na falha: o mesmo número reabre.
      await _reabre(alheio.porta);
    },
  );
}

/// Reabre a porta UDP, esperando o sistema soltá-la.
///
/// O Dart fecha o soquete em outra thread, depois de o `close` voltar. Medido em
/// 2026-12-25: reabrir na mesma hora falha em 18% das vezes com a máquina livre.
/// Esperar não esconde um vazamento, porque a porta esquecida aberta nunca volta.
Future<void> _reabre(int porta) async {
  final limite = DateTime.now().add(const Duration(seconds: 2));
  while (true) {
    try {
      (await RawDatagramSocket.bind(InternetAddress.anyIPv4, porta)).close();
      return;
    } on SocketException {
      if (DateTime.now().isAfter(limite)) rethrow;
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
  }
}
