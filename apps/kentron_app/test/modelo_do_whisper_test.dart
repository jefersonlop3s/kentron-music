import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/modelo_do_whisper.dart';

/// O download do modelo do Whisper contra um **servidor HTTP local de verdade**
/// (não um mock do cliente): prova a retomada por `Range`, o recomeço quando a
/// origem ignora o `Range`, a falha alta e a regra de descarte do parcial.
///
/// Tudo roda num diretório temporário — a pasta real do usuário (`~/.kentron`)
/// nunca é tocada.
void main() {
  late HttpServer servidor;
  late Directory raiz;
  late List<String?> ranges;
  late List<int> conteudo;

  /// O catálogo de mentira: o tamanho é o do conteúdo servido.
  ModeloWhisper modelo() => ModeloWhisper(
    id: 'teste',
    rotulo: 'Teste',
    nota: 'teste',
    url: 'http://127.0.0.1:${servidor.port}/ggml-teste.bin',
    sha256: 'a' * 64,
    bytes: BigInt.from(conteudo.length),
    arquivo: 'ggml-teste.bin',
    instalado: false,
    padrao: true,
    caminho: '${raiz.path}/whisper/ggml-teste.bin',
  );

  /// O instalador de mentira: confere que o parcial tem o conteúdo completo e o
  /// promove — o que a ponte faz depois do sha256.
  Future<ModeloWhisper> instalar(String raizDada, String id, String arquivo) async {
    final bytes = await File(arquivo).readAsBytes();
    expect(bytes.length, conteudo.length, reason: 'o parcial está completo');
    expect(bytes, conteudo, reason: 'os bytes são os servidos');
    final destino = '$raizDada/whisper/ggml-teste.bin';
    await File(arquivo).rename(destino);
    return ModeloWhisper(
      id: id,
      rotulo: 'Teste',
      nota: 'teste',
      url: '',
      sha256: 'a' * 64,
      bytes: BigInt.from(conteudo.length),
      arquivo: 'ggml-teste.bin',
      instalado: true,
      padrao: true,
      caminho: destino,
    );
  }

  setUp(() async {
    conteudo = List<int>.generate(300 * 1024, (i) => i % 251);
    ranges = <String?>[];
    raiz = Directory.systemTemp.createTempSync('kentron-whisper-');
    servidor = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    servidor.listen((requisicao) async {
      final faixa = requisicao.headers.value(HttpHeaders.rangeHeader);
      ranges.add(faixa);
      // Sem `Range` (ou quando o teste quer ignorá-lo), entrega tudo com 200.
      if (faixa == null) {
        requisicao.response
          ..statusCode = HttpStatus.ok
          ..headers.contentLength = conteudo.length
          ..add(conteudo);
        await requisicao.response.close();
        return;
      }
      final inicio = int.parse(
        RegExp(r'bytes=(\d+)-').firstMatch(faixa)!.group(1)!,
      );
      final resto = conteudo.sublist(inicio);
      requisicao.response
        ..statusCode = HttpStatus.partialContent
        ..headers.contentLength = resto.length
        ..headers.set(
          HttpHeaders.contentRangeHeader,
          'bytes $inicio-${conteudo.length - 1}/${conteudo.length}',
        )
        ..add(resto);
      await requisicao.response.close();
    });
  });

  tearDown(() async {
    await servidor.close(force: true);
    if (raiz.existsSync()) raiz.deleteSync(recursive: true);
  });

  Future<File> parcialCom(int bytes) async {
    final pasta = Directory('${raiz.path}/whisper')..createSync(recursive: true);
    final parcial = File('${pasta.path}/ggml-teste.bin.part');
    await parcial.writeAsBytes(conteudo.sublist(0, bytes));
    return parcial;
  }

  test('retoma do parcial com Range e instala o arquivo completo', () async {
    final parcial = await parcialCom(100 * 1024);
    final progressos = <ProgressoDoModelo>[];

    final resultado = await baixarModeloDoWhisper(
      modelo(),
      raiz: raiz.path,
      instalador: instalar,
      aoProgredir: progressos.add,
    );

    expect(ranges, <String>['bytes=102400-'], reason: 'pediu só o que falta');
    expect(await parcial.exists(), isFalse, reason: 'o parcial foi promovido');
    expect(resultado.instalado, isTrue);
    final arquivo = File('${raiz.path}/whisper/ggml-teste.bin');
    expect(await arquivo.length(), conteudo.length);
    expect(progressos.last.recebidos, conteudo.length);
    expect(progressos.last.retomado, isTrue);
    expect(progressos.last.fracao, 1.0);
  });

  test('quando a origem ignora o Range, recomeça do zero — avisando', () async {
    // O servidor entrega 200 com o arquivo inteiro mesmo com `Range` pedido: o
    // serviço tem de descartar o parcial e baixar de novo, não somar lixo.
    servidor.close(force: true);
    servidor = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    servidor.listen((requisicao) async {
      ranges.add(requisicao.headers.value(HttpHeaders.rangeHeader));
      requisicao.response
        ..statusCode = HttpStatus.ok
        ..headers.contentLength = conteudo.length
        ..add(conteudo);
      await requisicao.response.close();
    });
    await parcialCom(100 * 1024);
    final progressos = <ProgressoDoModelo>[];

    final resultado = await baixarModeloDoWhisper(
      modelo(),
      raiz: raiz.path,
      instalador: instalar,
      aoProgredir: progressos.add,
    );

    expect(ranges.length, 2, reason: 'pediu com Range, depois sem');
    expect(ranges.first, isNotNull);
    expect(ranges.last, isNull);
    expect(resultado.instalado, isTrue);
    expect(
      await File('${raiz.path}/whisper/ggml-teste.bin').length(),
      conteudo.length,
      reason: 'o arquivo final não tem os 100 KB duplicados',
    );
    expect(progressos.last.retomado, isFalse, reason: 'o recomeço é declarado');
  });

  test('a falha da origem estoura alto e preserva o parcial', () async {
    servidor.close(force: true);
    servidor = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    servidor.listen((requisicao) async {
      requisicao.response.statusCode = HttpStatus.internalServerError;
      await requisicao.response.close();
    });
    final parcial = await parcialCom(100 * 1024);

    await expectLater(
      baixarModeloDoWhisper(
        modelo(),
        raiz: raiz.path,
        instalador: instalar,
      ),
      throwsA(
        isA<Exception>().having(
          (e) => e.toString(),
          'mensagem',
          contains('500'),
        ),
      ),
    );
    expect(
      await parcial.exists(),
      isTrue,
      reason: 'erro passageiro não pode custar o download',
    );
  });

  test('o parcial só é descartado quando o instalador recusa o hash', () async {
    Future<ModeloWhisper> recusa(String _, String __, String ___) async =>
        throw Exception('o arquivo não é o aprovado: sha256 diverge');
    Future<ModeloWhisper> falhaDeDisco(String _, String __, String ___) async =>
        throw Exception('permissão negada');

    final porHash = await parcialCom(conteudo.length);
    await expectLater(
      baixarModeloDoWhisper(
        modelo(),
        raiz: raiz.path,
        instalador: recusa,
      ),
      throwsA(isA<Exception>()),
    );
    expect(await porHash.exists(), isFalse, reason: 'hash errado: descarta');

    final porPermissao = await parcialCom(conteudo.length);
    await expectLater(
      baixarModeloDoWhisper(
        modelo(),
        raiz: raiz.path,
        instalador: falhaDeDisco,
      ),
      throwsA(isA<Exception>()),
    );
    expect(
      await porPermissao.exists(),
      isTrue,
      reason: 'erro que não é de conteúdo preserva os bytes baixados',
    );
  });

  test('a escolha do modelo persiste e preserva as outras chaves', () async {
    final ajustes = File('${raiz.path}/ajustes.json');
    await ajustes.writeAsString('{"idioma": "pt", "acidentes": "sustenidos"}');

    await salvarModeloEscolhido('medium-q5_0', raiz: raiz.path);
    expect(await carregarModeloEscolhido(raiz: raiz.path), 'medium-q5_0');

    // As preferências vizinhas continuam lá.
    final lido = jsonDecode(await ajustes.readAsString()) as Map<String, dynamic>;
    expect(lido['idioma'], 'pt');
    expect(lido['acidentes'], 'sustenidos');

    // `null` limpa a escolha, sem apagar o resto.
    await salvarModeloEscolhido(null, raiz: raiz.path);
    expect(await carregarModeloEscolhido(raiz: raiz.path), isNull);
    final depois = jsonDecode(await ajustes.readAsString()) as Map<String, dynamic>;
    expect(depois['idioma'], 'pt');
  });

  test('remover apaga o arquivo e limpa a escolha quando era o modelo em uso',
      () async {
    final pasta = Directory('${raiz.path}/whisper')..createSync(recursive: true);
    final arquivo = File('${pasta.path}/ggml-teste.bin')..writeAsBytesSync(conteudo);
    final m = ModeloWhisper(
      id: 'teste',
      rotulo: 'Teste',
      nota: 'teste',
      url: '',
      sha256: 'a' * 64,
      bytes: BigInt.from(conteudo.length),
      arquivo: 'ggml-teste.bin',
      instalado: true,
      padrao: true,
      caminho: arquivo.path,
    );
    await salvarModeloEscolhido('teste', raiz: raiz.path);

    await removerModeloDoWhisper(m, raiz: raiz.path);

    expect(arquivo.existsSync(), isFalse);
    expect(await carregarModeloEscolhido(raiz: raiz.path), isNull);
  });

  test('remover recusa caminho fora da pasta whisper', () async {
    final fora = File('${raiz.path}/outro.bin')..writeAsBytesSync(conteudo);
    final m = ModeloWhisper(
      id: 'x',
      rotulo: 'X',
      nota: '',
      url: '',
      sha256: 'a' * 64,
      bytes: BigInt.from(conteudo.length),
      arquivo: 'outro.bin',
      instalado: true,
      padrao: false,
      caminho: fora.path,
    );
    await expectLater(
      removerModeloDoWhisper(m, raiz: raiz.path),
      throwsA(isA<StateError>()),
    );
    expect(fora.existsSync(), isTrue, reason: 'nada do usuário foi apagado');
  });
}
