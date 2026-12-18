import 'dart:convert';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:kentron_app/src/stage/idioma.dart' show arquivoDeAjustes;

/// A chave, no `ajustes.json`, da opção "aceitar sozinha a atualização da banda"
/// (ADR-0040, fatia 4, ponto 5).
const String chaveDeAceitarAtualizacao = 'banda_aceita_atualizacao';

/// Lê a opção. **Desligada** por padrão: arquivo ausente, ilegível ou com a chave
/// em outro tipo devolve `false` — na dúvida, a banda pergunta.
Future<bool> carregarAceitaAtualizacao({String? raiz}) async {
  if (kIsWeb) return false;
  final arquivo = arquivoDeAjustes(raiz: raiz);
  if (!arquivo.existsSync()) return false;
  try {
    final json = jsonDecode(arquivo.readAsStringSync());
    if (json is! Map<String, dynamic>) return false;
    return json[chaveDeAceitarAtualizacao] == true;
  } on Object {
    return false;
  }
}

/// Grava a opção **preservando as outras chaves** do arquivo de ajustes.
Future<void> salvarAceitaAtualizacao(bool valor, {String? raiz}) async {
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
  json[chaveDeAceitarAtualizacao] = valor;
  arquivo.parent.createSync(recursive: true);
  arquivo.writeAsStringSync(const JsonEncoder.withIndent('  ').convert(json));
}
