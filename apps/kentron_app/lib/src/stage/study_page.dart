import 'dart:async';

import 'package:core_l10n/core_l10n.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/cifra_renderizada.dart';
import 'package:kentron_app/src/stage/player_engine.dart';
import 'package:material_ui/material_ui.dart';

/// As velocidades do estudo (com trava de tom) — do mais rápido ao mais lento.
const velocidadesDeEstudo = <double>[1.0, 0.9, 0.8, 0.75];

/// Cria o motor real (`just_audio`) do estudo. Função de topo para a tela
/// receber um dublê nos testes — o default toca som de verdade.
PlayerEngine criarEngineJustAudio(String caminho) => JustAudioEngine();

/// A tela de **Estudo**: toca a **gravação** com velocidade que preserva o tom,
/// loop A-B e metrônomo no compasso.
///
/// O mixer de stems (e o mixdown que o alimentava) saiu em 2026-12-02: a
/// separação de 6 stems do Demucs não isola instrumento — medido no acervo do
/// dono, o piano saiu **quase mudo** (−48,7 dB contra ≈ −19 dos outros) e o
/// baixo carrega a **voz**. Enquanto isso não muda, um mixer que finge separar é
/// pior que não ter: o GAP está aberto e o Estudo toca o que a gravação tem.
///
/// O que fica é o que o dono pediu: *"se o player só tocasse a música com a cifra
/// renderizada, já era de grande valia"*.
class StudyPage extends StatefulWidget {
  const StudyPage({
    super.key,
    required this.titulo,
    required this.mix,
    this.bpm,
    this.cifra,
    this.criarEngine = criarEngineJustAudio,
  });

  /// Título da obra, para o cabeçalho.
  final String titulo;

  /// O **áudio importado** — o único player do estudo.
  final String mix;

  /// O andamento lido pelo motor, em BPM. É o **único** dado de tempo que a
  /// tela usa: o pulso pisca a cada batida e o número aparece ao lado.
  ///
  /// O **compasso** (3/4, 4/4, 6/8) **não** entra: enquanto o usuário não puder
  /// indicá-lo (GAP de 2026-12-02), desenhar as batidas do compasso seria afirmar
  /// um dado que não temos. Sem compasso, o pulso é regular, sem acento de barra.
  final double? bpm;

  /// A **cifra da obra**, quando existe: o Estudo mostra a cifra embaixo do
  /// transporte — é o que o músico espera da tela (dono, 2026-12-02).
  final SongDetail? cifra;

  /// Cria o player único; os testes injetam um dublê (sem som).
  final PlayerEngine Function(String caminho) criarEngine;

  @override
  State<StudyPage> createState() => _StudyPageState();
}

class _StudyPageState extends State<StudyPage> {
  PlayerEngine? _player;
  final List<StreamSubscription<Object?>> _assinaturas =
      <StreamSubscription<Object?>>[];
  bool _tocando = false;
  Duration _posicao = Duration.zero;
  Duration? _duracao;
  double _velocidade = 1.0;
  Duration? _loopA;
  Duration? _loopB;
  String? _erro;

  @override
  void initState() {
    super.initState();
    unawaited(_inicializar());
  }

  Future<void> _inicializar() async {
    try {
      final motor = widget.criarEngine(widget.mix);
      await motor.abrir(widget.mix);
      _player = motor;
    } on Object catch (erro) {
      if (mounted) setState(() => _erro = '$erro');
      return;
    }
    final motor = _player!;
    _assinaturas
      ..add(motor.posicao.listen((p) {
        if (mounted) setState(() => _posicao = p);
      }))
      ..add(motor.duracao.listen((d) {
        if (mounted) setState(() => _duracao = d);
      }))
      ..add(motor.estado.listen((e) {
        if (!mounted) return;
        setState(() => _tocando = e == EstadoPlayer.tocando);
      }));
  }

