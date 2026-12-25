import 'dart:async';

import 'package:core_l10n/core_l10n.dart';
import 'package:kentron_app/src/design/kentron_widgets.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/biblioteca_dir.dart';
import 'package:kentron_app/src/stage/estudo_guiado.dart'
    show batidasDaContagem;
import 'package:kentron_app/src/stage/pesos_da_polifonia.dart';
import 'package:kentron_app/src/stage/preferencias_da_partitura.dart';
import 'package:kentron_app/src/stage/player_engine.dart';
import 'package:kentron_app/src/stage/score_renderer.dart';
import 'package:material_ui/material_ui.dart';

/// Cria o player da partitura/tablatura. Função de topo para os testes
/// injetarem um dublê sem som; no app abre o `just_audio` real.
PlayerEngine criarEngineScore(String caminho) => JustAudioEngine();

/// Carrega a notação do motor para a tela. Função de topo para os testes
/// herméticos injetarem um dublê — o default é a ponte real.
Future<NotacaoResumo> carregarNotacaoDaAnalise(String caminho, String titulo) =>
    notacaoDaAnalise(caminho: caminho, titulo: titulo);

/// Carrega a partitura polifônica de piano (Basic Pitch + grade contínua) da
/// gravação já analisada; o peso precisa estar instalado na biblioteca.
Future<NotacaoResumo> carregarNotacaoPolifonicaDaAnalise(
  String caminho,
  String titulo,
) => notacaoPolifonicaDaAnalise(
  baseDir: bibliotecaDir(),
  caminho: caminho,
  titulo: titulo,
);

/// A **partitura/tablatura** da gravação: o motor decide a grade, os acordes e a
/// linha do baixo (com corda/traste), e esta tela desenha.
///
/// Sem grade confiável o motor **abstém** e a tela diz isso — não desenha
/// compasso inventado. A mesma notação pode ser vista como pauta (clave de fá)
/// ou como tablatura de contrabaixo quando há linha do baixo.
class ScorePage extends StatefulWidget {
  const ScorePage({
    super.key,
    this.caminho,
    this.titulo,
    this.carregar,
    this.carregarPolifonica,
    this.criarEngine = criarEngineScore,
    this.raiz,
  });

  /// Caminho do áudio já analisado (o que o app está mostrando).
  final String? caminho;

  /// Título da obra; vazio deixa o motor usar o nome do arquivo.
  final String? titulo;

  /// Carregador injetável para testes; `null` usa a ponte real.
  final Future<NotacaoResumo> Function(String caminho, String titulo)? carregar;

  /// Carregador injetável da partitura polifônica; `null` baixa/instala o peso
  /// (quando falta) e chama a ponte real.
  final Future<NotacaoResumo> Function(String caminho, String titulo)?
  carregarPolifonica;

  /// Cria o player da gravação; os testes injetam um dublê (sem som).
  final PlayerEngine Function(String caminho) criarEngine;

  /// Raiz do `ajustes.json`; `null` usa a pasta de dados real do app. Os testes
  /// injetam uma pasta temporária para não ler nem gravar os ajustes do usuário.
  final String? raiz;

  @override
  State<ScorePage> createState() => _ScorePageState();
}

class _ScorePageState extends State<ScorePage> {
  Future<NotacaoResumo>? _futuro;
  ScoreMode _modo = ScoreMode.staff;
  NotacaoResumo? _polifonica;
  bool _carregandoPolifonica = false;
  bool _falhouPolifonica = false;

  PlayerEngine? _player;
  final List<StreamSubscription<Object?>> _assinaturas =
      <StreamSubscription<Object?>>[];
  bool _tentouPlayer = false;
  bool _tocando = false;
  Duration _posicao = Duration.zero;
  Duration? _duracao;
  double _velocidade = 1.0;
  String? _erroPlayer;
  NotacaoResumo? _resumoBase;
  Duration? _loopA;
  Duration? _loopB;

  /// A contagem de um compasso antes de retomar a reprodução (depois de uma
  /// busca, de um loop marcado ou ao chegar ao fim).
  Timer? _tempoContagem;
  int? _contagemRestante;
  bool _pedeContagem = false;

  @override
  void initState() {
    super.initState();
    _velocidade = carregarVelocidadeDaPartitura(raiz: widget.raiz);
    _futuro = _carregar();
    final futuro = _futuro;
    if (futuro != null) unawaited(_observarCarga(futuro));
  }

