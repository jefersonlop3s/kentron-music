import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/pesos_da_polifonia.dart';

Future<HttpServer> _origem(Uint8List conteudo) async {
  final servidor = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  unawaited(() async {
    await for (final pedido in servidor) {
      pedido.response.statusCode = HttpStatus.ok;
      pedido.response.headers.contentType = ContentType.binary;
      pedido.response.headers.contentLength = conteudo.length;
      pedido.response.add(conteudo);
      await pedido.response.close();
    }
  }());
  return servidor;
}

void main() {
  test(
    'baixa o peso polifônico para o .part e entrega ao instalador',
    () async {
      final temp = await Directory.systemTemp.createTemp('kentron-polifonia-');
      addTearDown(() async {
        if (temp.existsSync()) await temp.delete(recursive: true);
      });
      final conteudo = Uint8List.fromList(
        List<int>.generate(64 * 1024, (i) => i % 251),
      );
      final servidor = await _origem(conteudo);
      addTearDown(() => servidor.close(force: true));
      final info = PesosInfo(
        url: 'http://127.0.0.1:${servidor.port}/nmp.onnx',
        sha256: 'hash',
        bytes: BigInt.from(conteudo.length),
        instalado: false,
        caminho: '${temp.path}/modelos/basic_pitch/nmp.onnx',
      );
      String? instalado;
      final resultado = await baixarEInstalarPesoPolifonico(
        info: info,
        instalar: (arquivo) async {
          instalado = arquivo;
          expect(File(arquivo).readAsBytesSync(), conteudo);
          return PesosInfo(
            url: info.url,
            sha256: info.sha256,
            bytes: info.bytes,
            instalado: true,
            caminho: info.caminho,
          );
        },
      );
      expect(resultado.instalado, isTrue);
      expect(instalado, '${info.caminho}.part');
    },
  );

  test('peso já instalado não baixa de novo', () async {
    final info = PesosInfo(
      url: 'http://127.0.0.1:1/nao-usado',
      sha256: 'hash',
      bytes: BigInt.from(1),
      instalado: true,
      caminho: '/nao/usado',
    );
    var chamou = false;
    final resultado = await baixarEInstalarPesoPolifonico(
      info: info,
      instalar: (arquivo) async {
        chamou = true;
        return info;
      },
    );
    expect(resultado, same(info));
    expect(chamou, isFalse);
  });
}
