import 'dart:async';

import 'package:core_l10n/core_l10n.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/bass_chart.dart';
import 'package:kentron_app/src/stage/daw_grid.dart';
import 'package:kentron_app/src/stage/drum_chart.dart';
import 'package:kentron_app/src/stage/mix_do_estudo.dart';
import 'package:kentron_app/src/stage/player_engine.dart';
import 'package:material_ui/material_ui.dart';

/// Um canal do mixer do Estudo: o nome (já localizado), o caminho do stem e o
/// motor que o toca.
class CanalDeEstudo {
  CanalDeEstudo({
    required this.nome,
    required this.caminho,
    bool mudoInicial = false,
  }) : mudo = mudoInicial,
       mudoPorDesign = mudoInicial;

  final String nome;
  final String caminho;

  /// Volume do fader (0..1), antes de solo/mute.
  double volume = 1.0;
  bool mudo;
  bool solo = false;

  /// O mute **de fábrica** (o click entra mudo). Não conta como "o usuário mexeu
  /// no mixer": sem isso o Estudo renderizava um mixdown logo ao abrir e o dono
  /// nunca ouvia a gravação — medido no uso real de 2026-12-02.
  final bool mudoPorDesign;
}

/// Cria o motor real (`just_audio`) para um caminho. Existe como função de topo
/// para a tela receber um dublê nos testes — o default toca som de verdade.
PlayerEngine criarEngineJustAudio(String caminho) => JustAudioEngine();

/// O envelope de um arquivo pelo motor (E-005 F3.4). Função de topo pelo mesmo
/// motivo: a tela recebe um dublê nos testes.
Future<List<double>> picosDoArquivo(String caminho, int baldes) =>
    picosDoAudio(caminho: caminho, baldes: baldes);

/// Os golpes de bateria de um stem pelo motor (E-005 F3.4).
Future<List<GolpePeca>> golpesDoArquivo(String caminho) =>
    mapearPecas(caminho: caminho);

/// As três leituras do Estudo (F3.4): a **grade** multitrack, o **baixo** em
/// clave de fá e a **bateria** por peça.
enum ModoDoEstudo { grade, baixo, bateria }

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
    this.mix,
    this.compassoS,
    this.batidas,
    this.baixo = const <BaixoTrecho>[],
    this.caminhoDaBateria,
    this.criarEngine = criarEngineJustAudio,
    this.mixar = mixarStemsNaBiblioteca,
    this.carregarPicos = picosDoArquivo,
    this.mapearBateria = golpesDoArquivo,
  });

  /// Título da obra, para o cabeçalho.
  final String titulo;

  /// O **áudio importado** (o mix). É o que toca por padrão: seis stems tocados
  /// por seis players sem clock comum produziam *flam* — medido no uso real de
  /// 2026-12-01 ("só bateria, voz grave, meia velocidade"). Os stems entram
  /// **só** quando o mixer pede (solo/mute), e entram juntos.
  final String? mix;

  /// Os stems: nome já localizado → caminho do arquivo (`mudo` desliga o canal
  /// já na abertura — o **click** entra mudo, para não somar um pulso grave ao
  /// material que o músico está estudando).
  final List<({String nome, String caminho, bool mudo})> stems;

  /// A duração da barra (do motor), para o metrônomo. `null` = motor abstém.
  final double? compassoS;

  /// As batidas por compasso (do motor).
  final int? batidas;

  /// O baixo por trecho, como o motor o leu (F3.4). Vazio = o motor absteve.
  final List<BaixoTrecho> baixo;

  /// O stem de percussão, quando a separação o gerou (F3.4). `null` = sem
  /// bateria para mapear.
  final String? caminhoDaBateria;

  /// Cria o **player único** do estudo; os testes injetam um dublê (sem som).
  final PlayerEngine Function(String caminho) criarEngine;

  /// Renderiza a seleção do mixer num WAV só (solo/mute/fader). É o que faz o
  /// Estudo tocar **um** arquivo em vez de N players defasados. Os testes
  /// injetam um dublê.
  final Future<String> Function(
    String caminhoAudio,
    List<({String caminho, double ganho})> canais,
  )
  mixar;

  /// Lê o envelope de um arquivo (grade). Os testes injetam um dublê.
  final Future<List<double>> Function(String caminho, int baldes) carregarPicos;

  /// Mapeia os golpes do stem de bateria. Os testes injetam um dublê.
  final Future<List<GolpePeca>> Function(String caminho) mapearBateria;

  @override
  State<StudyPage> createState() => _StudyPageState();
}

