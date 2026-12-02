//! Teste hermético do Estudo (E-005 F3.1/F3.2) — agora com **um player só**.
//!
//! O motor de áudio e o mixdown são DUBLADOS (nenhum som, nenhuma FFI). O que se
//! prova é a tela: transporte, velocidade com trava de tom, mixer (solo/mute/
//! fader) que **renderiza** a seleção num arquivo e troca a fonte, loop A-B e
//! metrônomo — pelo mesmo código que o app usa.

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/main.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/bass_chart.dart';
import 'package:kentron_app/src/stage/daw_grid.dart';
import 'package:kentron_app/src/stage/drum_chart.dart';
import 'package:kentron_app/src/stage/player_engine.dart';
import 'package:kentron_app/src/stage/study_page.dart';
import 'package:material_ui/material_ui.dart';

class MotorDuble implements PlayerEngine {
  final StreamController<Duration> _posicao = StreamController<Duration>.broadcast();
  final StreamController<Duration?> _duracao = StreamController<Duration?>.broadcast();
  final StreamController<EstadoPlayer> _estado = StreamController<EstadoPlayer>.broadcast();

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
  Future<void> definirVolume(double volume) async => chamadas.add('vol:$volume');

  @override
  Future<void> definirLoop(Duration? inicio, Duration? fim) async =>
      chamadas.add('loop:$inicio-$fim');

  void publicarPosicao(Duration quando) => _posicao.add(quando);

  void publicarDuracao(Duration quando) => _duracao.add(quando);

