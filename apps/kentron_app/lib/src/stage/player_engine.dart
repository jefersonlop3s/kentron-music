import 'dart:io' show Platform;

import 'package:just_audio/just_audio.dart';

/// O estado do player, para a tela reagir.
enum EstadoPlayer { ocioso, carregando, tocando, pausado, concluido, erro }

/// O motor de áudio do Estudo (E-005 F3) — a fronteira entre a tela e o pacote
/// de áudio.
///
/// Existe como **abstração** porque os testes são **herméticos**: o app real usa
/// o `just_audio` (ver [JustAudioEngine]); os testes injetam um dublê que não
/// toca som e responde na hora.
abstract class PlayerEngine {
  /// Abre o arquivo de áudio (caminho do disco do usuário).
  Future<void> abrir(String caminho);

  /// Começa (ou retoma) a reprodução.
  Future<void> tocar();

  /// Pausa.
  Future<void> pausar();

  /// Salta para `posicao`.
  Future<void> buscar(Duration posicao);

  /// Define a **velocidade** (ex.: 0,75×–1,0×) com **trava de tom**: muda o
  /// tempo, não a altura (o time-stretch do estudo).
  Future<void> definirVelocidade(double fator);

  /// Define o volume (0..1) — o fader/solo/mute do mixer.
  Future<void> definirVolume(double volume);

  /// Loop A-B (F3.1). `null` em ambos desliga o recorte.
  Future<void> definirLoop(Duration? inicio, Duration? fim);

  /// Liga/desliga o realce de presença **no próprio player**, quando a
  /// plataforma tem efeito nativo. Onde não há — iOS e web (o
  /// `DarwinAudioEffect` do `just_audio` é mixin vazio, medido em 2026-12-09) —
  /// devolve `false` e o realce tem de vir do render do núcleo.
  ///
  /// Devolve `true` só quando o efeito foi **de fato** aplicado: a tela usa isso
  /// para não mostrar um toggle ligado que não faz nada.
  Future<bool> definirPresenca({required bool ativa, required double db});

  /// Posição corrente, para a barra de progresso.
  Stream<Duration> get posicao;

  /// Duração do áudio, quando conhecida.
  Stream<Duration?> get duracao;

  /// Estado, para os botões reagirem.
  Stream<EstadoPlayer> get estado;

  /// Libera os recursos.
  Future<void> liberar();
}

/// A implementação real, sobre o `just_audio`.
///
/// O equalizador nativo do Android entra no pipeline **já na construção**: o
/// `just_audio` só aceita efeitos no `AudioPipeline` do `AudioPlayer`.
class JustAudioEngine implements PlayerEngine {
  JustAudioEngine([AudioPlayer? player]) : this._(player, AndroidEqualizer());

  JustAudioEngine._(AudioPlayer? player, AndroidEqualizer equalizador)
      : _equalizador = equalizador,
        _player = player ??
            AudioPlayer(
              audioPipeline:
                  AudioPipeline(androidAudioEffects: [equalizador]),
            );

  final AudioPlayer _player;
  final AndroidEqualizer _equalizador;

  /// As bandas do equalizador são **do aparelho** — a curva que sai delas não é
  /// a de 1,2–5 kHz que o dono validou. Por isso este caminho é opção explícita
  /// na tela, e o padrão é o render do núcleo.
  @override
  Future<bool> definirPresenca({required bool ativa, required double db}) async {
    if (!Platform.isAndroid) {
      return false;
    }
    if (!ativa) {
      await _equalizador.setEnabled(false);
      return false;
    }
    final parametros = await _equalizador.parameters;
    var aplicou = false;
    for (final banda in parametros.bands) {
      final sobrepoe = banda.lowerFrequency <= 5000 && banda.upperFrequency >= 1200;
      if (!sobrepoe) {
        continue;
      }
      await banda.setGain(
        db.clamp(parametros.minDecibels, parametros.maxDecibels),
      );
      aplicou = true;
    }
    if (!aplicou) {
      return false;
    }
    await _equalizador.setEnabled(true);
    return true;
  }

  @override
  Future<void> abrir(String caminho) => _player.setFilePath(caminho);

  @override
  Future<void> tocar() => _player.play();

  @override
  Future<void> pausar() => _player.pause();

  @override
  Future<void> buscar(Duration posicao) => _player.seek(posicao);

  /// **Time-stretch:** o `setSpeed` muda o tempo e **preserva o tom** (o
  /// `just_audio` delega ao mecanismo da plataforma — Sonic no Android,
  /// AVAudioEngine no iOS). Não é preciso mexer no `pitch`.
  @override
  Future<void> definirVelocidade(double fator) => _player.setSpeed(fator);

  @override
  Future<void> definirVolume(double volume) =>
      _player.setVolume(volume.clamp(0.0, 1.0));

  @override
  Future<void> definirLoop(Duration? inicio, Duration? fim) async {
    if (inicio == null || fim == null) {
      await _player.setClip();
      await _player.setLoopMode(LoopMode.off);
      return;
    }
    await _player.setClip(start: inicio, end: fim);
    await _player.setLoopMode(LoopMode.one);
  }

  @override
  Stream<Duration> get posicao => _player.positionStream;

  @override
  Stream<Duration?> get duracao => _player.durationStream;

  @override
  Stream<EstadoPlayer> get estado => _player.playerStateStream.map((s) {
    if (s.processingState == ProcessingState.loading ||
        s.processingState == ProcessingState.buffering) {
      return EstadoPlayer.carregando;
    }
    if (s.processingState == ProcessingState.completed) {
      return EstadoPlayer.concluido;
    }
    return s.playing ? EstadoPlayer.tocando : EstadoPlayer.pausado;
  });

  @override
  Future<void> liberar() => _player.dispose();
}
