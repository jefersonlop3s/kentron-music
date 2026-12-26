import 'dart:async';

import 'package:core_l10n/core_l10n.dart';
import 'package:kentron_app/src/stage/erro_do_nucleo.dart';
import 'package:kentron_app/src/stage/estudo_guiado.dart'
    show batidasDaContagem;
import 'package:kentron_app/src/stage/player_do_estudo.dart';
import 'package:kentron_app/src/stage/player_engine.dart';
import 'package:kentron_app/src/stage/preferencias_da_partitura.dart';
import 'package:material_ui/material_ui.dart';

/// Quem toca a gravação embaixo da Partitura e da Linha do baixo: abre o
/// arquivo, busca, repete um trecho, muda o andamento e conta um compasso antes
/// de retomar. A tela desenha a música; o [PlayerEmbaixo] desenha os controles.
class TocadorDaGravacao extends ChangeNotifier {
  TocadorDaGravacao({required this.criarEngine, this.raiz, this.aoFalharAoGravar})
    : _velocidade = carregarVelocidadeDaPartitura(raiz: raiz);

  final PlayerEngine Function(String caminho) criarEngine;

  /// Raiz do `ajustes.json`; `null` é a pasta do app.
  final String? raiz;

  /// O andamento escolhido não pôde ser guardado: vale agora, some depois.
  final void Function(Object erro)? aoFalharAoGravar;

  PlayerEngine? _motor;
  final List<StreamSubscription<Object?>> _assinaturas =
      <StreamSubscription<Object?>>[];
  bool _tentou = false;
  bool _descartado = false;
  bool _tocando = false;
  Duration _posicao = Duration.zero;
  Duration? _duracao;
  double _velocidade;
  double? _bpm;
  double _inicioS = 0;
  String? _compasso;
  Duration? _inicio;
  Duration? _fim;
  Timer? _tique;
  int? _contagem;
  bool _pedeContagem = false;
  String? _erro;

  bool get tocando => _tocando;
  Duration get posicao => _posicao;
  Duration? get duracao => _duracao;

  /// A posição em segundos, como o motor conta os compassos.
  double get segundos => _posicao.inMicroseconds / 1000000;

  /// O andamento da gravação e o que está valendo; sem o primeiro, não há o que
  /// mudar.
  double? get bpm => _bpm;
  double? get bpmPedido => _bpm == null ? null : _bpm! * _velocidade;
  double get velocidade => _velocidade;

  /// Quantas batidas faltam para o som voltar; `null` fora da contagem.
  int? get contagem => _contagem;
  Duration? get inicio => _inicio;
  Duration? get fim => _fim;
  String? get erro => _erro;

  /// Há o que mostrar embaixo: a gravação abriu, ou se sabe por que não.
  bool get aVista => _motor != null || _erro != null;

  int? get batida => _bpm == null || segundos < _inicioS
      ? null
      : ((segundos - _inicioS) * _bpm! / 60).floor();

  void _avisar() {
    if (!_descartado) notifyListeners();
  }

  void _falhou(Object erro) {
    _erro = '$erro';
    _avisar();
  }

  /// O andamento e o compasso do que está na tela. [inicioS] é o segundo do
  /// primeiro tempo 1.
  void acompanhar({
    required double bpm,
    required String? compasso,
    required double inicioS,
  }) {
    _bpm = bpm.isFinite && bpm > 0 ? bpm : null;
    _compasso = compasso;
    _inicioS = inicioS;
    _avisar();
  }

  Future<void> abrir(String caminho) async {
    if (_tentou || caminho.trim().isEmpty) return;
    _tentou = true;
    PlayerEngine? motor;
    try {
      motor = criarEngine(caminho);
      await motor.abrir(caminho);
      if (_descartado) {
        await motor.liberar();
        return;
      }
      _motor = motor;
      _assinaturas
        ..add(
          motor.posicao.listen((p) {
            _posicao = p;
            _avisar();
          }),
        )
        ..add(
          motor.duracao.listen((d) {
            _duracao = d;
            _avisar();
          }),
        )
        ..add(
          motor.estado.listen((e) {
            if (e == EstadoPlayer.concluido) _pedeContagem = true;
            _tocando = e == EstadoPlayer.tocando;
            _avisar();
          }),
        );
      _avisar();
    } on Object catch (erro) {
      if (motor != null) unawaited(motor.liberar());
      _falhou(erro);
    }
  }

  Future<void> tocarOuPausar() async {
    final motor = _motor;
    if (motor == null) return;
    if (_contagem != null) {
      _pararContagem();
      _avisar();
      return;
    }
    if (_tocando) {
      try {
        await motor.pausar();
        _tocando = false;
        _avisar();
      } on Object catch (erro) {
        _falhou(erro);
      }
      return;
    }
    // Quem busca um ponto ou repete um trecho volta a tocar depois de um
    // compasso de contagem, no andamento em que a gravação vai soar.
    final pedido = bpmPedido;
    if ((_pedeContagem || _fim != null) && pedido != null) {
      _contagem = batidasDaContagem(_compasso);
      _avisar();
      _contar(pedido);
      return;
    }
    await _tocar();
  }

