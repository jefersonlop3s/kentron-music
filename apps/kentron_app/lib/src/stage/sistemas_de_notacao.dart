import 'dart:convert';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:kentron_app/src/stage/idioma.dart' show arquivoDeAjustes;

/// Os **sistemas de notação** que o músico escolhe no Ajustes (decisão do dono,
/// 2026-12-11): Common (C, D, E), Latino (Dó, Ré, Mi), Alemão (H = Si) e
/// Nashville (1, 4, 5).
///
/// A conversão é de **exibição**: a cifra guardada continua em Common, e o nome
/// exibido é derivado. Nashville depende do **tom da obra** — sem tom, o nome
/// fica como está (o app não inventa a tônica).
enum SistemaDeNotacao {
  common('common'),
  latin('latin'),
  german('german'),
  nashville('nashville');

  const SistemaDeNotacao(this.chave);

  /// O valor que fica no `ajustes.json`.
  final String chave;
}

const Map<String, String> _latino = <String, String>{
  'C': 'Dó',
  'D': 'Ré',
  'E': 'Mi',
  'F': 'Fá',
  'G': 'Sol',
  'A': 'Lá',
  'B': 'Si',
};

const Map<String, int> _classeDaLetra = <String, int>{
  'C': 0,
  'D': 2,
  'E': 4,
  'F': 5,
  'G': 7,
  'A': 9,
  'B': 11,
};

/// Os graus cromáticos do Nashville, na ordem do intervalo.
const List<String> _graus = <String>[
  '1',
  'b2',
  '2',
  'b3',
  '3',
  '4',
  'b5',
  '5',
  'b6',
  '6',
  'b7',
  '7',
];

final RegExp _acorde = RegExp(r'^([A-G])([#b]?)(.*)$');

/// O nome do acorde no sistema escolhido.
///
/// `acorde` pode trazer baixo (`C/E`), e o baixo é convertido também. Nome que
/// não é acorde (texto solto) volta como veio — a função não inventa.
String nomeDoAcorde(
  String acorde,
  SistemaDeNotacao sistema, {
  String? tom,
}) {
  final partes = acorde.split('/');
  final principal = _converter(partes.first, sistema, tom);
  if (partes.length == 1) return principal;
  return '$principal/${_converter(partes[1], sistema, tom)}';
}

String _converter(String nome, SistemaDeNotacao sistema, String? tom) {
  final achado = _acorde.firstMatch(nome.trim());
  if (achado == null) return nome;
  final letra = achado.group(1)!;
  final acidente = achado.group(2) ?? '';
  final resto = achado.group(3) ?? '';
  switch (sistema) {
    case SistemaDeNotacao.common:
      return nome;
    case SistemaDeNotacao.latin:
      return '${_latino[letra]}$acidente$resto';
    case SistemaDeNotacao.german:
      // Alemão: o Si natural é `H`; o Si bemol é `B`.
      if (letra == 'B' && acidente.isEmpty) return 'H$resto';
      if (letra == 'B' && acidente == 'b') return 'B$resto';
      return '$letra$acidente$resto';
    case SistemaDeNotacao.nashville:
      final raiz = _classe(tom);
      final nota = _classe('$letra$acidente');
      if (raiz == null || nota == null) return nome;
      return '${_graus[(nota - raiz) % 12]}$resto';
  }
}

/// A classe de altura (0–11) de uma nota como `C`, `F#`, `Bb`; `null` fora.
int? _classe(String? nota) {
  if (nota == null) return null;
  final achado = _acorde.firstMatch(nota.trim());
  if (achado == null) return null;
  final base = _classeDaLetra[achado.group(1)!];
  if (base == null) return null;
  final acidente = achado.group(2) ?? '';
  final desvio = acidente == '#' ? 1 : (acidente == 'b' ? -1 : 0);
  return (base + desvio + 12) % 12;
}

/// Lê o sistema salvo. Arquivo ausente ou chave ilegível devolve **Common**.
Future<SistemaDeNotacao> carregarSistema({String? raiz}) async {
  if (kIsWeb) return SistemaDeNotacao.common;
  final arquivo = arquivoDeAjustes(raiz: raiz);
  if (!arquivo.existsSync()) return SistemaDeNotacao.common;
  try {
    final json = jsonDecode(arquivo.readAsStringSync());
    if (json is! Map<String, dynamic>) return SistemaDeNotacao.common;
    final valor = json['sistema'];
    return SistemaDeNotacao.values.firstWhere(
      (sistema) => sistema.chave == valor,
      orElse: () => SistemaDeNotacao.common,
    );
  } on Object {
    return SistemaDeNotacao.common;
  }
}

/// Grava o sistema **preservando as outras chaves** do arquivo de ajustes.
Future<void> salvarSistema(SistemaDeNotacao valor, {String? raiz}) async {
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
  json['sistema'] = valor.chave;
  arquivo.parent.createSync(recursive: true);
  arquivo.writeAsStringSync(const JsonEncoder.withIndent('  ').convert(json));
}
