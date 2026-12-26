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
