/// As versões da cifra de uma obra (ADR-0040, fatia 3): de quando, de quem e **o
/// que mudou em cada uma, em palavras** (E-016, F4.4). “Comparar” e “Voltar para
/// esta” ficam à vista; fixar e apagar, em “Mais opções”.
///
/// A tela **traduz**: quem lê, move e apaga revisão é a ponte (fatia 2), que valida
/// o `id` e o `rev` antes de qualquer caminho. As funções vêm injetáveis para o
/// teste não ir ao disco.
library;

import 'dart:async';

import 'package:core_l10n/core_l10n.dart';
import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:kentron_app/src/design/kentron_widgets.dart';
import 'package:kentron_app/src/rust/revisoes.dart';
import 'package:kentron_app/src/stage/biblioteca_dir.dart';
import 'package:kentron_app/src/stage/comparacao_de_cifras_page.dart';
import 'package:kentron_app/src/stage/diferenca_de_cifra.dart';
import 'package:kentron_app/src/stage/erro_do_nucleo.dart';
import 'package:kentron_app/src/stage/mudancas_da_cifra.dart';
import 'package:material_ui/material_ui.dart';

/// As cinco funções da ponte que a tela usa.
typedef ListarRevisoes =
    Future<HistoricoDaCifra> Function({
      required String baseDir,
      required String id,
    });
typedef LerRevisao =
    Future<String> Function({
      required String baseDir,
      required String id,
      required String rev,
    });
typedef MoverRevisao =
    Future<HistoricoDaCifra> Function({
      required String baseDir,
      required String id,
      required String rev,
    });
typedef FixarRevisao =
    Future<HistoricoDaCifra> Function({
      required String baseDir,
      required String id,
      required String rev,
      required bool fixa,
    });

/// O rótulo de onde a revisão veio.
String rotuloDaOrigem(CoreL10n l10n, OrigemDaCifra origem) => switch (origem) {
  OrigemDaCifra.anterior => l10n.revisaoOrigemAnterior,
  OrigemDaCifra.digitada => l10n.revisaoOrigemDigitada,
  OrigemDaCifra.colada => l10n.revisaoOrigemColada,
  OrigemDaCifra.arquivo => l10n.revisaoOrigemArquivo,
  OrigemDaCifra.gerada => l10n.revisaoOrigemGerada,
  OrigemDaCifra.banda => l10n.revisaoOrigemBanda,
  OrigemDaCifra.musicxml => l10n.revisaoOrigemMusicxml,
};

class RevisoesDaCifraPage extends StatefulWidget {
  const RevisoesDaCifraPage({
    super.key,
    required this.obraId,
    required this.titulo,
    this.listar = listarRevisoesDaCifra,
    this.ler = lerRevisaoDaCifra,
    this.usar = usarRevisaoDaCifra,
    this.manter = manterRevisaoDaCifra,
    this.fixar = fixarRevisaoDaCifra,
    this.apagar = apagarRevisaoDaCifra,
    this.agora = DateTime.now,
  });

  final String obraId;
  final String titulo;
  final ListarRevisoes listar;
  final LerRevisao ler;
  final MoverRevisao usar;
  final MoverRevisao manter;
  final FixarRevisao fixar;
  final MoverRevisao apagar;

  /// O relógio, para o teste dizer que dia é hoje.
  final DateTime Function() agora;

  @override
  State<RevisoesDaCifraPage> createState() => _RevisoesDaCifraPageState();
}

enum _Acao { fixar, soltar, apagar }

class _RevisoesDaCifraPageState extends State<RevisoesDaCifraPage> {
  HistoricoDaCifra? _historico;
  bool _carregando = true;
  String? _erro;

  /// O texto de cada versão já lida: o conteúdo de um `rev` não muda.
  final Map<String, String> _textos = <String, String>{};

  @override
  void initState() {
    super.initState();
    _recarregar();
  }

  Future<String> _texto(String rev) async => _textos[rev] ??= await widget.ler(
    baseDir: bibliotecaDir(),
    id: widget.obraId,
    rev: rev,
  );

  /// Lê as versões para dizer o que mudou em cada uma. A que não se lê fica sem
  /// a frase; o erro aparece se a pessoa pedir para comparar.
  Future<void> _lerTextos(HistoricoDaCifra historico) async {
    for (final r in historico.revisoes) {
      try {
        await _texto(r.rev);
      } on Object {
        continue;
      }
      if (!mounted) return;
    }
    if (mounted) setState(() {});
  }

