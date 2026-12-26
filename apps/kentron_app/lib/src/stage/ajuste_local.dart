import 'dart:convert';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:kentron_app/src/stage/idioma.dart' show arquivoDeAjustes;

Map<String, dynamic> _ler(String? raiz) {
  try {
    final arquivo = arquivoDeAjustes(raiz: raiz);
    if (!arquivo.existsSync()) return <String, dynamic>{};
    final lido = jsonDecode(arquivo.readAsStringSync());
    return lido is Map<String, dynamic> ? lido : <String, dynamic>{};
  } on Object {
    // Ajuste estragado não pode impedir uma tela de abrir.
    return <String, dynamic>{};
  }
}

/// O valor de [chave] no `ajustes.json`; `null` quando não há, quando o arquivo
/// não se lê e no web, que não guarda ajustes.
Object? lerAjuste(String chave, {String? raiz}) =>
    kIsWeb ? null : _ler(raiz)[chave];

/// Guarda [valor] em [chave] e deixa as outras chaves como estavam. Lê e grava
/// sem esperar no meio: duas gravações seguidas não se apagam.
void gravarAjuste(String chave, Object? valor, {String? raiz}) {
  if (kIsWeb) return;
  final ajustes = _ler(raiz)..[chave] = valor;
  final arquivo = arquivoDeAjustes(raiz: raiz);
  arquivo.parent.createSync(recursive: true);
  arquivo.writeAsStringSync(
    '${const JsonEncoder.withIndent('  ').convert(ajustes)}\n',
  );
}
