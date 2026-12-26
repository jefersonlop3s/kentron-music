import 'dart:async';

import 'package:kentron_app/src/stage/player_engine.dart';

/// Um player sem som, que anota o que lhe pediram e publica o que o teste manda.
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

  void publicarEstado(EstadoPlayer estado) => _estado.add(estado);
}
