import 'package:core_l10n/core_l10n.dart';
import 'package:flutter/widgets.dart';
import 'package:kentron_app/src/stage/ordem_da_agenda.dart';

/// A data gravada num evento ([iso], `AAAA-MM-DD`) como a pessoa fala:
/// “Domingo, 27 de dezembro”. `null` sem data.
///
/// Um texto que não é data aparece como está: escondê-lo diria que o evento não
/// tem data.
String? dataDoEventoPorExtenso(
  BuildContext context,
  String? iso, {
  DateTime? hoje,
  bool curta = false,
}) {
  final texto = (iso ?? '').trim();
  if (texto.isEmpty) return null;
  final dia = diaDoTexto(texto);
  if (dia == null) return texto;
  return diaPorExtenso(context, dia, hoje: hoje, curta: curta);
}

/// [dia] por extenso, no idioma da tela.
String diaPorExtenso(
  BuildContext context,
  DateTime dia, {
  DateTime? hoje,
  bool curta = false,
}) => dataPorExtenso(
  dia,
  Localizations.localeOf(context).toString(),
  hoje: hoje ?? DateTime.now(),
  curta: curta,
);

/// “Hoje”, “Amanhã” ou “Depois de amanhã”; `null` para os outros dias.
String? diaPerto(CoreL10n l10n, DateTime dia, DateTime agora) =>
    switch (DateTime.utc(dia.year, dia.month, dia.day)
        .difference(DateTime.utc(agora.year, agora.month, agora.day))
        .inDays) {
      0 => l10n.diaHoje,
      1 => l10n.diaAmanha,
      2 => l10n.diaDepoisDeAmanha,
      _ => null,
    };

/// O tipo gravado (`culto`, `ensaio`, `evento`) com o nome da tela. Tipo que o
/// app não conhece aparece como veio.
String? nomeDoTipoDeEvento(CoreL10n l10n, String? tipo) {
  final texto = (tipo ?? '').trim();
  return switch (texto.toLowerCase()) {
    '' => null,
    'culto' => l10n.agendaTypeService,
    'ensaio' => l10n.agendaTypeRehearsal,
    'evento' => l10n.agendaTypeEvent,
    _ => texto,
  };
}
