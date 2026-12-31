//! Recursos gráficos da ficha da Google Play e ícones de marca.
//!
//! Roda **só** quando pedido, porque gera binários versionados:
//!
//!   flutter test test/loja_google_play_test.dart \
//!     --dart-define=CAPTURAS_LOJA=true
//!
//! Saída:
//! - `assets/brand/`: fontes da marca (ícone mestre, arredondado, frente
//!   adaptativa e monocromático), todas desenhadas pelo mesmo `Icons.graphic_eq`
//!   e tokens do `KentronLogo` (`kentron_widgets.dart` / `kentron_theme.dart`);
//! - `../../store/google-play/`: ícone 512×512 da loja, gráfico de recursos
//!   1024×500 e capturas de telefone 1080×1920 (9:16).
//!
//! Nenhum áudio toca: as telas usam os mesmos dados de exemplo e dublês dos
//! testes de widget. As capturas são da interface real do app, sem a faixa
//! DEBUG (o harness monta o `MaterialApp` com `debugShowCheckedModeBanner: false`).
import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:core_l10n/core_l10n.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:kentron_app/src/rust/banda.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/agenda_page.dart';
import 'package:kentron_app/src/stage/ajustes_page.dart';
import 'package:kentron_app/src/stage/banda_no_app.dart';
import 'package:kentron_app/src/stage/banda_page.dart';
import 'package:kentron_app/src/stage/chord_dictionary_page.dart';
import 'package:kentron_app/src/stage/home_page.dart';
import 'package:kentron_app/src/stage/idioma.dart';
import 'package:kentron_app/src/stage/onboarding_page.dart';
import 'package:kentron_app/src/stage/partitura_page.dart';
import 'package:kentron_app/src/stage/clique_player.dart';
import 'package:kentron_app/src/stage/library_page.dart';
import 'package:kentron_app/src/stage/player_engine.dart';
import 'package:kentron_app/src/stage/sistemas_de_notacao.dart';
import 'package:kentron_app/src/stage/song_reader_page.dart';
import 'package:kentron_app/src/stage/study_page.dart';
import 'package:material_ui/material_ui.dart';

import 'suporte/banda_falsa.dart';
import 'suporte/ponte_real.dart';

const bool _rodar = bool.fromEnvironment('CAPTURAS_LOJA');
const String _dirMarca = 'assets/brand';
const String _dirLoja = '../../store/google-play';
const String _dirTelas = '$_dirLoja/screenshots';
const String _dirTelasPc = '$_dirLoja/screenshots-pc';

const Size _telaLogica = Size(360, 640);
const double _escalaDaTela = 3; // 1080×1920
const Size _telaPcLogica = Size(1280, 720);
const double _escalaPc = 1.5; // 1920×1080

Future<void> _fontes() async {
  final sans = FontLoader('IBMPlexSans')
    ..addFont(rootBundle.load('assets/fonts/IBMPlexSans-Regular.ttf'))
    ..addFont(rootBundle.load('assets/fonts/IBMPlexSans-Medium.ttf'))
    ..addFont(rootBundle.load('assets/fonts/IBMPlexSans-SemiBold.ttf'))
    ..addFont(rootBundle.load('assets/fonts/IBMPlexSans-Bold.ttf'));
  await sans.load();
  final serifa = FontLoader('IBMPlexSerif')
    ..addFont(rootBundle.load('assets/fonts/IBMPlexSerif-SemiBold.ttf'))
    ..addFont(rootBundle.load('assets/fonts/IBMPlexSerif-Bold.ttf'));
  await serifa.load();
  final mono = FontLoader('JetBrainsMono')
    ..addFont(rootBundle.load('assets/fonts/JetBrainsMono-Regular.ttf'))
    ..addFont(rootBundle.load('assets/fonts/JetBrainsMono-Medium.ttf'))
    ..addFont(rootBundle.load('assets/fonts/JetBrainsMono-SemiBold.ttf'))
    ..addFont(rootBundle.load('assets/fonts/JetBrainsMono-Bold.ttf'));
  await mono.load();
  final icones = FontLoader('MaterialIcons')
    ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
  await icones.load();
  // Os seletores sem família explícita caem no Ahem do harness de teste.
  // Registrá-lo com a fonte do app mantém a captura fiel à tela real.
  for (final familia in <String>['Roboto', 'Ahem']) {
    final fallback = FontLoader(familia)
      ..addFont(rootBundle.load('assets/fonts/IBMPlexSans-Regular.ttf'))
      ..addFont(rootBundle.load('assets/fonts/IBMPlexSans-Medium.ttf'))
      ..addFont(rootBundle.load('assets/fonts/IBMPlexSans-SemiBold.ttf'))
      ..addFont(rootBundle.load('assets/fonts/IBMPlexSans-Bold.ttf'));
    await fallback.load();
  }
}

Widget _montar(Widget tela) => MaterialApp(
  debugShowCheckedModeBanner: false,
  theme: KentronTheme.dark(),
  locale: const Locale('pt'),
  localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
    CoreL10n.delegate,
    ...GlobalMaterialLocalizations.delegates,
  ],
  supportedLocales: CoreL10n.supportedLocales,
  home: tela,
);

