//! Teste hermético do Estudo (E-005 F3.1/F3.2).
//!
//! O motor de áudio é DUBLADO — nenhum som, nenhuma FFI. O que se prova é a tela:
//! o transporte (tocar/pausar), a velocidade com trava de tom, o mixer
//! (mute/solo/fader) e o metrônomo — pelo mesmo código que o app usa.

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
  double ultimoVolume = 1.0;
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
  Future<void> definirVolume(double volume) async {
    ultimoVolume = volume;
    chamadas.add('vol:$volume');
  }

  @override
  Future<void> definirLoop(Duration? inicio, Duration? fim) async =>
      chamadas.add('loop:$inicio-$fim');

  /// Publica a posição como o motor real faria (cursor da grade).
  void publicarPosicao(Duration quando) => _posicao.add(quando);

  /// Publica a duração como o motor real faria (a grade precisa dela).
  void publicarDuracao(Duration quando) => _duracao.add(quando);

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
  List<MotorDuble> motores, {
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
    // Nenhuma FFI no teste: o envelope e os golpes são dublados.
    carregarPicos:
        carregarPicos ??
        (String caminho, int baldes) async => const <double>[0.5, 0.5],
    mapearBateria:
        mapearBateria ??
        (String caminho) async => const <GolpePeca>[],
  ),
);