  /// A notação que está na tela (a polifônica, quando aberta; senão a do
  /// relatório), para a contagem usar o compasso e o BPM visíveis.
  NotacaoResumo? get _resumoVisivel => _polifonica ?? _resumoBase;

  Future<void> _observarCarga(Future<NotacaoResumo> futuro) async {
    try {
      final resumo = await futuro;
      if (!mounted) return;
      _resumoBase = resumo;
      if (resumo.compassos.isNotEmpty) {
        await _inicializarPlayer();
      }
    } on Object {
      // A própria tela mostra a abstenção do motor; o player não abre sem
      // notação para acompanhar.
    }
  }

  Future<void> _inicializarPlayer() async {
    if (_tentouPlayer) return;
    final caminho = widget.caminho?.trim() ?? '';
    if (caminho.isEmpty) return;
    _tentouPlayer = true;
    PlayerEngine? motor;
    try {
      motor = widget.criarEngine(caminho);
      await motor.abrir(caminho);
      if (!mounted) {
        await motor.liberar();
        return;
      }
      setState(() => _player = motor);
      _assinaturas
        ..add(
          motor.posicao.listen((p) {
            if (mounted) setState(() => _posicao = p);
          }),
        )
        ..add(
          motor.duracao.listen((d) {
            if (mounted) setState(() => _duracao = d);
          }),
        )
        ..add(
          motor.estado.listen((e) {
            if (!mounted) return;
            if (e == EstadoPlayer.concluido) _pedeContagem = true;
            setState(() => _tocando = e == EstadoPlayer.tocando);
          }),
        );
    } on Object catch (erro) {
      if (motor != null) unawaited(motor.liberar());
      if (mounted) setState(() => _erroPlayer = '$erro');
    }
  }

  @override
  void dispose() {
    _tempoContagem?.cancel();
    for (final assinatura in _assinaturas) {
      unawaited(assinatura.cancel());
    }
    unawaited(_player?.pausar());
    unawaited(_player?.liberar());
    super.dispose();
  }

  bool get _temLoop => _loopA != null && _loopB != null && _loopB! > _loopA!;

  void _iniciarContagem() {
    final resumo = _resumoVisivel;
    if (resumo == null) return;
    // A contagem pulsa no andamento em que a gravação vai soar: o BPM da
    // notação corrigido pela velocidade do player (a 0,5× o compasso dura o
    // dobro). Sem BPM válido não há contagem.
    final bpm = resumo.bpm * _velocidade;
    if (bpm <= 0) return;
    final total = batidasDaContagem(
      '${resumo.compassoNum}/${resumo.compassoDen}',
    );
    _tempoContagem?.cancel();
    setState(() => _contagemRestante = total);
    _agendarTiqueDaContagem(total, bpm);
  }

  void _agendarTiqueDaContagem(int restante, double bpm) {
    final intervalo = Duration(milliseconds: (60000 / bpm).round());
    _tempoContagem = Timer(intervalo, () {
      if (!mounted) return;
      if (restante <= 1) {
        _tempoContagem = null;
        setState(() => _contagemRestante = null);
        unawaited(_tocarAgora());
        return;
      }
      setState(() => _contagemRestante = restante - 1);
      _agendarTiqueDaContagem(restante - 1, bpm);
    });
  }

  void _cancelarContagem() {
    _tempoContagem?.cancel();
    _tempoContagem = null;
    if (mounted && _contagemRestante != null) {
      setState(() => _contagemRestante = null);
    }
  }

  Future<void> _alternarPlay() async {
    final motor = _player;
    if (motor == null) return;
    if (_contagemRestante != null) {
      _cancelarContagem();
      return;
    }
    if (_tocando) {
      try {
        await motor.pausar();
        if (mounted) setState(() => _tocando = false);
      } on Object catch (erro) {
        if (mounted) setState(() => _erroPlayer = '$erro');
      }
      return;
    }
    final resumo = _resumoVisivel;
    if ((_pedeContagem || _temLoop) && resumo != null && resumo.bpm > 0) {
      _iniciarContagem();
      return;
    }
    await _tocarAgora();
  }

  Future<void> _tocarAgora() async {
    final motor = _player;
    if (motor == null) return;
    _pedeContagem = false;
    try {
      await motor.definirVelocidade(_velocidade);
      await motor.tocar();
      if (mounted) setState(() => _tocando = true);
    } on Object catch (erro) {
      if (mounted) setState(() => _erroPlayer = '$erro');
    }
  }

