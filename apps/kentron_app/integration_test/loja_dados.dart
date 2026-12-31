//! Os dados de demonstração em inglês e espanhol: o mesmo acervo inventado das
//! medições de UX, com títulos, letra, eventos e nomes reescritos. Só as capturas
//! das lojas usam.
library;

import 'package:kentron_app/src/rust/bridge.dart';

import '../medicoes/ux/exemplos.dart';

/// O que muda de um idioma para outro nas capturas.
class TextosDaLoja {
  const TextosDaLoja({
    required this.tituloRua,
    required this.nomes,
    required this.fins,
    required this.artistas,
    required this.letraDaRua,
    required this.verso,
    required this.linhas,
    required this.casamento,
    required this.culto,
    required this.ensaio,
    required this.vigilia,
    required this.notaTransicao,
    required this.pessoas,
    required this.coral,
    required this.aparelhos,
    required this.voz,
    required this.baixo,
  });

  final String tituloRua;
  final List<String> nomes;
  final List<String> fins;
  final List<String> artistas;
  final String letraDaRua;
  final String verso;
  final (String, String) linhas;
  final String casamento;
  final String culto;
  final String ensaio;
  final String vigilia;
  final String notaTransicao;

  /// Nome e funções de cada um dos cinco.
  final List<(String, List<String>)> pessoas;
  final String coral;
  final List<String> aparelhos;
  final String voz;
  final String baixo;
}

const Map<String, TextosDaLoja> textosDaLoja = <String, TextosDaLoja>{
  'en': TextosDaLoja(
    tituloRua: 'Station Street',
    nomes: <String>[
      'Morning', 'Station', 'Porch', 'Tide', 'Road', 'Window', 'Garden', //
      'Lantern', 'City', 'Rain', 'Wind', 'Harbor', 'Night', 'Bridge', 'Meadow',
      'Path', 'Sky', 'River', 'Campfire', 'Moon', 'Hill', 'House', 'Square',
      'Trail',
    ],
    fins: <String>[
      'on Thursday', 'Street', 'of Clay', 'in December', 'Without End', //
      'of the South', 'of Glass', 'Far Away', 'on Sunday', 'in the Middle',
      'Returning', 'Ahead', 'of Paper', 'at a Distance', 'of Salt',
      'in October',
    ],
    artistas: <String>[
      'Backyard Band', 'Tide Trio', 'Ann Lume', 'Aurora Collective', //
      'The Neighbors', 'Porch Duo', 'Nate Prado', 'Bea Farrow',
      'Saturday Circle', 'Pier Quartet',
    ],
    letraDaRua: '''
{title: Station Street}
{artist: Backyard Band}
{key: G}
{time: 4/4}
{tempo: 96}

[Verse 1]
[G]I left the window open [D/F#]to hear the train go by
[Em]Every car takes something [C]I could never say goodbye
[G]Down along the sidewalk [D/F#]the rain has slowed my pace
[Em]Those who wait at stations [C]know this conver[D]sation

[Chorus]
[C]Stay a little [D]longer, the night be[G]longs to us [Em]
[C]Let the clock keep [D]getting it [G]wrong
[C]Stay a little [D]longer, the street is [Em]long
And I [Am7]saved for you the best part of the [D4]way [D]

[Verse 2]
[G]The coffee on the table [D/F#]and the paper from before
[Em]I counted all the windows [C]on the hill across the shore
[G]If longing has a timetable [D/F#]it always comes on time
[Em]Sit down here beside me [C]tell me how your [D]picture shines

[Bridge]
[Am7]And if tomorrow there's no [Bm7]train
[C]We can walk, it's all the [D]same
[Am7]What is ours has no hour to ar[D4]rive [D]

[Outro]
[C]Stay a little [D]longer, the night be[G]longs to us
''',
    verso: 'Verse 1',
    linhas: ('A sample line for this chart', 'Another line in the same key'),
    casamento: "Anna and Ben's wedding",
    culto: 'Sunday morning service',
    ensaio: 'Full rehearsal',
    vigilia: "New Year's Eve vigil",
    notaTransicao: 'hold the last chord',
    pessoas: <(String, List<String>)>[
      ('Anna', <String>['vocals']),
      ('Ben', <String>['guitar', 'vocals']),
      ('Carla', <String>['keys']),
      ('David', <String>['bass']),
      ('Ed', <String>['drums']),
    ],
    coral: 'Square Choir',
    aparelhos: <String>[
      "Anna's tablet",
      "Ben's phone",
      "Carla's phone",
      "David's phone",
    ],
    voz: 'Vocals',
    baixo: 'Bass',
  ),
  'es': TextosDaLoja(
    tituloRua: 'Calle de la Estación',
    nomes: <String>[
      'Mañana', 'Calle', 'Balcón', 'Marea', 'Camino', 'Ventana', 'Patio', //
      'Faro', 'Ciudad', 'Lluvia', 'Viento', 'Puerto', 'Noche', 'Puente',
      'Jardín', 'Sendero', 'Cielo', 'Río', 'Fogata', 'Luna', 'Sierra', 'Casa',
      'Plaza', 'Senda',
    ],
    fins: <String>[
      'de Jueves', 'de la Estación', 'de Tierra', 'de Diciembre', 'sin Fin', //
      'del Sur', 'de Cristal', 'Lejana', 'de Domingo', 'del Medio',
      'de Regreso', 'Adelante', 'de Papel', 'a lo Lejos', 'de Sal',
      'de Octubre',
    ],
    artistas: <String>[
      'Banda del Patio', 'Trío Marea', 'Ana Lume', 'Colectivo Aurora', //
      'Los Vecinos', 'Dúo Balcón', 'Nelio Prado', 'Bea Farías',
      'Rueda de Sábado', 'Cuarteto Muelle',
    ],
    letraDaRua: '''
{title: Calle de la Estación}
{artist: Banda del Patio}
{key: G}
{time: 4/4}
{tempo: 96}

[Estrofa 1]
[G]Dejé la ventana abierta [D/F#]para oír el tren pasar
[Em]Cada vagón se lleva [C]lo que no supe contar
[G]Por la acera la llovizna [D/F#]fue calmando mi andar
[Em]Quien espera en la estación [C]ya conoce este can[D]tar

[Estribillo]
[C]Quédate un [D]poco, la noche es [G]nuestra [Em]
[C]Deja que el re[D]loj se equi[G]voque
[C]Quédate un [D]poco, la calle es [Em]larga
Y yo guar[Am7]dé para ti lo mejor del ca[D4]mino [D]

[Estrofa 2]
[G]El café quedó en la mesa [D/F#]y el diario de anteayer
[Em]He contado cada luz [C]que en el cerro vi encender
[G]Si la nostalgia tiene hora [D/F#]siempre llega sin tardar
[Em]Siéntate aquí a mi lado [C]y me vuelves a mi[D]rar

[Puente]
[Am7]Y si mañana no hay [Bm7]tren
[C]Vamos a pie, está [D]bien
[Am7]Lo que es nuestro no tiene hora de lle[D4]gar [D]

[Final]
[C]Quédate un [D]poco, la noche es [G]nuestra
''',
    verso: 'Estrofa 1',
    linhas: (
      'Una línea de ejemplo para el cifrado',
      'Otra línea en el mismo tono',
    ),
    casamento: 'Boda de Ana y Bruno',
    culto: 'Culto de la mañana',
    ensaio: 'Ensayo general',
    vigilia: 'Vigilia de Año Nuevo',
    notaTransicao: 'mantén el último acorde',
    pessoas: <(String, List<String>)>[
      ('Ana', <String>['voz']),
      ('Bruno', <String>['guitarra', 'voz']),
      ('Carla', <String>['teclado']),
      ('David', <String>['bajo']),
      ('Edu', <String>['batería']),
    ],
    coral: 'Coro de la Plaza',
    aparelhos: <String>[
      'Tableta de Ana',
      'Móvil de Bruno',
      'Móvil de Carla',
      'Móvil de David',
    ],
    voz: 'Voz',
    baixo: 'Bajo',
  ),
};