class _StudyPageState extends State<StudyPage> {
  /// O **player único** do estudo. Um player, um relógio: é o que remove o
  /// *flam* de seis fontes independentes (defeito de 2026-12-01).
  PlayerEngine? _player;

  /// O arquivo carregado agora: o mix importado ou o mixdown da seleção.
  String? _fonteAtual;

  /// `true` enquanto o mixdown da seleção está sendo renderizado.
  bool _mixando = false;
  String? _erroMix;
  Timer? _debounceMix;

  /// O estado do mixer exige render? (solo, mute ou fader fora do neutro)
  bool get _mixerMexido => _canais.any(
    (c) =>
        c.solo ||
        c.mudo != c.mudoPorDesign ||
        (c.volume - 1.0).abs() > 0.005,
  );

  /// A fonte padrão: o mix importado; sem ele, o primeiro stem.
  String? get _fontePadrao =>
      widget.mix ?? (_canais.isEmpty ? null : _canais.first.caminho);

  late final List<CanalDeEstudo> _canais = <CanalDeEstudo>[
    for (final stem in widget.stems)
      CanalDeEstudo(
        nome: stem.nome,
        caminho: stem.caminho,
        mudoInicial: stem.mudo,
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
  ModoDoEstudo _modo = ModoDoEstudo.grade;

  /// O envelope de cada canal, pelo caminho do stem (F3.4).
  final Map<String, List<double>> _picos = <String, List<double>>{};
  bool _carregandoPicos = false;
  String? _erroPicos;
  List<GolpePeca>? _golpes;
  bool _carregandoGolpes = false;
  String? _erroGolpes;

  @override
  void initState() {
    super.initState();
    unawaited(_inicializar());
  }

  Future<void> _inicializar() async {
    if (_canais.isEmpty) return;
    final fonte = _fontePadrao;
    if (fonte == null) return;
    try {
      final motor = widget.criarEngine(fonte);
      await motor.abrir(fonte);
      _player = motor;
      _fonteAtual = fonte;
    } on Object catch (erro) {
      if (mounted) setState(() => _erro = '$erro');
      return;
    }
    // O transporte é o do **player único** (mix ou mixdown da seleção).
    final mestre = _player!;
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
    _aplicarMixer(imediato: true);
    unawaited(_carregarEnvelopes());
  }

  /// Troca a fonte **mantendo posição e velocidade**; se estava tocando, segue.
  Future<void> _trocarFonte(String fonte) async {
    final motor = _player;
    if (motor == null || fonte == _fonteAtual) return;
    final estavaTocando = _tocando;
    final posicao = _posicao;
    await motor.pausar();
    await motor.abrir(fonte);
    _fonteAtual = fonte;
    await motor.definirVelocidade(_velocidade);
    await motor.buscar(posicao);
    await _aplicarLoop();
    if (estavaTocando) await motor.tocar();
  }

  /// Lê o envelope de cada stem para a grade (F3.4). Um canal que falha fica
  /// **sem onda** e a grade continua — o erro é dito, não escondido.
  Future<void> _carregarEnvelopes() async {
    if (mounted) setState(() => _carregandoPicos = true);
    String? erro;
    for (final canal in _canais) {
      try {
        final picos = await widget.carregarPicos(canal.caminho, 512);
        _picos[canal.caminho] = picos;
      } on Object catch (falha) {
        erro ??= '$falha';
      }
    }
    if (!mounted) return;
    setState(() {
      _carregandoPicos = false;
      _erroPicos = erro;
    });
  }

  /// Mapeia os golpes do stem de percussão — só quando o músico abre a aba
  /// (a conta roda sobre o audio inteiro; não se paga por ela antes da hora).
  Future<void> _carregarGolpes() async {
    final caminho = widget.caminhoDaBateria;
    if (_golpes != null || _carregandoGolpes || caminho == null) return;
    setState(() {
      _carregandoGolpes = true;
      _erroGolpes = null;
    });
    try {
      final golpes = await widget.mapearBateria(caminho);
      if (!mounted) return;
      setState(() => _golpes = golpes);
    } on Object catch (erro) {
      if (!mounted) return;
      setState(() => _erroGolpes = '$erro');
    } finally {
      if (mounted) setState(() => _carregandoGolpes = false);
    }
  }

  /// Troca a leitura do Estudo; a bateria carrega os golpes na primeira vez.
  void _mudarModo(ModoDoEstudo modo) {
    setState(() => _modo = modo);
    if (modo == ModoDoEstudo.bateria) unawaited(_carregarGolpes());
  }

  @override
  void dispose() {
    for (final assinatura in _assinaturas) {
      unawaited(assinatura.cancel());
    }
    _debounceMix?.cancel();
    unawaited(_player?.pausar());
    unawaited(_player?.liberar());
    super.dispose();
  }

  /// Aplica o mixer: sem alteração, toca o **mix** direto; com solo/mute/fader,
  /// renderiza a seleção num WAV e troca a fonte. Fader é **debounced** (o
  /// arrasto não dispara uma renderização por pixel); solo/mute é imediato.
  void _aplicarMixer({bool imediato = false}) {
    _debounceMix?.cancel();
    if (!_mixerMexido) {
      final padrao = _fontePadrao;
      if (padrao != null) unawaited(_trocarFonte(padrao));
      return;
    }
    if (imediato) {
      unawaited(_renderizarMix());
    } else {
      _debounceMix = Timer(
        const Duration(milliseconds: 250),
        () => unawaited(_renderizarMix()),
      );
    }
  }

  /// A seleção atual como o núcleo a quer: caminho + ganho (0 = fora).
  List<({String caminho, double ganho})> get _selecaoDoMixer {
    final algumSolo = _canais.any((c) => c.solo);
    return <({String caminho, double ganho})>[
      for (final canal in _canais)
        (
          caminho: canal.caminho,
          ganho: !canal.mudo && (!algumSolo || canal.solo) ? canal.volume : 0.0,
        ),
    ];
  }

  /// Renderiza o mixdown da seleção e o toca — um arquivo, um relógio.
  Future<void> _renderizarMix() async {
    if (_mixando) return;
    final audio = widget.mix;
    if (audio == null) return;
    final selecao = _selecaoDoMixer;
    if (selecao.every((c) => c.ganho <= 0)) {
      // Tudo mudo: sem fonte. Pausar é o resultado honesto (não há o que tocar).
      await _player?.pausar();
      return;
    }
    setState(() {
      _mixando = true;
      _erroMix = null;
    });
    try {
      final fonte = await widget.mixar(audio, selecao);
      if (!mounted) return;
      await _trocarFonte(fonte);
    } on Object catch (erro) {
      if (mounted) setState(() => _erroMix = '$erro');
    } finally {
      if (mounted) setState(() => _mixando = false);
    }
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

  Future<void> _buscar(Duration posicao) async {
    await _player?.buscar(posicao);
  }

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
          if (_mixando)
            const Padding(
              padding: EdgeInsets.only(bottom: 8),
              child: LinearProgressIndicator(),
            ),
          if (_erroMix != null)
            Text(
              _erroMix!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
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
            SegmentedButton<ModoDoEstudo>(
              segments: <ButtonSegment<ModoDoEstudo>>[
                ButtonSegment<ModoDoEstudo>(
                  value: ModoDoEstudo.grade,
                  label: Text(l10n.studyModeGrid),
                  icon: const Icon(Icons.view_timeline),
                ),
                ButtonSegment<ModoDoEstudo>(
                  value: ModoDoEstudo.baixo,
                  label: Text(l10n.studyModeBass),
                  icon: const Icon(Icons.music_note),
                ),
                ButtonSegment<ModoDoEstudo>(
                  value: ModoDoEstudo.bateria,
                  label: Text(l10n.studyModeDrums),
                  icon: const Icon(Icons.album),
                ),
              ],
              selected: <ModoDoEstudo>{_modo},
              onSelectionChanged: (Set<ModoDoEstudo> escolha) =>
                  _mudarModo(escolha.first),
            ),
            const SizedBox(height: 12),
            ..._leituraDoModo(l10n),
            const SizedBox(height: 16),
            Text(l10n.studyMixer, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            for (final canal in _canais)
              _CanalDoMixer(
                canal: canal,
                aoMudar: (volume) {
                  setState(() => canal.volume = volume);
                  _aplicarMixer();
                },
                aoAlternarMudo: () {
                  setState(() => canal.mudo = !canal.mudo);
                  _aplicarMixer(imediato: true);
                },
                aoAlternarSolo: () {
                  setState(() => canal.solo = !canal.solo);
                  _aplicarMixer(imediato: true);
                },
              ),
          ],
        ],
      ),
    );
  }