  Future<void> _buscar(Duration posicao) async {
    final motor = _player;
    if (motor == null) return;
    _cancelarContagem();
    try {
      await motor.buscar(posicao);
      if (!_tocando) _pedeContagem = true;
      if (mounted) setState(() => _posicao = posicao);
    } on Object catch (erro) {
      if (mounted) setState(() => _erroPlayer = '$erro');
    }
  }

  Future<void> _definirVelocidade(double valor) async {
    final motor = _player;
    if (motor == null) return;
    setState(() => _velocidade = valor);
    try {
      await motor.definirVelocidade(valor);
    } on Object catch (erro) {
      if (mounted) setState(() => _erroPlayer = '$erro');
    }
    try {
      salvarVelocidadeDaPartitura(valor, raiz: widget.raiz);
    } on Object catch (erro) {
      if (!mounted) return;
      final l10n = CoreL10n.of(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${l10n.scorePrefsSaveFailed}: $erro')),
      );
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
    if (valido && !_tocando) _pedeContagem = true;
    try {
      await _player?.definirLoop(valido ? inicio : null, valido ? fim : null);
    } on Object catch (erro) {
      if (mounted) setState(() => _erroPlayer = '$erro');
    }
  }

  Future<void> _abrirPolifonica() async {
    final caminho = widget.caminho?.trim() ?? '';
    if (caminho.isEmpty) return;
    final titulo = widget.titulo ?? '';
    setState(() {
      _carregandoPolifonica = true;
      _falhouPolifonica = false;
    });
    try {
      final loader = widget.carregarPolifonica;
      final Future<NotacaoResumo> futuro = loader != null
          ? Future<NotacaoResumo>.sync(() => loader(caminho, titulo))
          : Future<NotacaoResumo>.sync(() async {
              await baixarEInstalarPesoPolifonico();
              return carregarNotacaoPolifonicaDaAnalise(caminho, titulo);
            });
      final resumo = await futuro;
      if (!mounted) return;
      setState(() {
        _polifonica = resumo;
        _carregandoPolifonica = false;
      });
      unawaited(_inicializarPlayer());
    } on Object {
      if (!mounted) return;
      setState(() {
        _carregandoPolifonica = false;
        _falhouPolifonica = true;
      });
    }
  }

  Widget _comandoPolifonico(BuildContext context, CoreL10n l10n) {
    if (_carregandoPolifonica) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          const SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
          const SizedBox(width: 8),
          Flexible(child: Text(l10n.scorePolyphonicLoading)),
        ],
      );
    }
    final cores = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (_falhouPolifonica) ...<Widget>[
          Text(
            l10n.scorePolyphonicUnavailable,
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: cores.error),
          ),
          const SizedBox(height: 6),
        ],
        OutlinedButton.icon(
          onPressed: _abrirPolifonica,
          icon: const Icon(Icons.piano_outlined),
          label: Text(l10n.scorePolyphonicOpen),
        ),
      ],
    );
  }

  Future<NotacaoResumo>? _carregar() {
    final loader = widget.carregar;
    final caminho = widget.caminho?.trim() ?? '';
    if (loader == null && caminho.isEmpty) return null;
    final titulo = widget.titulo ?? '';
    // `Future.sync` converte até a exceção síncrona da ponte (não inicializada
    // num teste, por exemplo) em erro do FutureBuilder — a tela mostra a
    // abstenção, nunca quebra o build.
    return Future<NotacaoResumo>.sync(() {
      if (loader != null) return loader(caminho, titulo);
      return carregarNotacaoDaAnalise(caminho, titulo);
    });
  }

  Widget _desenhada(NotacaoResumo resumo, {Widget? acao}) {
    final compassoAtivo = compassoEm(resumo, _posicao);
    final fracao = fracaoNoCompassoEm(resumo, _posicao);
    return _NotacaoDesenhada(
      resumo: resumo,
      modo: _modo,
      onModo: (modo) => setState(() => _modo = modo),
      acao: acao,
      mostrarPlayer: _player != null || _erroPlayer != null,
      tocando: _tocando,
      posicao: _posicao,
      duracao: _duracao,
      velocidade: _velocidade,
      erroPlayer: _erroPlayer,
      aoAlternarPlay: _alternarPlay,
      aoBuscar: _buscar,
      aoDefinirVelocidade: _definirVelocidade,
      compassoAtivo: compassoAtivo,
      fracaoNoCompasso: fracao,
      contagem: _contagemRestante,
      loopA: _loopA,
      loopB: _loopB,
      aoMarcarLoopA: _marcarLoopA,
      aoMarcarLoopB: _marcarLoopB,
      aoLimparLoop: _limparLoop,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = CoreL10n.of(context);
    return Scaffold(
      appBar: AppBar(title: NomeDaTela(l10n.scoreTitle)),
      body: _corpo(context, l10n),
    );
  }

  Widget _corpo(BuildContext context, CoreL10n l10n) {
    final futuro = _futuro;
    if (futuro == null) {
      return _Mensagem(
        icone: Icons.music_note_outlined,
        titulo: l10n.scoreUnavailable,
        detalhe: l10n.scoreSourceMissing,
      );
    }
    final polifonica = _polifonica;
    if (polifonica != null) {
      return _desenhada(
        polifonica,
        acao: TextButton.icon(
          onPressed: () => setState(() => _polifonica = null),
          icon: const Icon(Icons.lyrics_outlined),
          label: Text(l10n.scoreShowBassChart),
        ),
      );
    }
    return FutureBuilder<NotacaoResumo>(
      future: futuro,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                const CircularProgressIndicator(),
                const SizedBox(height: 16),
                Text(l10n.scoreLoading),
              ],
            ),
          );
        }
        final resumo = snapshot.data;
        if (snapshot.hasError || resumo == null) {
          return Column(
            children: <Widget>[
              Expanded(
                child: _Mensagem(
                  icone: Icons.music_off_outlined,
                  titulo: l10n.scoreUnavailable,
                  detalhe: l10n.scoreAbstained,
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                child: _comandoPolifonico(context, l10n),
              ),
            ],
          );
        }
        return _desenhada(resumo, acao: _comandoPolifonico(context, l10n));
      },
    );
  }
}

