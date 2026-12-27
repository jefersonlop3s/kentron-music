import 'dart:convert';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:kentron_app/src/stage/ajuste_local.dart' show gravarAjuste;
import 'package:kentron_app/src/stage/idioma.dart' show arquivoDeAjustes;

/// A chave, no `ajustes.json`, dos nomes com que a pessoa se apresentou.
const String chaveDeQuemSou = 'agenda_quem_sou';

Map<String, dynamic> _ajustes(String? raiz) {
  try {
    final arquivo = arquivoDeAjustes(raiz: raiz);
    if (!arquivo.existsSync()) return <String, dynamic>{};
    final lido = jsonDecode(arquivo.readAsStringSync());
    return lido is Map<String, dynamic> ? lido : <String, dynamic>{};
  } on Object {
    return <String, dynamic>{};
  }
}

List<String> _nomes(Map<String, dynamic> ajustes) =>
    switch (ajustes[chaveDeQuemSou]) {
      final List<dynamic> lista => lista.whereType<String>().toList(),
      _ => <String>[],
    };

/// Quem usa este aparelho, entre os [participantes] de um evento; `null` quando
/// nenhum dos nomes já ditos está nele. São vários porque a mesma pessoa pode ser
/// “Bruno” numa banda e “Bruno Lima” na outra (E-016 F2.6).
String? quemSouEntre(Iterable<String> participantes, {String? raiz}) {
  if (kIsWeb) return null;
  final ditos = _nomes(_ajustes(raiz));
  for (final dito in ditos) {
    for (final nome in participantes) {
      if (nome.trim().toLowerCase() == dito.trim().toLowerCase()) return nome;
    }
  }
  return null;
}

/// O último nome com que a pessoa se apresentou, ou vazio.
String ultimoNomeDito({String? raiz}) =>
    kIsWeb ? '' : _nomes(_ajustes(raiz)).firstOrNull ?? '';

/// Guarda [nome] neste aparelho, no lugar de [antes] quando a pessoa trocou. Não
/// sai daqui: nem na cópia de segurança do evento, nem para a banda. As outras
/// chaves do arquivo ficam como estavam.
void guardarQuemSou(String nome, {String? antes, String? raiz}) {
  if (kIsWeb) return;
  final ajustes = _ajustes(raiz);
  ajustes[chaveDeQuemSou] = <String>[
    nome,
    ..._nomes(ajustes).where((dito) => dito != nome && dito != antes),
  ];
  final arquivo = arquivoDeAjustes(raiz: raiz);
  arquivo.parent.createSync(recursive: true);
  arquivo.writeAsStringSync(
    const JsonEncoder.withIndent('  ').convert(ajustes),
  );
}

/// Tira [nome] dos que a pessoa disse ser.
void esquecerQuemSou(String nome, {String? raiz}) {
  if (kIsWeb) return;
  final ditos = _nomes(_ajustes(raiz));
  gravarAjuste(
    chaveDeQuemSou,
    ditos
        .where((dito) => dito.trim().toLowerCase() != nome.trim().toLowerCase())
        .toList(),
    raiz: raiz,
  );
}