Future<void> _salvarImagem(
  WidgetTester tester,
  GlobalKey chave,
  String caminho, {
  double pixelRatio = 1,
}) async {
  await tester.pump();
  final boundary =
      chave.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  late Uint8List bytes;
  await tester.runAsync(() async {
    final imagem = await boundary.toImage(pixelRatio: pixelRatio);
    final dados = await imagem.toByteData(format: ui.ImageByteFormat.png);
    bytes = dados!.buffer.asUint8List();
    imagem.dispose();
  });
  final arquivo = File(caminho);
  arquivo.parent.createSync(recursive: true);
  arquivo.writeAsBytesSync(bytes);
  debugPrint('LOJA $caminho (${bytes.length} bytes)');
}

void _tamanhoDaTela(WidgetTester tester, Size logico, double escala) {
  tester.view.physicalSize = logico * escala;
  tester.view.devicePixelRatio = escala;
  addTearDown(tester.view.reset);
}

Future<void> _capturarTela(
  WidgetTester tester,
  Widget tela,
  String caminho, {
  required Size logica,
  required double escala,
}) async {
  _tamanhoDaTela(tester, logica, escala);
  final chave = GlobalKey();
  await tester.pumpWidget(RepaintBoundary(key: chave, child: _montar(tela)));
  await tester.pumpAndSettle();
  await _salvarImagem(tester, chave, caminho, pixelRatio: escala);
}

/// A marca do app: caixa esmeralda com o glifo de onda (`KentronLogo`).
Widget _marca({
  required double lado,
  required double raio,
  required double icone,
  bool arredondada = true,
  bool transparencia = false,
  Color corDoGlifo = KentronColors.primary,
}) {
  final caixa = arredondada
      ? Container(
          width: lado,
          height: lado,
          decoration: BoxDecoration(
            color: transparencia
                ? Colors.transparent
                : KentronColors.primaryContainer,
            borderRadius: BorderRadius.circular(raio),
          ),
          alignment: Alignment.center,
          child: Icon(Icons.graphic_eq, size: icone, color: corDoGlifo),
        )
      : SizedBox(
          width: lado,
          height: lado,
          child: ColoredBox(
            color: transparencia
                ? Colors.transparent
                : KentronColors.primaryContainer,
            child: Center(
              child: Icon(Icons.graphic_eq, size: icone, color: corDoGlifo),
            ),
          ),
        );
  return Directionality(textDirection: TextDirection.ltr, child: caixa);
}

