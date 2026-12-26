import 'dart:async';

import 'package:core_l10n/core_l10n.dart';
import 'package:kentron_app/src/design/kentron_widgets.dart';
import 'package:kentron_app/src/rust/anotacao.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:kentron_app/src/stage/acordes_no_tempo.dart';
import 'package:kentron_app/src/stage/anotacao_da_obra.dart';
import 'package:kentron_app/src/stage/biblioteca_dir.dart';
import 'package:kentron_app/src/stage/chord_dictionary_page.dart'
    show desenharDicionario;
import 'package:kentron_app/src/stage/aviso_da_cifra.dart';
import 'package:kentron_app/src/stage/cifra_renderizada.dart';
import 'package:kentron_app/src/stage/editor_de_cifra.dart';
import 'package:kentron_app/src/stage/erro_do_nucleo.dart';
import 'package:kentron_app/src/stage/estudo_guiado.dart';
import 'package:kentron_app/src/stage/foco_de_escuta.dart';
import 'package:kentron_app/src/stage/sistemas_de_notacao.dart';
import 'package:kentron_app/src/stage/clique_player.dart';
import 'package:kentron_app/src/stage/metronomo.dart';
import 'package:kentron_app/src/stage/palhetada_do_estudo.dart';
import 'package:kentron_app/src/stage/pesos_do_separador.dart';
import 'package:kentron_app/src/stage/player_engine.dart';
import 'package:kentron_app/src/stage/preferencias_do_estudo.dart';
import 'package:kentron_app/src/stage/separacao_de_stems.dart';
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
    this.obraId,
    this.abrirEditor = abrirEditorDaCifra,
    this.lerCifra,
    this.acordes = const <TrechoAcorde>[],
    this.cliquePlayer,
    this.criarEngine = criarEngineJustAudio,
    this.desenhar = desenharDicionario,
    this.lerAnotacao = lerAnotacaoDaObra,
    this.salvarAnotacao = salvarAnotacaoDaObra,
    this.stems,
    this.mixarFoco = _mixarFocoPadrao,
    this.separarStems = separarStemsNaBiblioteca,
    this.separarStemsComProgresso = separarStemsComProgressoNaBiblioteca,
    this.consumirSeparacaoInterrompida =
        consumirSeparacaoInterrompidaNaBiblioteca,
    this.excluirStems = excluirStemsNaBiblioteca,
    this.raiz,
    this.comecarEm = Duration.zero,
    this.aoFechar,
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

  /// O **id da obra** na biblioteca: é o que permite abrir o editor nativo da
  /// cifra (ADR-0057) e gravar a correção como revisão. `null` quando o Estudo
  /// foi aberto sem obra salva (aí o botão não aparece).
  final String? obraId;

  /// O editor nativo de cifras (ADR-0057); injetável no teste.
  final AbrirEditorDeCifra abrirEditor;

  /// Relê o ChordPro editado para a `CifraRenderizada` (default: `read_song` do
  /// núcleo). Injetável para o teste ser hermético.
  final Future<SongDetail> Function(String chordpro)? lerCifra;

  /// Os **acordes no tempo** do relatório do motor: alimentam a faixa do
  /// "agora × depois" (revisão do dono, 2026-12-11). Vazio = o motor absteve;
  /// a faixa não aparece e a tela não inventa acorde.
  final List<TrechoAcorde> acordes;

  /// O clique do metrônomo; os testes injetam um dublê (sem som).
  final CliquePlayer? cliquePlayer;

  /// Cria o player único; os testes injetam um dublê (sem som).
  final PlayerEngine Function(String caminho) criarEngine;

  /// Desenha os diagramas dos acordes; os testes injetam um dublê (sem FFI).
  final DesenharAcordes desenhar;

  /// A anotação pessoal da obra (ADR-0060): ler e gravar pela ponte; os testes
  /// injetam dublês (sem FFI). O cartão só aparece quando há `obraId`.
  final LerAnotacao lerAnotacao;
  final SalvarAnotacao salvarAnotacao;

  /// Os stems já separados/importados (o foco de escuta usa um deles). `null`
  /// quando a gravação ainda não tem stems: o player toca a mix completa.
  final Stems? stems;

  /// Renderiza o caminho da audição com foco (mixdown com o stem escolhido em
  /// 1,0 e os demais atenuados). Injetável nos testes; o default chama a ponte.
  final MixarFoco mixarFoco;

  /// Separa os stems da gravação sob demanda (botão no Estudo). Injetável nos
  /// testes; o default chama a ponte.
  final Future<Stems> Function(String caminho) separarStems;

  /// Separa os stems emitindo o progresso real por chunk (`0.0` a `1.0`).
  final Stream<ProgressoStems> Function(String caminho) separarStemsComProgresso;

  /// Lê e consome o marcador de separação interrompida (LMK/OOM). Injetável
  /// nos testes; o default lê `<biblioteca>/.separacao_em_andamento`.
  final Future<bool> Function() consumirSeparacaoInterrompida;

  /// Apaga os stems guardados da gravação (para refazer a separação). Injetável
  /// nos testes; o default chama a ponte.
  final Future<bool> Function(String caminho) excluirStems;

  /// Raiz do `ajustes.json`; `null` usa a pasta de dados real do app. Os testes
  /// injetam uma pasta temporária para não ler nem gravar os ajustes do usuário.
  final String? raiz;

  /// Onde a gravação começa: quem volta pelo “Continuar” segue de onde parou.
  final Duration comecarEm;

  /// Recebe onde a gravação estava ao sair. Zero quando ela tinha terminado.
  final ValueChanged<Duration>? aoFechar;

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
  FocoDeEscuta _foco = FocoDeEscuta.mixCompleta;
  bool _trocandoFoco = false;
  Stems? _stems;
  bool _separandoStems = false;
  EtapaSeparacao _etapaSeparacaoStems = EtapaSeparacao.preparando;
  double _progressoSeparacaoStems = 0;
  String? _erroStems;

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
  PreferenciasDoEstudo _preferencias = const PreferenciasDoEstudo();

  /// A cifra depois de uma edição salva (ADR-0057): vence a que veio do widget
  /// até o widget mudar de cifra.
  SongDetail? _cifraLocal;

  SongDetail? get _cifraAtual => _cifraLocal ?? widget.cifra;

  /// O estudo guiado: a cifra em uma rolagem só (o player fica fixo acima) e as
  /// chaves de cada linha para rolar até o acorde que está soando.
  final ScrollController _rolagem = ScrollController();
  final GlobalKey _chaveConteudo = GlobalKey();
  List<GlobalKey> _chavesDaLinha = <GlobalKey>[];
  List<MarcaDaCifra> _marcasDaCifra = const <MarcaDaCifra>[];
  List<int?> _alinhamento = const <int?>[];

  /// Os acordes que passam: nome pela cifra em uso, tempo pela análise (ADR-0044,
  /// emenda 1b).
  List<TrechoAcorde> _acordesQuePassam = const <TrechoAcorde>[];
  List<String> _acordesDoEstudo = const <String>[];
  int? _ultimaLinhaRolada;

  /// A contagem de um compasso antes de retomar a reprodução (depois de uma
  /// busca ou de marcar o loop); visual sempre, clique quando o metrônomo está
  /// ligado.
  Timer? _tempoContagem;
  int? _contagemRestante;
  bool _pedeContagem = false;

  @override
  void initState() {
    super.initState();
    // O andamento pedido nasce com o detectado — e **antes** do build, senão o
    // controle de BPM e o clique nascem desabilitados.
    _bpmEfetivo = widget.bpm;
    _preferencias = carregarPreferenciasDoEstudo(raiz: widget.raiz);
    _stems = widget.stems;
    _foco = _stems == null
        ? FocoDeEscuta.mixCompleta
        : carregarFocoDeEscuta(raiz: widget.raiz);
    _prepararCifra();
    carregarSistema(raiz: widget.raiz).then((valor) {
      if (mounted) setState(() => _sistema = valor);
    });
    unawaited(_inicializar());
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_verificarSeparacaoInterrompida());
    });
  }

  /// Avisa uma vez, ao abrir a obra, que a tentativa anterior de separar
  /// stems foi interrompida pelo Android (LMK/OOM).
  Future<void> _verificarSeparacaoInterrompida() async {
    final interrompida = await widget.consumirSeparacaoInterrompida();
    if (!interrompida || !mounted) return;
    await alertarSeparacaoInterrompida(context, CoreL10n.of(context));
  }

  @override
  void didUpdateWidget(StudyPage anterior) {
    super.didUpdateWidget(anterior);
    if (anterior.stems != widget.stems) {
      _stems = widget.stems;
      if (_stems == null) _foco = FocoDeEscuta.mixCompleta;
    }
    if (anterior.acordes != widget.acordes || anterior.cifra != widget.cifra) {
      if (anterior.cifra != widget.cifra) _cifraLocal = null;
      _prepararCifra();
    }
  }

  void _prepararCifra() {
    final cifra = _cifraAtual;
    _marcasDaCifra = cifra == null
        ? const <MarcaDaCifra>[]
        : achatarMarcasDaCifra(cifra);
    _alinhamento = cifra == null
        ? const <int?>[]
        : alinharAcordesComCifra(widget.acordes, cifra);
    _acordesQuePassam = acordesQuePassam(
      widget.acordes,
      _marcasDaCifra,
      _alinhamento,
    );
    _acordesDoEstudo = acordesDistintos(
      _marcasDaCifra.isEmpty
          ? widget.acordes.map((trecho) => trecho.acorde)
          : _marcasDaCifra.map((marca) => marca.acorde),
    );
    _chavesDaLinha = List<GlobalKey>.generate(
      cifra == null ? 0 : totalDeLinhasDaCifra(cifra),
      (_) => GlobalKey(),
    );
    _ultimaLinhaRolada = null;
  }

  /// Grava as preferências no `ajustes.json` e, se falhar, avisa na tela sem
  /// desfazer a escolha desta sessão (fail-loud, não fallback silencioso).
  void _gravarPreferencias() {
    try {
      salvarPreferenciasDoEstudo(_preferencias, raiz: widget.raiz);
    } on Object catch (erro) {
      if (!mounted) return;
      final l10n = CoreL10n.of(context);
      avisarErro(
        ScaffoldMessenger.of(context),
        l10n.studyPrefsSaveFailed,
        erro,
      );
    }
  }

  void _mudouVisao(VisaoDeDiagrama visao) {
    setState(() {
      _preferencias = _preferencias.copyWith(visao: visao);
    });
    _gravarPreferencias();
  }

  void _mudouAfinacao(int afinacao) {
    setState(() {
      _preferencias = _preferencias.copyWith(afinacao: afinacao);
    });
    _gravarPreferencias();
  }

  void _mudouCapo(int capo) {
    setState(() {
      _preferencias = _preferencias.copyWith(capo: capo);
    });
    _gravarPreferencias();
  }

  void _mudouPadraoDePalhetada(String padrao) {
    setState(() {
      _preferencias = _preferencias.copyWith(padraoDePalhetada: padrao);
    });
    _gravarPreferencias();
  }

  /// Abre o editor nativo da cifra (ADR-0057) numa rota empilhada: o player
  /// continua tocando porque esta tela não é desmontada. Ao salvar, relê o
  /// texto no parser e reancora a cifra sem reiniciar o áudio.
  Future<void> _editarCifra() async {
    final id = widget.obraId;
    if (id == null) return;
    final l10n = CoreL10n.of(context);
    final titulo = widget.titulo;
    final editada = await widget.abrirEditor(
      context,
      id: id,
      titulo: titulo,
      textoInicial: null,
    );
    if (!mounted || editada == null) return;
    try {
      final lida = await (widget.lerCifra ?? (t) => readSong(input: t))(
        editada.texto,
      );
      if (!mounted) return;
      setState(() {
        _cifraLocal = lida;
        _prepararCifra();
      });
    } on Object catch (erro) {
      if (!mounted) return;
      avisarErro(ScaffoldMessenger.of(context), l10n.comumNaoDeuCerto, erro);
      return;
    }
    final avisou = mostrarAvisoDaGravacao(
      context,
      resultado: editada.resultado,
      id: id,
      titulo: titulo,
    );
    if (!avisou) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.cifraSalvaNaObra)));
    }
  }

  Future<String> _caminhoDoFoco(FocoDeEscuta foco) async {
    final stems = _stems;
    if (foco == FocoDeEscuta.mixCompleta || stems == null) return widget.mix;
    return widget.mixarFoco(mix: widget.mix, stems: stems, foco: foco);
  }

  /// Confirmação antes de apagar os stems guardados da gravação.
  Future<bool> _confirmarExclusaoDeStems(CoreL10n l10n) async {
    final resposta = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.stemsExcluirTitulo),
        content: Text(l10n.stemsExcluirMensagem),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(l10n.comumCancelar),
          ),
          FilledButton(
            key: const Key('confirmar-excluir-stems'),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(l10n.comumExcluir),
          ),
        ],
      ),
    );
    return resposta ?? false;
  }

  /// Exclui os stems do cache; com [separarDeNovo], separa imediatamente.
  Future<void> _excluirStems({required bool separarDeNovo}) async {
    if (_separandoStems) return;
    final l10n = CoreL10n.of(context);
    if (!await _confirmarExclusaoDeStems(l10n)) return;
    if (!mounted) return;
    // Quem está ouvindo um foco não pode continuar preso a um mixdown dos
    // stems apagados: volta para a mix antes de excluir.
    if (_foco != FocoDeEscuta.mixCompleta) {
      await _mudarFoco(FocoDeEscuta.mixCompleta);
      if (!mounted || _foco != FocoDeEscuta.mixCompleta) return;
    }
    setState(() {
      _separandoStems = true;
      _erroStems = null;
    });
    try {
      await widget.excluirStems(widget.mix);
    } on Object catch (erro) {
      if (mounted) {
        setState(() {
          _erroStems = '$erro';
          _separandoStems = false;
        });
      }
      return;
    }
    if (!mounted) return;
    setState(() {
      _stems = null;
      _separandoStems = false;
    });
    if (separarDeNovo) await _separarStems();
  }

  /// Separa os stems da gravação sob demanda (sem apagar antes), com progresso
  /// real por chunk e alerta explícito se falhar.
  Future<void> _separarStems() async {
    if (_separandoStems) return;
    final l10n = CoreL10n.of(context);
    setState(() {
      _separandoStems = true;
      _etapaSeparacaoStems = EtapaSeparacao.preparando;
      _progressoSeparacaoStems = 0;
      _erroStems = null;
    });
    String? falha;
    try {
      await for (final evento in widget.separarStemsComProgresso(widget.mix)) {
        if (!mounted) return;
        if (evento.erro != null) {
          falha = evento.erro;
        } else if (evento.stems != null) {
          setState(() {
            _stems = evento.stems;
            _etapaSeparacaoStems = EtapaSeparacao.concluida;
            _progressoSeparacaoStems = 1;
          });
        } else {
          setState(() {
            _etapaSeparacaoStems = evento.etapa;
            _progressoSeparacaoStems =
                evento.fracao.clamp(0.0, 1.0).toDouble();
          });
        }
      }
      if (falha == null && _stems == null) {
        falha = l10n.separacaoFalhouSemMotivo;
      }
    } on Object catch (erro) {
      falha = '$erro';
    }
    if (!mounted) return;
    setState(() {
      _separandoStems = false;
      if (falha != null) _erroStems = falha;
    });
    if (falha != null && mounted) {
      await alertarFalhaSeparacao(context, l10n, falha);
    }
  }

  Future<void> _inicializar() async {
    var caminho = widget.mix;
    try {
      try {
        caminho = await _caminhoDoFoco(_foco);
      } on Object catch (erro) {
        if (_foco == FocoDeEscuta.mixCompleta) rethrow;
        // O foco salvo não pôde ser renderizado: cai na mix completa e mostra
        // o motivo na tela (fail-loud, sem esconder a falha).
        _foco = FocoDeEscuta.mixCompleta;
        if (mounted) setState(() => _erro = '$erro');
      }
      final motor = widget.criarEngine(caminho);
      await motor.abrir(caminho);
      if (widget.comecarEm > Duration.zero) {
        await motor.buscar(widget.comecarEm);
        if (mounted) setState(() => _posicao = widget.comecarEm);
      }
      _player = motor;
    } on Object catch (erro) {
      if (mounted) setState(() => _erro = '$erro');
      return;
    }
    final motor = _player!;
    _assinaturas
      ..add(
        motor.posicao.listen((p) {
          if (!mounted) return;
          setState(() => _posicao = p);
          _agendarRolagem();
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
  }

  @override
  void dispose() {
    for (final assinatura in _assinaturas) {
      unawaited(assinatura.cancel());
    }
    _tempoContagem?.cancel();
    _rolagem.dispose();
    _relogio?.parar();
    unawaited(_cliquePlayer?.liberar());
    unawaited(_player?.pausar());
    unawaited(_player?.liberar());
    final fim = _duracao;
    final terminou =
        fim != null && _posicao >= fim - const Duration(seconds: 2);
    widget.aoFechar?.call(terminou ? Duration.zero : _posicao);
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

  /// Troca o foco de escuta **sem trocar de player**: renderiza a fonte nova
  /// (mix completa ou mixdown com o stem destacado), mantém posição, velocidade,
  /// loop e o estado de tocar/pausar. A escolha fica em `ajustes.json`.
  Future<void> _mudarFoco(FocoDeEscuta novo) async {
    if (_trocandoFoco || _separandoStems || novo == _foco) return;
    if (novo != FocoDeEscuta.mixCompleta && _stems == null) return;
    final motor = _player;
    final anterior = _foco;
    if (motor == null) {
      setState(() => _foco = novo);
      _gravarFoco(novo);
      return;
    }
    setState(() {
      _foco = novo;
      _trocandoFoco = true;
      _erro = null;
    });
    try {
      final fonte = await _caminhoDoFoco(novo);
      final posicao = _posicao;
      final estavaTocando = _tocando;
      _cancelarContagem();
      await motor.pausar();
      _relogio?.parar();
      _metronomo?.parar();
      await motor.abrir(fonte);
      await motor.definirVelocidade(_fatorDeVelocidade);
      final inicio = _loopA;
      final fim = _loopB;
      final loopValido = inicio != null && fim != null && fim > inicio;
      await motor.definirLoop(
        loopValido ? inicio : null,
        loopValido ? fim : null,
      );
      if (posicao > Duration.zero) await motor.buscar(posicao);
      if (estavaTocando) {
        await motor.tocar();
        _ligarCliqueSePreciso();
      }
      if (mounted) {
        setState(() {
          _posicao = posicao;
          _tocando = estavaTocando;
        });
      }
      _gravarFoco(novo);
    } on Object catch (erro) {
      if (!mounted) return;
      setState(() {
        _foco = anterior;
        _erro = '$erro';
      });
    } finally {
      if (mounted) setState(() => _trocandoFoco = false);
    }
  }

  void _gravarFoco(FocoDeEscuta foco) {
    try {
      salvarFocoDeEscuta(foco, raiz: widget.raiz);
    } on Object catch (erro) {
      if (!mounted) return;
      final l10n = CoreL10n.of(context);
      avisarErro(
        ScaffoldMessenger.of(context),
        l10n.studyPrefsSaveFailed,
        erro,
      );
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
      await motor.pausar();
      _relogio?.parar();
      _metronomo?.parar();
      if (mounted) setState(() => _tocando = false);
      return;
    }
    final temLoop = _loopA != null && _loopB != null && _loopB! > _loopA!;
    if ((_pedeContagem || temLoop) && _bpmEfetivo != null && _bpmEfetivo! > 0) {
      _iniciarContagem();
      return;
    }
    await _tocarAgora();
  }

  Future<void> _tocarAgora() async {
    final motor = _player;
    if (motor == null) return;
    _pedeContagem = false;
    await motor.definirVelocidade(_fatorDeVelocidade);
    await motor.tocar();
    if (mounted) setState(() => _tocando = true);
    _ligarCliqueSePreciso();
  }

  void _iniciarContagem() {
    final bpm = _bpmEfetivo;
    if (bpm == null || bpm <= 0) return;
    final total = batidasDaContagem(_cifraAtual?.time);
    _tempoContagem?.cancel();
    setState(() => _contagemRestante = total);
    _tocarCliqueDaContagem();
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
      _tocarCliqueDaContagem();
      _agendarTiqueDaContagem(restante - 1, bpm);
    });
  }

  void _tocarCliqueDaContagem() {
    if (_cliqueLigado) _cliquePlayer?.tocar();
  }

  void _cancelarContagem() {
    _tempoContagem?.cancel();
    _tempoContagem = null;
    if (mounted && _contagemRestante != null) {
      setState(() => _contagemRestante = null);
    }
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
    _cancelarContagem();
    await _player?.buscar(posicao);
    if (!_tocando) _pedeContagem = true;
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
    if (valido && !_tocando) _pedeContagem = true;
    await _player?.definirLoop(valido ? inicio : null, valido ? fim : null);
  }

  /// O índice global da marca da cifra que corresponde ao acorde soando.
  int? _indiceAtivoNaCifra() {
    final segundos = _posicao.inMilliseconds / 1000.0;
    final trecho = indiceDoAcordeEm(widget.acordes, segundos);
    if (trecho == null || trecho >= _alinhamento.length) return null;
    final marca = _alinhamento[trecho];
    if (marca == null || marca >= _marcasDaCifra.length) return null;
    return marca;
  }

  void _agendarRolagem() {
    if (!mounted || _cifraAtual == null) return;
    final indice = _indiceAtivoNaCifra();
    if (indice == null) return;
    final linha = _marcasDaCifra[indice].linha;
    if (linha == _ultimaLinhaRolada || linha >= _chavesDaLinha.length) return;
    _ultimaLinhaRolada = linha;
    WidgetsBinding.instance.addPostFrameCallback((_) => _rolarParaLinha(linha));
  }

  void _rolarParaLinha(int linha) {
    if (!mounted || !_rolagem.hasClients) return;
    final linhaCtx = _chavesDaLinha[linha].currentContext;
    final conteudoCtx = _chaveConteudo.currentContext;
    if (linhaCtx == null || conteudoCtx == null) return;
    final linhaObj = linhaCtx.findRenderObject();
    final conteudoObj = conteudoCtx.findRenderObject();
    if (linhaObj is! RenderBox ||
        conteudoObj is! RenderBox ||
        !linhaObj.hasSize ||
        !conteudoObj.hasSize) {
      return;
    }
    final topo = linhaObj.localToGlobal(Offset.zero, ancestor: conteudoObj).dy;
    final alvo = (_rolagem.offset + topo - 72).clamp(
      _rolagem.position.minScrollExtent,
      _rolagem.position.maxScrollExtent,
    );
    if ((alvo - _rolagem.offset).abs() < 1) return;
    unawaited(
      _rolagem.animateTo(
        alvo.toDouble(),
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      ),
    );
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
    final cifraAtual = _cifraAtual;
    final indiceAtivo = _indiceAtivoNaCifra();
    final segundos = _posicao.inMilliseconds / 1000.0;
    final acordeAtivo = acordeEm(_acordesQuePassam, segundos)?.acorde;
    return Scaffold(
      appBar: AppBar(
        title: NomeDaTela(widget.titulo, detalhe: l10n.studyTitle),
        actions: acoesDaBarra(context, <AcaoDaBarra>[
          if (widget.obraId != null && cifraAtual != null)
            AcaoDaBarra(
              chave: const Key('estudo-editar-cifra'),
              icone: Icons.edit_note,
              nome: l10n.cifraEditar,
              fazer: _editarCifra,
              fixa: true,
            ),
          // O que apaga fica no menu, longe da cifra (E-016, EST-3).
          if (_stems != null) ...<AcaoDaBarra>[
            AcaoDaBarra(
              chave: const Key('estudo-excluir-e-separar-stems'),
              icone: Icons.refresh,
              nome: l10n.stemsExcluirESeparar,
              fazer: _separandoStems
                  ? null
                  : () => _excluirStems(separarDeNovo: true),
              recolhida: true,
            ),
            AcaoDaBarra(
              chave: const Key('estudo-excluir-stems'),
              icone: Icons.delete_outline,
              nome: l10n.stemsExcluir,
              fazer: _separandoStems
                  ? null
                  : () => _excluirStems(separarDeNovo: false),
              recolhida: true,
            ),
          ],
        ], chaveDoMenu: const Key('estudo-mais')),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                if (_erro != null)
                  FraseDeErro(l10n.scorePlayerError, detalhe: _erro!),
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
                  contagem: _contagemRestante,
                  bpm: widget.bpm,
                  time: cifraAtual?.time,
                  foco: _foco,
                  temStems: _stems != null,
                  trocandoFoco: _trocandoFoco,
                  aoMudarFoco: _mudarFoco,
                  aoAlternarPlay: _alternarPlay,
                  aoBuscar: _buscar,
                  aoDefinirBpm: _definirBpm,
                  aoAlternarClique: _alternarClique,
                  aoMarcarA: _marcarLoopA,
                  aoMarcarB: _marcarLoopB,
                  aoLimparLoop: _limparLoop,
                ),
                if (_stems == null) ...<Widget>[
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 4,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: <Widget>[
                      OutlinedButton.icon(
                        key: const Key('estudo-separar-stems'),
                        onPressed: _separandoStems ? null : _separarStems,
                        icon: const Icon(Icons.graphic_eq, size: 18),
                        label: Text(l10n.audioImportSeparate),
                      ),
                      IconButton(
                        key: const Key('estudo-separacao-info'),
                        tooltip: l10n.separacaoInfoTitulo,
                        onPressed: () => mostrarInfoSeparacao(context, l10n),
                        icon: const Icon(Icons.info_outline, size: 20),
                      ),
                    ],
                  ),
                ],
                if (_separandoStems)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: ProgressoDaSeparacao(
                      etapa: _etapaSeparacaoStems,
                      fracao: _progressoSeparacaoStems,
                      l10n: l10n,
                    ),
                  ),
                if (_erroStems != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: FraseDeErro(
                      l10n.audioImportSeparateFailed,
                      detalhe: _erroStems!,
                    ),
                  ),
                if (widget.acordes.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 8),
                  _FaixaDoAgora(
                    acordes: _acordesQuePassam,
                    daGravacao: (trecho) =>
                        _marcasDaCifra.isNotEmpty &&
                        _alinhamento[trecho] == null,
                    posicao: _posicao,
                    sistema: _sistema,
                    tom: cifraAtual?.key,
                    l10n: l10n,
                  ),
                ],
                if (widget.bpm != null) ...<Widget>[
                  const SizedBox(height: 8),
                  PalhetadaDoEstudo(
                    time: cifraAtual?.time,
                    posicao: _posicao,
                    tocando: _tocando,
                    bpm: widget.bpm!,
                    padraoInicial: _preferencias.padraoDePalhetada,
                    aoMudarPadrao: _mudouPadraoDePalhetada,
                  ),
                ],
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: SizedBox.expand(
              key: _chaveConteudo,
              child: SingleChildScrollView(
                key: const Key('estudo-conteudo'),
                controller: _rolagem,
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    if (widget.acordes.isNotEmpty) ...<Widget>[
                      EstudoGuiado(
                        acordes: _acordesDoEstudo,
                        acordeAtivo: acordeAtivo,
                        sistema: _sistema,
                        tom: cifraAtual?.key,
                        visaoInicial: _preferencias.visao,
                        afinacaoInicial: _preferencias.afinacao,
                        capoInicial: _preferencias.capo,
                        aoMudarVisao: _mudouVisao,
                        aoMudarAfinacao: _mudouAfinacao,
                        aoMudarCapo: _mudouCapo,
                        desenhar: widget.desenhar,
                      ),
                      const SizedBox(height: 16),
                    ],
                    // A anotação pessoal da obra (ADR-0060): só com obra salva, e
                    // só neste aparelho.
                    if (widget.obraId != null) ...<Widget>[
                      AnotacaoDaObraCard(
                        obraId: widget.obraId!,
                        baseDir: bibliotecaDir(),
                        ler: widget.lerAnotacao,
                        salvar: widget.salvarAnotacao,
                      ),
                      const SizedBox(height: 16),
                    ],
                    if (cifraAtual != null) ...<Widget>[
                      CifraRenderizada(
                        cifra: cifraAtual,
                        sistema: _sistema,
                        indiceAtivo: indiceAtivo,
                        chavesDeLinha: _chavesDaLinha,
                      ),
                      const SizedBox(height: 24),
                    ],
                  ],
                ),
              ),
            ),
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
    required this.contagem,
    required this.bpm,
    this.time,
    required this.foco,
    required this.temStems,
    required this.trocandoFoco,
    required this.aoMudarFoco,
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
  final int? contagem;
  final double? bpm;
  final String? time;
  final FocoDeEscuta foco;
  final bool temStems;
  final bool trocandoFoco;
  final ValueChanged<FocoDeEscuta> aoMudarFoco;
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
            if (contagem != null) ...<Widget>[
              const SizedBox(width: 16),
              Text(
                l10n.studyCountIn,
                style: Theme.of(context).textTheme.labelLarge,
              ),
              const SizedBox(width: 6),
              Text(
                '$contagem',
                key: const Key('estudo-contagem'),
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: Theme.of(context).colorScheme.primary,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ],
        ),
        if (temStems)
          Padding(
            padding: const EdgeInsets.only(top: 4, bottom: 4),
            child: Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 4,
              children: <Widget>[
                Text(
                  l10n.studyListen,
                  style: Theme.of(context).textTheme.labelLarge,
                ),
                DropdownButton<FocoDeEscuta>(
                  key: const Key('estudo-foco'),
                  value: foco,
                  onChanged: trocandoFoco
                      ? null
                      : (v) {
                          if (v != null) aoMudarFoco(v);
                        },
                  items: <DropdownMenuItem<FocoDeEscuta>>[
                    for (final f in kFocosDeEscuta)
                      DropdownMenuItem<FocoDeEscuta>(
                        value: f,
                        key: ValueKey<String>(
                          'estudo-foco-${idDoFocoDeEscuta(f)}',
                        ),
                        child: Text(rotuloDoFoco(l10n, f)),
                      ),
                  ],
                ),
                if (trocandoFoco)
                  const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
              ],
            ),
          )
        else
          Padding(
            padding: const EdgeInsets.only(top: 2, bottom: 4),
            child: Text(
              l10n.studySemStems,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        if (temStems && foco != FocoDeEscuta.mixCompleta)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text(
              l10n.studyFocoDestaque,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        Slider(
          value: posicao.inMilliseconds
              .clamp(0, total.inMilliseconds)
              .toDouble(),
          max: total.inMilliseconds > 0 ? total.inMilliseconds.toDouble() : 1,
          onChanged: total.inMilliseconds > 0
              ? (v) => aoBuscar(Duration(milliseconds: v.round()))
              : null,
        ),
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          runSpacing: 4,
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
              onPressed: bpm == null
                  ? null
                  : () => aoAlternarClique(!cliqueLigado),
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
                  : '${l10n.studyLoop}: ${minutosESegundos(loopA!)}–${minutosESegundos(loopB!)}',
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

Future<String> _mixarFocoPadrao({
  required String mix,
  required Stems stems,
  required FocoDeEscuta foco,
}) => mixarComFoco(mix: mix, stems: stems, foco: foco);

/// O rótulo do foco no seletor do player.
String rotuloDoFoco(CoreL10n l10n, FocoDeEscuta foco) => switch (foco) {
  FocoDeEscuta.mixCompleta => l10n.studyFocoMix,
  FocoDeEscuta.bateria => l10n.stemsBateria,
  FocoDeEscuta.baixo => l10n.stemsBaixo,
  FocoDeEscuta.voz => l10n.stemsVoz,
  FocoDeEscuta.violaoGuitarra => l10n.studyFocoCordas,
  FocoDeEscuta.teclado => l10n.stemsTeclado,
  FocoDeEscuta.outros => l10n.studyFocoOutros,
};

typedef MixarFoco =
    Future<String> Function({
      required String mix,
      required Stems stems,
      required FocoDeEscuta foco,
    });

String minutosESegundos(Duration d) {
  final minutos = d.inMinutes;
  final segundos = d.inSeconds % 60;
  return '$minutos:${segundos.toString().padLeft(2, '0')}';
}

/// A faixa do **agora × depois**: o acorde que soa e a próxima mudança, pelo
/// tempo do player, com o nome escrito como na cifra. É a contagem que o dono
/// pediu (2026-12-11) — o acorde anda na linha do tempo, num bloco só.
class _FaixaDoAgora extends StatelessWidget {
  const _FaixaDoAgora({
    required this.acordes,
    required this.daGravacao,
    required this.posicao,
    required this.sistema,
    required this.tom,
    required this.l10n,
  });

  final List<TrechoAcorde> acordes;

  /// Se a cifra não escreve o acorde do trecho: ele aparece entre parênteses,
  /// para não se passar pelo dela.
  final bool Function(int trecho) daGravacao;
  final Duration posicao;
  final SistemaDeNotacao sistema;
  final String? tom;
  final CoreL10n l10n;

  @override
  Widget build(BuildContext context) {
    final segundos = posicao.inMilliseconds / 1000.0;
    final agora = indiceDoAcordeEm(acordes, segundos);
    final depois = proximoAcorde(acordes, segundos);
    if (agora == null && depois == null) return const SizedBox.shrink();
    final cores = Theme.of(context).colorScheme;
    Widget acorde(int trecho, TextStyle estilo, {String resto = ''}) {
      final nome = nomeDoAcorde(acordes[trecho].acorde, sistema, tom: tom);
      if (!daGravacao(trecho)) return Text('$nome$resto', style: estilo);
      return Tooltip(
        message: l10n.studyChordFromRecording,
        child: Text(
          '($nome)$resto',
          style: estilo.copyWith(color: cores.onSurfaceVariant),
        ),
      );
    }

    // O nome é o que o músico escreveu, de qualquer tamanho: não cabendo lado a
    // lado, o "depois" desce uma linha.
    Widget parte(String rotulo, Widget nome, {Widget? antes}) => Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        ?antes,
        Text(
          rotulo,
          style: KentronType.labelSm.copyWith(
            color: cores.onSurfaceVariant,
            letterSpacing: 1.0,
            fontSize: 10,
          ),
        ),
        const SizedBox(width: 8),
        Flexible(child: nome),
      ],
    );

    return Wrap(
      spacing: 16,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: <Widget>[
        parte(
          l10n.stageNow,
          agora == null
              ? Text('—', style: KentronType.notationMd.copyWith(fontSize: 24))
              : acorde(
                  agora,
                  KentronType.notationMd.copyWith(
                    color: cores.secondary,
                    fontSize: 24,
                  ),
                ),
        ),
        parte(
          l10n.stageAfter,
          depois == null
              ? Text(
                  '—',
                  style: KentronType.labelMd.copyWith(color: cores.outline),
                )
              : acorde(
                  depois.indice,
                  KentronType.labelMd.copyWith(
                    color: cores.primary,
                    fontSize: 13,
                  ),
                  resto: ' · ${depois.faltamS.toStringAsFixed(1)} s',
                ),
          antes: const Padding(
            padding: EdgeInsets.only(right: 8),
            child: Icon(
              Icons.arrow_forward,
              size: 14,
              color: KentronColors.outline,
            ),
          ),
        ),
      ],
    );
  }
}
