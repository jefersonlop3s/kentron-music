import 'dart:convert';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:kentron_app/src/stage/afinacoes.dart';
import 'package:kentron_app/src/stage/estudo_guiado.dart' show VisaoDeDiagrama;
import 'package:kentron_app/src/stage/idioma.dart' show arquivoDeAjustes;

/// As preferências do **Estudo guiado** que sobrevivem a fechar o app.
///
/// Vivem no `ajustes.json` comum (as mesmas chaves do idioma, do sistema de
/// notação e dos acidentes), com uma chave por escolha para não criar um arquivo
/// por tela. As outras chaves do arquivo são preservadas em toda gravação.
class PreferenciasDoEstudo {
  const PreferenciasDoEstudo({
    this.visao = VisaoDeDiagrama.braco,
    this.afinacao = 0,
    this.capo = 0,
    this.padraoDePalhetada = 'down',
    this.mostrarPalhetada = false,
  });

  /// O que o bloco de acordes mostra (violão, teclado ou oculto).
  final VisaoDeDiagrama visao;

  /// Índice em [kAfinacoes].
  final int afinacao;

  /// Capotraste em casas (0 = Não; 1–7).
  final int capo;

  /// `down`, `alternate` ou `syncopated` (o catálogo local da palhetada).
  final String padraoDePalhetada;

  /// A palhetada aparece só para quem a liga (ADR-0046, atualização de 2026-12-25).
  final bool mostrarPalhetada;

  PreferenciasDoEstudo copyWith({
    VisaoDeDiagrama? visao,
    int? afinacao,
    int? capo,
    String? padraoDePalhetada,
    bool? mostrarPalhetada,
  }) => PreferenciasDoEstudo(
    visao: visao ?? this.visao,
    afinacao: afinacao ?? this.afinacao,
    capo: capo ?? this.capo,
    padraoDePalhetada: padraoDePalhetada ?? this.padraoDePalhetada,
    mostrarPalhetada: mostrarPalhetada ?? this.mostrarPalhetada,
  );

  /// O id estável da afinação (`e_standard`, `eb`, `drop_d`, `dadgad`).
  String get afinacaoId =>
      kAfinacoes[afinacao.clamp(0, kAfinacoes.length - 1)].id;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PreferenciasDoEstudo &&
          runtimeType == other.runtimeType &&
          visao == other.visao &&
          afinacao == other.afinacao &&
          capo == other.capo &&
          padraoDePalhetada == other.padraoDePalhetada &&
          mostrarPalhetada == other.mostrarPalhetada;

  @override
  int get hashCode =>
      visao.hashCode ^
      afinacao.hashCode ^
      capo.hashCode ^
      padraoDePalhetada.hashCode ^
      mostrarPalhetada.hashCode;
}

/// As chaves no `ajustes.json` — nomes estáveis, separados das outras telas.
const String chaveVisaoDoEstudo = 'estudo_visao';
const String chaveAfinacaoDoEstudo = 'estudo_afinacao';
const String chaveCapotrasteDoEstudo = 'estudo_capotraste';
const String chavePalhetadaDoEstudo = 'estudo_palhetada';
const String chaveMostrarPalhetada = 'estudo_mostrar_palhetada';

const Set<String> _padroesConhecidos = <String>{
  'down',
  'alternate',
  'syncopated',
};

String _visaoParaTexto(VisaoDeDiagrama visao) => switch (visao) {
  VisaoDeDiagrama.braco => 'violao',
  VisaoDeDiagrama.teclado => 'teclado',
  VisaoDeDiagrama.oculto => 'oculto',
};

VisaoDeDiagrama _visaoDeTexto(Object? valor) => switch (valor) {
  'teclado' => VisaoDeDiagrama.teclado,
  'oculto' => VisaoDeDiagrama.oculto,
  _ => VisaoDeDiagrama.braco,
};

/// Lê as preferências do `ajustes.json` de [raiz] (ou da pasta do app).
///
/// Arquivo ausente, JSON inválido ou valor fora do catálogo caem no **padrão**
/// de cada campo, sem derrubar o Estudo: um ajuste corrompido não pode impedir o
/// músico de estudar. A chave de visão entende `violao`, `teclado` e `oculto`.
PreferenciasDoEstudo carregarPreferenciasDoEstudo({String? raiz}) {
  if (kIsWeb) return const PreferenciasDoEstudo();
  final arquivo = arquivoDeAjustes(raiz: raiz);
  if (!arquivo.existsSync()) return const PreferenciasDoEstudo();
  try {
    final lido = jsonDecode(arquivo.readAsStringSync());
    if (lido is! Map<String, dynamic>) return const PreferenciasDoEstudo();
    final visao = _visaoDeTexto(lido[chaveVisaoDoEstudo]);
    final idAfinacao = lido[chaveAfinacaoDoEstudo];
    final afinacaoBanco = kAfinacoes.indexWhere((a) => a.id == idAfinacao);
    final afinacao = afinacaoBanco < 0 ? 0 : afinacaoBanco;
    final capoBruto = lido[chaveCapotrasteDoEstudo];
    final capo = capoBruto is int && capoBruto >= 0 && capoBruto <= 7
        ? capoBruto
        : 0;
    final palhetadaBruta = lido[chavePalhetadaDoEstudo];
    final palhetada =
        palhetadaBruta is String && _padroesConhecidos.contains(palhetadaBruta)
        ? palhetadaBruta
        : 'down';
    return PreferenciasDoEstudo(
      visao: visao,
      afinacao: afinacao,
      capo: capo,
      padraoDePalhetada: palhetada,
      mostrarPalhetada: lido[chaveMostrarPalhetada] == true,
    );
  } on Object {
    return const PreferenciasDoEstudo();
  }
}

/// Grava as cinco chaves do estudo **preservando as outras chaves** do
/// `ajustes.json` (idioma, sistema de notação, acidentes, banda…).
///
/// I/O síncrono de arquivo pequeno, como os outros ajustes; se a gravação falhar
/// a exceção sobe para a tela — o estudo não finge que salvou.
void salvarPreferenciasDoEstudo(PreferenciasDoEstudo valor, {String? raiz}) {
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
  json[chaveVisaoDoEstudo] = _visaoParaTexto(valor.visao);
  json[chaveAfinacaoDoEstudo] = valor.afinacaoId;
  json[chaveCapotrasteDoEstudo] = valor.capo.clamp(0, 7);
  json[chaveMostrarPalhetada] = valor.mostrarPalhetada;
  json[chavePalhetadaDoEstudo] =
      _padroesConhecidos.contains(valor.padraoDePalhetada)
      ? valor.padraoDePalhetada
      : 'down';
  arquivo.parent.createSync(recursive: true);
  arquivo.writeAsStringSync(const JsonEncoder.withIndent('  ').convert(json));
}
