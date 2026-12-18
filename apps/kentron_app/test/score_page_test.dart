//! Corte C do R4: a `ScorePage` desenha a notação do motor (partitura e
//! tablatura) e abstém quando o motor não tem grade confiável.

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/main.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/player_engine.dart';
import 'package:kentron_app/src/stage/score_page.dart';
import 'package:kentron_app/src/stage/score_renderer.dart';
import 'package:material_ui/material_ui.dart';

class MotorDuble implements PlayerEngine {
  final StreamController<Duration> _posicao =
      StreamController<Duration>.broadcast();
  final StreamController<Duration?> _duracao =
      StreamController<Duration?>.broadcast();
  final StreamController<EstadoPlayer> _estado =
      StreamController<EstadoPlayer>.broadcast();
  final List<String> chamadas = <String>[];
  double ultimaVelocidade = 1.0;
  bool tocando = false;

  @override
  Future<void> abrir(String caminho) async => chamadas.add('abrir:$caminho');

  @override
  Future<void> tocar() async {
    tocando = true;
    chamadas.add('tocar');
  }

  @override
  Future<void> pausar() async {
    tocando = false;
    chamadas.add('pausar');
  }

  @override
  Future<void> buscar(Duration posicao) async =>
      chamadas.add('buscar:${posicao.inMilliseconds}');

  @override
  Future<void> definirVelocidade(double fator) async {
    ultimaVelocidade = fator;
    chamadas.add('vel:$fator');
  }

  @override
  Future<void> definirVolume(double volume) async {}

  @override
  Future<void> definirLoop(Duration? inicio, Duration? fim) async =>
      chamadas.add('loop:$inicio-$fim');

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

  void publicarPosicao(Duration quando) => _posicao.add(quando);

  void publicarDuracao(Duration? quando) => _duracao.add(quando);
}

NotacaoResumo _notacao({
  bool comNotas = true,
  bool comAcordes = true,
  bool comEventos = true,
  int foraDaAfinacao = 0,
  int foraDaGrade = 0,
  int cortadas = 0,
  int baixaConfianca = 0,
  bool polifonica = false,
}) {
  final eventosPrimeiro = <EventoNotacao>[
    if (comAcordes)
      const EventoNotacao(
        inicioTicks: 0,
        duracaoTicks: 0,
        acorde: 'G',
        notas: <NotaNotacao>[],
      ),
    if (comNotas)
      const EventoNotacao(
        inicioTicks: 0,
        duracaoTicks: 4,
        notas: <NotaNotacao>[
          NotaNotacao(midi: 43, nota: 'G2', corda: 1, traste: 0),
        ],
      ),
    if (comNotas)
      const EventoNotacao(
        inicioTicks: 8,
        duracaoTicks: 4,
        acorde: 'C',
        notas: <NotaNotacao>[
          NotaNotacao(midi: 36, nota: 'C2', corda: 3, traste: 3),
        ],
      ),
  ];
  final eventosSegundo = <EventoNotacao>[
    if (comAcordes)
      const EventoNotacao(
        inicioTicks: 0,
        duracaoTicks: 0,
        acorde: 'D',
        notas: <NotaNotacao>[],
      ),
    if (comNotas)
      const EventoNotacao(
        inicioTicks: 8,
        duracaoTicks: 8,
        notas: <NotaNotacao>[
          NotaNotacao(midi: 33, nota: 'A1', corda: 3, traste: 0),
        ],
      ),
  ];
  return NotacaoResumo(
    titulo: 'Noite Feliz',
    tom: 'G',
    compassoNum: 4,
    compassoDen: 4,
    bpm: 120,
    instrumento: comNotas ? 'Contrabaixo (4 cordas)' : 'Cifra',
    afinacao: comNotas
        ? Uint8List.fromList(<int>[28, 33, 38, 43])
        : Uint8List(0),
    compassos: comEventos
        ? <CompassoNotacao>[
            CompassoNotacao(eventos: eventosPrimeiro),
            CompassoNotacao(eventos: eventosSegundo),
          ]
        : <CompassoNotacao>[
            const CompassoNotacao(eventos: <EventoNotacao>[]),
            const CompassoNotacao(eventos: <EventoNotacao>[]),
          ],
    notasForaDaAfinacao: foraDaAfinacao,
    notasForaDaGrade: foraDaGrade,
    notasCortadasNoCompasso: cortadas,
    notasBaixaConfianca: baixaConfianca,
    polifonica: polifonica,
  );
}