  /// A versão de que [r] partiu. Se ela já saiu da lista, vale a vizinha.
  RevisaoDaCifra? _anterior(HistoricoDaCifra h, RevisaoDaCifra r) {
    final i = h.revisoes.indexWhere((x) => x.rev == r.rev);
    for (final x in h.revisoes) {
      if (x.rev == r.pai && x.rev != r.rev) return x;
    }
    return i > 0 ? h.revisoes[i - 1] : null;
  }

  /// O que [r] mudou, em até duas frases.
  String? _oQueMudou(CoreL10n l10n, HistoricoDaCifra h, RevisaoDaCifra r) {
    final anterior = _anterior(h, r);
    if (anterior == null) return r.pai == null ? l10n.revisaoPrimeira : null;
    final antes = _textos[anterior.rev];
    final depois = _textos[r.rev];
    if (antes == null || depois == null) return null;
    final frases = frasesDasMudancas(l10n, mudancasDaCifra(antes, depois));
    if (frases.isEmpty) return null;
    return <String>[
      ...frases.take(2),
      if (frases.length > 2) l10n.mudancaMais(frases.length - 2),
    ].join(' · ');
  }

  Future<void> _recarregar() async {
    setState(() {
      _carregando = true;
      _erro = null;
    });
    try {
      final historico = await widget.listar(
        baseDir: bibliotecaDir(),
        id: widget.obraId,
      );
      if (!mounted) return;
      setState(() {
        _historico = historico;
        _carregando = false;
      });
      unawaited(_lerTextos(historico));
    } on Object catch (erro) {
      if (!mounted) return;
      setState(() {
        _carregando = false;
        _erro = '$erro';
      });
    }
  }

