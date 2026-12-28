//! Uma palavra para cada coisa (E-016 F2.13, TRA-3): a peça é “música”, o texto com
//! acordes é “cifra”, e “obra” só aparece onde o assunto é direito autoral.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Direito autoral: o relatório de uso e o campo da obra de que esta deriva.
const _direitoAutoral = <String>{
  'usoEmpty',
  'usoWorks',
  'usoPublicWorks',
  'usoWorksWithoutRecord',
  'obraCampoObraOriginal',
};

void main() {
  final proibidas = <String, RegExp>{
    'pt': RegExp(r'\b(obras?|modo palco|grupos?)\b', caseSensitive: false),
    'pt_PT': RegExp(r'\b(obras?|modo palco|grupos?)\b', caseSensitive: false),
    'es': RegExp(r'\b(obras?|modo escenario|grupos?)\b', caseSensitive: false),
    'es_ES': RegExp(
      r'\b(obras?|modo escenario|grupos?)\b',
      caseSensitive: false,
    ),
    'en': RegExp(r'\b(works?|stage mode|groups?)\b'),
  };
  // Em inglês “work” também é verbo (“that didn't work”): estas chaves o usam assim.
  const verbo = <String>{
    'settingsTurnHelp',
    'comumNaoDeuCerto',
    'bandaCofreIndisponivel',
  };

  for (final MapEntry(key: lingua, value: proibida) in proibidas.entries) {
    test('os textos em $lingua dizem “música”, “palco” e “banda”', () {
      final arb =
          jsonDecode(
                File(
                  '../../packages/core_l10n/lib/l10n/app_$lingua.arb',
                ).readAsStringSync(),
              )
              as Map<String, dynamic>;
      final erradas = <String>[
        for (final MapEntry(:key, :value) in arb.entries)
          if (!key.startsWith('@') &&
              !_direitoAutoral.contains(key) &&
              !(lingua == 'en' && verbo.contains(key)) &&
              // O nome do parâmetro ({obras}) não aparece na tela.
              proibida.hasMatch(
                (value as String).replaceAll(RegExp(r'\{\w+\}'), ''),
              ))
            '$key: $value',
      ];
      expect(erradas, isEmpty);
    });
  }

  // F3.5 (BAL-3): os papéis da banda pelo que fazem. “Líder” é a função da pessoa
  // na lista de Pessoas; “voz líder” e “split maestro” são da mesa de som.
  // “Conductor”, em inglês, é também quem rege: uma das funções prontas.
  const funcaoDaPessoa = <String>{'comunidadeLider', 'funcoesQueTocam'};
  const mesaDeSom = <String>{
    'familyWorkstationDetail',
    'shortcutWorkstationSplit',
    'wsSplit',
    'fohSoloVox',
  };
  final papeis = <String, RegExp>{
    'pt': RegExp('âncora|sucessor|condutor|líder', caseSensitive: false),
    'pt_PT': RegExp('âncora|sucessor|condutor|líder', caseSensitive: false),
    'es': RegExp(r'\bancla|sucesor|conductor|líder', caseSensitive: false),
    'es_ES': RegExp(r'\bancla|sucesor|conductor|líder', caseSensitive: false),
    'en': RegExp(r'\banchor|successor|conductor|leader', caseSensitive: false),
  };
  for (final MapEntry(key: lingua, value: proibida) in papeis.entries) {
    test('os textos em $lingua dizem o papel pelo que ele faz', () {
      final arb =
          jsonDecode(
                File(
                  '../../packages/core_l10n/lib/l10n/app_$lingua.arb',
                ).readAsStringSync(),
              )
              as Map<String, dynamic>;
      expect(<String>[
        for (final MapEntry(:key, :value) in arb.entries)
          if (!key.startsWith('@') &&
              !funcaoDaPessoa.contains(key) &&
              !mesaDeSom.contains(key) &&
              proibida.hasMatch(
                (value as String).replaceAll(RegExp(r'\{\w+\}'), ''),
              ))
            '$key: $value',
      ], isEmpty);
    });
  }
}
