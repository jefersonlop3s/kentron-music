import 'package:core_l10n/core_l10n.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/score_renderer.dart';
import 'package:material_ui/material_ui.dart';

/// Carrega a notação do motor para a tela. Função de topo para os testes
/// herméticos injetarem um dublê — o default é a ponte real.
Future<NotacaoResumo> carregarNotacaoDaAnalise(
  String caminho,
  String titulo,
) => notacaoDaAnalise(caminho: caminho, titulo: titulo);

/// A **partitura/tablatura** da gravação: o motor decide a grade, os acordes e a
/// linha do baixo (com corda/traste), e esta tela desenha.
///
/// Sem grade confiável o motor **abstém** e a tela diz isso — não desenha
/// compasso inventado. A mesma notação pode ser vista como pauta (clave de fá)
/// ou como tablatura de contrabaixo quando há linha do baixo.
class ScorePage extends StatefulWidget {
  const ScorePage({super.key, this.caminho, this.titulo, this.carregar});

  /// Caminho do áudio já analisado (o que o app está mostrando).
  final String? caminho;

  /// Título da obra; vazio deixa o motor usar o nome do arquivo.
  final String? titulo;

  /// Carregador injetável para testes; `null` usa a ponte real.
  final Future<NotacaoResumo> Function(String caminho, String titulo)? carregar;

  @override
  State<ScorePage> createState() => _ScorePageState();
}

class _ScorePageState extends State<ScorePage> {
  Future<NotacaoResumo>? _futuro;
  ScoreMode _modo = ScoreMode.staff;

  @override
  void initState() {
    super.initState();
    _futuro = _carregar();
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

  @override
  Widget build(BuildContext context) {
    final l10n = CoreL10n.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.scoreTitle)),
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
          return _Mensagem(
            icone: Icons.music_off_outlined,
            titulo: l10n.scoreUnavailable,
            detalhe: l10n.scoreAbstained,
          );
        }
        return _NotacaoDesenhada(
          resumo: resumo,
          modo: _modo,
          onModo: (modo) => setState(() => _modo = modo),
        );
      },
    );
  }
}

class _NotacaoDesenhada extends StatelessWidget {
  const _NotacaoDesenhada({
    required this.resumo,
    required this.modo,
    required this.onModo,
  });

  final NotacaoResumo resumo;
  final ScoreMode modo;
  final ValueChanged<ScoreMode> onModo;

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
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: <Widget>[
                  _Dado(
                    rotulo: l10n.scoreKey,
                    valor: resumo.tom ?? '—',
                  ),
                  _Dado(
                    rotulo: l10n.scoreTime,
                    valor: '${resumo.compassoNum}/${resumo.compassoDen}',
                  ),
                  _Dado(
                    rotulo: l10n.audioImportBpm,
                    valor: resumo.bpm.toStringAsFixed(0),
                  ),
                  _Dado(
                    rotulo: l10n.scoreBars,
                    valor: '${resumo.compassos.length}',
                  ),
                  _Dado(rotulo: l10n.scoreNotes, valor: '$notas'),
                  _Dado(
                    rotulo: l10n.scoreInstrument,
                    valor: resumo.instrumento,
                  ),
                ],
              ),
              if (temTab) ...<Widget>[
                const SizedBox(height: 12),
                SegmentedButton<ScoreMode>(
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
                  child: ScoreRenderer(resumo: resumo, mode: modo),
                ),
        ),
      ],
    );
  }
}

class _Dado extends StatelessWidget {
  const _Dado({required this.rotulo, required this.valor});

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
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: cores.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            valor,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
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
