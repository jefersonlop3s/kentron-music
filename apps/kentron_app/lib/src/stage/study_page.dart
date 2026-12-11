import 'dart:async';

import 'package:core_l10n/core_l10n.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:kentron_app/src/stage/acordes_no_tempo.dart';
import 'package:kentron_app/src/stage/cifra_renderizada.dart';
import 'package:kentron_app/src/stage/sistemas_de_notacao.dart';
import 'package:kentron_app/src/stage/clique_player.dart';
import 'package:kentron_app/src/stage/metronomo.dart';
import 'package:kentron_app/src/stage/player_engine.dart';
import 'package:material_ui/material_ui.dart';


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
    this.acordes = const <TrechoAcorde>[],
    this.cliquePlayer,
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

  /// Os **acordes no tempo** do relatório do motor: alimentam a faixa do
  /// "agora × depois" (revisão do dono, 2026-12-11). Vazio = o motor absteve;
  /// a faixa não aparece e a tela não inventa acorde.
  final List<TrechoAcorde> acordes;

  /// O clique do metrônomo; os testes injetam um dublê (sem som).
  final CliquePlayer? cliquePlayer;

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
  /// O andamento **pedido** (o play segue este BPM; a velocidade é derivada).
  /// `null` quando o motor abstém do andamento.
  double? _bpmEfetivo;

  bool _cliqueLigado = false;
  Metronomo? _metronomo;
  RelogioDoClique? _relogio;
  CliquePlayer? _cliquePlayer;
  Duration? _loopA;
  Duration? _loopB;
  String? _erro;
  SistemaDeNotacao _sistema = SistemaDeNotacao.common;

  @override
  void initState() {
    super.initState();
    // O andamento pedido nasce com o detectado — e **antes** do build, senão o
    // controle de BPM e o clique nascem desabilitados.
    _bpmEfetivo = widget.bpm;
    carregarSistema().then((valor) {
      if (mounted) setState(() => _sistema = valor);
    });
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
    _relogio?.parar();
    unawaited(_cliquePlayer?.liberar());
    unawaited(_player?.pausar());
    unawaited(_player?.liberar());
    super.dispose();
  }

  /// A velocidade que faz a gravação soar no BPM pedido: `pedido / detectado`.
  /// O `setSpeed` do player preserva o tom (time-stretch).
  double get _fatorDeVelocidade {
    final detectado = widget.bpm;
    final pedido = _bpmEfetivo;
    if (detectado == null || detectado <= 0 || pedido == null) return 1.0;
    return (pedido / detectado).clamp(0.5, 2.0);
  }

  Future<void> _alternarPlay() async {
    final motor = _player;
    if (motor == null) return;
    if (_tocando) {
      await motor.pausar();
      _relogio?.parar();
      _metronomo?.parar();
      if (mounted) setState(() => _tocando = false);
      return;
    }
    await motor.definirVelocidade(_fatorDeVelocidade);
    await motor.tocar();
    if (mounted) setState(() => _tocando = true);
    _ligarCliqueSePreciso();
  }

  /// O relógio do clique: só existe quando o clique está ligado e tocando.
  void _ligarCliqueSePreciso() {
    final bpm = widget.bpm;
    if (!_cliqueLigado || bpm == null || bpm <= 0) return;
    _metronomo ??= Metronomo(aoClique: () => _cliquePlayer?.tocar());
    final metronomo = _metronomo!;
    metronomo
      ..sincronizar(_posicao, bpm)
      ..definirVelocidade(_fatorDeVelocidade);
    _relogio ??= RelogioDoClique(aoTick: () => metronomo.aoTick(bpm));
    _relogio!.iniciar();
  }

  Future<void> _alternarClique(bool ligado) async {
    if (ligado) {
      _cliquePlayer ??= widget.cliquePlayer ?? JustAudioClique();
      await _cliquePlayer!.preparar();
    }
    if (mounted) setState(() => _cliqueLigado = ligado);
    if (!ligado) {
      _relogio?.parar();
      _metronomo?.parar();
      return;
    }
    if (_tocando) _ligarCliqueSePreciso();
  }

  Future<void> _definirBpm(double bpm) async {
    final novo = bpm.clamp(30.0, 300.0);
    setState(() => _bpmEfetivo = novo);
    await _player?.definirVelocidade(_fatorDeVelocidade);
    _metronomo
      ?..sincronizar(_posicao, widget.bpm ?? 0)
      ..definirVelocidade(_fatorDeVelocidade);
  }

  Future<void> _buscar(Duration posicao) async {
    await _player?.buscar(posicao);
    _metronomo
      ?..sincronizar(posicao, widget.bpm ?? 0)
      ..definirVelocidade(_fatorDeVelocidade);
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
            bpmEfetivo: _bpmEfetivo,
            cliqueLigado: _cliqueLigado,
            loopA: _loopA,
            loopB: _loopB,
            batidaCorrente: _batidaCorrente,
            bpm: widget.bpm,
            time: widget.cifra?.time,
            aoAlternarPlay: _alternarPlay,
            aoBuscar: _buscar,
            aoDefinirBpm: _definirBpm,
            aoAlternarClique: _alternarClique,
            aoMarcarA: _marcarLoopA,
            aoMarcarB: _marcarLoopB,
            aoLimparLoop: _limparLoop,
          ),
          if (widget.acordes.isNotEmpty) ...<Widget>[
            const SizedBox(height: 12),
            _FaixaDoAgora(
              acordes: widget.acordes,
              posicao: _posicao,
              l10n: l10n,
            ),
          ],
          const SizedBox(height: 24),
          if (widget.cifra != null) ...<Widget>[
            CifraRenderizada(cifra: widget.cifra!, sistema: _sistema),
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
    required this.bpmEfetivo,
    required this.cliqueLigado,
    required this.loopA,
    required this.loopB,
    required this.batidaCorrente,
    required this.bpm,
    this.time,
    required this.aoAlternarPlay,
    required this.aoBuscar,
    required this.aoDefinirBpm,
    required this.aoAlternarClique,
    required this.aoMarcarA,
    required this.aoMarcarB,
    required this.aoLimparLoop,
  });

  final CoreL10n l10n;
  final bool tocando;
  final Duration posicao;
  final Duration? duracao;
  final double? bpmEfetivo;
  final bool cliqueLigado;
  final Duration? loopA;
  final Duration? loopB;
  final int? batidaCorrente;
  final double? bpm;
  final String? time;
  final VoidCallback aoAlternarPlay;
  final ValueChanged<Duration> aoBuscar;
  final ValueChanged<double> aoDefinirBpm;
  final ValueChanged<bool> aoAlternarClique;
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
            if (time != null)
              Text(
                // O compasso aparece **só quando é conhecido**: o do motor
                // confiável ou o que o usuário indicou (`{time}` da obra). O
                // BPM fica no controle de andamento, abaixo — um lugar só.
                time!,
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
            Text(l10n.studyTempo),
            const SizedBox(width: 8),
            IconButton(
              tooltip: l10n.studyBpmMenos,
              icon: const Icon(Icons.remove),
              onPressed: bpmEfetivo == null
                  ? null
                  : () => aoDefinirBpm((bpmEfetivo! - 1).roundToDouble()),
            ),
            Text(
              bpmEfetivo == null
                  ? l10n.audioImportNoReading
                  : '${bpmEfetivo!.round()} BPM',
            ),
            IconButton(
              tooltip: l10n.studyBpmMais,
              icon: const Icon(Icons.add),
              onPressed: bpmEfetivo == null
                  ? null
                  : () => aoDefinirBpm((bpmEfetivo! + 1).roundToDouble()),
            ),
            TextButton(
              onPressed: bpmEfetivo == null
                  ? null
                  : () => aoDefinirBpm(bpmEfetivo! / 2),
              child: const Text('÷2'),
            ),
            TextButton(
              onPressed: bpmEfetivo == null
                  ? null
                  : () => aoDefinirBpm(bpmEfetivo! * 2),
              child: const Text('×2'),
            ),
            IconButton(
              tooltip: l10n.studyClick,
              isSelected: cliqueLigado,
              icon: Icon(cliqueLigado ? Icons.volume_up : Icons.volume_off),
              onPressed: bpm == null ? null : () => aoAlternarClique(!cliqueLigado),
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


/// A faixa do **agora × depois**: o acorde que soa e a próxima mudança, lidos
/// do relatório do motor pelo tempo do player. É a contagem que o dono pediu
/// (2026-12-11) — o acorde anda na linha do tempo, num bloco só.
class _FaixaDoAgora extends StatelessWidget {
  const _FaixaDoAgora({
    required this.acordes,
    required this.posicao,
    required this.l10n,
  });

  final List<TrechoAcorde> acordes;
  final Duration posicao;
  final CoreL10n l10n;

  @override
  Widget build(BuildContext context) {
    final segundos = posicao.inMilliseconds / 1000.0;
    final agora = acordeEm(acordes, segundos);
    final depois = proximoAcorde(acordes, segundos);
    if (agora == null && depois == null) return const SizedBox.shrink();
    final cores = Theme.of(context).colorScheme;
    return Row(
      children: <Widget>[
        Text(
          l10n.stageNow.toUpperCase(),
          style: KentronType.labelSm.copyWith(
            color: cores.onSurfaceVariant,
            letterSpacing: 1.0,
            fontSize: 10,
          ),
        ),
        const SizedBox(width: 8),
        Text(
          agora?.acorde ?? '—',
          style: KentronType.notationMd.copyWith(
            color: cores.secondary,
            fontSize: 24,
          ),
        ),
        const SizedBox(width: 16),
        const Icon(Icons.arrow_forward, size: 14, color: KentronColors.outline),
        const SizedBox(width: 8),
        Text(
          l10n.stageAfter.toUpperCase(),
          style: KentronType.labelSm.copyWith(
            color: cores.onSurfaceVariant,
            letterSpacing: 1.0,
            fontSize: 10,
          ),
        ),
        const SizedBox(width: 8),
        if (depois != null)
          Text(
            '${depois.acorde.acorde} · ${depois.faltamS.toStringAsFixed(1)} s',
            style: KentronType.labelMd.copyWith(
              color: cores.primary,
              fontSize: 13,
            ),
          )
        else
          Text('—', style: KentronType.labelMd.copyWith(color: cores.outline)),
      ],
    );
  }
}
