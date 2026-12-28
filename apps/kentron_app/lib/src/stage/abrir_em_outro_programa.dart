import 'dart:io';

import 'package:flutter/services.dart';
import 'package:kentron_app/src/stage/biblioteca_dir.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

const _nativo = MethodChannel('kentron/nativo');

/// Escreve [bytes] em [pasta] sem passar por cima do que a pessoa corrigiu: um
/// arquivo de mesmo nome com outro conteúdo fica, e o novo ganha um número.
File escreverSemPassarPorCima(Directory pasta, String nome, List<int> bytes) {
  pasta.createSync(recursive: true);
  final ponto = nome.lastIndexOf('.');
  final base = ponto < 0 ? nome : nome.substring(0, ponto);
  final extensao = ponto < 0 ? '' : nome.substring(ponto);
  var arquivo = File('${pasta.path}/$nome');
  for (var n = 2; arquivo.existsSync(); n++) {
    final atual = arquivo.readAsBytesSync();
    if (atual.length == bytes.length &&
        Iterable<int>.generate(
          bytes.length,
        ).every((i) => atual[i] == bytes[i])) {
      return arquivo;
    }
    arquivo = File('${pasta.path}/$base ($n)$extensao');
  }
  arquivo.writeAsBytesSync(bytes);
  return arquivo;
}

/// Abre o arquivo no programa do aparelho que o lê; `false` quando não há um.
/// No iPhone é a folha de compartilhar, que lista quem o abre.
Future<bool> abrirEmOutroPrograma(
  String nome,
  List<int> bytes, {
  required String mimeType,
}) async {
  // No Android o outro programa só recebe o que está na pasta que o provedor
  // empresta, dentro do cache.
  final raiz = Platform.isAndroid
      ? (await getTemporaryDirectory()).path
      : raizDoApp();
  final arquivo = escreverSemPassarPorCima(
    Directory('$raiz/${Platform.isAndroid ? 'partituras' : 'exports'}'),
    nome,
    bytes,
  );
  if (Platform.isAndroid) {
    final abriu = await _nativo.invokeMethod<bool>(
      'abrirArquivo',
      <String, String>{'caminho': arquivo.path, 'tipo': mimeType},
    );
    return abriu ?? false;
  }
  if (Platform.isIOS) {
    await SharePlus.instance.share(
      ShareParams(
        files: <XFile>[XFile(arquivo.path, mimeType: mimeType)],
        subject: nome,
      ),
    );
    return true;
  }
  return launchUrl(Uri.file(arquivo.path));
}
