import 'dart:async';

import 'package:core_l10n/core_l10n.dart';
import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:kentron_app/src/design/kentron_widgets.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/biblioteca_dir.dart';
import 'package:kentron_app/src/stage/erro_do_nucleo.dart';
import 'package:kentron_app/src/stage/pesos_da_polifonia.dart';
import 'package:kentron_app/src/stage/player_engine.dart';
import 'package:kentron_app/src/stage/score_renderer.dart';
import 'package:kentron_app/src/stage/tocador_da_gravacao.dart';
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

/// As três vistas da gravação: a pauta e a tablatura do baixo, e o piano.
enum VistaDaPartitura { partitura, tablatura, piano }

/// A **partitura** da gravação: o motor decide os compassos, os acordes e as
/// notas; esta tela desenha, toca junto e leva a pessoa às notas em dúvida.
///
/// Sem compasso confiável o motor **abstém**, e a tela diz isso: não desenha
/// compasso inventado.
class ScorePage extends StatefulWidget {
  const ScorePage({
    super.key,
    this.caminho,
    this.titulo,
    this.vistaInicial = VistaDaPartitura.partitura,
    this.carregar,
    this.carregarPolifonica,
    this.criarEngine = criarEngineScore,
    this.raiz,
  });

  /// Caminho do áudio já analisado (o que o app está mostrando).
  final String? caminho;

  /// Título da obra; vazio deixa o motor usar o nome do arquivo.
  final String? titulo;

  final VistaDaPartitura vistaInicial;

  /// Carregador injetável para testes; `null` usa a ponte real.
  final Future<NotacaoResumo> Function(String caminho, String titulo)? carregar;

  /// Carregador injetável da partitura de piano; `null` baixa/instala o peso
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
  late VistaDaPartitura _vista = widget.vistaInicial;

  /// O que cada leitura deu. Sem resumo e sem falha, ainda está lendo.
  NotacaoResumo? _baixo;
  bool _semBaixo = false;
  NotacaoResumo? _piano;
  bool _lendoPiano = false;
  bool _semPiano = false;

  /// Qual das notas para conferir está à vista; `null` antes do primeiro toque.
  int? _conferindo;

  late final TocadorDaGravacao _tocador = TocadorDaGravacao(
    criarEngine: widget.criarEngine,
    raiz: widget.raiz,
    aoFalharAoGravar: (erro) {
      if (!mounted) return;
      avisarErro(
        ScaffoldMessenger.of(context),
        CoreL10n.of(context).scorePrefsSaveFailed,
        erro,
      );
    },
  );

  String get _caminho => widget.caminho?.trim() ?? '';
  bool get _semGravacao => widget.carregar == null && _caminho.isEmpty;

  /// A notação que está na tela.
  NotacaoResumo? get _resumo =>
      _vista == VistaDaPartitura.piano ? _piano : _baixo;

  @override
  void initState() {
    super.initState();
    if (!_semGravacao) unawaited(_lerBaixo());
    if (_vista == VistaDaPartitura.piano) unawaited(_lerPiano());
  }

  @override
  void dispose() {
    _tocador.dispose();
    super.dispose();
  }

  Future<void> _lerBaixo() async {
    try {
      final resumo = await (widget.carregar ?? carregarNotacaoDaAnalise)(
        _caminho,
        widget.titulo ?? '',
      );
      if (!mounted) return;
      setState(() {
        _baixo = resumo;
        if (_vista == VistaDaPartitura.tablatura && !temTablatura(resumo)) {
          _vista = VistaDaPartitura.partitura;
        }
      });
      _acompanhar();
    } on Object {
      // Falha aqui é a abstenção do motor, e a tela a diz com palavras.
      if (mounted) setState(() => _semBaixo = true);
    }
  }