  @override
  void dispose() {
    for (final assinatura in _assinaturas) {
      unawaited(assinatura.cancel());
    }
    unawaited(_player?.pausar());
    unawaited(_player?.liberar());
    super.dispose();
  }

  Future<void> _alternarPlay() async {
    final motor = _player;
    if (motor == null) return;
    if (_tocando) {
      await motor.pausar();
      if (mounted) setState(() => _tocando = false);
      return;
    }
    await motor.definirVelocidade(_velocidade);
    await motor.tocar();
    if (mounted) setState(() => _tocando = true);
  }

  Future<void> _buscar(Duration posicao) async => _player?.buscar(posicao);

  Future<void> _mudarVelocidade(double fator) async {
    setState(() => _velocidade = fator);
    await _player?.definirVelocidade(fator);
  }

  Future<void> _marcarLoopA() async {
    setState(() => _loopA = _posicao);
    await _aplicarLoop();
  }

  Future<void> _marcarLoopB() async {
    setState(() => _loopB = _posicao);
    await _aplicarLoop();
  }

  Future<void> _limparLoop() async {
    setState(() {
      _loopA = null;
      _loopB = null;
    });
    await _aplicarLoop();
  }

  Future<void> _aplicarLoop() async {
    final inicio = _loopA;
    final fim = _loopB;
    final valido = inicio != null && fim != null && fim > inicio;
    await _player?.definirLoop(valido ? inicio : null, valido ? fim : null);
  }

  /// O índice da batida corrente no compasso, para o metrônomo (F3.3). `null`
  /// quando o motor abstém do compasso — a tela não inventa um pulso.
  /// O índice da batida corrente (contínuo, sem módulo): serve para a tela saber
  /// **quando** piscar, não para dizer em que tempo do compasso está.
  int? get _batidaCorrente {
    final bpm = widget.bpm;
    if (bpm == null || bpm <= 0) return null;
    final segundos = _posicao.inMilliseconds / 1000.0;
    return (segundos * bpm / 60.0).floor();
  }