const _tons = <String>['G', 'C', 'D', 'E', 'A', 'F', 'Am', 'Em', 'Bb', 'Dm'];

String _id(int n) => 'obra-${n.toString().padLeft(3, '0')}';

/// Reescreve, no idioma de [t], o que [semear] gravou em português: as músicas e
/// os eventos, com os mesmos identificadores.
Future<void> traduzir(String acervo, TextosDaLoja t) async {
  final ids = <String>[for (var n = 0; n < 313; n++) _id(n)];
  for (var n = 0; n < ids.length; n++) {
    final titulo =
        '${t.nomes[n % t.nomes.length]} ${t.fins[n ~/ t.nomes.length]}';
    final tom = _tons[(n * 3) % _tons.length];
    final compasso = n % 11 == 5 ? '6/8' : (n % 7 == 3 ? '3/4' : '4/4');
    await salvarNaBiblioteca(
      baseDir: acervo,
      id: ids[n],
      chordpro: ids[n] == rua
          ? t.letraDaRua
          : '{title: $titulo}\n'
                '{artist: ${t.artistas[(n * 7) % t.artistas.length]}}\n'
                '{key: $tom}\n{time: $compasso}\n'
                '{tempo: ${64 + (n * 5) % 80}}\n\n'
                '[${t.verso}]\n[$tom]${t.linhas.$1}\n'
                '[$tom]${t.linhas.$2}\n',
    );
  }
  final participantes = <ParticipanteAgenda>[
    for (final (nome, papeis) in t.pessoas)
      ParticipanteAgenda(nome: nome, papeis: papeis),
  ];
  for (final (slug, nome, dias, tipo, hora, musicas)
      in <(String, String, int, String, String, int)>[
        ('casamento', t.casamento, 58, 'outro', '17:00', 9),
        for (final d in <int>[-25, -18, -11, -4, 3])
          ('culto-da-manh', t.culto, d, 'culto', '10:00', 6),
        ('ensaio-geral', t.ensaio, 2, 'ensaio', '19:30', 5),
        ('vigilia', t.vigilia, 7, 'culto', '22:00', 8),
      ]) {
    await salvarEventoAgenda(
      baseDir: acervo,
      id: '$slug-${emDias(dias)}',
      nome: nome,
      data: emDias(dias),
      tipo: tipo,
      horaInicio: hora,
      execucoes: <EntradaAgenda>[
        EntradaAgenda(
          songId: rua,
          tom: 'A',
          capo: 2,
          bpm: 92,
          compasso: '4/4',
          notaTransicao: t.notaTransicao,
          atribuicoes: const <AtribuicaoAgenda>[],
        ),
        for (var i = 1; i < musicas; i++)
          EntradaAgenda(
            songId: ids[i * 17],
            tom: _tons[i % _tons.length],
            bpm: 70 + i * 6,
            atribuicoes: const <AtribuicaoAgenda>[],
          ),
      ],
      participantes: participantes,
    );
  }
}
