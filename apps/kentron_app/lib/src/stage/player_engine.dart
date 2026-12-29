import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart'
    show
        ErrorDescription,
        FlutterError,
        FlutterErrorDetails,
        kIsWeb,
        visibleForTesting;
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
/// O equalizador nativo entra no pipeline **já na construção** (o `just_audio`
/// só aceita efeitos no `AudioPipeline`) — mas **só no Android**: o
/// `AndroidEqualizer` chama métodos que o darwin não implementa e, fora do
/// Android, virava `MissingPluginException` ao abrir o player (medido no macOS
/// em 2026-12-11 — `docs/gaps/2026-12-11-just-audio-equalizador-macos.md`).
class JustAudioEngine implements PlayerEngine {
  /// Cria o motor real. No Android o equalizador entra no pipeline; nas demais
  /// plataformas o player é construído **sem** ele.
  factory JustAudioEngine([AudioPlayer? player]) {
    if (player != null) return JustAudioEngine._(player, null);
    if (!kIsWeb && Platform.isAndroid) {
      final equalizador = AndroidEqualizer();
      return JustAudioEngine._(
        AudioPlayer(
          audioPipeline: AudioPipeline(androidAudioEffects: [equalizador]),
        ),
        equalizador,
      );
    }
    return JustAudioEngine._(AudioPlayer(), null);
  }

  JustAudioEngine._(AudioPlayer? player, AndroidEqualizer? equalizador)
    : _equalizador = equalizador,
      _player = player!;

  final AudioPlayer _player;
  final AndroidEqualizer? _equalizador;

  /// As bandas do equalizador são **do aparelho** — a curva que sai delas não é
  /// a de 1,2–5 kHz que o dono validou. Por isso este caminho é opção explícita
  /// na tela, e o padrão é o render do núcleo.
  @override
  Future<bool> definirPresenca({
    required bool ativa,
    required double db,
  }) async {
    final equalizador = _equalizador;
    if (!Platform.isAndroid || equalizador == null) {
      return false;
    }
    if (!ativa) {
      await equalizador.setEnabled(false);
      return false;
    }
    final parametros = await equalizador.parameters;
    var aplicou = false;
    for (final banda in parametros.bands) {
      final sobrepoe =
          banda.lowerFrequency <= 5000 && banda.upperFrequency >= 1200;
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
    await equalizador.setEnabled(true);
    return true;
  }

  /// Com um trecho marcado, o `just_audio` recarrega a fonte recortada e passa
  /// a contar a posição e a duração **do começo do trecho**. Quem usa o motor
  /// fala sempre em posição da gravação inteira: o desvio se resolve aqui.
  Duration _recorte = Duration.zero;
  bool _recortado = false;
  Duration? _inteira;

  /// O `just_audio_windows` 0.2.4 lê o começo e o fim do recorte no lugar
  /// errado e toca a gravação inteira: no Windows o motor volta ao começo.
  bool _voltaSozinho = !kIsWeb && Platform.isWindows;
  StreamSubscription<Duration>? _laco;

  /// Liga no teste o laço do Windows.
  @visibleForTesting
  set voltaSozinho(bool sim) => _voltaSozinho = sim;

  Future<void> _soltarOLaco() async {
    final laco = _laco;
    _laco = null;
    await laco?.cancel();
  }

  Future<void> _lacoPelaPosicao(Duration? inicio, Duration? fim) async {
    await _soltarOLaco();
    if (inicio == null || fim == null) return;
    final onde = _player.position;
    if (onde < inicio || onde >= fim) await _player.seek(inicio);
    _laco = _player
        .createPositionStream(
          minPeriod: const Duration(milliseconds: 20),
          maxPeriod: const Duration(milliseconds: 50),
        )
        .listen((p) {
          if (p >= fim) unawaited(_player.seek(inicio));
        });
  }

  Duration _noRecorte(Duration naGravacao) =>
      naGravacao > _recorte ? naGravacao - _recorte : Duration.zero;

  @override
  Future<void> abrir(String caminho) {
    _recorte = Duration.zero;
    _recortado = false;
    _inteira = null;
    unawaited(_soltarOLaco());
    return _player.setFilePath(caminho);
  }

  /// O `play()` do `just_audio` só completa quando a reprodução termina ou é
  /// pausada/interrompida (medido no Android em 2026-12-21): aguardá-lo aqui
  /// deixava pendurada a troca de foco do Estudo (`_trocandoFoco` preso, seletor
  /// desabilitado) e as ações que dependiam do início. O contrato deste método é
  /// **começar**; o erro assíncrono do player sobe ao Flutter em vez de sumir.
  @override
  Future<void> tocar() async {
    unawaited(
      _player.play().catchError((Object erro, StackTrace pilha) {
        FlutterError.reportError(
          FlutterErrorDetails(
            exception: erro,
            stack: pilha,
            library: 'kentron_app player',
            context: ErrorDescription('ao tocar o áudio'),
          ),
        );
      }),
    );
  }

  @override
  Future<void> pausar() => _player.pause();

  @override
  Future<void> buscar(Duration posicao) => _player.seek(_noRecorte(posicao));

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
    if (_voltaSozinho) return _lacoPelaPosicao(inicio, fim);
    final onde = _recorte + _player.position;
    if (inicio == null || fim == null) {
      await _player.setLoopMode(LoopMode.off);
      // Sem recorte não há o que desfazer, e recarregar voltava a 0:00.
      if (!_recortado) return;
      _recorte = Duration.zero;
      _recortado = false;
      await _player.setClip();
      _inteira = null;
      await _player.seek(onde);
      return;
    }
    if (!_recortado) _inteira = _player.duration;
    _recorte = inicio;
    _recortado = true;
    await _player.setClip(start: inicio, end: fim);
    await _player.setLoopMode(LoopMode.one);
    await _player.seek(onde < fim ? _noRecorte(onde) : Duration.zero);
  }

  @override
  Stream<Duration> get posicao =>
      _player.positionStream.map((p) => p + _recorte);

  @override
  Stream<Duration?> get duracao =>
      _player.durationStream.map((d) => _recortado ? _inteira ?? d : d);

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
  Future<void> liberar() async {
    await _soltarOLaco();
    await _player.dispose();
  }
}
