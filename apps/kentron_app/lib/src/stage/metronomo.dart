import 'dart:async';

/// Decide **quando** o clique toca, a partir da posição do player.
///
/// O `just_audio` publica a posição de forma **grossa** (~200 ms) — esperar por
/// ela atrasaria o clique. Entre duas atualizações a posição é **interpolada**
/// pelo tempo decorrido × velocidade, e a batida é contada na **posição de
/// mídia** com o BPM **detectado**: mudar a velocidade muda o intervalo em tempo
/// de relógio (60 / BPM efetivo), não a batida na gravação.
class Metronomo {
  Metronomo({required this.aoClique, DateTime Function()? relogio})
    : _relogio = relogio ?? DateTime.now;

  /// Chamado uma vez por batida.
  final void Function() aoClique;
  final DateTime Function() _relogio;

  Duration _base = Duration.zero;
  DateTime? _instante;
  double _velocidade = 1.0;
  int? _ultima;

  /// Ancora a posição conhecida no instante atual (play, seek, troca de BPM).
  void sincronizar(Duration posicao, double bpm) {
    _base = posicao;
    _instante = _relogio();
    _ultima = bpm > 0 ? _batida(posicao.inMicroseconds / 1e6, bpm) : null;
  }

  /// Troca a velocidade **a partir de agora**: a posição de mídia já decorrida
  /// é congelada na base, senão o novo fator reescalaria o passado.
  void definirVelocidade(double fator) {
    final instante = _instante;
    if (instante != null) {
      final decorrido =
          _relogio().difference(instante).inMicroseconds / 1e6 * _velocidade;
      _base += Duration(microseconds: (decorrido * 1e6).round());
      _instante = _relogio();
    }
    _velocidade = fator;
  }

  void parar() => _instante = null;

  /// Chamado a cada tique do relógio; `true` quando cruzou uma batida.
  bool aoTick(double bpm) {
    final instante = _instante;
    if (instante == null || bpm <= 0) return false;
    final decorrido = _relogio().difference(instante).inMicroseconds / 1e6;
    final segundos = _base.inMicroseconds / 1e6 + decorrido * _velocidade;
    final batida = _batida(segundos, bpm);
    if (_ultima == null) {
      _ultima = batida;
      return false;
    }
    if (batida != _ultima) {
      _ultima = batida;
      aoClique();
      return true;
    }
    return false;
  }

  static int _batida(double segundos, double bpm) => (segundos * bpm / 60.0).floor();
}

/// Liga/desliga o tique de 5 ms (o relógio que interpola a posição).
class RelogioDoClique {
  RelogioDoClique({required this.aoTick, this.intervalo = const Duration(milliseconds: 5)});

  final void Function() aoTick;
  final Duration intervalo;
  Timer? _timer;

  bool get ativo => _timer != null;

  void iniciar() {
    if (_timer != null) return;
    _timer = Timer.periodic(intervalo, (_) => aoTick());
  }

  void parar() {
    _timer?.cancel();
    _timer = null;
  }
}
