/// A regra do **círculo de quintas** usada na transposição coletiva do evento
/// (E-006 F1.2): os doze tons na ordem do círculo, com a mesma grafia de
/// `key_choices` (bemóis nas teclas pretas).
///
/// A prévia desenha o círculo; aqui fica a regra que o dado precisa: um tom
/// fora do círculo (ou fora dos tons aceitos pela tela) **não** é transposto, e
/// a grafia enarmônica é escolhida entre os tons aceitos (`C#` vira `Db`, ou o
/// contrário, quando o conjunto oferece só uma das duas).
library;

import 'package:kentron_app/src/stage/estudo_guiado.dart' show transporAcorde;

/// Os doze tons do círculo, começando em Dó e subindo por quintas.
const List<String> circuloDeQuintas = <String>[
  'C',
  'G',
  'D',
  'A',
  'E',
  'B',
  'Gb',
  'Db',
  'Ab',
  'Eb',
  'Bb',
  'F',
];

final RegExp _tomSimples = RegExp(r'^([A-G])([#b]?)$');

const Map<String, int> _classeDasBases = <String, int>{
  'C': 0,
  'D': 2,
  'E': 4,
  'F': 5,
  'G': 7,
  'A': 9,
  'B': 11,
};

/// A classe de altura (0–11) de um tom simples (`C`, `F#`, `Bb`), ou `null`
/// quando o texto não é um tom simples.
int? classeDoTom(String tom) {
  final achado = _tomSimples.firstMatch(tom.trim());
  if (achado == null) return null;
  final base = _classeDasBases[achado.group(1)!]!;
  final acidente = achado.group(2) ?? '';
  final desvio = acidente == '#' ? 1 : (acidente == 'b' ? -1 : 0);
  return (base + desvio) % 12;
}

/// `true` quando [tom] é um dos doze tons do círculo (ou de [aceitos], quando
/// a tela restringe o conjunto).
bool tomNoCirculo(String tom, {List<String> aceitos = circuloDeQuintas}) {
  final limpo = tom.trim();
  if (classeDoTom(limpo) == null) return false;
  return aceitos.isEmpty || aceitos.contains(limpo);
}

/// Transpõe [tom] em [semitons] dentro do círculo de quintas.
///
/// Devolve o tom transposto na grafia de [aceitos] (enarmonia resolvida pela
/// classe de altura); devolve `null` quando [tom] não é um tom simples ou
/// quando o resultado não cabe no círculo aceito — quem chama mantém o tom
/// original em vez de inventar um tom fora da regra.
String? transporTomNoCirculo(
  String tom,
  int semitons, {
  List<String> aceitos = circuloDeQuintas,
}) {
  final limpo = tom.trim();
  if (classeDoTom(limpo) == null) return null;
  final destino = transporAcorde(limpo, semitons);
  if (classeDoTom(destino) == null) return null;
  if (aceitos.isEmpty) {
    return circuloDeQuintas.contains(destino) ? destino : null;
  }
  if (aceitos.contains(destino)) return destino;
  final classe = classeDoTom(destino);
  for (final candidato in aceitos) {
    if (classeDoTom(candidato) == classe) return candidato;
  }
  return null;
}