  void _dizer(String frase) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(frase)));
  }

  /// Roda uma operação da ponte que devolve o histórico novo; em erro, diz o erro
  /// e **não** muda o que a tela mostra.
  Future<void> _mudar(
    Future<HistoricoDaCifra> Function() operacao,
    String Function(CoreL10n l10n) frase,
  ) async {
    final l10n = CoreL10n.of(context);
    try {
      final historico = await operacao();
      if (!mounted) return;
      setState(() => _historico = historico);
      _dizer(frase(l10n));
    } on Object catch (erro) {
      if (!mounted) return;
      avisarErro(
        ScaffoldMessenger.of(context),
        l10n.comumNaoDeuCerto,
        erro,
      );
    }
  }

  Future<void> _usar(String rev) => _mudar(
    () => widget.usar(baseDir: bibliotecaDir(), id: widget.obraId, rev: rev),
    (l10n) => l10n.revisaoUsada,
  );

  /// A pendente da banda deixa de esperar decisão sem trocar a em uso: a
  /// pergunta não volta e a revisão continua no histórico para usar depois.
  Future<void> _manter(String rev) => _mudar(
    () => widget.manter(baseDir: bibliotecaDir(), id: widget.obraId, rev: rev),
    (l10n) => l10n.revisaoMantida,
  );

  Future<void> _fixar(String rev, {required bool fixa}) => _mudar(
    () => widget.fixar(
      baseDir: bibliotecaDir(),
      id: widget.obraId,
      rev: rev,
      fixa: fixa,
    ),
    (l10n) => fixa ? l10n.revisaoFixada : l10n.revisaoSolta,
  );

  Future<void> _apagar(String rev) async {
    final l10n = CoreL10n.of(context);
    final confirmou = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.revisaoApagarTitulo),
        content: Text(l10n.revisaoApagarCorpo),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.comumCancelar),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.revisaoApagar),
          ),
        ],
      ),
    );
    if (confirmou != true || !mounted) return;
    await _mudar(
      () =>
          widget.apagar(baseDir: bibliotecaDir(), id: widget.obraId, rev: rev),
      (l10n) => l10n.revisaoApagada,
    );
  }

  /// Mostra o que muda se esta revisão passar a ser a em uso; a tela de lá pode
  /// devolver "usar esta".
  Future<void> _comparar(RevisaoDaCifra revisao) async {
    final emUso = _historico?.emUso;
    if (emUso == null) return;
    final l10n = CoreL10n.of(context);
    final String antes;
    final String depois;
    try {
      antes = await _texto(emUso);
      depois = await _texto(revisao.rev);
    } on Object catch (erro) {
      if (!mounted) return;
      avisarErro(
        ScaffoldMessenger.of(context),
        l10n.comumNaoDeuCerto,
        erro,
      );
      return;
    }
    if (!mounted) return;
    final usar = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => ComparacaoDeCifrasPage(
          titulo: widget.titulo,
          antes: antes,
          depois: depois,
          verbo: _verboDeUsar(l10n, _historico!, revisao),
        ),
      ),
    );
    if (usar == true && mounted) await _usar(revisao.rev);
  }

  /// Só se **volta** para a que veio antes. A mais nova que a em uso (a da banda,
  /// ou a que ficou para trás depois de um “Voltar”) se usa.
  String _verboDeUsar(CoreL10n l10n, HistoricoDaCifra h, RevisaoDaCifra r) {
    final ordem = <String>[for (final x in h.revisoes) x.rev];
    return ordem.indexOf(r.rev) < ordem.indexOf(h.emUso ?? '')
        ? l10n.revisaoVoltarParaEsta
        : l10n.revisaoUsar;
  }

  String? _quando(BuildContext context, String? em) {
    final data = em == null ? null : DateTime.tryParse(em)?.toLocal();
    if (data == null) return null;
    final l10n = CoreL10n.of(context);
    final dia = diaQuePassou(
      data,
      Localizations.localeOf(context).toString(),
      agora: widget.agora(),
      hoje: l10n.diaHoje,
      ontem: l10n.diaOntem,
    );
    final hora = MaterialLocalizations.of(context).formatTimeOfDay(
      TimeOfDay.fromDateTime(data),
      alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
    );
    return '$dia, $hora';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = CoreL10n.of(context);
    return Scaffold(
      appBar: AppBar(
        title: NomeDaTela(widget.titulo, detalhe: l10n.revisaoHistoricoTitulo),
      ),
      body: _corpo(context, l10n),
    );
  }

  Widget _corpo(BuildContext context, CoreL10n l10n) {
    if (_carregando) return const Center(child: CircularProgressIndicator());
    final erro = _erro;
    if (erro != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              FraseDeErro(l10n.comumNaoDeuCerto, detalhe: erro),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: _recarregar,
                child: Text(l10n.comumTentarNovamente),
              ),
            ],
          ),
        ),
      );
    }
    final historico = _historico!;
    if (historico.revisoes.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(16),
        child: Text(l10n.revisaoVazia),
      );
    }
    // A mais nova primeiro: é a que o músico acabou de fazer.
    final reversa = historico.revisoes.reversed.toList();
    return ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        for (final revisao in reversa)
          _noMeio(_cartao(context, l10n, historico, revisao)),
        _noMeio(
          Text(
            l10n.revisaoGuardadas(historico.limite),
            style: KentronType.bodyMd.copyWith(
              fontSize: 14,
              color: KentronColors.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }

  Widget _noMeio(Widget filho) => Align(
    alignment: Alignment.topCenter,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 720),
      child: SizedBox(width: double.infinity, child: filho),
    ),
  );

  Widget _cartao(
    BuildContext context,
    CoreL10n l10n,
    HistoricoDaCifra historico,
    RevisaoDaCifra r,
  ) {
    final autor = (r.autor == null || r.autor!.trim().isEmpty)
        ? l10n.revisaoDesteAparelho
        : l10n.revisaoPorAutor(r.autor!);
    final origem = rotuloDaOrigem(l10n, r.origem);
    final quando = _quando(context, r.em);
    final mudou = _oQueMudou(l10n, historico, r);
    final apagada = KentronType.bodyMd.copyWith(
      fontSize: 14,
      color: KentronColors.onSurfaceVariant,
    );
    return Card(
      key: ValueKey<String>('revisao-${r.rev}'),
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 4, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: <Widget>[
                      Text(
                        quando ?? origem,
                        style: KentronType.bodyMd.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (r.emUso) _Etiqueta(l10n.revisaoEmUso, destaque: true),
                      if (r.fixa) _Etiqueta(l10n.revisaoFixa),
                      if (r.pendente) _Etiqueta(l10n.revisaoPendente),
                    ],
                  ),
                ),
                _maisOpcoes(l10n, r),
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    quando == null ? autor : '$origem · $autor',
                    style: apagada,
                  ),
                  if ((r.rotulo ?? '').isNotEmpty)
                    Text(r.rotulo!, style: apagada),
                  if (mudou != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(mudou, style: KentronType.bodyMd),
                    ),
                  if (!r.emUso)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: <Widget>[
                          if (historico.emUso != null)
                            TextButton(
                              key: ValueKey<String>('comparar-${r.rev}'),
                              onPressed: () => _comparar(r),
                              child: Text(l10n.revisaoComparar),
                            ),
                          OutlinedButton(
                            key: ValueKey<String>('usar-${r.rev}'),
                            onPressed: () => _usar(r.rev),
                            child: Text(_verboDeUsar(l10n, historico, r)),
                          ),
                          if (r.pendente)
                            TextButton(
                              key: ValueKey<String>('manter-${r.rev}'),
                              onPressed: () => _manter(r.rev),
                              child: Text(l10n.revisaoManterMinha),
                            ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _maisOpcoes(CoreL10n l10n, RevisaoDaCifra r) {
    final podeApagar = !r.emUso && !r.fixa;
    return PopupMenuButton<_Acao>(
      key: ValueKey<String>('acoes-${r.rev}'),
      tooltip: l10n.stageMore,
      onSelected: (acao) => switch (acao) {
        _Acao.fixar => _fixar(r.rev, fixa: true),
        _Acao.soltar => _fixar(r.rev, fixa: false),
        _Acao.apagar => _apagar(r.rev),
      },
      itemBuilder: (context) => <PopupMenuEntry<_Acao>>[
        PopupMenuItem<_Acao>(
          value: r.fixa ? _Acao.soltar : _Acao.fixar,
          child: Text(r.fixa ? l10n.revisaoSoltar : l10n.revisaoFixar),
        ),
        const PopupMenuDivider(),
        PopupMenuItem<_Acao>(
          value: _Acao.apagar,
          enabled: podeApagar,
          child: ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(l10n.revisaoApagar),
            subtitle: podeApagar
                ? null
                : Text(
                    r.emUso
                        ? l10n.revisaoNaoApagaEmUso
                        : l10n.revisaoNaoApagaFixa,
                  ),
          ),
        ),
      ],
    );
  }
}

