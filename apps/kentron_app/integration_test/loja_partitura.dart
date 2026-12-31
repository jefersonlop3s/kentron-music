//! A partitura inventada que as capturas das lojas mostram.
library;

/// Partitura inventada para a captura: oito compassos em Sol, voz e baixo.
String partituraDeAmostra({
  String titulo = 'Rua da Estação',
  String voz = 'Voz',
  String baixo = 'Baixo',
}) {
  String nota(String p, int oitava, int dur, String tipo) =>
      // A armadura é de Sol: o Fá é sempre sustenido.
      '<note><pitch><step>$p</step>${p == 'F' ? '<alter>1</alter>' : ''}'
      '<octave>$oitava</octave></pitch>'
      '<duration>$dur</duration><type>$tipo</type></note>';
  String acorde(String raiz, {bool menor = false}) =>
      '<harmony><root><root-step>$raiz</root-step></root>'
      '<kind>${menor ? 'minor' : 'major'}</kind></harmony>';
  const harmonia = <(String, bool)>[
    ('G', false),
    ('D', false),
    ('E', true),
    ('C', false),
    ('G', false),
    ('D', false),
    ('C', false),
    ('G', false),
  ];
  const melodia = <List<String>>[
    ['B', 'D', 'G', 'D'],
    ['A', 'F', 'A', 'D'],
    ['G', 'B', 'E', 'B'],
    ['E', 'G', 'C', 'G'],
    ['D', 'G', 'B', 'G'],
    ['F', 'A', 'D', 'A'],
    ['E', 'C', 'E', 'G'],
    ['G', 'D', 'B', 'G'],
  ];
  String parte(String id, bool cantada) {
    final b = StringBuffer('<part id="$id">');
    for (var c = 0; c < harmonia.length; c++) {
      b.write('<measure number="${c + 1}">');
      if (c == 0) {
        b.write(
          '<attributes><divisions>1</divisions><key><fifths>1</fifths></key>'
          '<time><beats>4</beats><beat-type>4</beat-type></time>'
          '<clef><sign>${cantada ? 'G' : 'F'}</sign><line>${cantada ? 2 : 4}</line>'
          '</clef></attributes>',
        );
      }
      if (cantada) {
        b.write(acorde(harmonia[c].$1, menor: harmonia[c].$2));
        for (final p in melodia[c]) {
          b.write(nota(p, p == 'C' || p == 'D' ? 5 : 4, 1, 'quarter'));
        }
      } else {
        b.write(nota(harmonia[c].$1, 2, 2, 'half'));
        b.write(nota(harmonia[c].$1, 2, 2, 'half'));
      }
      b.write('</measure>');
    }
    b.write('</part>');
    return b.toString();
  }

  return '<?xml version="1.0" encoding="UTF-8"?><score-partwise version="4.0">'
      '<work><work-title>$titulo</work-title></work><part-list>'
      '<score-part id="P1"><part-name>$voz</part-name></score-part>'
      '<score-part id="P2"><part-name>$baixo</part-name></score-part>'
      '</part-list>${parte('P1', true)}${parte('P2', false)}</score-partwise>';
}
