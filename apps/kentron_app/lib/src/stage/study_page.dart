import 'dart:async';

import 'package:core_l10n/core_l10n.dart';
import 'package:kentron_app/src/stage/player_engine.dart';
import 'package:material_ui/material_ui.dart';

/// Um canal do mixer do Estudo: o nome (já localizado), o caminho do stem e o
/// motor que o toca.
class CanalDeEstudo {
  CanalDeEstudo({required this.nome, required this.caminho, required this.engine});

  final String nome;
  final String caminho;
  final PlayerEngine engine;

  /// Volume do fader (0..1), antes de solo/mute.
  double volume = 1.0;
  bool mudo = false;
  bool solo = false;
}

/// Cria o motor real (`just_audio`) para um caminho. Existe como função de topo
/// para a tela receber um dublê nos testes — o default toca som de verdade.
PlayerEngine criarEngineJustAudio(String caminho) => JustAudioEngine();

/// As velocidades que o Estudo oferece (F3.1) — desacelerar para estudar.
const velocidadesDeEstudo = <double>[1.0, 0.9, 0.8, 0.75];

/// A tela de **Estudo** (E-005 F3): toca a gravação **por stems**, com mixer
/// (solo/mute/fader), velocidade com trava de tom e metrônomo no compasso do
/// motor. Os stems vêm da separação (F2); o compasso, do relatório do motor.
class StudyPage extends StatefulWidget {
  const StudyPage({
    super.key,
    required this.titulo,
    required this.stems,
    this.compassoS,
    this.batidas,
    this.criarEngine = criarEngineJustAudio,
  });

  /// Título da obra, para o cabeçalho.
  final String titulo;

  /// Os stems: nome já localizado → caminho do arquivo.
  final List<({String nome, String caminho})> stems;

  /// A duração da barra (do motor), para o metrônomo. `null` = motor abstém.
  final double? compassoS;

  /// As batidas por compasso (do motor).
  final int? batidas;

  /// Cria um motor por stem; os testes injetam um dublê (sem som).
  final PlayerEngine Function(String caminho) criarEngine;

  @override
  State<StudyPage> createState() => _StudyPageState();
}

class _StudyPageState extends State<StudyPage> {
  late final List<CanalDeEstudo> _canais = <CanalDeEstudo>[
    for (final stem in widget.stems)
      CanalDeEstudo(
        nome: stem.nome,
        caminho: stem.caminho,
        engine: widget.criarEngine(stem.caminho),
      ),
  ];

