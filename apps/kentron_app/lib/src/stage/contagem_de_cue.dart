import 'dart:convert';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:kentron_app/src/stage/idioma.dart' show arquivoDeAjustes;

/// A chave, no `ajustes.json`, da opção "contagem regressiva do cue"
/// (E-006 F3.2): a banda escolhe se o cue mostra contagem antes de disparar.
const String chaveDeContagemDeCue = 'banda_contagem_cue';

/// Lê a opção. **Desligada** por padrão: arquivo ausente, ilegível ou com a
/// chave em outro tipo devolve `false` — na dúvida, o cue dispara na hora.
Future<bool> carregarContagemDeCue({String? raiz}) async {
  if (kIsWeb) return false;
  final arquivo = arquivoDeAjustes(raiz: raiz);
  if (!arquivo.existsSync()) return false;
  try {
    final json = jsonDecode(arquivo.readAsStringSync());
    if (json is! Map<String, dynamic>) return false;
    return json[chaveDeContagemDeCue] == true;
  } on Object {
    return false;
  }
}

/// Grava a opção **preservando as outras chaves** do arquivo de ajustes.
Future<void> salvarContagemDeCue(bool valor, {String? raiz}) async {
  if (kIsWeb) return;
  final arquivo = arquivoDeAjustes(raiz: raiz);
  Map<String, dynamic> json = <String, dynamic>{};
  if (arquivo.existsSync()) {
    try {
      final lido = jsonDecode(arquivo.readAsStringSync());
      if (lido is Map<String, dynamic>) json = lido;
    } on Object {
      // arquivo corrompido: a gravação recomeça o mapa, sem derrubar o app
    }
  }
  json[chaveDeContagemDeCue] = valor;
  arquivo.parent.createSync(recursive: true);
  arquivo.writeAsStringSync(const JsonEncoder.withIndent('  ').convert(json));
}
