import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;

import 'package:kentron_app/src/stage/biblioteca_dir.dart';
import 'package:material_ui/material_ui.dart';

/// O **idioma da interface** escolhido pelo usuário — `null` significa "seguir o
/// sistema".
///
/// A escolha vive em `<pasta de dados do app>/ajustes.json` (`~/.kentron` no
/// macOS/Linux), então sobrevive a fechar o app. O `main` lê **antes** do
/// `runApp` para a primeira tela já nascer no idioma certo.
class ControleDeIdioma extends ValueNotifier<Locale?> {
  ControleDeIdioma(super.valor, {this.salvar = salvarIdioma});

  /// Persistência. Default: o arquivo de ajustes; os testes injetam um dublê
  /// para não tocar na pasta real do usuário.
  final Future<void> Function(Locale? idioma) salvar;

  /// Troca o idioma; **primeiro muda a tela**, depois tenta gravar. Se a gravação
  /// falhar, o erro sobe para a tela (fail-loud) e a escolha vale nesta sessão.
  Future<void> definir(Locale? idioma) async {
    value = idioma;
    await salvar(idioma);
  }
}

/// O arquivo de ajustes, na pasta de dados do app.
File arquivoDeAjustes({String? raiz}) =>
    File('${raiz ?? raizDoApp()}/ajustes.json');

/// Lê o idioma salvo. Arquivo ausente ou ilegível devolve `null` (segue o
/// sistema) — ajuste corrompido não pode impedir o app de abrir.
Future<Locale?> carregarIdioma({String? raiz}) async {
  // No web não há arquivo local (o alvo não persiste — decisão de escopo):
  // segue o idioma do sistema em vez de estourar no `dart:io`.
  if (kIsWeb) return null;
  final arquivo = arquivoDeAjustes(raiz: raiz);
  if (!arquivo.existsSync()) return null;
  try {
    final json = jsonDecode(await arquivo.readAsString());
    if (json is! Map<String, dynamic>) return null;
    final codigo = json['idioma'];
    if (codigo is! String || codigo.trim().isEmpty) return null;
    return Locale(codigo);
  } on Object {
    return null;
  }
}

/// Grava a escolha. `null` remove a chave (volta a seguir o sistema). **As outras
/// chaves do arquivo ficam como estavam** (o sistema de notação, os acidentes, a
/// opção da banda): trocar o idioma não pode apagar o que o músico ajustou.
Future<void> salvarIdioma(Locale? idioma, {String? raiz}) async {
  if (kIsWeb) return;
  final arquivo = arquivoDeAjustes(raiz: raiz);
  await arquivo.parent.create(recursive: true);
  final json = <String, Object?>{};
  if (arquivo.existsSync()) {
    try {
      final lido = jsonDecode(await arquivo.readAsString());
      if (lido is Map<String, dynamic>) json.addAll(lido);
    } on Object {
      // arquivo corrompido: recomeça só com o idioma, sem derrubar o app
    }
  }
  if (idioma != null) {
    json['idioma'] = idioma.languageCode;
  } else {
    json.remove('idioma');
  }
  await arquivo.writeAsString(
    '${const JsonEncoder.withIndent('  ').convert(json)}\n',
  );
}

/// Deixa o controle de idioma visível para as telas (dentro do `MaterialApp`).
class IdiomaScope extends InheritedNotifier<ControleDeIdioma> {
  const IdiomaScope({
    super.key,
    required ControleDeIdioma controle,
    required super.child,
  }) : super(notifier: controle);

  /// O controle, ou `null` quando a tela roda fora do app (testes isolados).
  static ControleDeIdioma? maybeOf(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<IdiomaScope>()
      ?.notifier;
}