  Future<void> _lerPiano() async {
    if (_piano != null || _lendoPiano || _caminho.isEmpty) return;
    setState(() {
      _lendoPiano = true;
      _semPiano = false;
    });
    try {
      final carregar = widget.carregarPolifonica;
      if (carregar == null) await baixarEInstalarPesoPolifonico();
      final resumo = await (carregar ?? carregarNotacaoPolifonicaDaAnalise)(
        _caminho,
        widget.titulo ?? '',
      );
      if (mounted) setState(() => _piano = resumo);
    } on Object {
      if (mounted) setState(() => _semPiano = true);
    }
    if (!mounted) return;
    setState(() => _lendoPiano = false);
    _acompanhar();
  }

  /// O player segue o andamento e os compassos do que está na tela.
  void _acompanhar() {
    final resumo = _resumo;
    if (resumo == null || resumo.compassos.isEmpty) return;
    _tocador.acompanhar(
      bpm: resumo.bpm,
      compasso: '${resumo.compassoNum}/${resumo.compassoDen}',
      inicioS: resumo.compassos.first.inicioS,
    );
    unawaited(_tocador.abrir(_caminho));
  }

  void _trocarVista(VistaDaPartitura vista) {
    setState(() {
      _vista = vista;
      _conferindo = null;
    });
    if (vista == VistaDaPartitura.piano) unawaited(_lerPiano());
    _acompanhar();
  }

