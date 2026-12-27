import 'dart:io';

import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/biblioteca_dir.dart';

/// Os modelos **Cohere Transcribe 2.0** (ADR-0072): catálogo, download com
/// retomada e remoção. O **Nano (450M)** fica em `<raiz>/cohere/nano` e é o
/// padrão experimental em desktop e mobile; o **2B** fica em
/// `<raiz>/cohere/2b` e é uma opção **somente desktop** (download de ~3 GB).
///
/// Os pesos vêm dos repositórios públicos próprios no Hugging Face (revisões
/// pinadas, Apache-2.0) e o Rust confere o sha256 de cada arquivo antes de
/// promover o `.part` — o mesmo padrão do Whisper e do separador (ADR-0027).

/// O catálogo do Cohere Nano, com o estado de instalação de cada arquivo.
Future<List<ArquivoCohere>> arquivosDoCohereNano({String? raiz}) =>
    arquivosCohereNano(raiz: raiz ?? raizDoApp());

/// O catálogo do Cohere 2B (desktop), com o estado de instalação de cada arquivo.
Future<List<ArquivoCohere>> arquivosDoCohere2B({String? raiz}) =>
    arquivosCohere2B(raiz: raiz ?? raizDoApp());

/// `true` quando os sete arquivos do Nano estão presentes (sem conferir hash —
/// quem confere é o instalador; para saber o estado conferido use o catálogo).
Future<bool> modeloCohereNanoPronto() =>
    cohereNanoPronto(raiz: raizDoApp());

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
}) {
  final base = raiz ?? raizDoApp();
  return _baixarModeloCohere(
    base: base,
    aoProgredir: aoProgredir,
    instalar: instalar ?? _instalarNanoPelaPonte,
    catalogo: catalogo ?? () => arquivosDoCohereNano(raiz: base),
  );
}

/// Baixa e instala o conjunto Cohere 2B (desktop, ~3 GB), com a mesma
/// retomada e sha256 do Nano.
Future<void> baixarModeloCohere2B({
  AoProgredirCohere? aoProgredir,
  String? raiz,
  InstaladorCohere? instalar,
  Future<List<ArquivoCohere>> Function()? catalogo,
}) {
  final base = raiz ?? raizDoApp();
  return _baixarModeloCohere(
    base: base,
    aoProgredir: aoProgredir,
    instalar: instalar ?? _instalar2BPelaPonte,
    catalogo: catalogo ?? () => arquivosDoCohere2B(raiz: base),
  );
}

Future<void> _baixarModeloCohere({
  required String base,
  required InstaladorCohere instalar,
  required Future<List<ArquivoCohere>> Function() catalogo,
  AoProgredirCohere? aoProgredir,
}) async {
  final arquivos = await catalogo();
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
          await instalar(base, parcial.path, arquivo.nome);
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
          await instalar(base, parcial.path, arquivo.nome);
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

Future<void> _instalarNanoPelaPonte(
  String raiz,
  String arquivo,
  String nome,
) => instalarArquivoCohereNano(raiz: raiz, arquivo: arquivo, nome: nome);

Future<void> _instalar2BPelaPonte(
  String raiz,
  String arquivo,
  String nome,
) => instalarArquivoCohere2B(raiz: raiz, arquivo: arquivo, nome: nome);

/// Remove os sete arquivos do Cohere Nano (e parciais `.part`).
Future<void> apagarModeloCohereNano({String? raiz}) =>
    removerModeloCohereNano(raiz: raiz ?? raizDoApp());

/// Remove os sete arquivos do Cohere 2B (e parciais `.part`).
Future<void> apagarModeloCohere2B({String? raiz}) =>
    removerModeloCohere2B(raiz: raiz ?? raizDoApp());
