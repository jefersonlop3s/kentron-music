import 'dart:async';

import 'package:just_audio/just_audio.dart';

/// Toca o **clique** do metrônomo. Abstraído para o teste não abrir áudio.
abstract class CliquePlayer {
  Future<void> preparar();
  void tocar();
  Future<void> liberar();
}

/// O clique real: um WAV curto do próprio app, tocado no `just_audio`.
///
/// O `play()` não é aguardado: ele completa quando o som acaba, e o clique
/// seguinte precisa poder disparar antes disso.
class JustAudioClique implements CliquePlayer {
  JustAudioClique([AudioPlayer? player]) : _player = player ?? AudioPlayer();

  final AudioPlayer _player;

  @override
  Future<void> preparar() async {
    await _player.setAsset('assets/click.wav');
    await _player.setVolume(0.7);
  }

  @override
  void tocar() {
    unawaited(_player.seek(Duration.zero));
    unawaited(_player.play());
  }

  @override
  Future<void> liberar() => _player.dispose();
}