  void publicarEstado(EstadoPlayer estado) => _estado.add(estado);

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

Widget _app(
  List<MotorDuble> motores,
  List<({String caminho, double ganho})> mixagens, {
  String? mix,
  List<({String nome, String caminho, bool mudo})> stems =
      const <({String nome, String caminho, bool mudo})>[
        (nome: 'Voz', caminho: '/tmp/voz.wav', mudo: false),
        (nome: 'Bateria', caminho: '/tmp/bateria.wav', mudo: false),
      ],
  int batidas = 4,
  List<BaixoTrecho> baixo = const <BaixoTrecho>[],
  String? caminhoDaBateria,
  Future<List<double>> Function(String, int)? carregarPicos,
  Future<List<GolpePeca>> Function(String)? mapearBateria,
  Future<String> Function(String, List<({String caminho, double ganho})>)? mixar,
}) => KentronApp(
  locale: const Locale('pt'),
  home: StudyPage(
    titulo: 'Espelhos Mágicos',
    mix: mix,
    stems: stems,
    compassoS: 1.9,
    batidas: batidas,
    baixo: baixo,
    caminhoDaBateria: caminhoDaBateria,
    criarEngine: (_) {
      final motor = MotorDuble();
      motores.add(motor);
      return motor;
    },
    mixar:
        mixar ??
        (String _, List<({String caminho, double ganho})> canais) async {
          mixagens.addAll(canais);
          return '/tmp/mix-renderizado.wav';
        },
    // Nenhuma FFI no teste: o envelope e os golpes são dublados.
    carregarPicos:
        carregarPicos ??
        (String caminho, int baldes) async => const <double>[0.5, 0.5],
    mapearBateria:
        mapearBateria ?? (String caminho) async => const <GolpePeca>[],
  ),
);

void main() {
  testWidgets('abre o mix num player só — não um por stem', (tester) async {
    // O defeito do uso real: seis players independentes somados davam *flam*.
    final motores = <MotorDuble>[];
    await tester.pumpWidget(
      _app(motores, <({String caminho, double ganho})>[], mix: '/tmp/mix.wav'),
    );
    await tester.pumpAndSettle();

    expect(motores.length, 1, reason: 'um player para o estudo');
    expect(motores.single.chamadas, contains('abrir:/tmp/mix.wav'));

    await tester.tap(find.byTooltip('Tocar'));
    await tester.pumpAndSettle();
    expect(motores.single.tocando, isTrue);
  });

  testWidgets('sem o mix, o primeiro stem é a fonte', (tester) async {
    final motores = <MotorDuble>[];
    await tester.pumpWidget(_app(motores, <({String caminho, double ganho})>[]));
    await tester.pumpAndSettle();

    expect(motores.length, 1);
    expect(motores.single.chamadas, contains('abrir:/tmp/voz.wav'));
    expect(find.text('Voz'), findsNWidgets(2), reason: 'grade e mixer');
  });

  testWidgets('o click nasce mudo e isso NÃO força o mixdown', (tester) async {
    // O defeito do uso real (2026-12-02): o click entra mudo por desenho, e o
    // mixer contava isso como "usuário mexeu" — o Estudo abria com o mixdown dos
    // stems e o dono nunca ouvia a gravação.
    final motores = <MotorDuble>[];
    final mixagens = <({String caminho, double ganho})>[];
    await tester.pumpWidget(
      _app(
        motores,
        mixagens,
        mix: '/tmp/mix.wav',
        stems: const <({String nome, String caminho, bool mudo})>[
          (nome: 'Voz', caminho: '/tmp/voz.wav', mudo: false),
          (nome: 'Click', caminho: '/tmp/click.wav', mudo: true),
        ],
      ),
    );
    await tester.pumpAndSettle();

    expect(mixagens, isEmpty, reason: 'nenhum mixdown no estado neutro');
    expect(motores.single.chamadas.first, 'abrir:/tmp/mix.wav');
  });

  testWidgets('o mute renderiza a seleção e troca a fonte sem parar', (
    tester,
  ) async {
    final motores = <MotorDuble>[];
    final mixagens = <({String caminho, double ganho})>[];
    await tester.pumpWidget(
      _app(motores, mixagens, mix: '/tmp/mix.wav'),
    );
    await tester.pumpAndSettle();
    final motor = motores.single;

    await tester.tap(find.byTooltip('Tocar'));
    await tester.pumpAndSettle();
    expect(motor.tocando, isTrue);

    // Muta a Voz (o primeiro canal).
    await tester.tap(find.byIcon(Icons.volume_up).first);
    await tester.pumpAndSettle();

    expect(
      mixagens.map((m) => m.caminho),
      <String>['/tmp/voz.wav', '/tmp/bateria.wav'],
      reason: 'o núcleo recebe a seleção inteira, com ganho por canal',
    );
    expect(mixagens.first.ganho, 0.0, reason: 'a voz está muda');
    expect(mixagens.last.ganho, 1.0);
    expect(motor.chamadas, contains('abrir:/tmp/mix-renderizado.wav'));
    expect(motor.tocando, isTrue, reason: 'a troca não interrompe o estudo');
    expect(
      motor.chamadas.any((c) => c.startsWith('buscar:')),
      isTrue,
      reason: 'a posição é preservada na troca',
    );
  });

  testWidgets('o solo isola o canal no mixdown', (tester) async {
    final motores = <MotorDuble>[];
    final mixagens = <({String caminho, double ganho})>[];
    await tester.pumpWidget(
      _app(motores, mixagens, mix: '/tmp/mix.wav'),
    );
    await tester.pumpAndSettle();

    // Solo na Bateria (o segundo canal).
    await tester.tap(find.byIcon(Icons.headphones_outlined).last);
    await tester.pumpAndSettle();

    expect(mixagens.last.caminho, '/tmp/bateria.wav');
    expect(mixagens.last.ganho, 1.0, reason: 'o canal em solo toca');
    expect(mixagens.first.ganho, 0.0, reason: 'os outros saem');
  });

  testWidgets('o click entra mudo: não soma no mixdown', (tester) async {
    final motores = <MotorDuble>[];
    final mixagens = <({String caminho, double ganho})>[];
    await tester.pumpWidget(
      _app(
        motores,
        mixagens,
        mix: '/tmp/mix.wav',
        stems: const <({String nome, String caminho, bool mudo})>[
          (nome: 'Voz', caminho: '/tmp/voz.wav', mudo: false),
          (nome: 'Bateria', caminho: '/tmp/bateria.wav', mudo: false),
          (nome: 'Click', caminho: '/tmp/click.wav', mudo: true),
        ],
      ),
    );
    await tester.pumpAndSettle();

    // Qualquer mudança no mixer força a renderização da seleção.
    await tester.tap(find.byIcon(Icons.volume_up).first);
    await tester.pumpAndSettle();

    final click = mixagens.lastWhere((m) => m.caminho == '/tmp/click.wav');
    expect(click.ganho, 0.0, reason: 'o click começa fora do mix');
  });

  testWidgets('o fader é debounced e entra no ganho', (tester) async {
    final motores = <MotorDuble>[];
    final mixagens = <({String caminho, double ganho})>[];
    await tester.pumpWidget(
      _app(motores, mixagens, mix: '/tmp/mix.wav'),
    );
    await tester.pumpAndSettle();

    // O primeiro Slider é a barra de posição do transporte; o mixer vem depois.
    final fader = tester.widget<Slider>(find.byType(Slider).at(1));
    fader.onChanged!(0.4);
    await tester.pump();
    expect(mixagens, isEmpty, reason: 'o arrasto não renderiza por pixel');

    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect(mixagens, isNotEmpty, reason: 'depois do debounce, renderiza');
    expect(mixagens.lastWhere((m) => m.caminho == '/tmp/voz.wav').ganho, 0.4);
  });

  testWidgets('tudo mudo pausa — não renderiza silêncio', (tester) async {
    final motores = <MotorDuble>[];
    final mixagens = <({String caminho, double ganho})>[];
    await tester.pumpWidget(
      _app(motores, mixagens, mix: '/tmp/mix.wav'),
    );
    await tester.pumpAndSettle();
    final motor = motores.single;
    await tester.tap(find.byTooltip('Tocar'));
    await tester.pumpAndSettle();

    // Muta a Voz: um canal ativo ainda toca, então o mixdown é renderizado.
    await tester.tap(find.byIcon(Icons.volume_up).first);
    await tester.pumpAndSettle();
    final aberturas = motor.chamadas.where((c) => c.startsWith('abrir:')).length;
    expect(motor.tocando, isTrue);

    // Muta o outro canal: não há o que tocar — pausa em vez de tocar silêncio.
    await tester.tap(find.byIcon(Icons.volume_up).first);
    await tester.pumpAndSettle();

    expect(motor.tocando, isFalse, reason: 'sem canal ativo não há o que tocar');
    expect(
      motor.chamadas.where((c) => c.startsWith('abrir:')).length,
      aberturas,
      reason: 'tudo mudo não gera um WAV de silêncio',
    );
  });

  testWidgets('mudar a velocidade aplica ao player único', (tester) async {
    final motores = <MotorDuble>[];
    await tester.pumpWidget(
      _app(motores, <({String caminho, double ganho})>[], mix: '/tmp/mix.wav'),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('0.8×'));
    await tester.pumpAndSettle();

    expect(motores.single.ultimaVelocidade, 0.8);
  });

  testWidgets('o loop A-B é do player único', (tester) async {
    final motores = <MotorDuble>[];
    await tester.pumpWidget(
      _app(motores, <({String caminho, double ganho})>[], mix: '/tmp/mix.wav'),
    );
    await tester.pumpAndSettle();
    final motor = motores.single;
    motor.publicarPosicao(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    await tester.tap(find.text('A'));
    motor.publicarPosicao(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    await tester.tap(find.text('B'));
    await tester.pumpAndSettle();

    expect(
      motor.chamadas.where((c) => c.startsWith('loop:')).last,
      contains('0:00:02.000000'),
    );
  });

  testWidgets('o metrônomo mostra uma batida por tempo do compasso', (tester) async {
    final motores = <MotorDuble>[];
    await tester.pumpWidget(_app(motores, <({String caminho, double ganho})>[], batidas: 4));
    await tester.pumpAndSettle();

    expect(find.byType(CircleAvatar), findsNWidgets(4));
  });

  testWidgets('a grade mostra o envelope dos stems e busca pelo toque (F3.4)', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final motores = <MotorDuble>[];
    final pedidos = <String>[];
    await tester.pumpWidget(
      _app(
        motores,
        <({String caminho, double ganho})>[],
        carregarPicos: (String caminho, int baldes) async {
          pedidos.add('$caminho@$baldes');
          return const <double>[0.1, 0.9, 0.4, 0.6];
        },
      ),
    );
    await tester.pumpAndSettle();
    motores.single.publicarDuracao(const Duration(seconds: 100));
    await tester.pumpAndSettle();

    expect(find.byType(DawGrid), findsOneWidget);
    expect(pedidos, <String>['/tmp/voz.wav@512', '/tmp/bateria.wav@512']);

    final grade = tester.getRect(find.byType(DawGrid));
    final larguraDaFaixa = grade.width - DawGrid.larguraDoRotulo;
    await tester.tapAt(
      Offset(
        grade.left + DawGrid.larguraDoRotulo + larguraDaFaixa * 0.25,
        grade.top + DawGrid.alturaDaRegua + DawGrid.alturaDoCanal / 2,
      ),
    );
    await tester.pumpAndSettle();
    final buscas = motores.single.chamadas
        .where((c) => c.startsWith('buscar:'))
        .toList();
    expect(buscas.length, 1, reason: 'um player, uma busca');
    expect(
      int.parse(buscas.first.split(':').last),
      inInclusiveRange(24000, 26000),
    );
  });

  testWidgets('o modo Baixo desenha a pauta e diz as notas (F3.4)', (tester) async {
    tester.view.physicalSize = const Size(1200, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final motores = <MotorDuble>[];
    await tester.pumpWidget(
      _app(
        motores,
        <({String caminho, double ganho})>[],
        baixo: const <BaixoTrecho>[
          BaixoTrecho(
            inicioS: 0,
            fimS: 2,
            midi: 40,
            nota: 'E2',
            confianca: 0.9,
            cifra: 'C/E',
          ),
          BaixoTrecho(inicioS: 2, fimS: 4, midi: 45, nota: 'A2', confianca: 0.8, cifra: null),
        ],
      ),
    );
    await tester.pumpAndSettle();
    motores.single.publicarDuracao(const Duration(seconds: 4));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Baixo'));
    await tester.pumpAndSettle();

    expect(find.byType(BassChart), findsOneWidget);
    expect(find.text('E2 · A2'), findsOneWidget);
  });

  testWidgets('o modo Bateria mostra os golpes por peça (F3.4)', (tester) async {
    tester.view.physicalSize = const Size(1200, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final motores = <MotorDuble>[];
    await tester.pumpWidget(
      _app(
        motores,
        <({String caminho, double ganho})>[],
        caminhoDaBateria: '/tmp/bateria.wav',
        mapearBateria: (String caminho) async => const <GolpePeca>[
          GolpePeca(tempoS: 0.0, peca: 'kick', energia: 10),
          GolpePeca(tempoS: 0.5, peca: 'snare', energia: 8),
          GolpePeca(tempoS: 1.0, peca: 'kick', energia: 9),
        ],
      ),
    );
    await tester.pumpAndSettle();
    motores.single.publicarDuracao(const Duration(seconds: 2));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.album));
    await tester.pumpAndSettle();

    expect(find.byType(DrumChart), findsOneWidget);
    expect(find.text('Bumbo'), findsOneWidget);
    expect(find.text('Caixa'), findsOneWidget);
  });

  testWidgets('sem stem de bateria, o modo diz por quê (F3.4)', (tester) async {
    final motores = <MotorDuble>[];
    await tester.pumpWidget(_app(motores, <({String caminho, double ganho})>[]));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.album));
    await tester.pumpAndSettle();

    expect(find.textContaining('Sem stem de bateria'), findsOneWidget);
  });

  testWidgets('sem baixo, o modo diz que o motor absteve (F3.4)', (tester) async {
    final motores = <MotorDuble>[];
    await tester.pumpWidget(_app(motores, <({String caminho, double ganho})>[]));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Baixo'));
    await tester.pumpAndSettle();

    expect(find.textContaining('O motor não apontou baixo'), findsOneWidget);
  });

  test('a pauta de fá ancora em G2 e conta as linhas diatônicas', () {
    expect(BassChart.meiosEspacos(43), 0, reason: 'G2 é a âncora');
    expect(BassChart.meiosEspacos(45), 1, reason: 'A2 fica um passo acima de G2');
  });

  test('o chart da bateria conta os golpes por peça', () {
    final contagem = DrumChart.contagem(const <GolpePeca>[
      GolpePeca(tempoS: 0.0, peca: 'kick', energia: 1),
      GolpePeca(tempoS: 0.1, peca: 'kick', energia: 1),
      GolpePeca(tempoS: 0.2, peca: 'snare', energia: 1),
    ]);
    expect(contagem['kick'], 2);
    expect(contagem['snare'], 1);
  });
}
