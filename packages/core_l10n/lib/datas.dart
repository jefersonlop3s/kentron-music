import 'package:intl/intl.dart';

/// A data como a pessoa fala, no idioma dela: “Domingo, 27 de dezembro”
/// (E-016 F2.7). É a única função de data do app: nenhuma tela mostra 2026-12-27.
///
/// O ano aparece só quando não é o de [hoje]. [curta] é para etiqueta e botão:
/// “Dom., 27 de dez.”.
///
/// [locale] é o do `Localizations`; os nomes dos dias e dos meses são carregados
/// por ele, junto com os textos do app.
String dataPorExtenso(
  DateTime dia,
  String locale, {
  required DateTime hoje,
  bool curta = false,
}) {
  final outroAno = dia.year != hoje.year;
  final formato = curta
      ? (outroAno ? DateFormat.yMMMEd(locale) : DateFormat.MMMEd(locale))
      : (outroAno ? DateFormat.yMMMMEEEEd(locale) : DateFormat.MMMMEEEEd(locale));
  final texto = formato.format(dia);
  return texto.isEmpty
      ? texto
      : '${texto[0].toUpperCase()}${texto.substring(1)}';
}

/// Dia e mês em números, na ordem do idioma: `27/12` ou `12/27`.
String diaEMes(DateTime dia, String locale) => DateFormat.Md(locale).format(dia);

/// O dia da semana abreviado, sem ponto: `dom`, `Sun`.
String diaDaSemana(DateTime dia, String locale) =>
    DateFormat.E(locale).format(dia).replaceAll('.', '');

/// Um número com uma casa, na escrita do idioma: `1,4` ou `1.4`.
String comUmaCasa(double valor, String locale) =>
    NumberFormat('0.0', locale).format(valor);

/// O dia de algo que já passou, como a pessoa fala: “Hoje”, “Ontem”, “Domingo”
/// na última semana, “12 de dezembro” antes disso. O ano só aparece quando não é
/// o de [agora]. [hoje] e [ontem] vêm dos textos do app.
String diaQuePassou(
  DateTime quando,
  String locale, {
  required DateTime agora,
  required String hoje,
  required String ontem,
}) {
  final dias = DateTime.utc(agora.year, agora.month, agora.day)
      .difference(DateTime.utc(quando.year, quando.month, quando.day))
      .inDays;
  if (dias == 0) return hoje;
  if (dias == 1) return ontem;
  if (dias > 1 && dias < 7) {
    final dia = DateFormat.EEEE(locale).format(quando);
    return '${dia[0].toUpperCase()}${dia.substring(1)}';
  }
  return quando.year == agora.year
      ? DateFormat.MMMMd(locale).format(quando)
      : DateFormat.yMMMMd(locale).format(quando);
}
