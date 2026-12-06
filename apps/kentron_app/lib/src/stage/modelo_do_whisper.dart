import 'dart:convert';
import 'dart:io';

import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/biblioteca_dir.dart';
import 'package:kentron_app/src/stage/idioma.dart' show arquivoDeAjustes;

/// O **modelo do Whisper**: catálogo, download com retomada e instalação.
///
/// A regra é a mesma dos pesos do separador (ADR-0027): o app baixa, o Rust
/// confere o sha256 e só então promove. O modelo vai para a **pasta de dados do
/// app** (`~/.kentron/whisper` no Unix, `%APPDATA%\kentron\whisper` no Windows,
/// o diretório privado no mobile) — nunca `/tmp`, que o sistema apaga.
///
/// O **padrão é o small q5_1** (181 MiB), o de melhor erro medido. O turbo e o
/// medium existem como opção para hardware com folga — e o app diz o tamanho
/// antes de baixar.

/// O catálogo, com o estado de instalação de cada modelo.
Future<List<ModeloWhisper>> modelosDoWhisper() => modelosWhisper(raiz: raizDoApp());

/// O veredito de instalação do modelo: `true` quando o arquivo está no lugar.
Future<bool> modeloDoWhisperInstalado(String id) async {
  final modelos = await modelosDoWhisper();
  return modelos.any((m) => m.id == id && m.instalado);
}

/// O caminho canônico de um modelo (existe ou não).
String caminhoDoModeloWhisper(ModeloWhisper modelo) =>
    '${raizDoApp()}/whisper/${modelo.arquivo}';

/// A chave do modelo em uso no `ajustes.json` — a mesma preferência do idioma e
/// dos acidentes, para não criar um arquivo por escolha.
const chaveModeloWhisperEmUso = 'modelo_whisper';

/// Lê o **modelo em uso** salvo. Ausente/ilegível devolve `null` (o app então
/// mostra os modelos instalados e não inventa escolha).
Future<String?> carregarModeloEscolhido({String? raiz}) async {
  final arquivo = arquivoDeAjustes(raiz: raiz);
  if (!arquivo.existsSync()) return null;
  try {
    final json = jsonDecode(await arquivo.readAsString());
    if (json is! Map<String, dynamic>) return null;
    final valor = json[chaveModeloWhisperEmUso];
    return valor is String && valor.isNotEmpty ? valor : null;
  } on Object {
    return null;
  }
}

/// Grava o modelo em uso **preservando as outras chaves** do `ajustes.json`.
/// `null`/vazio remove a chave (nenhum modelo em uso).
Future<void> salvarModeloEscolhido(String? id, {String? raiz}) async {
  final arquivo = arquivoDeAjustes(raiz: raiz);
  Map<String, dynamic> json = <String, dynamic>{};
  if (arquivo.existsSync()) {
    try {
      final lido = jsonDecode(await arquivo.readAsString());
      if (lido is Map<String, dynamic>) json = lido;
    } on Object {
      // arquivo corrompido: a gravação recomeça o mapa, sem derrubar o app
    }
  }
  if (id == null || id.isEmpty) {
    json.remove(chaveModeloWhisperEmUso);
  } else {
    json[chaveModeloWhisperEmUso] = id;
  }
  await arquivo.parent.create(recursive: true);
  await arquivo.writeAsString(const JsonEncoder.withIndent('  ').convert(json));
}

/// Remove um modelo instalado (o arquivo e o parcial, se houver). Só apaga
/// dentro da pasta `whisper/` — um caminho inesperado falha alto em vez de
/// apagar arquivo do usuário. Se o removido era o modelo em uso, a escolha é
/// limpa junto (não se guarda preferência por um arquivo que não existe).
Future<void> removerModeloDoWhisper(ModeloWhisper modelo, {String? raiz}) async {
  final caminho = File(modelo.caminho);
  final pasta = Directory('${raiz ?? raizDoApp()}/whisper').absolute.path;
  if (!caminho.absolute.path.startsWith('$pasta/')) {
    throw StateError('recusado: ${caminho.path} não está em $pasta');
  }
  if (await caminho.exists()) await caminho.delete();
  final parcial = File('${caminho.path}.part');
  if (await parcial.exists()) await parcial.delete();
  if (await carregarModeloEscolhido(raiz: raiz) == modelo.id) {
    await salvarModeloEscolhido(null, raiz: raiz);
  }
}

/// O progresso do download, em bytes.
class ProgressoDoModelo {
  const ProgressoDoModelo({
    required this.recebidos,
    required this.total,
    required this.retomado,
  });
  final int recebidos;
  final int total;
  final bool retomado;
  double get fracao => total <= 0 ? 0 : (recebidos / total).clamp(0.0, 1.0);
}

