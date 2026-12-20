import 'dart:convert';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:kentron_app/src/stage/idioma.dart' show arquivoDeAjustes;

/// O **seu instrumento** — a escolha do músico, separada do material que o
/// motor identifica na gravação.
///
/// A classificação de material fala do áudio analisado (piano/violão/guitarra
/// ou mix); esta escolha diz qual instrumento o músico toca. Fica no
/// `ajustes.json` comum, com chave própria, para sobreviver a fechar o app.
enum InstrumentoDoMusico { violao, guitarra, piano, teclado, contrabaixo, bateria, voz }

/// O catálogo na ordem em que aparece na tela.
const List<InstrumentoDoMusico> kInstrumentosDoMusico = <InstrumentoDoMusico>[
  InstrumentoDoMusico.violao,
  InstrumentoDoMusico.guitarra,
  InstrumentoDoMusico.piano,
  InstrumentoDoMusico.teclado,
  InstrumentoDoMusico.contrabaixo,
  InstrumentoDoMusico.bateria,
  InstrumentoDoMusico.voz,
];

/// A chave no `ajustes.json` — nome estável, separado das outras telas.
const String chaveInstrumentoDoMusico = 'instrumento_do_musico';

/// O id textual gravado no `ajustes.json`.
String idDoInstrumentoDoMusico(InstrumentoDoMusico instrumento) =>
    switch (instrumento) {
      InstrumentoDoMusico.violao => 'violao',
      InstrumentoDoMusico.guitarra => 'guitarra',
      InstrumentoDoMusico.piano => 'piano',
      InstrumentoDoMusico.teclado => 'teclado',
      InstrumentoDoMusico.contrabaixo => 'contrabaixo',
      InstrumentoDoMusico.bateria => 'bateria',
      InstrumentoDoMusico.voz => 'voz',
    };

/// Lê o id textual; valor desconhecido vira `null` (não inventa escolha).
InstrumentoDoMusico? instrumentoDoMusicoDoId(Object? id) {
  for (final instrumento in kInstrumentosDoMusico) {
    if (idDoInstrumentoDoMusico(instrumento) == id) return instrumento;
  }
  return null;
}

/// Lê o instrumento salvo no `ajustes.json` de [raiz] (ou da pasta do app).
///
/// Arquivo ausente, JSON inválido ou id desconhecido devolvem `null` — um
/// ajuste corrompido não impede o app de abrir.
InstrumentoDoMusico? carregarInstrumentoDoMusico({String? raiz}) {
  if (kIsWeb) return null;
  final arquivo = arquivoDeAjustes(raiz: raiz);
  if (!arquivo.existsSync()) return null;
  try {
    final lido = jsonDecode(arquivo.readAsStringSync());
    if (lido is! Map<String, dynamic>) return null;
    return instrumentoDoMusicoDoId(lido[chaveInstrumentoDoMusico]);
  } on Object {
    return null;
  }
}

/// Grava o instrumento **preservando as outras chaves** do `ajustes.json`
/// (idioma, estudo, sistema de notação, banda…).
///
/// Se a gravação falhar, a exceção sobe para a tela — o músico não fica com a
/// impressão de que a escolha foi salva.
void salvarInstrumentoDoMusico(InstrumentoDoMusico instrumento, {String? raiz}) {
  if (kIsWeb) return;
  final arquivo = arquivoDeAjustes(raiz: raiz);
  arquivo.parent.createSync(recursive: true);
  Map<String, dynamic> json = <String, dynamic>{};
  if (arquivo.existsSync()) {
    try {
      final lido = jsonDecode(arquivo.readAsStringSync());
      if (lido is Map<String, dynamic>) json = lido;
    } on Object {
      // arquivo corrompido: recomeça o mapa, sem derrubar o app
    }
  }
  json[chaveInstrumentoDoMusico] = idDoInstrumentoDoMusico(instrumento);
  arquivo.writeAsStringSync(
    '${const JsonEncoder.withIndent('  ').convert(json)}\n',
  );
}
