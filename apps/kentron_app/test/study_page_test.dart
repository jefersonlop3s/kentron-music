//! Teste hermético do **Estudo** (2026-12-02): só a gravação, num player.
//!
//! O mixer de stems e o mixdown saíram (GAP da separação automática). O que se
//! prova é o que fica: transporte, velocidade com trava de tom, loop A-B e
//! metrônomo — pelo mesmo código que o app usa.

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/main.dart';
import 'package:kentron_app/src/stage/player_engine.dart';
import 'package:kentron_app/src/stage/study_page.dart';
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
  Future<void> definirVolume(double volume) async => chamadas.add('vol:$volume');

  @override
  Future<void> definirLoop(Duration? inicio, Duration? fim) async =>
      chamadas.add('loop:$inicio-$fim');

  void publicarPosicao(Duration quando) => _posicao.add(quando);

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

Widget _app(List<MotorDuble> motores, {int? batidas = 4, double? compassoS = 1.9}) =>
    KentronApp(
      locale: const Locale('pt'),
      home: StudyPage(
        titulo: 'Espelhos Mágicos',
        mix: '/tmp/mix.wav',
        compassoS: compassoS,
        batidas: batidas,
        criarEngine: (_) {
          final motor = MotorDuble();
          motores.add(motor);
          return motor;
        },
      ),
    );

void main() {
  testWidgets('abre a gravação num player só', (tester) async {
    final motores = <MotorDuble>[];
    await tester.pumpWidget(_app(motores));
    await tester.pumpAndSettle();

    expect(motores.length, 1, reason: 'um player para o estudo');
    expect(motores.single.chamadas, contains('abrir:/tmp/mix.wav'));

    await tester.tap(find.byTooltip('Tocar'));
    await tester.pumpAndSettle();
    expect(motores.single.tocando, isTrue);
  });

  testWidgets('pausar e tocar de novo usam o mesmo player', (tester) async {
    final motores = <MotorDuble>[];
    await tester.pumpWidget(_app(motores));
    await tester.pumpAndSettle();
    final motor = motores.single;

    await tester.tap(find.byTooltip('Tocar'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Pausar'));
    await tester.pumpAndSettle();

    expect(motor.tocando, isFalse);
    expect(motor.chamadas.where((c) => c == 'tocar').length, 1);
  });

  testWidgets('a velocidade vai para o player único', (tester) async {
    final motores = <MotorDuble>[];
    await tester.pumpWidget(_app(motores));
    await tester.pumpAndSettle();

    await tester.tap(find.text('0.8×'));
    await tester.pumpAndSettle();

    expect(motores.single.ultimaVelocidade, 0.8);
  });

  testWidgets('o loop A-B é do player único', (tester) async {
    final motores = <MotorDuble>[];
    await tester.pumpWidget(_app(motores));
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
    await tester.pumpWidget(_app(motores, batidas: 4));
    await tester.pumpAndSettle();

    expect(find.byType(CircleAvatar), findsNWidgets(4));
  });

  testWidgets('sem compasso, o metrônomo não inventa pulso', (tester) async {
    final motores = <MotorDuble>[];
    await tester.pumpWidget(_app(motores, batidas: null, compassoS: null));
    await tester.pumpAndSettle();

    expect(find.byType(CircleAvatar), findsNothing);
  });

  testWidgets('a tela diz que o laboratório de stems está fora', (tester) async {
    final motores = <MotorDuble>[];
    await tester.pumpWidget(_app(motores));
    await tester.pumpAndSettle();

    expect(
      find.textContaining('laboratório de stems está fora'),
      findsOneWidget,
    );
  });
}