NotacaoResumo _notacaoLonga(int quantidade) => NotacaoResumo(
  titulo: 'Longa',
  tom: 'C',
  compassoNum: 4,
  compassoDen: 4,
  bpm: 120,
  instrumento: 'Contrabaixo (4 cordas)',
  afinacao: Uint8List.fromList(<int>[28, 33, 38, 43]),
  compassos: List<CompassoNotacao>.generate(
    quantidade,
    (i) => const CompassoNotacao(
      eventos: <EventoNotacao>[
        EventoNotacao(
          inicioTicks: 0,
          duracaoTicks: 4,
          acorde: 'C',
          notas: <NotaNotacao>[
            NotaNotacao(midi: 43, nota: 'G2', corda: 1, traste: 0),
          ],
        ),
      ],
    ),
  ),
  notasForaDaAfinacao: 0,
  notasForaDaGrade: 0,
  notasCortadasNoCompasso: 0,
  notasBaixaConfianca: 0,
  polifonica: false,
);

class _MotorQueFalha extends MotorDuble {
  @override
  Future<void> abrir(String caminho) async => throw StateError('sem áudio');
}

Widget _app(Widget home) => KentronApp(locale: const Locale('pt'), home: home);

void main() {
  late Directory raizTemp;
  setUp(() {
    raizTemp = Directory.systemTemp.createTempSync('kentron-score-test-');
  });
  tearDown(() {
    if (raizTemp.existsSync()) raizTemp.deleteSync(recursive: true);
  });

  test('a unidade de ticks e os sistemas seguem a fórmula do núcleo', () {
    expect(ticksDaBarra(4, 4), 16);
    expect(ticksDaBarra(3, 4), 12);
    expect(ticksDaBarra(6, 8), 12);
    expect(ticksDaBarra(5, 4), 20);
    expect(ticksDaBarra(0, 4), 16);
    expect(compassosPorSistema(360), 1);
    expect(compassosPorSistema(800), 4);
    expect(compassosPorSistema(0), 1);
  });

  testWidgets('desenha a partitura do motor e alterna para a tablatura', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        ScorePage(
          raiz: raizTemp.path,
          criarEngine: (_) => MotorDuble(),
          caminho: '/tmp/noite.wav',
          titulo: 'Noite Feliz',
          carregar: (caminho, titulo) async => _notacao(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Noite Feliz'), findsOneWidget);
    expect(find.text('G'), findsOneWidget);
    expect(find.text('4/4'), findsOneWidget);
    expect(find.text('120'), findsOneWidget);
    expect(find.text('Noite Feliz'), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('score-staff')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('score-tab')), findsNothing);
    expect(find.text('Partitura'), findsWidgets);
    expect(find.text('Tablatura'), findsOneWidget);

    await tester.tap(find.text('Tablatura'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('score-tab')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('score-staff')), findsNothing);

    await tester.tap(find.byIcon(Icons.music_note_outlined));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('score-staff')), findsOneWidget);
  });

  testWidgets(
    'mostra a abstenção do motor como abstenção, sem desenhar pauta',
    (tester) async {
      await tester.pumpWidget(
        _app(
          ScorePage(
            raiz: raizTemp.path,
            criarEngine: (_) => MotorDuble(),
            caminho: '/tmp/sem-grade.wav',
            carregar: (caminho, titulo) async =>
                throw StateError('sem grade confiável para notação'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.text('A partitura não está disponível para esta gravação.'),
        findsOneWidget,
      );
      expect(
        find.text(
          'O motor não tem grade de compasso confiável para esta gravação, '
          'então não desenha compassos.',
        ),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey<String>('score-staff')), findsNothing);
    },
  );

  testWidgets('sem gravação de origem explica como abrir a partitura', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(ScorePage(raiz: raizTemp.path, criarEngine: (_) => MotorDuble())),
    );
    await tester.pumpAndSettle();
    expect(
      find.text('Abra a partitura a partir da análise de uma gravação.'),
      findsOneWidget,
    );
  });

  testWidgets('sem linha do baixo não oferece a aba de tablatura', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        ScorePage(
          raiz: raizTemp.path,
          criarEngine: (_) => MotorDuble(),
          caminho: '/tmp/cifra.wav',
          carregar: (caminho, titulo) async =>
              _notacao(comNotas: false, comAcordes: true),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Tablatura'), findsNothing);
    expect(find.byKey(const ValueKey<String>('score-staff')), findsOneWidget);
  });

  testWidgets('sem eventos o motor avisa em vez de desenhar compassos vazios', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        ScorePage(
          raiz: raizTemp.path,
          criarEngine: (_) => MotorDuble(),
          caminho: '/tmp/vazio.wav',
          carregar: (caminho, titulo) async =>
              _notacao(comEventos: false, comNotas: false, comAcordes: false),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.text('O motor não encontrou notas nem acordes nesta gravação.'),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey<String>('score-staff')), findsNothing);
  });

  testWidgets('mostra os contadores de notas fora da afinação e da grade', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        ScorePage(
          raiz: raizTemp.path,
          criarEngine: (_) => MotorDuble(),
          caminho: '/tmp/avisos.wav',
          carregar: (caminho, titulo) async =>
              _notacao(foraDaAfinacao: 1, foraDaGrade: 2, cortadas: 3),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.text(
        '1 fora da afinação · 2 fora da grade · 3 cortada(s) no compasso',
      ),
      findsOneWidget,
    );
  });

  testWidgets('abre a partitura polifônica e volta para a cifra com baixo', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        ScorePage(
          raiz: raizTemp.path,
          criarEngine: (_) => MotorDuble(),
          caminho: '/tmp/piano.wav',
          titulo: 'Noite Feliz',
          carregar: (caminho, titulo) async => _notacao(),
          carregarPolifonica: (caminho, titulo) async =>
              _notacao(comAcordes: false, baixaConfianca: 2, polifonica: true),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Partitura polifônica (piano)'), findsOneWidget);

    await tester.tap(find.text('Partitura polifônica (piano)'));
    await tester.pumpAndSettle();
    expect(find.text('2 nota(s) de baixa confiança'), findsOneWidget);
    expect(find.text('Cifra e baixo'), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('score-staff')), findsOneWidget);

    await tester.tap(find.text('Cifra e baixo'));
    await tester.pumpAndSettle();
    expect(find.text('Partitura polifônica (piano)'), findsOneWidget);
    expect(find.text('2 nota(s) de baixa confiança'), findsNothing);
  });

  testWidgets('legado indisponível ainda oferece a partitura polifônica', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        ScorePage(
          raiz: raizTemp.path,
          criarEngine: (_) => MotorDuble(),
          caminho: '/tmp/piano.wav',
          titulo: 'Take Five',
          carregar: (caminho, titulo) async =>
              throw StateError('sem grade confiável para notação'),
          carregarPolifonica: (caminho, titulo) async =>
              _notacao(comAcordes: false, polifonica: true),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Partitura polifônica (piano)'), findsOneWidget);

    await tester.tap(find.text('Partitura polifônica (piano)'));
    await tester.pumpAndSettle();
    expect(find.text('Noite Feliz'), findsOneWidget);
    expect(find.text('Cifra e baixo'), findsOneWidget);
  });

  testWidgets('falha da partitura polifônica vira abstenção legível', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        ScorePage(
          raiz: raizTemp.path,
          criarEngine: (_) => MotorDuble(),
          caminho: '/tmp/piano.wav',
          titulo: 'Noite Feliz',
          carregar: (caminho, titulo) async => _notacao(),
          carregarPolifonica: (caminho, titulo) async =>
              throw StateError('peso ausente'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Partitura polifônica (piano)'));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'O motor não conseguiu transcrever a partitura polifônica desta gravação.',
      ),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey<String>('score-staff')), findsOneWidget);
  });

  test('o compasso ativo e a fração seguem o BPM e a fórmula', () {
    final resumo = _notacao();
    expect(duracaoDoCompassoEmSegundos(resumo), closeTo(2.0, 1e-9));
    expect(compassoEm(resumo, Duration.zero), 0);
    expect(
      fracaoNoCompassoEm(resumo, const Duration(milliseconds: 500)),
      closeTo(0.25, 1e-9),
    );
    expect(compassoEm(resumo, const Duration(seconds: 2)), 1);
    expect(compassoEm(resumo, const Duration(seconds: 4)), isNull);
    expect(fracaoNoCompassoEm(resumo, const Duration(seconds: 4)), isNull);
  });

  testWidgets('player da partitura anda no compasso, muda velocidade e busca', (
    tester,
  ) async {
    final motor = MotorDuble();
    await tester.pumpWidget(
      _app(
        ScorePage(
          raiz: raizTemp.path,
          caminho: '/tmp/noite.wav',
          titulo: 'Noite Feliz',
          carregar: (caminho, titulo) async => _notacao(),
          criarEngine: (_) => motor,
        ),
      ),
    );
    await tester.pumpAndSettle();
    motor.publicarDuracao(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey<String>('score-cursor-0')),
      findsOneWidget,
    );
    expect(find.text('Compasso 1 de 2'), findsOneWidget);

    await tester.tap(find.byKey(const Key('score-play')));
    await tester.pumpAndSettle();
    expect(motor.tocando, isTrue);
    expect(find.byTooltip('Pausar'), findsOneWidget);

    await tester.tap(find.byKey(const Key('score-velocidade')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('0.75×').last);
    await tester.pumpAndSettle();
    expect(motor.ultimaVelocidade, 0.75);

    motor.publicarPosicao(const Duration(milliseconds: 2500));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey<String>('score-cursor-1')),
      findsOneWidget,
    );
    expect(find.text('Compasso 2 de 2'), findsOneWidget);

    final slider = tester.widget<Slider>(
      find.byKey(const Key('score-progresso')),
    );
    slider.onChanged!(1000);
    await tester.pump();
    expect(motor.chamadas, contains('buscar:1000'));
  });

  testWidgets('a partitura rola até o sistema do compasso ativo', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(600, 700);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final motor = MotorDuble();
    await tester.pumpWidget(
      _app(
        ScorePage(
          raiz: raizTemp.path,
          caminho: '/tmp/longa.wav',
          titulo: 'Longa',
          carregar: (caminho, titulo) async => _notacaoLonga(12),
          criarEngine: (_) => motor,
        ),
      ),
    );
    await tester.pumpAndSettle();
    final rolagem = tester.widget<SingleChildScrollView>(
      find.byKey(const Key('score-scroll')),
    );
    expect(rolagem.controller!.offset, 0);

    motor.publicarPosicao(const Duration(seconds: 17));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey<String>('score-cursor-8')),
      findsOneWidget,
    );
    expect(find.text('Compasso 9 de 12'), findsOneWidget);
    expect(rolagem.controller!.offset, greaterThan(0));
  });

  testWidgets('falha ao abrir o áudio aparece no player', (tester) async {
    await tester.pumpWidget(
      _app(
        ScorePage(
          raiz: raizTemp.path,
          caminho: '/tmp/sem-audio.wav',
          titulo: 'Noite Feliz',
          carregar: (caminho, titulo) async => _notacao(),
          criarEngine: (_) => _MotorQueFalha(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Não foi possível abrir a gravação'),
      findsOneWidget,
    );
  });

  testWidgets(
    'Instrumento, polifônica e Partitura/Tablatura ficam numa linha só',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        _app(
          ScorePage(
            raiz: raizTemp.path,
            caminho: '/tmp/noite.wav',
            titulo: 'Noite Feliz',
            carregar: (caminho, titulo) async => _notacao(),
            criarEngine: (_) => MotorDuble(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('score-controles')), findsOneWidget);
      final instrumento = tester.getRect(
        find.byKey(const ValueKey<String>('score-instrumento')),
      );
      final acao = tester.getRect(
        find.byKey(const ValueKey<String>('score-acao')),
      );
      final modos = tester.getRect(
        find.byKey(const ValueKey<String>('score-modos')),
      );
      expect(acao.center.dy, closeTo(instrumento.center.dy, 1.0));
      expect(modos.center.dy, closeTo(instrumento.center.dy, 1.0));
      expect(instrumento.left, greaterThanOrEqualTo(0));
      expect(modos.right, lessThanOrEqualTo(390));
      expect(find.text('Partitura polifônica (piano)'), findsOneWidget);
      expect(find.text('Partitura'), findsWidgets);
      expect(find.text('Tablatura'), findsOneWidget);
    },
  );

  testWidgets('a velocidade persistida abre a partitura e a troca grava', (
    tester,
  ) async {
    final arquivo = File('${raizTemp.path}/ajustes.json');
    arquivo.writeAsStringSync(
      jsonEncode(<String, Object?>{'idioma': 'pt', 'score_velocidade': 0.75}),
    );
    final motor = MotorDuble();
    await tester.pumpWidget(
      _app(
        ScorePage(
          raiz: raizTemp.path,
          caminho: '/tmp/noite.wav',
          titulo: 'Noite Feliz',
          carregar: (caminho, titulo) async => _notacao(),
          criarEngine: (_) => motor,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('0.75×'), findsOneWidget);

    await tester.tap(find.byKey(const Key('score-velocidade')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('0.5×').last);
    await tester.pumpAndSettle();

    expect(motor.ultimaVelocidade, 0.5);
    final gravado =
        jsonDecode(arquivo.readAsStringSync()) as Map<String, dynamic>;
    expect(gravado['score_velocidade'], 0.5);
    expect(gravado['idioma'], 'pt');
  });

  testWidgets('loop A-B e contagem de um compasso antes de retomar', (
    tester,
  ) async {
    final motor = MotorDuble();
    await tester.pumpWidget(
      _app(
        ScorePage(
          raiz: raizTemp.path,
          caminho: '/tmp/noite.wav',
          titulo: 'Noite Feliz',
          carregar: (caminho, titulo) async => _notacao(),
          criarEngine: (_) => motor,
        ),
      ),
    );
    await tester.pumpAndSettle();
    motor.publicarDuracao(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    motor.publicarPosicao(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('score-loop-a')));
    await tester.pumpAndSettle();
    motor.publicarPosicao(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('score-loop-b')));
    await tester.pumpAndSettle();

    expect(
      motor.chamadas.where((c) => c.startsWith('loop:')).last,
      contains('0:00:02.000000'),
    );
    expect(find.text('Loop A-B: 0:02–0:03'), findsOneWidget);

    await tester.tap(find.byKey(const Key('score-play')));
    await tester.pump();
    expect(find.byKey(const Key('score-contagem')), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(const Key('score-contagem'))).data,
      '4',
    );
    expect(motor.tocando, isFalse);

    await tester.pump(const Duration(milliseconds: 500));
    expect(
      tester.widget<Text>(find.byKey(const Key('score-contagem'))).data,
      '3',
    );
    expect(motor.tocando, isFalse);
    expect(motor.chamadas.contains('tocar'), isFalse);

    await tester.pump(const Duration(milliseconds: 1500));
    await tester.pump();
    expect(find.byKey(const Key('score-contagem')), findsNothing);
    expect(motor.tocando, isTrue);
  });

  testWidgets('a contagem segue a velocidade da partitura', (tester) async {
    final arquivo = File('${raizTemp.path}/ajustes.json');
    arquivo.writeAsStringSync(
      jsonEncode(<String, Object?>{'score_velocidade': 0.5}),
    );
    final motor = MotorDuble();
    await tester.pumpWidget(
      _app(
        ScorePage(
          raiz: raizTemp.path,
          caminho: '/tmp/noite.wav',
          titulo: 'Noite Feliz',
          carregar: (caminho, titulo) async => _notacao(),
          criarEngine: (_) => motor,
        ),
      ),
    );
    await tester.pumpAndSettle();
    motor.publicarDuracao(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    motor.publicarPosicao(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('score-loop-a')));
    await tester.pumpAndSettle();
    motor.publicarPosicao(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('score-loop-b')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('score-play')));
    await tester.pump();
    expect(
      tester.widget<Text>(find.byKey(const Key('score-contagem'))).data,
      '4',
    );
    // 120 BPM a 0,5× = 60 BPM: cada batida dura 1 s.
    await tester.pump(const Duration(milliseconds: 500));
    expect(
      tester.widget<Text>(find.byKey(const Key('score-contagem'))).data,
      '4',
    );
    await tester.pump(const Duration(milliseconds: 500));
    expect(
      tester.widget<Text>(find.byKey(const Key('score-contagem'))).data,
      '3',
    );
  });

  testWidgets('limpar o loop desliga o recorte do player', (tester) async {
    final motor = MotorDuble();
    await tester.pumpWidget(
      _app(
        ScorePage(
          raiz: raizTemp.path,
          caminho: '/tmp/noite.wav',
          titulo: 'Noite Feliz',
          carregar: (caminho, titulo) async => _notacao(),
          criarEngine: (_) => motor,
        ),
      ),
    );
    await tester.pumpAndSettle();
    motor.publicarDuracao(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    motor.publicarPosicao(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('score-loop-a')));
    await tester.pumpAndSettle();
    motor.publicarPosicao(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('score-loop-b')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('score-loop-clear')));
    await tester.pumpAndSettle();
    final loops = motor.chamadas.where((c) => c.startsWith('loop:')).toList();
    expect(loops.last, 'loop:null-null');
    expect(find.text('Loop A-B'), findsOneWidget);
  });

  testWidgets('falha ao gravar a velocidade avisa e mantém a escolha', (
    tester,
  ) async {
    // Um arquivo onde deveria haver a pasta: gravar falha de verdade.
    final bloqueio = File('${raizTemp.path}/bloqueio')..writeAsStringSync('x');
    final motor = MotorDuble();
    await tester.pumpWidget(
      _app(
        ScorePage(
          raiz: bloqueio.path,
          caminho: '/tmp/noite.wav',
          titulo: 'Noite Feliz',
          carregar: (caminho, titulo) async => _notacao(),
          criarEngine: (_) => motor,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('score-velocidade')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('0.75×').last);
    await tester.pumpAndSettle();

    expect(motor.ultimaVelocidade, 0.75);
    expect(find.text('0.75×'), findsOneWidget);
    expect(
      find.textContaining('Não foi possível salvar a velocidade da partitura'),
      findsOneWidget,
    );
  });
}
