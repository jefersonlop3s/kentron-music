import 'dart:convert';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:kentron_app/src/stage/ajuste_local.dart';
import 'package:kentron_app/src/stage/idioma.dart' show arquivoDeAjustes;

/// O estado do **primeiro uso** no `ajustes.json`: se o onboarding já foi
/// concluído (ou pulado) e se a licença do conteúdo foi declarada.
///
/// As chaves vivem no mesmo arquivo das preferências do Estudo e do idioma,
/// com os outros valores preservados em toda gravação (o `IdiomaScope`, os
/// acidentes, o sistema de notação e a banda continuam intactos). No web não
/// há arquivo local — a leitura devolve o padrão e a gravação é no-op, como
/// os demais ajustes.
const String chaveOnboardingConcluido = 'onboarding_concluido';
const String chaveLicencaDeclarada = 'licenca_declarada';

Future<bool> _lerBooleano(String chave, {String? raiz}) async {
  if (kIsWeb) return false;
  final arquivo = arquivoDeAjustes(raiz: raiz);
  if (!arquivo.existsSync()) return false;
  try {
    final lido = jsonDecode(await arquivo.readAsString());
    if (lido is! Map<String, dynamic>) return false;
    return lido[chave] == true;
  } on Object {
    // Ajuste corrompido não pode impedir o app de abrir.
    return false;
  }
}

Future<void> _gravarBooleano(String chave, bool valor, {String? raiz}) async {
  if (kIsWeb) return;
  final arquivo = arquivoDeAjustes(raiz: raiz);
  await arquivo.parent.create(recursive: true);
  final json = <String, Object?>{};
  if (arquivo.existsSync()) {
    try {
      final lido = jsonDecode(await arquivo.readAsString());
      if (lido is Map<String, dynamic>) json.addAll(lido);
    } on Object {
      // arquivo corrompido: recomeça o mapa, sem derrubar o app
    }
  }
  json[chave] = valor;
  await arquivo.writeAsString(
    '${const JsonEncoder.withIndent('  ').convert(json)}\n',
  );
}

/// Se o onboarding já foi concluído/pulado neste aparelho.
Future<bool> carregarOnboardingConcluido({String? raiz}) =>
    _lerBooleano(chaveOnboardingConcluido, raiz: raiz);

/// Marca o onboarding como concluído — o app não o repete na próxima abertura.
Future<void> concluirOnboarding({String? raiz}) =>
    _gravarBooleano(chaveOnboardingConcluido, true, raiz: raiz);

/// Se o músico já declarou a licença do conteúdo. Lê na hora: a caixa não pode
/// aparecer e sumir na frente de quem já declarou.
bool licencaJaDeclarada({String? raiz}) =>
    lerAjuste(chaveLicencaDeclarada, raiz: raiz) == true;

/// Guarda a declaração de licença (texto livre decidido em 2026-11-27; aqui é
/// só o ato declarado — a procedência de cada obra continua no núcleo).
void salvarLicencaDeclarada(bool valor, {String? raiz}) =>
    gravarAjuste(chaveLicencaDeclarada, valor, raiz: raiz);
