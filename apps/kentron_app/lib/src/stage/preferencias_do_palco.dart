import 'dart:convert';

import 'package:core_l10n/core_l10n.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:kentron_app/src/stage/idioma.dart' show arquivoDeAjustes;
import 'package:material_ui/material_ui.dart';

/// O tamanho da letra da cifra no Palco. O acorde acompanha.
enum TamanhoDaLetra {
  pequena(16),
  normal(18),
  grande(21),
  muitoGrande(25),
  enorme(30);

  const TamanhoDaLetra(this.px);

  final double px;

  String nome(CoreL10n l10n) => switch (this) {
    pequena => l10n.stageLetterSmall,
    normal => l10n.stageLetterNormal,
    grande => l10n.stageLetterLarge,
    muitoGrande => l10n.stageLetterLarger,
    enorme => l10n.stageLetterHuge,
  };
}

/// O que o Palco mostra da música (ADR-0038, emenda 2).
enum VerNoPalco {
  /// Quem só canta vê a letra; os outros, a cifra completa.
  funcao,
  cifra,
  letra;

  String nome(CoreL10n l10n) => switch (this) {
    funcao => l10n.stageViewByRole,
    cifra => l10n.stageViewChart,
    letra => l10n.stageViewLyrics,
  };
}

/// O que cada pessoa ajusta no Palco. Vale para o aparelho, não para a banda.
@immutable
class PreferenciasDoPalco {
  const PreferenciasDoPalco({
    this.letra = TamanhoDaLetra.normal,
    this.anotacao = false,
    this.ver = VerNoPalco.funcao,
  });

  final TamanhoDaLetra letra;

  /// Mostrar a anotação pessoal acima da cifra (ADR-0060, emenda 1).
  final bool anotacao;

  final VerNoPalco ver;

  PreferenciasDoPalco copyWith({
    TamanhoDaLetra? letra,
    bool? anotacao,
    VerNoPalco? ver,
  }) => PreferenciasDoPalco(
    letra: letra ?? this.letra,
    anotacao: anotacao ?? this.anotacao,
    ver: ver ?? this.ver,
  );
}

/// A chave, no `ajustes.json`, do tamanho da letra. O valor é o nome.
const String chaveDaLetraDoPalco = 'palco_letra';

/// A chave, no `ajustes.json`, da anotação no Palco (`true`/`false`).
const String chaveDaAnotacaoNoPalco = 'palco_anotacao';

/// A chave, no `ajustes.json`, do que o Palco mostra. O valor é o nome.
const String chaveDoQueVerNoPalco = 'palco_ver';

/// Lê as escolhas. Arquivo ausente, ilegível ou com valor desconhecido dá o
/// padrão: ajuste estragado não pode impedir a cifra de abrir.
Future<PreferenciasDoPalco> carregarPreferenciasDoPalco({String? raiz}) async {
  const padrao = PreferenciasDoPalco();
  if (kIsWeb) return padrao;
  try {
    final arquivo = arquivoDeAjustes(raiz: raiz);
    if (!arquivo.existsSync()) return padrao;
    final json = jsonDecode(arquivo.readAsStringSync());
    if (json is! Map<String, dynamic>) return padrao;
    return PreferenciasDoPalco(
      letra:
          TamanhoDaLetra.values.asNameMap()[json[chaveDaLetraDoPalco]] ??
          padrao.letra,
      anotacao: json[chaveDaAnotacaoNoPalco] == true,
      ver:
          VerNoPalco.values.asNameMap()[json[chaveDoQueVerNoPalco]] ??
          padrao.ver,
    );
  } on Object {
    return padrao;
  }
}

/// Grava as escolhas, **preservando as outras chaves** do arquivo de ajustes.
Future<void> salvarPreferenciasDoPalco(
  PreferenciasDoPalco valor, {
  String? raiz,
}) async {
  if (kIsWeb) return;
  final arquivo = arquivoDeAjustes(raiz: raiz);
  var json = <String, dynamic>{};
  if (arquivo.existsSync()) {
    try {
      final lido = jsonDecode(arquivo.readAsStringSync());
      if (lido is Map<String, dynamic>) json = lido;
    } on FormatException {
      // Arquivo estragado: a gravação recomeça o mapa, sem derrubar o app.
    }
  }
  json[chaveDaLetraDoPalco] = valor.letra.name;
  json[chaveDaAnotacaoNoPalco] = valor.anotacao;
  json[chaveDoQueVerNoPalco] = valor.ver.name;
  arquivo.parent.createSync(recursive: true);
  arquivo.writeAsStringSync(
    '${const JsonEncoder.withIndent('  ').convert(json)}\n',
  );
}

/// Os cinco tamanhos lado a lado, cada um mostrando a letra como ela fica.
class EscolhaDaLetra extends StatelessWidget {
  const EscolhaDaLetra({
    super.key,
    required this.valor,
    required this.aoEscolher,
  });

  final TamanhoDaLetra valor;
  final ValueChanged<TamanhoDaLetra> aoEscolher;

  @override
  Widget build(BuildContext context) {
    final l10n = CoreL10n.of(context);
    final cores = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 8,
      children: <Widget>[
        Row(
          spacing: 8,
          children: <Widget>[
            for (final tamanho in TamanhoDaLetra.values)
              Expanded(
                child: Semantics(
                  button: true,
                  selected: tamanho == valor,
                  inMutuallyExclusiveGroup: true,
                  label: tamanho.nome(l10n),
                  excludeSemantics: true,
                  onTap: () => aoEscolher(tamanho),
                  child: Material(
                    color: tamanho == valor
                        ? cores.primary
                        : KentronColors.surfaceContainer,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: BorderSide(
                        color: tamanho == valor
                            ? cores.primary
                            : KentronColors.outline,
                      ),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      key: Key('letra-${tamanho.name}'),
                      onTap: () => aoEscolher(tamanho),
                      child: SizedBox(
                        height: 56,
                        child: Center(
                          child: Text(
                            'A',
                            // A amostra é o tamanho em si: não cresce com a
                            // letra do aparelho, ou as cinco ficariam iguais.
                            textScaler: TextScaler.noScaling,
                            style: TextStyle(
                              fontFamily: KentronType.sans,
                              fontSize: tamanho.px,
                              height: 1,
                              fontWeight: FontWeight.w600,
                              color: tamanho == valor
                                  ? cores.onPrimary
                                  : cores.onSurface,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
        Text(
          valor.nome(l10n),
          key: const Key('letra-escolhida'),
          style: Theme.of(context).textTheme.bodyMedium,
        ),
      ],
    );
  }
}