/// Fundo do gráfico de recursos: brilho esmeralda nas bordas e barras de onda
/// discretas, para o produto não sumir no fundo escuro da Play.
class _FundoDoGrafico extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final esquerda = Paint()
      ..color = KentronColors.primary.withValues(alpha: 0.16)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 110);
    canvas.drawCircle(
      Offset(size.width * 0.04, size.height * 0.92),
      250,
      esquerda,
    );
    final direita = Paint()
      ..color = KentronColors.secondary.withValues(alpha: 0.10)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 100);
    canvas.drawCircle(
      Offset(size.width * 0.98, size.height * 0.05),
      210,
      direita,
    );

    // Barras de onda nas laterais, espelhadas; ficam longe do texto central.
    final barras = Paint()
      ..color = KentronColors.primary.withValues(alpha: 0.13)
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 10;
    const alturas = <double>[18, 42, 76, 54, 30, 64, 44, 22];
    for (var lado = 0; lado < 2; lado++) {
      final baseX = lado == 0 ? 46.0 : size.width - 46.0;
      for (var i = 0; i < alturas.length; i++) {
        final x = baseX + (lado == 0 ? 1 : -1) * (i * 17.0);
        final h = alturas[(i + lado * 3) % alturas.length];
        canvas.drawLine(
          Offset(x, size.height / 2 - h / 2),
          Offset(x, size.height / 2 + h / 2),
          barras,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

Widget _graficoDeRecursos() => Material(
  type: MaterialType.transparency,
  child: SizedBox(
    width: 1024,
    height: 500,
    child: DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[
            Color(0xFF0B2A22),
            Color(0xFF101419),
            Color(0xFF0E3A2D),
          ],
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          CustomPaint(painter: _FundoDoGrafico()),
          Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: <Widget>[
                    Container(
                      width: 92,
                      height: 92,
                      decoration: BoxDecoration(
                        color: KentronColors.primaryContainer,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      alignment: Alignment.center,
                      child: const Icon(
                        Icons.graphic_eq,
                        size: 59,
                        color: KentronColors.primary,
                      ),
                    ),
                    const SizedBox(width: 26),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(
                        'Kentron',
                        style: KentronType.displayLg.copyWith(
                          fontSize: 68,
                          height: 1,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -1.5,
                        ),
                      ),
                    ),
                    Container(
                      width: 14,
                      height: 14,
                      margin: const EdgeInsets.only(left: 10, bottom: 18),
                      decoration: const BoxDecoration(
                        color: KentronColors.secondary,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 26),
                Text(
                  'Repertório, estudo e palco para bandas e equipes de louvor',
                  style: KentronType.titleLg.copyWith(
                    fontSize: 25,
                    color: KentronColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  'CIFRAS  ·  SETLISTS  ·  ENSAIO  ·  PALCO  ·  BANDA EM REDE LOCAL',
                  style: KentronType.labelMd.copyWith(
                    color: KentronColors.primary,
                    letterSpacing: 1.6,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  ),
);

SongSummary _obra(
  String id,
  String titulo,
  String artista, {
  bool audio = false,
  List<String> acordes = const <String>[],
}) => SongSummary(
  id: id,
  title: titulo,
  titulo: titulo,
  artist: artista,
  core: 'kentron_ffi',
  // Música com acordes tem cifra; sem isto a biblioteca escreve “sem cifra” em todas.
  sections: acordes.isEmpty ? 0 : 3,
  chords: acordes,
  temGravacao: audio,
);

SongDetail _cifra() => const SongDetail(
  title: 'Manhã de Luz',
  key: 'G',
  artist: 'Comunidade Viva',
  time: '4/4',
  language: 'pt-BR',
  core: 'kentron_ffi',
  sections: <SongSection>[
    SongSection(
      name: 'Verso',
      lines: <SongLine>[
        SongLine(
          text: 'De manhã a luz me encontra',
          chords: <ChordMark>[
            ChordMark(position: 0, chord: 'G'),
            ChordMark(position: 8, chord: 'D/F#'),
          ],
        ),
        SongLine(
          text: 'E o coração se acalma',
          chords: <ChordMark>[
            ChordMark(position: 0, chord: 'Em'),
            ChordMark(position: 8, chord: 'C'),
          ],
        ),
        SongLine(
          text: 'Em cada passo do caminho',
          chords: <ChordMark>[
            ChordMark(position: 0, chord: 'G'),
            ChordMark(position: 11, chord: 'D'),
          ],
        ),
      ],
    ),
    SongSection(
      name: 'Refrão',
      lines: <SongLine>[
        SongLine(
          text: 'Tua bondade me acompanha',
          chords: <ChordMark>[
            ChordMark(position: 0, chord: 'C'),
            ChordMark(position: 9, chord: 'G'),
          ],
        ),
        SongLine(
          text: 'Em todo tempo, em todo lugar',
          chords: <ChordMark>[
            ChordMark(position: 0, chord: 'Em'),
            ChordMark(position: 11, chord: 'C'),
          ],
        ),
        SongLine(
          text: 'Eu canto a ti, Senhor',
          chords: <ChordMark>[
            ChordMark(position: 0, chord: 'G'),
            ChordMark(position: 10, chord: 'D'),
          ],
        ),
      ],
    ),
  ],
);

// ── Estudo: dublês mínimos (o mesmo desenho dos testes de widget) ──────────

class _MotorFalso implements PlayerEngine {
  final StreamController<Duration> _posicao =
      StreamController<Duration>.broadcast();
  final StreamController<Duration?> _duracao =
      StreamController<Duration?>.broadcast();
  final StreamController<EstadoPlayer> _estado =
      StreamController<EstadoPlayer>.broadcast();

  @override
  Future<void> abrir(String caminho) async {}

  @override
  Future<void> tocar() async => _estado.add(EstadoPlayer.tocando);

  @override
  Future<void> pausar() async => _estado.add(EstadoPlayer.pausado);

  @override
  Future<void> buscar(Duration posicao) async {}

  @override
  Future<void> definirVelocidade(double fator) async {}

  @override
  Future<void> definirVolume(double volume) async {}

  @override
  Future<void> definirLoop(Duration? inicio, Duration? fim) async {}

  @override
  Future<bool> definirPresenca({
    required bool ativa,
    required double db,
  }) async => false;

  @override
  Stream<Duration> get posicao => _posicao.stream;

  @override
  Stream<Duration?> get duracao => _duracao.stream;

  @override
  Stream<EstadoPlayer> get estado => _estado.stream;

  @override
  Future<void> liberar() async {
    await _posicao.close();
    await _duracao.close();
    await _estado.close();
  }
}

class _CliqueFalso implements CliquePlayer {
  @override
  Future<void> preparar() async {}

  @override
  void tocar() {}

  @override
  Future<void> liberar() async {}
}

TrechoAcorde _trecho(double inicio, double fim, String acorde) => TrechoAcorde(
  inicioS: inicio,
  fimS: fim,
  acorde: acorde,
  confianca: 1,
  origemTerca: 'template',
  diatonico: true,
  acordeAvancado: acorde,
  extensoes: const <ExtensaoResumo>[],
  micro: false,
);

AcordeComPosicoes _comPosicoes(
  String acorde,
  List<int> casas,
  List<String> notas,
  List<NotaDoAcorde> graus, {
  int casaMin = 1,
  int dedos = 3,
}) => AcordeComPosicoes(
  acorde: acorde,
  raiz: acorde.split('/').first,
  sufixo: '',
  notas: graus,
  posicoes: <PosicaoAcorde>[
    PosicaoAcorde(
      casas: Int32List.fromList(casas),
      notas: notas,
      casaMin: casaMin,
      dedos: dedos,
    ),
  ],
);

Future<List<AcordeComPosicoes>> _desenharFalso(
  List<String> acordes,
  List<double> aberturaHz,
) async {
  final formas = <String, AcordeComPosicoes>{
    'G': AcordeComPosicoes(
      acorde: 'G',
      raiz: 'G',
      sufixo: '',
      notas: <NotaDoAcorde>[
        const NotaDoAcorde(nota: 'G', grau: '1'),
        const NotaDoAcorde(nota: 'B', grau: '3'),
        const NotaDoAcorde(nota: 'D', grau: '5'),
      ],
      posicoes: <PosicaoAcorde>[
        PosicaoAcorde(
          casas: Int32List.fromList(<int>[3, 2, 0, 0, 0, 3]),
          notas: <String>['G2', 'B2', 'D3', 'G3', 'B3', 'G4'],
          casaMin: 1,
          dedos: 3,
        ),
      ],
    ),
    'Em': AcordeComPosicoes(
      acorde: 'Em',
      raiz: 'E',
      sufixo: 'm',
      notas: <NotaDoAcorde>[
        const NotaDoAcorde(nota: 'E', grau: '1'),
        const NotaDoAcorde(nota: 'G', grau: 'b3'),
        const NotaDoAcorde(nota: 'B', grau: '5'),
      ],
      posicoes: <PosicaoAcorde>[
        PosicaoAcorde(
          casas: Int32List.fromList(<int>[0, 2, 2, 0, 0, 0]),
          notas: <String>['E2', 'B2', 'E3', 'G3', 'B3', 'E4'],
          casaMin: 1,
          dedos: 2,
        ),
      ],
    ),
    'C': AcordeComPosicoes(
      acorde: 'C',
      raiz: 'C',
      sufixo: '',
      notas: <NotaDoAcorde>[
        const NotaDoAcorde(nota: 'C', grau: '1'),
        const NotaDoAcorde(nota: 'E', grau: '3'),
        const NotaDoAcorde(nota: 'G', grau: '5'),
      ],
      posicoes: <PosicaoAcorde>[
        PosicaoAcorde(
          casas: Int32List.fromList(<int>[-1, 3, 2, 0, 1, 0]),
          notas: <String>['', 'C3', 'E3', 'G3', 'C4', 'E4'],
          casaMin: 1,
          dedos: 3,
        ),
      ],
    ),
  };
  return <AcordeComPosicoes>[
    for (final acorde in acordes)
      formas[acorde] ??
          _comPosicoes(
            acorde,
            <int>[0, 2, 2, 1, 0, 0],
            <String>['', '', '', '', '', ''],
            const <NotaDoAcorde>[NotaDoAcorde(nota: 'E', grau: '1')],
            dedos: 2,
          ),
  ];
}

// ── Estado falso da Banda ────────────────────────────────────────────────────

BandaFalsa _bandaDaAmostra() => BandaFalsa()
  ..papel = PapelNaBanda.ancora
  ..restaurada = true
  ..nomeDaBanda = 'Louvor Comunidade'
  ..minhaChave = 'ancora'
  ..condutor = 'ancora'
  ..possoPublicar = true
  ..membros = <MembroVisto>[
    membroDe('ancora', 'Tablet do louvor', ehHost: true),
    membroDe('voz', 'Ana · voz'),
    membroDe('violao', 'Bruno · violão'),
    membroDe('teclado', 'Carla · teclado'),
  ];

List<SongSummary> _obrasDeAmostra() => <SongSummary>[
  _obra(
    '1',
    'Manhã de Luz',
    'Comunidade Viva',
    audio: true,
    acordes: const <String>['G', 'D/F#', 'Em', 'C'],
  ),
  _obra(
    '2',
    'Águas Vivas',
    'Comunidade Viva',
    audio: true,
    acordes: const <String>['C', 'G', 'Am', 'F'],
  ),
  _obra(
    '3',
    'Canção do Caminho',
    'Coral Esperança',
    acordes: const <String>['D', 'A', 'Bm', 'G'],
  ),
  _obra(
    '4',
    'Teu Nome É Santo',
    'Banda Aurora',
    audio: true,
    acordes: const <String>['E', 'B', 'C#m', 'A'],
  ),
  _obra(
    '5',
    'Coração Firmado',
    'Coral Esperança',
    acordes: const <String>['Am', 'F', 'C', 'G'],
  ),
  _obra(
    '6',
    'Novo Dia',
    'Banda Aurora',
    acordes: const <String>['G', 'C', 'D'],
  ),
];

/// Partitura inventada para a captura: oito compassos em Sol, voz e baixo.
String _partituraDeAmostra() {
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
  String parte(String id, bool voz) {
    final b = StringBuffer('<part id="$id">');
    for (var c = 0; c < harmonia.length; c++) {
      b.write('<measure number="${c + 1}">');
      if (c == 0) {
        b.write(
          '<attributes><divisions>1</divisions><key><fifths>1</fifths></key>'
          '<time><beats>4</beats><beat-type>4</beat-type></time>'
          '<clef><sign>${voz ? 'G' : 'F'}</sign><line>${voz ? 2 : 4}</line>'
          '</clef></attributes>',
        );
      }
      if (voz) {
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
      '<work><work-title>Manhã de Luz</work-title></work><part-list>'
      '<score-part id="P1"><part-name>Voz</part-name></score-part>'
      '<score-part id="P2"><part-name>Baixo</part-name></score-part>'
      '</part-list>${parte('P1', true)}${parte('P2', false)}</score-partwise>';
}

List<EventoAgenda> _eventosDeAmostra() => <EventoAgenda>[
  const EventoAgenda(
    id: 'culto-comunidade',
    nome: 'Culto da comunidade',
    data: '2026-12-27',
    tipo: 'culto',
    execucoes: <ExecucaoAgenda>[
      ExecucaoAgenda(
        songId: '1',
        titulo: 'Manhã de Luz',
        tom: 'G',
        atribuicoes: <AtribuicaoAgenda>[],
      ),
      ExecucaoAgenda(
        songId: '2',
        titulo: 'Águas Vivas',
        tom: 'C',
        atribuicoes: <AtribuicaoAgenda>[],
      ),
      ExecucaoAgenda(
        songId: '4',
        titulo: 'Teu Nome É Santo',
        tom: 'E',
        atribuicoes: <AtribuicaoAgenda>[],
      ),
    ],
    participantes: <ParticipanteAgenda>[
      ParticipanteAgenda(nome: 'Ana', papeis: <String>['voz']),
      ParticipanteAgenda(nome: 'Bruno', papeis: <String>['violão']),
      ParticipanteAgenda(nome: 'Carla', papeis: <String>['teclado']),
    ],
    core: 'kentron_ffi',
  ),
  const EventoAgenda(
    id: 'ensaio-semana',
    nome: 'Ensaio da semana',
    data: '2026-12-30',
    tipo: 'ensaio',
    execucoes: <ExecucaoAgenda>[
      ExecucaoAgenda(
        songId: '3',
        titulo: 'Canção do Caminho',
        tom: 'D',
        atribuicoes: <AtribuicaoAgenda>[],
      ),
      ExecucaoAgenda(
        songId: '5',
        titulo: 'Coração Firmado',
        tom: 'Am',
        atribuicoes: <AtribuicaoAgenda>[],
      ),
    ],
    participantes: <ParticipanteAgenda>[],
    core: 'kentron_ffi',
  ),
  const EventoAgenda(
    id: 'proximo-domingo',
    nome: 'Culto do próximo domingo',
    data: '2027-01-03',
    tipo: 'culto',
    execucoes: <ExecucaoAgenda>[
      ExecucaoAgenda(
        songId: '6',
        titulo: 'Novo Dia',
        tom: 'G',
        atribuicoes: <AtribuicaoAgenda>[],
      ),
    ],
    participantes: <ParticipanteAgenda>[],
    core: 'kentron_ffi',
  ),
];

Widget _estudoDaAmostra(Directory raiz) => StudyPage(
  raiz: raiz.path,
  titulo: 'Manhã de Luz',
  mix: '/tmp/mix.wav',
  bpm: 96,
  cifra: _cifra(),
  acordes: <TrechoAcorde>[
    _trecho(0, 4, 'G'),
    _trecho(4, 8, 'D/F#'),
    _trecho(8, 12, 'Em'),
    _trecho(12, 16, 'C'),
  ],
  cliquePlayer: _CliqueFalso(),
  criarEngine: (_) => _MotorFalso(),
  desenhar: _desenharFalso,
);

Widget _leitorDaAmostra() => SongReaderPage(
  input: 'ignorado',
  ler: (String _) async => _cifra(),
  transpor: (String _, String _) async => _cifra(),
  tons: () async => const <String>['G', 'A', 'F'],
  carregarSistemaDeNotacao: () async => SistemaDeNotacao.common,
);

Widget _bandaDaTelaDeAmostra() => BandaPage(
  banda: _bandaDaAmostra(),
  lerQr: (_) async => null,
  cameraDisponivel: false,
  nomeDoAparelhoPadrao: 'Tablet do louvor',
);

/// O dia das capturas: os eventos de amostra são os próximos.
DateTime _diaDaAmostra() => DateTime(2026, 12, 26, 9);

Widget _agendaDaAmostra() => AgendaPage(
  carregarAgenda: (_) async => _eventosDeAmostra(),
  diretorioBase: '/tmp',
  relogio: _diaDaAmostra,
);

Widget _bibliotecaDaAmostra() => LibraryPage(
  listar: ({required String baseDir}) async => _obrasDeAmostra(),
  // Na tela larga a música aparece ao lado da lista.
  carregarCifra: ({required String baseDir, required String id}) async => '',
  lerCifra: (String _) async => _cifra(),
  temPartitura: (String _) => false,
);

Widget _inicioDaAmostra() => HomePage(
  diretorioBase: '/tmp',
  carregarBiblioteca: ({required String baseDir}) async => _obrasDeAmostra(),
  carregarAgenda: ({required String baseDir}) async => _eventosDeAmostra(),
  relogio: _diaDaAmostra,
);

void main() {
  if (!_rodar) {
    test(
      'recursos gráficos da loja (desligado)',
      () {},
      skip: 'rode com --dart-define=CAPTURAS_LOJA=true para gerar os arquivos',
    );
    return;
  }
  setUpAll(_fontes);

  group('ícones de marca', () {
    testWidgets('ícone mestre 1024, arredondado, adaptativo e monocromático', (
      tester,
    ) async {
      _tamanhoDaTela(tester, const Size(1024, 1024), 1);
      final chave = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: chave,
          child: _marca(
            lado: 1024,
            raio: 0,
            icone: 1024 * 18 / 28,
            arredondada: false,
          ),
        ),
      );
      await _salvarImagem(tester, chave, '$_dirMarca/icone-mestre-1024.png');

      _tamanhoDaTela(tester, const Size(1024, 1024), 1);
      final chaveArredondada = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: chaveArredondada,
          child: _marca(lado: 1024, raio: 1024 * 6 / 28, icone: 1024 * 18 / 28),
        ),
      );
      await _salvarImagem(
        tester,
        chaveArredondada,
        '$_dirMarca/icone-arredondado-1024.png',
      );

      _tamanhoDaTela(tester, const Size(432, 432), 1);
      final chaveFrente = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: chaveFrente,
          child: _marca(
            lado: 432,
            raio: 0,
            icone: 432 * 70 / 108,
            arredondada: false,
            transparencia: true,
          ),
        ),
      );
      await _salvarImagem(
        tester,
        chaveFrente,
        '$_dirMarca/icone-adaptativo-frente-432.png',
      );

      _tamanhoDaTela(tester, const Size(432, 432), 1);
      final chaveMono = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: chaveMono,
          child: _marca(
            lado: 432,
            raio: 0,
            icone: 432 * 70 / 108,
            arredondada: false,
            transparencia: true,
            corDoGlifo: Colors.white,
          ),
        ),
      );
      await _salvarImagem(
        tester,
        chaveMono,
        '$_dirMarca/icone-monocromatico-432.png',
      );
    });

    testWidgets('ícone da ficha da Google Play 512×512', (tester) async {
      _tamanhoDaTela(tester, const Size(512, 512), 1);
      final chave = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: chave,
          child: _marca(
            lado: 512,
            raio: 0,
            icone: 512 * 18 / 28,
            arredondada: false,
          ),
        ),
      );
      await _salvarImagem(tester, chave, '$_dirLoja/icone-512.png');
      expect(
        File('$_dirLoja/icone-512.png').lengthSync(),
        lessThan(1024 * 1024),
      );
    });
  });

  testWidgets('gráfico de recursos 1024×500', (tester) async {
    _tamanhoDaTela(tester, const Size(1024, 500), 1);
    final chave = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(key: chave, child: _montar(_graficoDeRecursos())),
    );
    await tester.pumpAndSettle();
    await _salvarImagem(
      tester,
      chave,
      '$_dirLoja/grafico-de-recursos-1024x500.png',
    );
  });

  group('capturas de telefone 1080×1920', () {
    testWidgets('01 biblioteca', (tester) async {
      _tamanhoDaTela(tester, _telaLogica, _escalaDaTela);
      final obras = <SongSummary>[
        _obra(
          '1',
          'Manhã de Luz',
          'Comunidade Viva',
          audio: true,
          acordes: ['G', 'D/F#', 'Em', 'C'],
        ),
        _obra(
          '2',
          'Águas Vivas',
          'Comunidade Viva',
          audio: true,
          acordes: ['C', 'G', 'Am', 'F'],
        ),
        _obra(
          '3',
          'Canção do Caminho',
          'Coral Esperança',
          acordes: ['D', 'A', 'Bm', 'G'],
        ),
        _obra(
          '4',
          'Teu Nome É Santo',
          'Banda Aurora',
          audio: true,
          acordes: ['E', 'B', 'C#m', 'A'],
        ),
        _obra(
          '5',
          'Coração Firmado',
          'Coral Esperança',
          acordes: ['Am', 'F', 'C', 'G'],
        ),
        _obra('6', 'Novo Dia', 'Banda Aurora', acordes: ['G', 'C', 'D']),
      ];
      final chave = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: chave,
          child: _montar(
            LibraryPage(listar: ({required String baseDir}) async => obras),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await _salvarImagem(
        tester,
        chave,
        '$_dirTelas/01-biblioteca.png',
        pixelRatio: _escalaDaTela,
      );
    });

    testWidgets('02 leitor de cifra', (tester) async {
      _tamanhoDaTela(tester, _telaLogica, _escalaDaTela);
      final chave = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: chave,
          child: _montar(
            SongReaderPage(
              input: 'ignorado',
              ler: (String _) async => _cifra(),
              transpor: (String _, String _) async => _cifra(),
              tons: () async => const <String>['G', 'A', 'F'],
              carregarSistemaDeNotacao: () async => SistemaDeNotacao.common,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await _salvarImagem(
        tester,
        chave,
        '$_dirTelas/02-leitor-de-cifra.png',
        pixelRatio: _escalaDaTela,
      );
    });

    testWidgets('03 estudo', (tester) async {
      _tamanhoDaTela(tester, _telaLogica, _escalaDaTela);
      final raiz = Directory.systemTemp.createTempSync('kentron-loja-estudo-');
      addTearDown(() => raiz.deleteSync(recursive: true));
      final chave = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: chave,
          child: _montar(
            StudyPage(
              raiz: raiz.path,
              titulo: 'Manhã de Luz',
              mix: '/tmp/mix.wav',
              bpm: 96,
              cifra: _cifra(),
              acordes: <TrechoAcorde>[
                _trecho(0, 4, 'G'),
                _trecho(4, 8, 'D/F#'),
                _trecho(8, 12, 'Em'),
                _trecho(12, 16, 'C'),
              ],
              cliquePlayer: _CliqueFalso(),
              criarEngine: (_) => _MotorFalso(),
              desenhar: _desenharFalso,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await _salvarImagem(
        tester,
        chave,
        '$_dirTelas/03-estudo.png',
        pixelRatio: _escalaDaTela,
      );
    });

    testWidgets('04 agenda', (tester) async {
      _tamanhoDaTela(tester, _telaLogica, _escalaDaTela);
      final eventos = <EventoAgenda>[
        const EventoAgenda(
          id: 'culto-comunidade',
          nome: 'Culto da comunidade',
          data: '2026-12-27',
          tipo: 'culto',
          execucoes: <ExecucaoAgenda>[
            ExecucaoAgenda(
              songId: '1',
              titulo: 'Manhã de Luz',
              tom: 'G',
              atribuicoes: <AtribuicaoAgenda>[],
            ),
            ExecucaoAgenda(
              songId: '2',
              titulo: 'Águas Vivas',
              tom: 'C',
              atribuicoes: <AtribuicaoAgenda>[],
            ),
            ExecucaoAgenda(
              songId: '4',
              titulo: 'Teu Nome É Santo',
              tom: 'E',
              atribuicoes: <AtribuicaoAgenda>[],
            ),
          ],
          participantes: <ParticipanteAgenda>[
            ParticipanteAgenda(nome: 'Ana', papeis: <String>['voz']),
            ParticipanteAgenda(nome: 'Bruno', papeis: <String>['violão']),
            ParticipanteAgenda(nome: 'Carla', papeis: <String>['teclado']),
          ],
          core: 'kentron_ffi',
        ),
        const EventoAgenda(
          id: 'ensaio-semana',
          nome: 'Ensaio da semana',
          data: '2026-12-30',
          tipo: 'ensaio',
          execucoes: <ExecucaoAgenda>[
            ExecucaoAgenda(
              songId: '3',
              titulo: 'Canção do Caminho',
              tom: 'D',
              atribuicoes: <AtribuicaoAgenda>[],
            ),
            ExecucaoAgenda(
              songId: '5',
              titulo: 'Coração Firmado',
              tom: 'Am',
              atribuicoes: <AtribuicaoAgenda>[],
            ),
          ],
          participantes: <ParticipanteAgenda>[],
          core: 'kentron_ffi',
        ),
        const EventoAgenda(
          id: 'proximo-domingo',
          nome: 'Culto do próximo domingo',
          data: '2027-01-03',
          tipo: 'culto',
          execucoes: <ExecucaoAgenda>[
            ExecucaoAgenda(
              songId: '6',
              titulo: 'Novo Dia',
              tom: 'G',
              atribuicoes: <AtribuicaoAgenda>[],
            ),
          ],
          participantes: <ParticipanteAgenda>[],
          core: 'kentron_ffi',
        ),
      ];
      final chave = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: chave,
          child: _montar(
            AgendaPage(
              carregarAgenda: (_) async => eventos,
              diretorioBase: '/tmp',
              relogio: _diaDaAmostra,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await _salvarImagem(
        tester,
        chave,
        '$_dirTelas/04-agenda.png',
        pixelRatio: _escalaDaTela,
      );
    });

    testWidgets('05 banda', (tester) async {
      _tamanhoDaTela(tester, _telaLogica, _escalaDaTela);
      final chave = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: chave,
          child: _montar(
            BandaPage(
              banda: _bandaDaAmostra(),
              lerQr: (_) async => null,
              cameraDisponivel: false,
              nomeDoAparelhoPadrao: 'Tablet do louvor',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await _salvarImagem(
        tester,
        chave,
        '$_dirTelas/05-banda.png',
        pixelRatio: _escalaDaTela,
      );
    });

    testWidgets('06 dicionário de acordes', (tester) async {
      _tamanhoDaTela(tester, _telaLogica, _escalaDaTela);
      final chave = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: chave,
          child: _montar(
            const ChordDictionaryPage(
              acordes: <String>['G', 'D/F#', 'Em', 'C'],
              desenhar: _desenharFalso,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await _salvarImagem(
        tester,
        chave,
        '$_dirTelas/06-dicionario-de-acordes.png',
        pixelRatio: _escalaDaTela,
      );
    });

    testWidgets('07 onboarding', (tester) async {
      _tamanhoDaTela(tester, _telaLogica, _escalaDaTela);
      final raiz = Directory.systemTemp.createTempSync('kentron-loja-onboard-');
      addTearDown(() => raiz.deleteSync(recursive: true));
      final chave = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: chave,
          child: _montar(
            OnboardingPage(
              raiz: raiz.path,
              diretorioBase: '/tmp/kentron-onboarding-loja',
              carregarSistemaInicial: () async => SistemaDeNotacao.common,
              salvarSistemaEscolhido: (_) async {},
              salvarConcluido: () async {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await _salvarImagem(
        tester,
        chave,
        '$_dirTelas/07-onboarding.png',
        pixelRatio: _escalaDaTela,
      );
    });

    testWidgets('08 ajustes', (tester) async {
      final raiz = Directory.systemTemp.createTempSync('kentron-loja-ajustes-');
      addTearDown(() => raiz.deleteSync(recursive: true));
      final controle = ControleDeIdioma(
        const Locale('pt'),
        salvar: (_) async {},
      );
      await _capturarTela(
        tester,
        IdiomaScope(
          controle: controle,
          child: AjustesPage(raiz: raiz.path),
        ),
        '$_dirTelas/08-ajustes.png',
        logica: _telaLogica,
        escala: _escalaDaTela,
      );
    });

    testWidgets('09 início', (tester) async {
      await _capturarTela(
        tester,
        _inicioDaAmostra(),
        '$_dirTelas/09-inicio.png',
        logica: _telaLogica,
        escala: _escalaDaTela,
      );
    });

    testWidgets('10 partitura', (tester) async {
      _tamanhoDaTela(tester, _telaLogica, _escalaDaTela);
      await tester.runAsync(abrirPonteReal);
      final chave = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: chave,
          child: _montar(
            PartituraPage(
              id: 'manha-de-luz',
              titulo: 'Manhã de Luz',
              ler: (_) async => _partituraDeAmostra(),
              raizDosAjustes: Directory.systemTemp.createTempSync('loja').path,
            ),
          ),
        ),
      );
      // O núcleo desenha e o SVG carrega em tempo real, fora do relógio falso.
      for (var i = 0; i < 6; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 250)),
        );
        await tester.pump();
      }
      await _salvarImagem(
        tester,
        chave,
        '$_dirTelas/10-partitura.png',
        pixelRatio: _escalaDaTela,
      );
    });
  });

  group('capturas para PC / telas grandes 1920×1080 (16:9)', () {
    testWidgets('01 biblioteca', (tester) async {
      await _capturarTela(
        tester,
        _bibliotecaDaAmostra(),
        '$_dirTelasPc/01-biblioteca.png',
        logica: _telaPcLogica,
        escala: _escalaPc,
      );
    });

    testWidgets('02 leitor de cifra', (tester) async {
      await _capturarTela(
        tester,
        _leitorDaAmostra(),
        '$_dirTelasPc/02-leitor-de-cifra.png',
        logica: _telaPcLogica,
        escala: _escalaPc,
      );
    });

    testWidgets('03 estudo', (tester) async {
      final raiz = Directory.systemTemp.createTempSync('kentron-pc-estudo-');
      addTearDown(() => raiz.deleteSync(recursive: true));
      await _capturarTela(
        tester,
        _estudoDaAmostra(raiz),
        '$_dirTelasPc/03-estudo.png',
        logica: _telaPcLogica,
        escala: _escalaPc,
      );
    });

    testWidgets('04 agenda', (tester) async {
      await _capturarTela(
        tester,
        _agendaDaAmostra(),
        '$_dirTelasPc/04-agenda.png',
        logica: _telaPcLogica,
        escala: _escalaPc,
      );
    });

    testWidgets('05 banda', (tester) async {
      await _capturarTela(
        tester,
        _bandaDaTelaDeAmostra(),
        '$_dirTelasPc/05-banda.png',
        logica: _telaPcLogica,
        escala: _escalaPc,
      );
    });

    testWidgets('06 início', (tester) async {
      await _capturarTela(
        tester,
        _inicioDaAmostra(),
        '$_dirTelasPc/06-inicio.png',
        logica: _telaPcLogica,
        escala: _escalaPc,
      );
    });

    testWidgets('07 ajustes', (tester) async {
      final raiz = Directory.systemTemp.createTempSync('kentron-pc-ajustes-');
      addTearDown(() => raiz.deleteSync(recursive: true));
      final controle = ControleDeIdioma(
        const Locale('pt'),
        salvar: (_) async {},
      );
      await _capturarTela(
        tester,
        IdiomaScope(
          controle: controle,
          child: AjustesPage(raiz: raiz.path),
        ),
        '$_dirTelasPc/07-ajustes.png',
        logica: _telaPcLogica,
        escala: _escalaPc,
      );
    });
  });
}