class _NotacaoDesenhada extends StatelessWidget {
  const _NotacaoDesenhada({
    required this.resumo,
    required this.modo,
    required this.onModo,
    this.acao,
    required this.mostrarPlayer,
    required this.tocando,
    required this.posicao,
    required this.duracao,
    required this.velocidade,
    required this.erroPlayer,
    required this.aoAlternarPlay,
    required this.aoBuscar,
    required this.aoDefinirVelocidade,
    required this.compassoAtivo,
    required this.fracaoNoCompasso,
    required this.contagem,
    required this.loopA,
    required this.loopB,
    required this.aoMarcarLoopA,
    required this.aoMarcarLoopB,
    required this.aoLimparLoop,
  });

  final NotacaoResumo resumo;
  final ScoreMode modo;
  final ValueChanged<ScoreMode> onModo;
  final Widget? acao;
  final bool mostrarPlayer;
  final bool tocando;
  final Duration posicao;
  final Duration? duracao;
  final double velocidade;
  final String? erroPlayer;
  final VoidCallback aoAlternarPlay;
  final ValueChanged<Duration> aoBuscar;
  final ValueChanged<double> aoDefinirVelocidade;
  final int? compassoAtivo;
  final double? fracaoNoCompasso;
  final int? contagem;
  final Duration? loopA;
  final Duration? loopB;
  final VoidCallback aoMarcarLoopA;
  final VoidCallback aoMarcarLoopB;
  final VoidCallback aoLimparLoop;

