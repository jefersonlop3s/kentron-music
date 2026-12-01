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
class JustAudioEngine implements PlayerEngine {
  JustAudioEngine([AudioPlayer? player]) : _player = player ?? AudioPlayer();

  final AudioPlayer _player;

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