  /// Leva à próxima nota em dúvida: a tela rola até ela e a gravação vai para o
  /// começo do compasso, pronta para ouvir.
  void _conferirProxima(NotacaoResumo resumo, List<NotaParaConferir> notas) {
    final proxima = _conferindo == null ? 0 : (_conferindo! + 1) % notas.length;
    setState(() => _conferindo = proxima);
    final inicio = resumo.compassos[notas[proxima].compasso].inicioS;
    unawaited(
      _tocador.buscar(Duration(microseconds: (inicio * 1000000).round())),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = CoreL10n.of(context);
    final resumo = _resumo;
    final nome = widget.titulo?.trim() ?? '';
    final titulo = nome.isNotEmpty ? nome : (_baixo ?? _piano)?.titulo ?? '';
    final baixo = _baixo;
    return Scaffold(
      appBar: AppBar(
        title: NomeDaTela(
          titulo.isEmpty ? l10n.scoreTitle : titulo,
          detalhe: titulo.isEmpty ? null : _detalhe(l10n, resumo),
        ),
      ),
      body: _semGravacao
          ? _Mensagem(
              titulo: l10n.scoreUnavailable,
              detalhe: l10n.scoreSourceMissing,
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                  child: EscolhaEmLinha<VistaDaPartitura>(
                    valor: _vista,
                    aoEscolher: _trocarVista,
                    opcoes: <(VistaDaPartitura, String, String)>[
                      (
                        VistaDaPartitura.partitura,
                        'score-vista-partitura',
                        l10n.scoreViewScore,
                      ),
                      if (baixo == null
                          ? _vista == VistaDaPartitura.tablatura
                          : temTablatura(baixo))
                        (
                          VistaDaPartitura.tablatura,
                          'score-vista-tablatura',
                          l10n.scoreViewTab,
                        ),
                      (
                        VistaDaPartitura.piano,
                        'score-vista-piano',
                        l10n.scoreViewPiano,
                      ),
                    ],
                  ),
                ),
                Expanded(child: _musica(l10n, resumo)),
                // O aviso serve à partitura: com a letra grande do aparelho ele
                // cresce até o tamanho da barra, e não por cima da música.
                if (resumo != null)
                  MediaQuery.withClampedTextScaling(
                    maxScaleFactor: 1.34,
                    child: _paraConferir(l10n, resumo),
                  ),
                if (resumo != null) PlayerEmbaixo(tocador: _tocador),
              ],
            ),
    );
  }

  /// “Contrabaixo · G · 4/4”: o que está escrito, sem ocupar a tela.
  String _detalhe(CoreL10n l10n, NotacaoResumo? resumo) => resumo == null
      ? l10n.scoreTitle
      : <String>[
          if (_vista == VistaDaPartitura.piano)
            l10n.scoreViewPiano
          else if (temTablatura(resumo))
            l10n.scoreBass
          else
            l10n.scoreTitle,
          ?resumo.tom,
          '${resumo.compassoNum}/${resumo.compassoDen}',
        ].join(' · ');

  Widget _musica(CoreL10n l10n, NotacaoResumo? resumo) {
    final piano = _vista == VistaDaPartitura.piano;
    if (resumo == null) {
      if (piano ? _semPiano : _semBaixo) {
        return _Mensagem(
          titulo: piano ? l10n.scorePianoUnavailable : l10n.scoreUnavailable,
          detalhe: piano ? l10n.scorePianoHint : l10n.scoreAbstained,
          aoTentarDeNovo: piano ? _lerPiano : null,
        );
      }
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 16,
          children: <Widget>[
            const CircularProgressIndicator(),
            Text(piano ? l10n.scorePianoLoading : l10n.scoreLoading),
          ],
        ),
      );
    }
    if (!temEventos(resumo)) return _Mensagem(titulo: l10n.scoreNoEvents);
    final notas = notasParaConferir(resumo);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: ListenableBuilder(
        listenable: _tocador,
        builder: (context, _) => ScoreRenderer(
          resumo: resumo,
          mode: _vista == VistaDaPartitura.tablatura
              ? ScoreMode.tab
              : ScoreMode.staff,
          compassoAtivo: compassoEm(resumo, _tocador.posicao),
          fracaoNoCompasso: fracaoNoCompassoEm(resumo, _tocador.posicao),
          foco: _conferindo == null ? null : notas[_conferindo!].compasso,
        ),
      ),
    );
  }

  Widget _paraConferir(CoreL10n l10n, NotacaoResumo resumo) {
    final notas = notasParaConferir(resumo);
    final deFora = resumo.notasForaDaAfinacao + resumo.notasForaDaGrade;
    if (notas.isEmpty && deFora == 0) return const SizedBox.shrink();
    final qual = _conferindo;
    final sobra = deFora == 0
        ? null
        : Text(
            l10n.scoreLeftOut(deFora),
            key: const Key('score-de-fora'),
            style: KentronType.bodyMd.copyWith(
              color: KentronColors.onSurfaceVariant,
            ),
          );
    if (notas.isEmpty) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
        child: sobra,
      );
    }
    return ListTile(
      key: const Key('score-conferir'),
      minTileHeight: 48,
      minVerticalPadding: 4,
      leading: const Icon(Icons.help_outline, color: KentronColors.secondary),
      title: Text(
        qual == null
            ? l10n.scoreCheck(notas.length)
            : l10n.scoreCheckAt(
                qual + 1,
                notas.length,
                notas[qual].nota,
                notas[qual].compasso + 1,
              ),
        style: KentronType.bodyMd.copyWith(fontWeight: FontWeight.w600),
      ),
      subtitle: sobra,
      trailing: const Icon(Icons.chevron_right),
      onTap: () => _conferirProxima(resumo, notas),
    );
  }
}

class _Mensagem extends StatelessWidget {
  const _Mensagem({required this.titulo, this.detalhe, this.aoTentarDeNovo});

  final String titulo;
  final String? detalhe;
  final VoidCallback? aoTentarDeNovo;

  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 12,
        children: <Widget>[
          const Icon(
            Icons.music_off_outlined,
            size: 48,
            color: KentronColors.onSurfaceVariant,
          ),
          Text(
            titulo,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          if (detalhe != null)
            Text(
              detalhe!,
              textAlign: TextAlign.center,
              style: KentronType.bodyMd.copyWith(
                color: KentronColors.onSurfaceVariant,
              ),
            ),
          if (aoTentarDeNovo != null)
            OutlinedButton(
              key: const Key('score-tentar-de-novo'),
              onPressed: aoTentarDeNovo,
              child: Text(CoreL10n.of(context).comumTentarNovamente),
            ),
        ],
      ),
    ),
  );
}