  @override
  Widget build(BuildContext context) {
    final l10n = CoreL10n.of(context);
    final cores = Theme.of(context).colorScheme;
    final temTab = temTablatura(resumo);
    final notas = totalDeNotas(resumo);
    final eventos = temEventos(resumo);
    final temAvisos =
        resumo.notasForaDaAfinacao > 0 ||
        resumo.notasForaDaGrade > 0 ||
        resumo.notasCortadasNoCompasso > 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                resumo.titulo,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              SingleChildScrollView(
                key: const Key('score-metadados'),
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: <Widget>[
                    _Dado(rotulo: l10n.scoreKey, valor: resumo.tom ?? '—'),
                    const SizedBox(width: 8),
                    _Dado(
                      rotulo: l10n.scoreTime,
                      valor: '${resumo.compassoNum}/${resumo.compassoDen}',
                    ),
                    const SizedBox(width: 8),
                    _Dado(
                      rotulo: l10n.audioImportBpm,
                      valor: resumo.bpm.toStringAsFixed(0),
                    ),
                    const SizedBox(width: 8),
                    _Dado(
                      rotulo: l10n.scoreBars,
                      valor: '${resumo.compassos.length}',
                    ),
                    const SizedBox(width: 8),
                    _Dado(rotulo: l10n.scoreNotes, valor: '$notas'),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              // Instrumento, ação da polifônica e Partitura|Tablatura na mesma
              // linha; em tela estreita a linha encolhe inteira (FittedBox),
              // sem quebrar para uma segunda linha.
              SizedBox(
                key: const Key('score-controles'),
                width: double.infinity,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: <Widget>[
                      _Dado(
                        key: const ValueKey<String>('score-instrumento'),
                        rotulo: l10n.scoreInstrument,
                        valor: resumo.instrumento,
                      ),
                      if (acao != null) ...<Widget>[
                        const SizedBox(width: 12),
                        KeyedSubtree(
                          key: const ValueKey<String>('score-acao'),
                          child: acao!,
                        ),
                      ],
                      if (temTab) ...<Widget>[
                        const SizedBox(width: 12),
                        KeyedSubtree(
                          key: const ValueKey<String>('score-modos'),
                          child: SegmentedButton<ScoreMode>(
                            showSelectedIcon: false,
                            segments: <ButtonSegment<ScoreMode>>[
                              ButtonSegment<ScoreMode>(
                                value: ScoreMode.staff,
                                icon: const Icon(Icons.music_note_outlined),
                                label: Text(l10n.scoreViewScore),
                              ),
                              ButtonSegment<ScoreMode>(
                                value: ScoreMode.tab,
                                icon: const Icon(Icons.grid_on_outlined),
                                label: Text(l10n.scoreViewTab),
                              ),
                            ],
                            selected: <ScoreMode>{modo},
                            onSelectionChanged: (selecao) {
                              if (selecao.isNotEmpty) onModo(selecao.first);
                            },
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              if (mostrarPlayer) ...<Widget>[
                const SizedBox(height: 10),
                if (erroPlayer != null)
                  Text(
                    l10n.scorePlayerError(erroPlayer!),
                    style: TextStyle(color: cores.error),
                  )
                else
                  Row(
                    children: <Widget>[
                      IconButton(
                        key: const Key('score-play'),
                        iconSize: 34,
                        icon: Icon(
                          tocando ? Icons.pause_circle : Icons.play_circle,
                        ),
                        tooltip: tocando ? l10n.studyPause : l10n.studyPlay,
                        onPressed: aoAlternarPlay,
                      ),
                      Expanded(
                        child: Slider(
                          key: const Key('score-progresso'),
                          value:
                              (duracao != null && duracao!.inMilliseconds > 0)
                              ? posicao.inMilliseconds
                                    .clamp(0, duracao!.inMilliseconds)
                                    .toDouble()
                              : 0,
                          max: (duracao != null && duracao!.inMilliseconds > 0)
                              ? duracao!.inMilliseconds.toDouble()
                              : 1,
                          onChanged:
                              (duracao != null && duracao!.inMilliseconds > 0)
                              ? (valor) => aoBuscar(
                                  Duration(milliseconds: valor.round()),
                                )
                              : null,
                        ),
                      ),
                      Text(
                        duracao == null
                            ? _mmss(posicao)
                            : '${_mmss(posicao)} / ${_mmss(duracao!)}',
                        key: const Key('score-tempo'),
                        style: Theme.of(context).textTheme.labelMedium,
                      ),
                      const SizedBox(width: 6),
                      DropdownButton<double>(
                        key: const Key('score-velocidade'),
                        value: velocidade,
                        isDense: true,
                        items: <DropdownMenuItem<double>>[
                          for (final v in const <double>[0.5, 0.75, 1.0])
                            DropdownMenuItem<double>(
                              value: v,
                              child: Text(_rotuloDeVelocidade(v)),
                            ),
                        ],
                        onChanged: (v) {
                          if (v != null) aoDefinirVelocidade(v);
                        },
                      ),
                    ],
                  ),
                if (erroPlayer == null && compassoAtivo != null)
                  Row(
                    children: <Widget>[
                      Text(
                        l10n.scoreActiveBar(
                          compassoAtivo! + 1,
                          resumo.compassos.length,
                        ),
                        key: ValueKey<String>('score-cursor-$compassoAtivo'),
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: cores.onSurfaceVariant,
                        ),
                      ),
                      if (contagem != null) ...<Widget>[
                        const SizedBox(width: 16),
                        Text(
                          l10n.studyCountIn,
                          style: Theme.of(context).textTheme.labelSmall
                              ?.copyWith(color: cores.onSurfaceVariant),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          '$contagem',
                          key: const Key('score-contagem'),
                          style: Theme.of(context).textTheme.titleSmall
                              ?.copyWith(
                                color: cores.primary,
                                fontWeight: FontWeight.bold,
                              ),
                        ),
                      ],
                    ],
                  ),
                if (erroPlayer == null) ...<Widget>[
                  const SizedBox(height: 4),
                  Row(
                    children: <Widget>[
                      TextButton(
                        key: const Key('score-loop-a'),
                        onPressed: aoMarcarLoopA,
                        child: const Text('A'),
                      ),
                      TextButton(
                        key: const Key('score-loop-b'),
                        onPressed: aoMarcarLoopB,
                        child: const Text('B'),
                      ),
                      Expanded(
                        child: Text(
                          loopA == null || loopB == null
                              ? l10n.studyLoop
                              : '${l10n.studyLoop}: ${_mmss(loopA!)}–${_mmss(loopB!)}',
                          key: const Key('score-loop'),
                          style: Theme.of(context).textTheme.labelMedium,
                        ),
                      ),
                      if (loopA != null || loopB != null)
                        IconButton(
                          key: const Key('score-loop-clear'),
                          tooltip: l10n.acaoCancelar,
                          icon: const Icon(Icons.close, size: 18),
                          onPressed: aoLimparLoop,
                        ),
                    ],
                  ),
                ],
              ],
              if (temAvisos) ...<Widget>[
                const SizedBox(height: 8),
                Text(
                  l10n.scoreIssues(
                    resumo.notasForaDaAfinacao,
                    resumo.notasForaDaGrade,
                    resumo.notasCortadasNoCompasso,
                  ),
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: cores.onSurfaceVariant,
                  ),
                ),
              ],
              if (resumo.notasBaixaConfianca > 0) ...<Widget>[
                const SizedBox(height: 4),
                Text(
                  l10n.scorePolyphonicLowConfidence(resumo.notasBaixaConfianca),
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: cores.onSurfaceVariant,
                  ),
                ),
              ],
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: !eventos
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      l10n.scoreNoEvents,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: cores.onSurfaceVariant,
                      ),
                    ),
                  ),
                )
              : Padding(
                  padding: const EdgeInsets.fromLTRB(8, 8, 8, 24),
                  child: ScoreRenderer(
                    resumo: resumo,
                    mode: modo,
                    compassoAtivo: compassoAtivo,
                    fracaoNoCompasso: fracaoNoCompasso,
                  ),
                ),
        ),
      ],
    );
  }
}

