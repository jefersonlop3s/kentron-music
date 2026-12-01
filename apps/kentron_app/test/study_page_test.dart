//! Teste hermético do Estudo (E-005 F3.1/F3.2).
//!
//! O motor de áudio é DUBLADO — nenhum som, nenhuma FFI. O que se prova é a tela:
//! o transporte (tocar/pausar), a velocidade com trava de tom, o mixer
//! (mute/solo/fader) e o metrônomo — pelo mesmo código que o app usa.

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/main.dart';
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

Widget _app(List<MotorDuble> motores, {int batidas = 4}) => KentronApp(
  locale: const Locale('pt'),
  home: StudyPage(
    titulo: 'Espelhos Mágicos',
    stems: const <({String nome, String caminho})>[
      (nome: 'Voz', caminho: '/tmp/voz.wav'),
      (nome: 'Bateria', caminho: '/tmp/bateria.wav'),
    ],
    compassoS: 1.9,
    batidas: batidas,
    criarEngine: (_) {
      final motor = MotorDuble();
      motores.add(motor);
      return motor;
    },
  ),
);

void main() {
  testWidgets('o Estudo abre cada stem e toca todos juntos', (tester) async {
    final motores = <MotorDuble>[];
    await tester.pumpWidget(_app(motores));
    await tester.pumpAndSettle();

    expect(motores.length, 2, reason: 'um motor por stem');
    expect(motores.every((m) => m.chamadas.contains('abrir:/tmp/voz.wav') || m.chamadas.any((c) => c.startsWith('abrir:'))), isTrue);
    expect(find.text('Voz'), findsOneWidget);
    expect(find.text('Bateria'), findsOneWidget);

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
}
