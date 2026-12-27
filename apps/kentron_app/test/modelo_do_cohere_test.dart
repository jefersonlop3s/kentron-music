import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/modelo_do_cohere.dart';

/// O download do conjunto Cohere Nano contra um **servidor HTTP local de
/// verdade** (não um mock do cliente): prova a retomada por `Range`, o
/// recomeço quando a origem ignora o `Range`, a falha alta, o descarte só no
/// erro de sha256 e a instalação de um parcial já completo.
///
/// Tudo roda num diretório temporário — a pasta real do usuário
/// (`~/.kentron`) nunca é tocada, e o catálogo é injetado (sem FFI).
void main() {
  late HttpServer servidor;
  late Directory raiz;
  late List<String?> ranges;
  late List<int> conteudo;
  late List<int> conteudoB;
  late bool ignorarRange;

  ArquivoCohere arquivo({String nome = 'encoder_model_int8.onnx'}) =>
      ArquivoCohere(
        nome: nome,
        url: 'http://127.0.0.1:${servidor.port}/$nome',
        sha256: 'a' * 64,
        bytes: BigInt.from(conteudo.length),
        instalado: false,
        caminho: '${raiz.path}/cohere/nano/$nome',
      );

  Future<void> instalar(String raizDada, String parcial, String nome) async {
    final bytes = await File(parcial).readAsBytes();
    expect(bytes, conteudo, reason: 'o parcial está completo');
    final destino = File('$raizDada/cohere/nano/$nome');
    await destino.parent.create(recursive: true);
    await File(parcial).rename(destino.path);
  }

  setUp(() async {
    conteudo = List<int>.generate(300 * 1024, (i) => i % 251);
    conteudoB = List<int>.generate(120 * 1024, (i) => (i * 7) % 251);
    ranges = <String?>[];
    ignorarRange = false;
    raiz = Directory.systemTemp.createTempSync('kentron-cohere-');
    servidor = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    servidor.listen((requisicao) async {
      final dados = requisicao.uri.path == '/b' ? conteudoB : conteudo;
      final faixa = requisicao.headers.value(HttpHeaders.rangeHeader);
      ranges.add(faixa);
      if (ignorarRange || faixa == null) {
        requisicao.response
          ..statusCode = HttpStatus.ok
          ..headers.contentLength = dados.length
          ..add(dados);
        await requisicao.response.close();
        return;
      }
      final inicio = int.parse(
        RegExp(r'bytes=(\d+)-').firstMatch(faixa)!.group(1)!,
      );
      final resto = dados.sublist(inicio);
      requisicao.response
        ..statusCode = HttpStatus.partialContent
        ..headers.contentLength = resto.length
        ..headers.set(
          HttpHeaders.contentRangeHeader,
          'bytes $inicio-${dados.length - 1}/${dados.length}',
        )
        ..add(resto);
      await requisicao.response.close();
    });
  });

  tearDown(() async {
    await servidor.close(force: true);
    if (raiz.existsSync()) raiz.deleteSync(recursive: true);
  });

  Future<File> parcialCom(
    int bytes, {
    String nome = 'encoder_model_int8.onnx',
  }) async {
    final pasta = Directory('${raiz.path}/cohere/nano')
      ..createSync(recursive: true);
    final parcial = File('${pasta.path}/$nome.part');
    await parcial.writeAsBytes(conteudo.sublist(0, bytes));
    return parcial;
  }

  test('retoma do parcial com Range e instala o arquivo completo', () async {
    final parcial = await parcialCom(100 * 1024);
    final progressos = <(int, int)>[];

    await baixarModeloCohereNano(
      raiz: raiz.path,
      catalogo: () async => <ArquivoCohere>[arquivo()],
      instalar: instalar,
      aoProgredir: (recebidos, total) => progressos.add((recebidos, total)),
    );

    expect(ranges, <String>['bytes=102400-'], reason: 'pediu só o que falta');
    expect(await parcial.exists(), isFalse, reason: 'o parcial foi promovido');
    final final_ = File('${raiz.path}/cohere/nano/encoder_model_int8.onnx');
    expect(await final_.length(), conteudo.length);
    expect(await final_.readAsBytes(), conteudo);
    expect(progressos.last, (conteudo.length, conteudo.length));
  });

  test(
    'quando a origem ignora o Range, recomeça do zero sem duplicar',
    () async {
      ignorarRange = true;
      final parcial = await parcialCom(100 * 1024);
      final progressos = <(int, int)>[];

      await baixarModeloCohereNano(
        raiz: raiz.path,
        catalogo: () async => <ArquivoCohere>[arquivo()],
        instalar: instalar,
        aoProgredir: (recebidos, total) => progressos.add((recebidos, total)),
      );

      expect(ranges, <String?>['bytes=102400-']);
      expect(await parcial.exists(), isFalse);
      final final_ = File('${raiz.path}/cohere/nano/encoder_model_int8.onnx');
      expect(await final_.length(), conteudo.length);
      expect(await final_.readAsBytes(), conteudo);
      expect(progressos.last, (conteudo.length, conteudo.length));
    },
  );

  test('a falha da origem estoura alto e preserva o parcial', () async {
    servidor.close(force: true);
    servidor = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    servidor.listen((requisicao) async {
      requisicao.response.statusCode = HttpStatus.internalServerError;
      await requisicao.response.close();
    });
    final parcial = await parcialCom(100 * 1024);

    await expectLater(
      baixarModeloCohereNano(
        raiz: raiz.path,
        catalogo: () async => <ArquivoCohere>[arquivo()],
        instalar: instalar,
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

  test('parcial já com o tamanho exato instala sem baixar de novo', () async {
    await parcialCom(conteudo.length);
    final progressos = <(int, int)>[];

    await baixarModeloCohereNano(
      raiz: raiz.path,
      catalogo: () async => <ArquivoCohere>[arquivo()],
      instalar: instalar,
      aoProgredir: (recebidos, total) => progressos.add((recebidos, total)),
    );

    expect(ranges, isEmpty, reason: 'nada a baixar');
    final final_ = File('${raiz.path}/cohere/nano/encoder_model_int8.onnx');
    expect(await final_.readAsBytes(), conteudo);
    expect(progressos.last, (conteudo.length, conteudo.length));
  });

  test('o parcial só é descartado quando o instalador recusa o hash', () async {
    Future<void> recusa(String _, String __, String ___) async =>
        throw Exception('sha256 do arquivo Cohere diverge');
    Future<void> falhaDeDisco(String _, String __, String ___) async =>
        throw Exception('permissão negada');

    final porHash = await parcialCom(conteudo.length);
    await expectLater(
      baixarModeloCohereNano(
        raiz: raiz.path,
        catalogo: () async => <ArquivoCohere>[arquivo()],
        instalar: recusa,
      ),
      throwsA(isA<Exception>()),
    );
    expect(await porHash.exists(), isFalse, reason: 'hash errado: descarta');

    final porPermissao = await parcialCom(conteudo.length);
    await expectLater(
      baixarModeloCohereNano(
        raiz: raiz.path,
        catalogo: () async => <ArquivoCohere>[arquivo()],
        instalar: falhaDeDisco,
      ),
      throwsA(isA<Exception>()),
    );
    expect(
      await porPermissao.exists(),
      isTrue,
      reason: 'erro que não é de conteúdo preserva os bytes baixados',
    );
  });

  test(
    'baixa os vários arquivos do catálogo e pula os já instalados',
    () async {
      final arquivoA = arquivo(nome: 'encoder_model_int8.onnx');
      final arquivoB = ArquivoCohere(
        nome: 'alignment_tokenizer/tokenizer.json',
        url: 'http://127.0.0.1:${servidor.port}/b',
        sha256: 'b' * 64,
        bytes: BigInt.from(conteudoB.length),
        instalado: false,
        caminho: '${raiz.path}/cohere/nano/alignment_tokenizer/tokenizer.json',
      );
      final arquivoInstalado = ArquivoCohere(
        nome: 'tokenizer.json',
        url: 'http://127.0.0.1:${servidor.port}/instalado',
        sha256: 'c' * 64,
        bytes: BigInt.from(conteudo.length),
        instalado: true,
        caminho: '${raiz.path}/cohere/nano/tokenizer.json',
      );

      Future<void> instalarMulti(
        String base,
        String parcial,
        String nome,
      ) async {
        final dados = await File(parcial).readAsBytes();
        final esperado = nome.contains('alignment') ? conteudoB : conteudo;
        expect(dados, esperado);
        final destino = File('$base/cohere/nano/$nome');
        await destino.parent.create(recursive: true);
        await File(parcial).rename(destino.path);
      }

      final progressos = <(int, int)>[];
      await baixarModeloCohereNano(
        raiz: raiz.path,
        catalogo: () async => <ArquivoCohere>[
          arquivoA,
          arquivoB,
          arquivoInstalado,
        ],
        instalar: instalarMulti,
        aoProgredir: (recebidos, total) => progressos.add((recebidos, total)),
      );

      final total = conteudo.length + conteudoB.length + conteudo.length;
      expect(progressos.last, (total, total));
      expect(await File(arquivoA.caminho).exists(), isTrue);
      expect(await File(arquivoB.caminho).readAsBytes(), conteudoB);
      expect(
        await File(arquivoInstalado.caminho).exists(),
        isFalse,
        reason: 'arquivo já instalado não foi baixado de novo',
      );
      expect(
        ranges,
        isNotEmpty,
        reason: 'os arquivos novos foram baixados da origem',
      );
    },
  );
}