void main() {

  testWidgets('com o mix, o play toca o MIX — não os seis stems', (tester) async {
    // O defeito do uso real: seis players independentes somados davam *flam*.
    // Agora o padrão é um player só (o áudio importado), e os stems entram
    // apenas quando o mixer pede.
    final motores = <MotorDuble>[];
    await tester.pumpWidget(_app(motores, mix: '/tmp/mix.wav'));
    await tester.pumpAndSettle();

    expect(motores.length, 3, reason: 'um motor para o mix + um por stem');
    // O mix é o motor do caminho importado (os stems são criados antes dele).
    final mix = motores.firstWhere(
      (m) => m.chamadas.contains('abrir:/tmp/mix.wav'),
    );

    await tester.scrollUntilVisible(
      find.byTooltip('Tocar'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byTooltip('Tocar'));
    await tester.pumpAndSettle();

    expect(mix.chamadas.contains('tocar'), isTrue, reason: 'o mix toca');
    for (final stem in motores.where((m) => m != mix)) {
      expect(
        stem.chamadas.contains('tocar'),
        isFalse,
        reason: 'os stems NÃO tocam no modo padrão',
      );
    }
  });

  testWidgets('o solo no meio da reprodução troca o mix pelos stems', (
    tester,
  ) async {
    // Sem troca de fonte, o solo viraria silêncio: o mix mudo e os stems
    // pausados. A troca mantém a posição e entra com todos os stems juntos.
    final motores = <MotorDuble>[];
    await tester.pumpWidget(_app(motores, mix: '/tmp/mix.wav'));
    await tester.pumpAndSettle();

    final mix = motores.firstWhere(
      (m) => m.chamadas.contains('abrir:/tmp/mix.wav'),
    );
    final stems = motores.where((m) => m != mix).toList();

    await tester.scrollUntilVisible(
      find.byTooltip('Tocar'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byTooltip('Tocar'));
    await tester.pumpAndSettle();
    expect(mix.tocando, isTrue);
    expect(stems.every((m) => !m.tocando), isTrue);

    await tester.scrollUntilVisible(
      find.byIcon(Icons.headphones_outlined).first,
      -200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byIcon(Icons.headphones_outlined).first);
    await tester.pumpAndSettle();

    expect(mix.tocando, isFalse, reason: 'o mix sai do ar no solo');
    expect(stems.every((m) => m.tocando), isTrue, reason: 'os stems entram juntos');
  });

  testWidgets('o click entra mudo: é ferramenta, não material', (tester) async {
    final motores = <MotorDuble>[];
    await tester.pumpWidget(
      _app(
        motores,
        stems: const <({String nome, String caminho, bool mudo})>[
          (nome: 'Voz', caminho: '/tmp/voz.wav', mudo: false),
          (nome: 'Click', caminho: '/tmp/click.wav', mudo: true),
        ],
      ),
    );
    await tester.pumpAndSettle();

    expect(motores.last.ultimoVolume, 0.0, reason: 'o click começa mudo');
    expect(motores.first.ultimoVolume, 1.0);
  });

  testWidgets('o Estudo abre cada stem e toca todos juntos', (tester) async {
    final motores = <MotorDuble>[];
    await tester.pumpWidget(_app(motores));
    await tester.pumpAndSettle();

    expect(motores.length, 2, reason: 'um motor por stem');
    expect(motores.every((m) => m.chamadas.contains('abrir:/tmp/voz.wav') || m.chamadas.any((c) => c.startsWith('abrir:'))), isTrue);
    // A grade (F3.4) e o mixer rotulam cada canal: o nome aparece nos dois.
    expect(find.text('Voz'), findsNWidgets(2));
    expect(
      find.descendant(
        of: find.byType(DawGrid),
        matching: find.text('Bateria'),
      ),
      findsOneWidget,
    );

    await tester.tap(find.byTooltip('Tocar'));
    await tester.pumpAndSettle();
    expect(motores.every((m) => m.tocando), isTrue, reason: 'o transporte vale para todos');
  });

  testWidgets('mudar a velocidade aplica o time-stretch a todos', (tester) async {
    final motores = <MotorDuble>[];
    await tester.pumpWidget(_app(motores));
    await tester.pumpAndSettle();

    await tester.tap(find.text('0.8×'));
    await tester.pumpAndSettle();

    expect(motores.every((m) => m.ultimaVelocidade == 0.8), isTrue);
  });

  testWidgets('o mute zera o volume do canal, os outros ficam', (tester) async {
    final motores = <MotorDuble>[];
    await tester.pumpWidget(_app(motores));
    await tester.pumpAndSettle();

    // O primeiro canal (Voz) começa com volume 1.0.
    expect(motores.first.ultimoVolume, 1.0);

    // Muta o primeiro canal (o ícone de volume da primeira linha).
    await tester.tap(find.byIcon(Icons.volume_up).first);
    await tester.pumpAndSettle();

    expect(motores.first.ultimoVolume, 0.0, reason: 'mudo zera o volume');
    expect(motores.last.ultimoVolume, 1.0, reason: 'os outros não mudam');
  });

  testWidgets('o metrônomo mostra uma batida por tempo do compasso', (tester) async {
    final motores = <MotorDuble>[];
    await tester.pumpWidget(_app(motores, batidas: 4));
    await tester.pumpAndSettle();

    // Quatro indicadores de batida (batidas = 4).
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
        carregarPicos: (String caminho, int baldes) async {
          pedidos.add('$caminho@$baldes');
          return const <double>[0.1, 0.9, 0.4, 0.6];
        },
      ),
    );
    await tester.pumpAndSettle();
    // O transporte avisa a duração: é ela que dá escala à grade.
    motores.first.publicarDuracao(const Duration(seconds: 100));
    await tester.pumpAndSettle();

    expect(find.byType(DawGrid), findsOneWidget);
    expect(pedidos, <String>['/tmp/voz.wav@512', '/tmp/bateria.wav@512']);

    // Tocar em 25% da **faixa** (depois do rótulo) busca 25% da música — nos
    // dois motores, que andam juntos.
    final grade = tester.getRect(find.byType(DawGrid));
    final larguraDaFaixa = grade.width - DawGrid.larguraDoRotulo;
    await tester.tapAt(
      Offset(
        grade.left + DawGrid.larguraDoRotulo + larguraDaFaixa * 0.25,
        grade.top + DawGrid.alturaDaRegua + DawGrid.alturaDoCanal / 2,
      ),
    );
    await tester.pumpAndSettle();
    final buscas = motores
        .expand((MotorDuble m) => m.chamadas)
        .where((String c) => c.startsWith('buscar:'))
        .toList();
    expect(buscas.length, 2, reason: 'o toque busca em todos os canais');
    final ms = int.parse(buscas.first.split(':').last);
    expect(ms, inInclusiveRange(24000, 26000), reason: 'buscou $ms ms');
  });

  testWidgets('o modo Baixo desenha a pauta e diz as notas (F3.4)', (tester) async {
    tester.view.physicalSize = const Size(1200, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final motores = <MotorDuble>[];
    await tester.pumpWidget(
      _app(
        motores,
        baixo: const <BaixoTrecho>[
          BaixoTrecho(
            inicioS: 0,
            fimS: 2,
            midi: 40,
            nota: 'E2',
            confianca: 0.9,
            cifra: 'C/E',
          ),
          BaixoTrecho(
            inicioS: 2,
            fimS: 4,
            midi: 45,
            nota: 'A2',
            confianca: 0.8,
            cifra: null,
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();
    motores.first.publicarDuracao(const Duration(seconds: 4));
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
        caminhoDaBateria: '/tmp/bateria.wav',
        mapearBateria: (String caminho) async => const <GolpePeca>[
          GolpePeca(tempoS: 0.0, peca: 'kick', energia: 10),
          GolpePeca(tempoS: 0.5, peca: 'snare', energia: 8),
          GolpePeca(tempoS: 1.0, peca: 'kick', energia: 9),
        ],
      ),
    );
    await tester.pumpAndSettle();
    motores.first.publicarDuracao(const Duration(seconds: 2));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.album));
    await tester.pumpAndSettle();

    expect(find.byType(DrumChart), findsOneWidget);
    // As peças aparecem na grade e o resumo conta os golpes.
    expect(find.text('Bumbo'), findsOneWidget);
    expect(find.text('Caixa'), findsOneWidget);
    // O resumo segue a ordem das faixas (de cima para baixo), não a do relógio.
    expect(find.text('Caixa 1 · Bumbo 2'), findsOneWidget);
  });

  testWidgets('sem stem de bateria, o modo diz por quê (F3.4)', (tester) async {
    tester.view.physicalSize = const Size(1200, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final motores = <MotorDuble>[];
    await tester.pumpWidget(_app(motores));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.album));
    await tester.pumpAndSettle();

    expect(find.text('Sem stem de bateria: separe os stems para ver a grade.'), findsOneWidget);
  });

  testWidgets('sem baixo, o modo diz que o motor absteve (F3.4)', (tester) async {
    tester.view.physicalSize = const Size(1200, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final motores = <MotorDuble>[];
    await tester.pumpWidget(_app(motores));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Baixo'));
    await tester.pumpAndSettle();

    expect(find.text('O motor não apontou baixo nesta gravação.'), findsOneWidget);
  });

  test('a pauta de fá ancora em G2 e conta as linhas diatônicas', () {
    // G2 (MIDI 43) é a linha de baixo; C4 fica três meios-espaços acima do topo
    // (A3), na primeira linha suplementar — a conta da clave de fá.
    expect(BassChart.meiosEspacos(43), 0);
    // E2 fica na primeira linha suplementar abaixo; A2, no espaço acima de G2;
    // C4, sobre a linha suplementar de cima; D2, na segunda linha abaixo.
    expect(BassChart.meiosEspacos(40), -2, reason: 'E2: linha suplementar');
    expect(BassChart.meiosEspacos(45), 1, reason: 'A2: espaço acima de G2');
    expect(BassChart.meiosEspacos(60), 10, reason: 'C4: linha suplementar de cima');
    expect(BassChart.meiosEspacos(38), -3, reason: 'D2: segunda linha abaixo');
  });

  test('o chart da bateria conta os golpes por peça', () {
    final contagem = DrumChart.contagem(const <GolpePeca>[
      GolpePeca(tempoS: 0, peca: 'kick', energia: 1),
      GolpePeca(tempoS: 1, peca: 'kick', energia: 1),
      GolpePeca(tempoS: 2, peca: 'hihat', energia: 1),
    ]);
    expect(contagem['kick'], 2);
    expect(contagem['hihat'], 1);
    expect(contagem['snare'], isNull);
  });
}
