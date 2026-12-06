import 'dart:convert';

import 'package:kentron_app/src/stage/idioma.dart' show arquivoDeAjustes;

/// Como escrever as notas **fora** da escala do tom — a tecla preta de
/// empréstimo/dominante secundária: `Eb` ou `D#`. Dentro da escala a armadura
/// manda sempre (`B/F#`, nunca `B/Gb`), e essa escolha não a altera.
enum Acidentes {
  bemoides('bemois'),
  sustenidos('sustenidos');

  const Acidentes(this.chave);

  /// O valor que a ponte entende.
  final String chave;
}

/// Lê a preferência salva. Arquivo ausente ou chave ilegível devolve **bemóis**
/// (o padrão do repertório e das cifras já salvas).
Future<Acidentes> carregarAcidentes({String? raiz}) async {
  final arquivo = arquivoDeAjustes(raiz: raiz);
  if (!arquivo.existsSync()) return Acidentes.bemoides;
  try {
    final json = jsonDecode(await arquivo.readAsString());
    if (json is! Map<String, dynamic>) return Acidentes.bemoides;
    final valor = json['acidentes'];
    return Acidentes.values.firstWhere(
      (a) => a.chave == valor,
      orElse: () => Acidentes.bemoides,
    );
  } on Object {
    return Acidentes.bemoides;
  }
}

/// Grava a preferência **preservando as outras chaves** do arquivo de ajustes
/// (idioma e o que vier depois).
Future<void> salvarAcidentes(Acidentes valor, {String? raiz}) async {
  final arquivo = arquivoDeAjustes(raiz: raiz);
  Map<String, dynamic> json = <String, dynamic>{};
  if (arquivo.existsSync()) {
    try {
      final lido = jsonDecode(await arquivo.readAsString());
      if (lido is Map<String, dynamic>) json = lido;
    } on Object {
      // arquivo corrompido: a gravação recomeça o mapa, sem derrubar o app
    }
  }
  json['acidentes'] = valor.chave;
  await arquivo.parent.create(recursive: true);
  await arquivo.writeAsString(const JsonEncoder.withIndent('  ').convert(json));
}
