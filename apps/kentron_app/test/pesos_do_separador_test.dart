import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/biblioteca_dir.dart';
import 'package:kentron_app/src/stage/pesos_do_separador.dart';

/// HTTP de verdade, em processo: o teste sobe um `HttpServer` local e o
/// downloader fala com ele pelo mesmo caminho que usaria na origem oficial.
/// Sem mock de cliente, sem FFI, sem rede externa.
class _Origem {
  _Origem(this.conteudo, {this.honraRange = true});
  final Uint8List conteudo;
  final bool honraRange;
  late HttpServer servidor;
  final pedidos = <String?>[];

  Uri get url => Uri.parse('http://127.0.0.1:${servidor.port}/peso.onnx');

  Future<void> subir() async {
    servidor = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    unawaited(_servir());
  }

  Future<void> _servir() async {
    await for (final pedido in servidor) {
      pedidos.add(pedido.headers.value(HttpHeaders.rangeHeader));
      final range = pedido.headers.value(HttpHeaders.rangeHeader);
      final fim = conteudo.length;
      var inicio = 0;
      if (range != null && honraRange) {
        inicio = int.parse(RegExp(r'bytes=(\d+)-').firstMatch(range)!.group(1)!);
        if (inicio >= fim) {
          pedido.response.statusCode = HttpStatus.requestedRangeNotSatisfiable;
          await pedido.response.close();
          continue;
        }
        pedido.response.statusCode = HttpStatus.partialContent;
        pedido.response.headers.set(
          HttpHeaders.contentRangeHeader,
          'bytes $inicio-${fim - 1}/$fim',
        );
      } else {
        pedido.response.statusCode = HttpStatus.ok;
      }
      pedido.response.headers.contentType = ContentType.binary;
      pedido.response.headers.contentLength = fim - inicio;
      pedido.response.add(conteudo.sublist(inicio));
      await pedido.response.close();
    }
  }

  Future<void> parar() => servidor.close(force: true);
}

PesosInfo _info(int bytes, Uri url, {bool instalado = false}) => PesosInfo(
  url: url.toString(),
  sha256: 'hash',
  bytes: BigInt.from(bytes),
  instalado: instalado,
  caminho: '/nao/usado',
);

