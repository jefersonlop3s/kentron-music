import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:kentron_app/src/stage/cifras_da_banda.dart';

/// F5.1: lê a caixa de cifras da âncora de `<caminho>`. Arquivo ausente ou
/// corrompido devolve `null` (a âncora recomeça vazia; nunca derruba a banda).
CaixaDeCifras? carregarCaixaDeCifrasDoDisco(
  String caminho, {
  void Function()? aoMudar,
}) {
  if (kIsWeb) return null;
  final arquivo = File(caminho);
  if (!arquivo.existsSync()) return null;
  try {
    final lido = jsonDecode(arquivo.readAsStringSync());
    if (lido is! Map) return null;
    return CaixaDeCifras.deJson(
      Map<String, Object?>.from(lido),
      aoMudar: aoMudar,
    );
  } on Object {
    return null;
  }
}

/// F5.1: grava a caixa da âncora em `<caminho>` (JSON). Não lança: a caixa é
/// memória de transporte e uma falha de disco não pode derrubar a sessão; quem
/// chama pode registrar o erro.
bool gravarCaixaDeCifrasNoDisco(String caminho, CaixaDeCifras caixa) {
  if (kIsWeb) return false;
  try {
    final arquivo = File(caminho);
    arquivo.parent.createSync(recursive: true);
    arquivo.writeAsStringSync(jsonEncode(caixa.paraJson()));
    return true;
  } on Object {
    return false;
  }
}