  /// A leitura do modo escolhido (F3.4): a grade, a pauta do baixo ou o chart da
  /// bateria. Cada uma diz o que sabe — e o que o motor absteve.
  List<Widget> _leituraDoModo(CoreL10n l10n) {
    final duracao = _duracao;
    switch (_modo) {
      case ModoDoEstudo.grade:
        return <Widget>[
          if (_carregandoPicos) const LinearProgressIndicator(),
          if (_erroPicos != null)
            Text(
              '$_erroPicos',
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          DawGrid(
            canais: <CanalDaGrade>[
              for (final canal in _canais)
                CanalDaGrade(
                  nome: canal.nome,
                  picos: _picos[canal.caminho] ?? const <double>[],
                ),
            ],
            posicao: _posicao,
            // Sem a duração do transporte a grade ainda não tem escala: ela
            // aparece vazia e se ajusta no primeiro aviso do motor.
            duracao: duracao ?? Duration.zero,
            loopA: _loopA,
            loopB: _loopB,
            compassoS: widget.compassoS,
            batidas: widget.batidas,
            aoBuscar: (Duration quando) => unawaited(_buscar(quando)),
          ),
        ];
      case ModoDoEstudo.baixo:
        if (widget.baixo.isEmpty) {
          return <Widget>[Text(l10n.studyBassEmpty)];
        }
        final notas = <String>[];
        for (final trecho in widget.baixo) {
          if (!notas.contains(trecho.nota)) notas.add(trecho.nota);
        }
        return <Widget>[
          BassChart(
            trechos: widget.baixo,
            duracao: duracao ?? Duration.zero,
            resumo: notas.join(' · '),
          ),
        ];
      case ModoDoEstudo.bateria:
        if (widget.caminhoDaBateria == null) {
          return <Widget>[Text(l10n.studyDrumsNoStem)];
        }
        if (_carregandoGolpes) return const <Widget>[LinearProgressIndicator()];
        if (_erroGolpes != null) {
          return <Widget>[
            Text(
              '$_erroGolpes',
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ];
        }
        final golpes = _golpes;
        if (golpes == null) return const <Widget>[LinearProgressIndicator()];
        if (golpes.isEmpty) return <Widget>[Text(l10n.studyDrumsEmpty)];
        final contagem = DrumChart.contagem(golpes);
        final rotulos = _rotulosDePecas(l10n);
        final resumo = <String>[
          for (final peca in DrumChart.pecas)
            if ((contagem[peca] ?? 0) > 0)
              '${rotulos[peca] ?? peca} ${contagem[peca]}',
        ].join(' · ');
        return <Widget>[
          DrumChart(
            golpes: golpes,
            duracao: duracao ?? Duration.zero,
            rotulos: rotulos,
            compassoS: widget.compassoS,
            batidas: widget.batidas,
            resumo: resumo,
          ),
        ];
    }
  }

  /// Os nomes das peças de bateria no idioma do app.
  Map<String, String> _rotulosDePecas(CoreL10n l10n) => <String, String>{
    'kick': l10n.pecaKick,
    'snare': l10n.pecaSnare,
    'hihat': l10n.pecaHihat,
    'rack_tom': l10n.pecaRackTom,
    'floor_tom': l10n.pecaFloorTom,
    'crash': l10n.pecaCrash,
  };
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