void main() {
  late Directory temp;
  late _Origem origem;
  final conteudo = Uint8List.fromList(
    List<int>.generate(300 * 1024, (i) => i % 251),
  );

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('kentron-pesos-');
    origem = _Origem(conteudo);
    await origem.subir();
  });

  tearDown(() async {
    definirBibliotecaDirParaTeste(null);
    await origem.parar();
    if (temp.existsSync()) await temp.delete(recursive: true);
  });

  test('baixa do zero, informa progresso e instala', () async {
    final parcial = '${temp.path}/modelos/$nomeDoParcial';
    final progresso = <ProgressoDoDownload>[];
    String? instaladoDe;

    final info = await baixarEInstalarPesos(
      info: _info(conteudo.length, origem.url),
      caminhoParcial: parcial,
      aoProgredir: progresso.add,
      instalar: (caminho) async {
        instaladoDe = caminho;
        return _info(conteudo.length, origem.url, instalado: true);
      },
    );

    expect(info.instalado, isTrue);
    expect(instaladoDe, parcial);
    expect(File(parcial).readAsBytesSync(), conteudo);
    expect(progresso, isNotEmpty);
    expect(progresso.last.recebidos, conteudo.length);
    expect(progresso.last.fracao, 1.0);
    expect(progresso.last.retomado, isFalse);
    expect(origem.pedidos.single, isNull, reason: 'sem parcial, sem Range');
  });

  test('retoma um parcial: manda Range e só completa o que falta', () async {
    final parcial = '${temp.path}/modelos/$nomeDoParcial';
    const jaBaixado = 120 * 1024;
    File(parcial)
      ..createSync(recursive: true)
      ..writeAsBytesSync(conteudo.sublist(0, jaBaixado));

    final progresso = <ProgressoDoDownload>[];
    await baixarEInstalarPesos(
      info: _info(conteudo.length, origem.url),
      caminhoParcial: parcial,
      aoProgredir: progresso.add,
      instalar: (caminho) async =>
          _info(conteudo.length, origem.url, instalado: true),
    );

    expect(origem.pedidos.single, 'bytes=$jaBaixado-');
    expect(File(parcial).readAsBytesSync(), conteudo);
    expect(progresso.first.retomado, isTrue);
    expect(progresso.last.recebidos, conteudo.length);
  });

  test('origem que ignora Range: recomeça do zero e diz que recomeçou', () async {
    await origem.parar();
    origem = _Origem(conteudo, honraRange: false);
    await origem.subir();

    final parcial = '${temp.path}/modelos/$nomeDoParcial';
    File(parcial)
      ..createSync(recursive: true)
      ..writeAsBytesSync(conteudo.sublist(0, 60 * 1024));

    final progresso = <ProgressoDoDownload>[];
    await baixarEInstalarPesos(
      info: _info(conteudo.length, origem.url),
      caminhoParcial: parcial,
      aoProgredir: progresso.add,
      instalar: (caminho) async =>
          _info(conteudo.length, origem.url, instalado: true),
    );

    expect(origem.pedidos.length, 2, reason: 'primeiro com Range, segundo sem');
    expect(File(parcial).readAsBytesSync(), conteudo);
    expect(progresso.every((p) => !p.retomado), isTrue,
        reason: 'recomeçou: nada de dizer que retomou');
  });

  test('hash recusado pela ponte: apaga o parcial e falha alto', () async {
    final parcial = '${temp.path}/modelos/$nomeDoParcial';
    await expectLater(
      baixarEInstalarPesos(
        info: _info(conteudo.length, origem.url),
        caminhoParcial: parcial,
        instalar: (caminho) async => throw Exception('sha256 não bate'),
      ),
      throwsA(
        isA<PesosDoSeparadorErro>().having(
          (e) => e.mensagem,
          'mensagem',
          contains('recusado'),
        ),
      ),
    );
    expect(File(parcial).existsSync(), isFalse,
        reason: 'arquivo completo e errado não serve para retomar');
  });

  test('status de erro da origem vira exceção com o código', () async {
    await origem.parar();
    final vazio = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    unawaited(() async {
      await for (final pedido in vazio) {
        pedido.response.statusCode = HttpStatus.notFound;
        await pedido.response.close();
      }
    }());
    final parcial = '${temp.path}/modelos/$nomeDoParcial';
    await expectLater(
      baixarEInstalarPesos(
        info: _info(conteudo.length, Uri.parse(
          'http://127.0.0.1:${vazio.port}/peso.onnx',
        )),
        caminhoParcial: parcial,
        instalar: (caminho) async => _info(0, Uri.parse('http://x')),
      ),
      throwsA(isA<PesosDoSeparadorErro>()),
    );
    await vazio.close(force: true);
  });

  test('já instalado não baixa nada', () async {
    final info = await baixarEInstalarPesos(
      info: _info(conteudo.length, origem.url, instalado: true),
      caminhoParcial: '${temp.path}/modelos/$nomeDoParcial',
      instalar: (caminho) async => throw StateError('não devia instalar'),
    );
    expect(info.instalado, isTrue);
    expect(origem.pedidos, isEmpty);
  });

  test('marcador de separação interrompida é consumido uma única vez', () async {
    definirBibliotecaDirParaTeste(temp.path);
    final arquivo = File('${temp.path}/$nomeMarcadorSeparacaoEmAndamento');
    expect(await consumirSeparacaoInterrompidaNaBiblioteca(), isFalse);
    arquivo.writeAsStringSync('separacao em andamento\n');
    expect(await consumirSeparacaoInterrompidaNaBiblioteca(), isTrue);
    expect(arquivo.existsSync(), isFalse);
    expect(await consumirSeparacaoInterrompidaNaBiblioteca(), isFalse);
  });

}