  final List<StreamSubscription<Object?>> _assinaturas = <StreamSubscription<Object?>>[];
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
    if (_canais.isEmpty) return;
    try {
      for (final canal in _canais) {
        await canal.engine.abrir(canal.caminho);
      }
    } on Object catch (erro) {
      if (mounted) setState(() => _erro = '$erro');
      return;
    }
    // A UI segue o PRIMEIRO canal (o "mestre"); o transporte vale para todos.
    final mestre = _canais.first.engine;
    _assinaturas
      ..add(mestre.posicao.listen((p) {
        if (mounted) setState(() => _posicao = p);
      }))
      ..add(mestre.duracao.listen((d) {
        if (mounted) setState(() => _duracao = d);
      }))
      ..add(mestre.estado.listen((e) {
        if (!mounted) return;
        setState(() {
          _tocando = e == EstadoPlayer.tocando;
        });
      }));
    _aplicarVolumes();
  }

  @override
  void dispose() {
    for (final assinatura in _assinaturas) {
      unawaited(assinatura.cancel());
    }
    for (final canal in _canais) {
      unawaited(canal.engine.liberar());
    }
    super.dispose();
  }

  bool get _algumSolo => _canais.any((c) => c.solo);

  /// Aplica solo/mute/fader a cada canal (o volume efetivo é o do fader, zerado
  /// quando mudo — e quando outro canal está em solo).
  void _aplicarVolumes() {
    for (final canal in _canais) {
      final ativo = !canal.mudo && (!_algumSolo || canal.solo);
      unawaited(canal.engine.definirVolume(ativo ? canal.volume : 0.0));
    }
  }

  Future<void> _alternarPlay() async {
    if (_tocando) {
      for (final canal in _canais) {
        await canal.engine.pausar();
      }
    } else {
      for (final canal in _canais) {
        await canal.engine.definirVelocidade(_velocidade);
        await canal.engine.tocar();
      }
    }
    if (mounted) setState(() => _tocando = !_tocando);
  }

  Future<void> _buscar(Duration posicao) async {
    for (final canal in _canais) {
      await canal.engine.buscar(posicao);
    }
  }

  Future<void> _mudarVelocidade(double fator) async {
    setState(() => _velocidade = fator);
    for (final canal in _canais) {
      await canal.engine.definirVelocidade(fator);
    }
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
    for (final canal in _canais) {
      await canal.engine.definirLoop(valido ? inicio : null, valido ? fim : null);
    }
  }

  /// O índice da batida corrente no compasso, para o metrônomo (F3.3). `null`
  /// quando o motor abstém do compasso — a tela não inventa um pulso.
  int? get _batidaCorrente {
    final compassoS = widget.compassoS;
    final batidas = widget.batidas;
    if (compassoS == null || batidas == null || batidas <= 0 || compassoS <= 0) {
      return null;
    }
    final porBatida = compassoS / batidas;
    return ((_posicao.inMilliseconds / 1000.0) / porBatida).floor() % batidas;
  }

  @override
  Widget build(BuildContext context) {
    final CoreL10n l10n = CoreL10n.of(context);
    return Scaffold(
      appBar: AppBar(title: Text('${l10n.studyTitle} · ${widget.titulo}')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          if (_erro != null)
            Text(_erro!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          if (_canais.isEmpty) Text(l10n.studyNoStems),
          if (_canais.isNotEmpty) ...<Widget>[
            _Transporte(
              l10n: l10n,
              tocando: _tocando,
              posicao: _posicao,
              duracao: _duracao,
              velocidade: _velocidade,
              loopA: _loopA,
              loopB: _loopB,
              batidaCorrente: _batidaCorrente,
              batidas: widget.batidas,
              aoAlternarPlay: _alternarPlay,
              aoBuscar: _buscar,
              aoMudarVelocidade: _mudarVelocidade,
              aoMarcarA: _marcarLoopA,
              aoMarcarB: _marcarLoopB,
              aoLimparLoop: _limparLoop,
            ),
            const SizedBox(height: 16),
            Text(l10n.studyMixer, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            for (final canal in _canais)
              _CanalDoMixer(
                canal: canal,
                aoMudar: (volume) {
                  setState(() => canal.volume = volume);
                  _aplicarVolumes();
                },
                aoAlternarMudo: () {
                  setState(() => canal.mudo = !canal.mudo);
                  _aplicarVolumes();
                },
                aoAlternarSolo: () {
                  setState(() => canal.solo = !canal.solo);
                  _aplicarVolumes();
                },
              ),
          ],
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
    required this.batidas,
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
  final int? batidas;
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
        // Metrônomo (F3.3): o pulso do compasso do motor — ou a abstenção.
        Row(
          children: <Widget>[
            for (int i = 0; i < (batidas ?? 0); i++)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: CircleAvatar(
                  radius: i == batidaCorrente ? 9 : 6,
                  backgroundColor: i == batidaCorrente
                      ? Theme.of(context).colorScheme.primary
                      : Theme.of(context).disabledColor,
                ),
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
                icon: const Icon(Icons.close, size: 18),
                onPressed: aoLimparLoop,
              ),
          ],
        ),
      ],
    );
  }
}

class _CanalDoMixer extends StatelessWidget {
  const _CanalDoMixer({
    required this.canal,
    required this.aoMudar,
    required this.aoAlternarMudo,
    required this.aoAlternarSolo,
  });

  final CanalDeEstudo canal;
  final ValueChanged<double> aoMudar;
  final VoidCallback aoAlternarMudo;
  final VoidCallback aoAlternarSolo;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        SizedBox(width: 90, child: Text(canal.nome)),
        IconButton(
          icon: Icon(canal.mudo ? Icons.volume_off : Icons.volume_up, size: 20),
          onPressed: aoAlternarMudo,
        ),
        IconButton(
          icon: Icon(canal.solo ? Icons.headphones : Icons.headphones_outlined, size: 20),
          onPressed: aoAlternarSolo,
        ),
        Expanded(
          child: Slider(
            value: canal.volume,
            onChanged: aoMudar,
          ),
        ),
      ],
    );
  }
}

String _mmss(Duration d) {
  final minutos = d.inMinutes;
  final segundos = d.inSeconds % 60;
  return '$minutos:${segundos.toString().padLeft(2, '0')}';
}