  void _contar(double bpm) {
    _tique = Timer(Duration(milliseconds: (60000 / bpm).round()), () {
      final falta = _contagem! - 1;
      if (falta == 0) {
        _pararContagem();
        unawaited(_tocar());
      } else {
        _contagem = falta;
        _contar(bpm);
      }
      _avisar();
    });
  }

  void _pararContagem() {
    _tique?.cancel();
    _tique = null;
    _contagem = null;
  }

  Future<void> _tocar() async {
    _pedeContagem = false;
    try {
      await _motor?.definirVelocidade(_velocidade);
      await _motor?.tocar();
      _tocando = true;
      _avisar();
    } on Object catch (erro) {
      _falhou(erro);
    }
  }

  Future<void> buscar(Duration quando) async {
    final motor = _motor;
    if (motor == null) return;
    _pararContagem();
    // Dois toques seguidos em “voltar 5 segundos” voltam dez.
    _posicao = quando;
    if (!_tocando) _pedeContagem = true;
    _avisar();
    try {
      await motor.buscar(quando);
    } on Object catch (erro) {
      _falhou(erro);
    }
  }

  /// Silencia para outra tela tocar.
  Future<void> parar() async {
    _pararContagem();
    if (_tocando) await tocarOuPausar();
  }

  /// O primeiro toque marca o começo, o segundo o fim, e o terceiro volta à
  /// música inteira.
  Future<void> marcarTrecho() async {
    if (_inicio != null && _fim != null) {
      _inicio = null;
      _fim = null;
    } else if (_inicio == null || _posicao <= _inicio!) {
      _inicio = _posicao;
    } else {
      _fim = _posicao;
      if (!_tocando) _pedeContagem = true;
    }
    _avisar();
    try {
      await _motor?.definirLoop(_fim == null ? null : _inicio, _fim);
    } on Object catch (erro) {
      _falhou(erro);
    }
  }

  Future<void> definirBpm(double novo) async {
    final daGravacao = _bpm;
    if (daGravacao == null) return;
    _velocidade = (novo / daGravacao).clamp(
      kVelocidadeMinima,
      kVelocidadeMaxima,
    );
    _avisar();
    try {
      await _motor?.definirVelocidade(_velocidade);
    } on Object catch (erro) {
      _falhou(erro);
    }
    try {
      salvarVelocidadeDaPartitura(_velocidade, raiz: raiz);
    } on Object catch (erro) {
      aoFalharAoGravar?.call(erro);
    }
  }

  @override
  void dispose() {
    _descartado = true;
    _tique?.cancel();
    for (final assinatura in _assinaturas) {
      unawaited(assinatura.cancel());
    }
    unawaited(_motor?.pausar());
    unawaited(_motor?.liberar());
    super.dispose();
  }
}

/// O player do Estudo embaixo de outra tela, com o painel do andamento.
class PlayerEmbaixo extends StatefulWidget {
  const PlayerEmbaixo({super.key, required this.tocador});

  final TocadorDaGravacao tocador;

  @override
  State<PlayerEmbaixo> createState() => _PlayerEmbaixoState();
}

class _PlayerEmbaixoState extends State<PlayerEmbaixo> {
  bool _andamento = false;

  @override
  Widget build(BuildContext context) {
    final l10n = CoreL10n.of(context);
    final tocador = widget.tocador;
    return ListenableBuilder(
      listenable: tocador,
      builder: (context, _) {
        if (!tocador.aVista) return const SizedBox.shrink();
        final erro = tocador.erro;
        if (erro != null) {
          return SafeArea(
            top: false,
            minimum: const EdgeInsets.all(16),
            child: FraseDeErro(l10n.scorePlayerError, detalhe: erro),
          );
        }
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            if (_andamento && tocador.bpm != null)
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight:
                      MediaQuery.sizeOf(context).height * parteDoPainelDoEstudo,
                ),
                child: PainelDoEstudo(
                  titulo: l10n.studyTempoTitle,
                  aoFechar: () => setState(() => _andamento = false),
                  child: AjusteDoAndamento(
                    bpm: tocador.bpm!,
                    bpmPedido: tocador.bpmPedido!,
                    aoMudar: tocador.definirBpm,
                  ),
                ),
              ),
            PlayerDoEstudo(
              tocando: tocador.tocando,
              posicao: tocador.posicao,
              duracao: tocador.duracao,
              contagem: tocador.contagem,
              batida: tocador.batida,
              bpm: tocador.bpm,
              bpmPedido: tocador.bpmPedido,
              inicio: tocador.inicio,
              fim: tocador.fim,
              aoTocar: tocador.tocarOuPausar,
              aoBuscar: tocador.buscar,
              aoMarcarTrecho: tocador.marcarTrecho,
              aoAbrirAndamento: () => setState(() => _andamento = !_andamento),
            ),
          ],
        );
      },
    );
  }
}
