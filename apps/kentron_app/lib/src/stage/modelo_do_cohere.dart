import 'dart:io';

import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/biblioteca_dir.dart';

/// O modelo **Cohere Transcribe 2.0 Nano** (ADR-0072): catálogo, download com
/// retomada e remoção. Os sete arquivos vêm do repositório público
/// `jefersonlop3s/kentron-cohere-transcribe-2.0-nano-onnx` (Apache-2.0,
/// revisão pinada) para `<raiz>/cohere/nano`.
///
/// A regra é a mesma do Whisper (ADR-0027): o app baixa para a pasta de dados,
/// o Rust confere o sha256 de cada arquivo e só então promove do `.part`.

/// O catálogo, com o estado de instalação de cada arquivo.
Future<List<ArquivoCohere>> arquivosDoCohereNano({String? raiz}) =>
    arquivosCohereNano(raiz: raiz ?? raizDoApp());

/// `true` quando os sete arquivos estão presentes (sem conferir hash — quem
/// confere é o instalador; para saber o estado conferido use o catálogo).
Future<bool> modeloCohereNanoPronto() => cohereNanoPronto(raiz: raizDoApp());

/// Progresso do download em bytes.
typedef AoProgredirCohere = void Function(int recebidos, int total);

/// Instalador de um arquivo já baixado (default: a ponte, que confere sha256).
typedef InstaladorCohere =
    Future<void> Function(String raiz, String arquivo, String nome);

/// Baixa e instala os arquivos que faltam, um por vez, com `Range` (retoma o
/// `.part` de onde parou) e sha256 conferido na ponte antes de promover.
///
/// `raiz`, `instalar` e `catalogo` existem para o teste rodar contra um
/// servidor local e um diretório temporário — sem tocar na pasta real do
/// usuário.
Future<void> baixarModeloCohereNano({
  AoProgredirCohere? aoProgredir,
  String? raiz,
  InstaladorCohere? instalar,
  Future<List<ArquivoCohere>> Function()? catalogo,
}) async {
  final base = raiz ?? raizDoApp();
  final arquivos = await (catalogo ?? () => arquivosDoCohereNano(raiz: base))();
  final total = arquivos.fold<int>(0, (s, a) => s + a.bytes.toInt());
  var concluidos = arquivos
      .where((a) => a.instalado)
      .fold<int>(0, (s, a) => s + a.bytes.toInt());
  aoProgredir?.call(concluidos, total);

  final http = HttpClient();
  try {
    for (final arquivo in arquivos) {
      if (arquivo.instalado) continue;
      final destino = File(arquivo.caminho);
      await destino.parent.create(recursive: true);
      final parcial = File('${arquivo.caminho}.part');
      var existente = await parcial.exists() ? await parcial.length() : 0;
      if (existente > arquivo.bytes.toInt()) {
        await parcial.writeAsBytes(const <int>[]);
        existente = 0;
      }

      // O `.part` já tem o tamanho exato (ex.: o app fechou depois de baixar e
      // antes de instalar): tenta instalar antes de baixar tudo de novo.
      if (existente == arquivo.bytes.toInt()) {
        try {
          await (instalar ?? _instalarPelaPonte)(
            base,
            parcial.path,
            arquivo.nome,
          );
          concluidos += arquivo.bytes.toInt();
          aoProgredir?.call(concluidos, total);
          continue;
        } on Object catch (erro) {
          if (!erro.toString().contains('sha256')) rethrow;
          await parcial.delete();
          existente = 0;
        }
      }

      var instalado = false;
      for (var tentativa = 0; tentativa < 2 && !instalado; tentativa++) {
        final pedido = await http.getUrl(Uri.parse(arquivo.url));
        pedido.followRedirects = true;
        pedido.headers.set(HttpHeaders.acceptEncodingHeader, 'identity');
        if (existente > 0) {
          pedido.headers.set(HttpHeaders.rangeHeader, 'bytes=$existente-');
        }
        final resposta = await pedido.close();
        if (resposta.statusCode == HttpStatus.requestedRangeNotSatisfiable) {
          await resposta.drain<void>();
          await parcial.writeAsBytes(const <int>[]);
          existente = 0;
          continue;
        }
        // A origem pode ignorar o Range e mandar o arquivo inteiro (200):
        // recomeça a escrita do zero, avisando que não retomou.
        if (resposta.statusCode == HttpStatus.ok && existente > 0) {
          existente = 0;
        }
        if (resposta.statusCode != HttpStatus.ok &&
            resposta.statusCode != HttpStatus.partialContent) {
          await resposta.drain<void>();
          throw Exception('a origem respondeu ${resposta.statusCode}');
        }
        final saida = parcial.openWrite(
          mode: existente > 0 ? FileMode.append : FileMode.write,
        );
        try {
          await for (final bloco in resposta) {
            saida.add(bloco);
            existente += bloco.length;
            aoProgredir?.call(concluidos + existente, total);
          }
        } finally {
          await saida.flush();
          await saida.close();
        }
        if (existente < arquivo.bytes.toInt()) {
          throw Exception(
            'o download de ${arquivo.nome} parou em $existente de '
            '${arquivo.bytes} bytes — tente de novo (o parcial fica para retomar)',
          );
        }
        try {
          await (instalar ?? _instalarPelaPonte)(
            base,
            parcial.path,
            arquivo.nome,
          );
        } on Object catch (erro) {
          if (erro.toString().contains('sha256') && await parcial.exists()) {
            await parcial.delete();
          }
          rethrow;
        }
        concluidos += arquivo.bytes.toInt();
        aoProgredir?.call(concluidos, total);
        instalado = true;
      }
      if (!instalado) {
        throw Exception(
          'a origem não aceitou a retomada de ${arquivo.nome} nem entregou o arquivo',
        );
      }
    }
  } finally {
    http.close(force: true);
  }
}

Future<void> _instalarPelaPonte(String raiz, String arquivo, String nome) =>
    instalarArquivoCohereNano(raiz: raiz, arquivo: arquivo, nome: nome);

/// Remove os sete arquivos do Cohere Nano (e parciais `.part`).
Future<void> apagarModeloCohereNano({String? raiz}) =>
    removerModeloCohereNano(raiz: raiz ?? raizDoApp());