/// Instala um arquivo já baixado, conferindo o sha256 (default: a ponte).
/// Existe como parâmetro para o teste exercitar o download **sem FFI**.
typedef InstaladorDoModelo =
    Future<ModeloWhisper> Function(String raiz, String id, String arquivo);

/// Baixa e instala o modelo escolhido — com `Range` (retoma) e sha256 conferido.
///
/// Mesmas regras medidas da origem do separador: a URL `resolve` responde 302
/// para uma URL assinada (não se cacheia), o destino aceita `Range`, e quando a
/// origem ignora o `Range` o download **recomeça avisando**.
///
/// `raiz` e `instalador` existem para o teste rodar contra um servidor local e um
/// diretório temporário — **sem tocar** na pasta real do usuário.
Future<ModeloWhisper> baixarModeloDoWhisper(
  ModeloWhisper modelo, {
  void Function(ProgressoDoModelo)? aoProgredir,
  String? raiz,
  InstaladorDoModelo? instalador,
}) async {
  final base = raiz ?? raizDoApp();
  final pasta = Directory('$base/whisper');
  await pasta.create(recursive: true);
  final parcial = File('${pasta.path}/${modelo.arquivo}.part');

  var existente = await parcial.exists() ? await parcial.length() : 0;
  if (existente >= modelo.bytes.toInt()) {
    return _instalarOuLimpar(modelo, parcial, base, instalador);
  }

  final http = HttpClient();
  try {
    var recomecos = 0;
    while (recomecos < 2) {
      final retomado = existente > 0;
      final pedido = await http.getUrl(Uri.parse(modelo.url));
      pedido.followRedirects = true;
      pedido.headers.set(HttpHeaders.acceptEncodingHeader, 'identity');
      if (existente > 0) {
        pedido.headers.set(HttpHeaders.rangeHeader, 'bytes=$existente-');
      }
      final resposta = await pedido.close();

      final recomecou = resposta.statusCode ==
              HttpStatus.requestedRangeNotSatisfiable ||
          (resposta.statusCode == HttpStatus.ok && existente > 0);
      if (recomecou && recomecos == 0) {
        await resposta.drain<void>();
        existente = 0;
        recomecos++;
        await parcial.writeAsBytes(const <int>[]);
        continue;
      }
      if (resposta.statusCode != HttpStatus.ok &&
          resposta.statusCode != HttpStatus.partialContent) {
        await resposta.drain<void>();
        throw Exception('a origem respondeu ${resposta.statusCode}');
      }

      final restante = resposta.contentLength;
      final total = restante > 0 ? existente + restante : modelo.bytes.toInt();
      var recebidos = existente;
      var reportado = recebidos;
      final saida = parcial.openWrite(mode: FileMode.append);
      try {
        await for (final bloco in resposta) {
          saida.add(bloco);
          recebidos += bloco.length;
          if (recebidos - reportado >= 2 * 1024 * 1024) {
            reportado = recebidos;
            aoProgredir?.call(
              ProgressoDoModelo(
                recebidos: recebidos,
                total: total,
                retomado: retomado,
              ),
            );
          }
        }
      } finally {
        await saida.flush();
        await saida.close();
      }
      aoProgredir?.call(
        ProgressoDoModelo(
          recebidos: recebidos,
          total: total,
          retomado: retomado,
        ),
      );
      if (recebidos < total) {
        throw Exception(
          'o download parou em $recebidos de $total bytes — tente de novo '
          '(o parcial fica para retomar)',
        );
      }
      return await _instalarOuLimpar(modelo, parcial, base, instalador);
    }
    throw Exception('a origem não aceitou a retomada nem entregou o arquivo');
  } finally {
    http.close(force: true);
  }
}

/// Instala o parcial. **Só descarta o arquivo quando o Rust recusa o hash** — um
/// erro passageiro (permissão, disco) não pode custar 190 MB de download; nesse
/// caso o parcial fica para a próxima tentativa.
Future<ModeloWhisper> _instalarOuLimpar(
  ModeloWhisper modelo,
  File parcial,
  String base,
  InstaladorDoModelo? instalador,
) async {
  try {
    return await (instalador ?? _instalarPelaPonte)(
      base,
      modelo.id,
      parcial.path,
    );
  } on Object catch (erro) {
    final recusadoPorHash = erro.toString().contains('sha256');
    if (recusadoPorHash && await parcial.exists()) await parcial.delete();
    throw Exception('o modelo baixado foi recusado: $erro');
  }
}

/// O instalador real: a ponte do núcleo (confere o sha256 e promove).
Future<ModeloWhisper> _instalarPelaPonte(
  String raiz,
  String id,
  String arquivo,
) => instalarModeloWhisper(raiz: raiz, id: id, arquivo: arquivo);