  @override
  Widget build(BuildContext context) {
    final CoreL10n l10n = CoreL10n.of(context);
    final cores = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text('${l10n.studyTitle} · ${widget.titulo}')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          if (_erro != null) Text(_erro!, style: TextStyle(color: cores.error)),
          _Transporte(
            l10n: l10n,
            tocando: _tocando,
            posicao: _posicao,
            duracao: _duracao,
            velocidade: _velocidade,
            loopA: _loopA,
            loopB: _loopB,
            batidaCorrente: _batidaCorrente,
            bpm: widget.bpm,
            time: widget.cifra?.time,
            aoAlternarPlay: _alternarPlay,
            aoBuscar: _buscar,
            aoMudarVelocidade: _mudarVelocidade,
            aoMarcarA: _marcarLoopA,
            aoMarcarB: _marcarLoopB,
            aoLimparLoop: _limparLoop,
          ),
          const SizedBox(height: 24),
          if (widget.cifra != null) ...<Widget>[
            CifraRenderizada(cifra: widget.cifra!),
            const SizedBox(height: 24),
          ],
          // Fail-loud do que **não** está no produto: o laboratório de stems
          // saiu do Estudo e o motivo está registrado, não escondido.
          Text(
            l10n.studyStemsGap,
            style: Theme.of(context)
                .textTheme
                .bodySmall
                ?.copyWith(color: cores.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

class _Transporte extends StatelessWidget {
  const _Transporte({
    required this.l10n,
    required this.tocando,
    required this.posicao,
    required this.duracao,
    required this.velocidade,
    required this.loopA,
    required this.loopB,
    required this.batidaCorrente,
    required this.bpm,
    this.time,
    required this.aoAlternarPlay,
    required this.aoBuscar,
    required this.aoMudarVelocidade,
    required this.aoMarcarA,
    required this.aoMarcarB,
    required this.aoLimparLoop,
  });

  final CoreL10n l10n;
  final bool tocando;
  final Duration posicao;
  final Duration? duracao;
  final double velocidade;
  final Duration? loopA;
  final Duration? loopB;
  final int? batidaCorrente;
  final double? bpm;
  final String? time;
  final VoidCallback aoAlternarPlay;
  final ValueChanged<Duration> aoBuscar;
  final ValueChanged<double> aoMudarVelocidade;
  final VoidCallback aoMarcarA;
  final VoidCallback aoMarcarB;
  final VoidCallback aoLimparLoop;

  @override
  Widget build(BuildContext context) {
    final total = duracao ?? Duration.zero;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        // O pulso: **um** indicador que pisca a cada batida do andamento, com o
        // BPM ao lado. Sem as bolinhas do compasso — elas afirmavam 3/4, 4/4 ou
        // 6/8 que o motor (e o usuário) ainda não podem garantir.
        Row(
          children: <Widget>[
            _Pulso(batida: batidaCorrente),
            const SizedBox(width: 8),
            Text(
              // O compasso aparece **só quando é conhecido**: o do motor
              // confiável ou o que o usuário indicou (`{time}` da obra).
              [
                if (bpm != null) '${bpm!.round()} BPM' else l10n.audioImportNoReading,
                if (time != null) time,
              ].join(' · '),
              style: Theme.of(context).textTheme.labelLarge,
            ),
          ],
        ),
        Slider(
          value: posicao.inMilliseconds.clamp(0, total.inMilliseconds).toDouble(),
          max: total.inMilliseconds > 0 ? total.inMilliseconds.toDouble() : 1,
          onChanged: total.inMilliseconds > 0
              ? (v) => aoBuscar(Duration(milliseconds: v.round()))
              : null,
        ),
        Row(
          children: <Widget>[
            IconButton(
              iconSize: 40,
              icon: Icon(tocando ? Icons.pause_circle : Icons.play_circle),
              tooltip: tocando ? l10n.studyPause : l10n.studyPlay,
              onPressed: aoAlternarPlay,
            ),
            const SizedBox(width: 8),
            Text(l10n.studySpeed),
            const SizedBox(width: 8),
            for (final fator in velocidadesDeEstudo)
              Padding(
                padding: const EdgeInsets.only(right: 4),
                child: ChoiceChip(
                  label: Text('$fator×'),
                  selected: velocidade == fator,
                  onSelected: (_) => aoMudarVelocidade(fator),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: <Widget>[
            TextButton(onPressed: aoMarcarA, child: const Text('A')),
            TextButton(onPressed: aoMarcarB, child: const Text('B')),
            Text(
              loopA == null || loopB == null
                  ? l10n.studyLoop
                  : '${l10n.studyLoop}: ${_mmss(loopA!)}–${_mmss(loopB!)}',
            ),
            if (loopA != null || loopB != null)
              IconButton(
                tooltip: l10n.acaoCancelar,
                icon: const Icon(Icons.close, size: 18),
                onPressed: aoLimparLoop,
              ),
          ],
        ),
      ],
    );
  }
}

/// Um indicador que pisca a cada batida — "tic-tac" visual, sem compasso.
class _Pulso extends StatelessWidget {
  const _Pulso({required this.batida});

  final int? batida;

  @override
  Widget build(BuildContext context) {
    final cores = Theme.of(context).colorScheme;
    // Pisca no **início** de cada batida: o indicador acende quando o número
    // muda. Sem acento de barra: não sabemos onde começa o compasso.
    final aceso = batida != null && batida!.isEven;
    return Container(
      width: 14,
      height: 14,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: batida == null
            ? cores.outlineVariant
            : (aceso ? cores.primary : cores.outline),
      ),
    );
  }
}

String _mmss(Duration d) {
  final minutos = d.inMinutes;
  final segundos = d.inSeconds % 60;
  return '$minutos:${segundos.toString().padLeft(2, '0')}';
}
