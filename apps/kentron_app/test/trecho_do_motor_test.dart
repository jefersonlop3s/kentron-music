// O motor de áudio fala sempre em posição da gravação inteira, com ou sem
// trecho marcado. O dublê imita o `just_audio`: recortar recarrega a fonte,
// volta a 0 e passa a contar do começo do recorte.
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';
import 'package:kentron_app/src/stage/player_engine.dart';

const _inteira = Duration(seconds: 6);

class _JustAudio extends Fake implements AudioPlayer {
  Duration _posicao = Duration.zero;
  Duration _duracao = _inteira;
  int recargas = 0;
  final posicoes = StreamController<Duration>.broadcast();
  final duracoes = StreamController<Duration?>.broadcast();

  void andar(Duration ate) {
    _posicao = ate;
    posicoes.add(ate);
  }

  @override
  Duration get position => _posicao;
  @override
  Duration? get duration => _duracao;
  @override
  Stream<Duration> get positionStream => posicoes.stream;
  @override
  Stream<Duration?> get durationStream => duracoes.stream;
  @override
  Stream<Duration> createPositionStream({
    int steps = 800,
    Duration minPeriod = const Duration(milliseconds: 200),
    Duration maxPeriod = const Duration(milliseconds: 200),
  }) => posicoes.stream;

  @override
  Future<void> seek(Duration? position, {int? index}) async =>
      andar(position ?? Duration.zero);

  @override
  Future<Duration?> setClip({
    Duration? start,
    Duration? end,
    dynamic tag,
  }) async {
    recargas += 1;
    _duracao = start == null ? _inteira : end! - start;
    andar(Duration.zero);
    duracoes.add(_duracao);
    return _duracao;
  }

  @override
  Future<void> setLoopMode(LoopMode mode) async {}
}

Duration _s(int s) => Duration(seconds: s);

void main() {
  late _JustAudio player;
  late JustAudioEngine motor;
  var posicao = Duration.zero;
  Duration? duracao;

  setUp(() {
    player = _JustAudio();
    motor = JustAudioEngine(player)..voltaSozinho = false;
    posicao = Duration.zero;
    duracao = null;
    motor.posicao.listen((p) => posicao = p);
    motor.duracao.listen((d) => duracao = d);
  });

  test('marcar só o começo não recarrega nem tira do lugar', () async {
    await motor.buscar(_s(2));
    await motor.definirLoop(null, null);
    expect(player.recargas, 0);
    await pumpEventQueue();
    expect(posicao, _s(2));
  });

  test('com o trecho, posição e duração são as da gravação', () async {
    await motor.buscar(_s(3));
    await motor.definirLoop(_s(2), _s(4));
    await pumpEventQueue();
    expect(posicao, _s(3));
    await pumpEventQueue();
    expect(duracao, _inteira);
    await motor.buscar(const Duration(milliseconds: 2500));
    await pumpEventQueue();
    expect(posicao, const Duration(milliseconds: 2500));
  });

  test('quem estava fora do trecho vai para o começo dele', () async {
    await motor.buscar(_s(4));
    await motor.definirLoop(_s(2), _s(4));
    await pumpEventQueue();
    expect(posicao, _s(2));
  });

  test('desfazer o trecho mantém o ponto', () async {
    await motor.buscar(_s(3));
    await motor.definirLoop(_s(2), _s(4));
    await motor.definirLoop(null, null);
    await pumpEventQueue();
    expect(posicao, _s(3));
    await pumpEventQueue();
    expect(duracao, _inteira);
  });

  test('onde o recorte não funciona, o motor volta ao começo', () async {
    motor.voltaSozinho = true;
    await motor.buscar(_s(3));
    await motor.definirLoop(_s(2), _s(4));
    expect(player.recargas, 0);
    await pumpEventQueue();
    expect(posicao, _s(3));
    player.andar(const Duration(milliseconds: 4010));
    await pumpEventQueue();
    expect(posicao, _s(2));
    await motor.definirLoop(null, null);
    player.andar(_s(5));
    await pumpEventQueue();
    expect(posicao, _s(5));
  });
}
