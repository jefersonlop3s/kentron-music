/// O histórico da cifra de uma obra (ADR-0040, fatia 3): as revisões, de quem e de
/// quando, e o que o músico faz com elas — usar uma, comparar com a em uso, fixar
/// e apagar.
///
/// A tela **traduz**: quem lê, move e apaga revisão é a ponte (fatia 2), que valida
/// o `id` e o `rev` antes de qualquer caminho. As funções vêm injetáveis para o
/// teste não ir ao disco.
library;

import 'package:core_l10n/core_l10n.dart';
import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:kentron_app/src/design/kentron_widgets.dart';
import 'package:kentron_app/src/rust/revisoes.dart';
import 'package:kentron_app/src/stage/biblioteca_dir.dart';
import 'package:kentron_app/src/stage/diferenca_de_cifra.dart';
import 'package:kentron_app/src/stage/erro_do_nucleo.dart';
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
  });

  final String obraId;
  final String titulo;
  final ListarRevisoes listar;
  final LerRevisao ler;
  final MoverRevisao usar;
  final MoverRevisao manter;
  final FixarRevisao fixar;
  final MoverRevisao apagar;

  @override
  State<RevisoesDaCifraPage> createState() => _RevisoesDaCifraPageState();
}

enum _Acao { usar, manter, comparar, fixar, soltar, apagar }

class _RevisoesDaCifraPageState extends State<RevisoesDaCifraPage> {
  HistoricoDaCifra? _historico;
  bool _carregando = true;
  String? _erro;

  @override
  void initState() {
    super.initState();
    _recarregar();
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
      final diretorio = bibliotecaDir();
      antes = await widget.ler(
        baseDir: diretorio,
        id: widget.obraId,
        rev: emUso,
      );
      depois = await widget.ler(
        baseDir: diretorio,
        id: widget.obraId,
        rev: revisao.rev,
      );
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
        builder: (_) => ComparacaoDeRevisoesPage(
          titulo: widget.titulo,
          antes: antes,
          depois: depois,
        ),
      ),
    );
    if (usar == true && mounted) await _usar(revisao.rev);
  }

  String _quando(BuildContext context, String? em) {
    final l10n = CoreL10n.of(context);
    final data = em == null ? null : DateTime.tryParse(em);
    if (data == null) return l10n.revisaoSemData;
    final local = data.toLocal();
    final m = MaterialLocalizations.of(context);
    return '${m.formatShortDate(local)} '
        '${m.formatTimeOfDay(TimeOfDay.fromDateTime(local))}';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = CoreL10n.of(context);
    return Scaffold(
      appBar: KentronAppBar(titulo: l10n.revisaoHistoricoTitulo),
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
    final cabecalho = Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(widget.titulo, style: KentronType.titleMd),
          const SizedBox(height: 4),
          if (historico.revisoes.isNotEmpty)
            Text(
              l10n.revisaoContagem(historico.revisoes.length, historico.limite),
              style: Theme.of(context).textTheme.bodySmall,
            ),
        ],
      ),
    );
    if (historico.revisoes.isEmpty) {
      return ListView(
        children: <Widget>[
          cabecalho,
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(l10n.revisaoVazia),
          ),
        ],
      );
    }
    // A mais nova primeiro: é a que o músico acabou de fazer.
    final reversa = historico.revisoes.reversed.toList();
    return ListView(
      children: <Widget>[
        cabecalho,
        for (final revisao in reversa)
          _linha(context, l10n, historico, revisao),
      ],
    );
  }

  Widget _linha(
    BuildContext context,
    CoreL10n l10n,
    HistoricoDaCifra historico,
    RevisaoDaCifra r,
  ) {
    final autor = (r.autor == null || r.autor!.trim().isEmpty)
        ? l10n.revisaoDesteAparelho
        : l10n.revisaoPorAutor(r.autor!);
    final podeApagar = !r.emUso && !r.fixa;
    return ListTile(
      key: ValueKey<String>('revisao-${r.rev}'),
      isThreeLine: (r.rotulo ?? '').isNotEmpty,
      title: Wrap(
        spacing: 6,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: <Widget>[
          Text(
            rotuloDaOrigem(l10n, r.origem),
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          if (r.emUso) _Etiqueta(l10n.revisaoEmUso, destaque: true),
          if (r.fixa) _Etiqueta(l10n.revisaoFixa),
          if (r.pendente) _Etiqueta(l10n.revisaoPendente),
        ],
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          if ((r.rotulo ?? '').isNotEmpty) Text(r.rotulo!),
          Text('$autor · ${_quando(context, r.em)}'),
        ],
      ),
      trailing: PopupMenuButton<_Acao>(
        key: ValueKey<String>('acoes-${r.rev}'),
        onSelected: (acao) => switch (acao) {
          _Acao.usar => _usar(r.rev),
          _Acao.manter => _manter(r.rev),
          _Acao.comparar => _comparar(r),
          _Acao.fixar => _fixar(r.rev, fixa: true),
          _Acao.soltar => _fixar(r.rev, fixa: false),
          _Acao.apagar => _apagar(r.rev),
        },
        itemBuilder: (context) => <PopupMenuEntry<_Acao>>[
          if (r.pendente)
            PopupMenuItem<_Acao>(
              value: _Acao.manter,
              child: Text(l10n.revisaoManterMinha),
            ),
          if (!r.emUso)
            PopupMenuItem<_Acao>(
              value: _Acao.usar,
              child: Text(l10n.revisaoUsar),
            ),
          if (!r.emUso && historico.emUso != null)
            PopupMenuItem<_Acao>(
              value: _Acao.comparar,
              child: Text(l10n.revisaoComparar),
            ),
          PopupMenuItem<_Acao>(
            value: r.fixa ? _Acao.soltar : _Acao.fixar,
            child: Text(r.fixa ? l10n.revisaoSoltar : l10n.revisaoFixar),
          ),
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
      ),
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
      child: Text(texto, style: Theme.of(context).textTheme.labelSmall),
    );
  }
}

/// O que muda ao ir da cifra em uso à revisão escolhida, linha a linha. Devolve
/// `true` quando o músico toca em "Usar esta".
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