class _Dado extends StatelessWidget {
  const _Dado({super.key, required this.rotulo, required this.valor});

  final String rotulo;
  final String valor;

  @override
  Widget build(BuildContext context) {
    final cores = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: cores.surfaceContainerHighest.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            rotulo,
            style: Theme.of(
              context,
            ).textTheme.labelSmall?.copyWith(color: cores.onSurfaceVariant),
          ),
          const SizedBox(height: 2),
          Text(
            valor,
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

class _Mensagem extends StatelessWidget {
  const _Mensagem({
    required this.icone,
    required this.titulo,
    required this.detalhe,
  });

  final IconData icone;
  final String titulo;
  final String detalhe;

  @override
  Widget build(BuildContext context) {
    final cores = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(icone, size: 56, color: cores.primary),
            const SizedBox(height: 16),
            Text(
              titulo,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Text(
              detalhe,
              textAlign: TextAlign.center,
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(color: cores.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}

String _mmss(Duration d) {
  final minutos = d.inMinutes;
  final segundos = d.inSeconds % 60;
  return '$minutos:${segundos.toString().padLeft(2, '0')}';
}

String _rotuloDeVelocidade(double v) =>
    v == 1.0 ? '1×' : '${v.toStringAsFixed(v == 0.5 ? 1 : 2)}×';
