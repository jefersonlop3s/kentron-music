import 'dart:convert';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:kentron_app/src/stage/idioma.dart' show arquivoDeAjustes;

/// Até onde o andamento da partitura e da linha do baixo vai: da quarta parte ao
/// dobro da gravação.
const double kVelocidadeMinima = 0.25;
const double kVelocidadeMaxima = 2;

/// A chave no `ajustes.json` — nome estável, separado das outras telas.
const String chaveVelocidadeDaPartitura = 'score_velocidade';

double normalizarVelocidadeDaPartitura(Object? valor) {
  if (valor is num && valor >= kVelocidadeMinima && valor <= kVelocidadeMaxima) {
    return valor.toDouble();
  }
  return 1.0;
}

/// Lê a velocidade da partitura do `ajustes.json` de [raiz] (ou da pasta do
/// app). Ausente, corrompido ou fora da faixa cai em **1×**, sem derrubar a
/// tela — um ajuste inválido não pode impedir o músico de tocar.
double carregarVelocidadeDaPartitura({String? raiz}) {
  if (kIsWeb) return 1.0;
  final arquivo = arquivoDeAjustes(raiz: raiz);
  if (!arquivo.existsSync()) return 1.0;
  try {
    final lido = jsonDecode(arquivo.readAsStringSync());
    if (lido is! Map<String, dynamic>) return 1.0;
    return normalizarVelocidadeDaPartitura(lido[chaveVelocidadeDaPartitura]);
  } on Object {
    return 1.0;
  }
}

/// Grava a velocidade da partitura **preservando as outras chaves** do
/// `ajustes.json` (idioma, sistema de notação, acidentes, estudo, banda…).
///
/// I/O síncrono de arquivo pequeno, como os outros ajustes; se a gravação falhar
/// a exceção sobe para a tela — a partitura não finge que salvou.
void salvarVelocidadeDaPartitura(double valor, {String? raiz}) {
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
  json[chaveVelocidadeDaPartitura] = normalizarVelocidadeDaPartitura(valor);
  arquivo.parent.createSync(recursive: true);
  arquivo.writeAsStringSync(const JsonEncoder.withIndent('  ').convert(json));
}