/// Uma etiqueta curta ao lado do nome da origem ("Em uso", "Fixada"…).
class _Etiqueta extends StatelessWidget {
  const _Etiqueta(this.texto, {this.destaque = false});

  final String texto;
  final bool destaque;

  @override
  Widget build(BuildContext context) {
    final cores = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: destaque ? cores.primaryContainer : null,
        border: Border.all(color: destaque ? cores.primary : cores.outline),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(texto, style: KentronType.bodyMd.copyWith(fontSize: 12)),
    );
  }
}

/// O que muda entre duas versões de um texto, linha a linha: é a do **evento**. A
/// da cifra é [ComparacaoDeCifrasPage]. Devolve `true` quando o músico toca em
/// "Usar esta".
class ComparacaoDeRevisoesPage extends StatelessWidget {
  const ComparacaoDeRevisoesPage({
    super.key,
    required this.titulo,
    required this.antes,
    required this.depois,
  });

  final String titulo;
  final String antes;
  final String depois;

  @override
  Widget build(BuildContext context) {
    final l10n = CoreL10n.of(context);
    final linhas = compararLinhas(antes, depois);
    final cores = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: KentronAppBar(titulo: l10n.revisaoCompararTitulo),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(titulo, style: KentronType.titleMd),
                const SizedBox(height: 4),
                Text(
                  semDiferenca(linhas)
                      ? l10n.revisaoSemDiferenca
                      : l10n.revisaoCompararLegenda,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: <Widget>[
                for (final linha in linhas)
                  Container(
                    key: ValueKey<String>('linha-${linha.tipo.name}'),
                    color: switch (linha.tipo) {
                      TipoDeLinha.igual => null,
                      TipoDeLinha.saiu => cores.errorContainer,
                      TipoDeLinha.entrou => cores.primaryContainer,
                    },
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Text(
                      '${switch (linha.tipo) {
                        TipoDeLinha.igual => '  ',
                        TipoDeLinha.saiu => '− ',
                        TipoDeLinha.entrou => '+ ',
                      }}${linha.texto}',
                      style: const TextStyle(fontFamily: KentronType.mono),
                    ),
                  ),
              ],
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: FilledButton(
                onPressed: () => Navigator.of(context).pop(true),
                child: Text(l10n.revisaoUsar),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
