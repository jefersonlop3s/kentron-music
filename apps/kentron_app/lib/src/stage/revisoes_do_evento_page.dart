/// O histórico de revisões do **evento** (ADR-0043): a lista das versões que o
/// evento já teve, com origem, autor, data e qual está em uso; o músico pode
/// voltar a uma delas, comparar com a em uso, fixar/soltar e apagar — sem
/// cópia `-minha`.
library;

import 'package:core_l10n/core_l10n.dart';
import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:kentron_app/src/design/kentron_widgets.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/biblioteca_dir.dart';
import 'package:kentron_app/src/stage/data_do_evento.dart';
import 'package:kentron_app/src/stage/erro_do_nucleo.dart';
import 'package:kentron_app/src/stage/evento_da_agenda.dart';
import 'package:kentron_app/src/stage/revisoes_da_cifra_page.dart'
    show ComparacaoDeRevisoesPage;
import 'package:kentron_app/src/stage/revisoes_do_evento.dart';
import 'package:material_ui/material_ui.dart';

typedef ListarHistoricoDeEvento =
    Future<HistoricoDoEvento> Function({
      required String baseDir,
      required EventoAgenda evento,
    });
typedef UsarRevisaoDeEvento =
    Future<EventoAgenda> Function({
      required String baseDir,
      required String id,
      required String rev,
    });
typedef FixarRevisaoDeEvento =
    Future<HistoricoDoEvento> Function({
      required String baseDir,
      required String id,
      required String rev,
      required bool fixa,
    });
typedef ApagarRevisaoDeEvento =
    Future<HistoricoDoEvento> Function({
      required String baseDir,
      required String id,
      required String rev,
    });

class RevisoesDoEventoPage extends StatefulWidget {
  const RevisoesDoEventoPage({
    super.key,
    required this.evento,
    this.listar = listarHistoricoDoEvento,
    this.usar = usarRevisaoDoEvento,
    this.fixar = fixarRevisaoDoEvento,
    this.apagar = apagarRevisaoDoEvento,
  });

  final EventoAgenda evento;
  final ListarHistoricoDeEvento listar;
  final UsarRevisaoDeEvento usar;
  final FixarRevisaoDeEvento fixar;
  final ApagarRevisaoDeEvento apagar;

  @override
  State<RevisoesDoEventoPage> createState() => _RevisoesDoEventoPageState();
}

enum _Acao { usar, comparar, fixar, soltar, apagar }

class _RevisoesDoEventoPageState extends State<RevisoesDoEventoPage> {
  HistoricoDoEvento? _historico;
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
      final h = await widget.listar(
        baseDir: bibliotecaDir(),
        evento: widget.evento,
      );
      if (!mounted) return;
      setState(() {
        _historico = h;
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

  Future<void> _mudar(
    Future<HistoricoDoEvento> Function() operacao,
    String Function(CoreL10n l10n) frase,
  ) async {
    final l10n = CoreL10n.of(context);
    try {
      final h = await operacao();
      if (!mounted) return;
      setState(() => _historico = h);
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

  Future<void> _usar(String rev) async {
    final l10n = CoreL10n.of(context);
    try {
      final salvo = await widget.usar(
        baseDir: bibliotecaDir(),
        id: widget.evento.id,
        rev: rev,
      );
      if (!mounted) return;
      _dizer(l10n.eventoRevisaoUsada);
      Navigator.of(context).pop(salvo);
    } on Object catch (erro) {
      if (!mounted) return;
      avisarErro(
        ScaffoldMessenger.of(context),
        l10n.comumNaoDeuCerto,
        erro,
      );
    }
  }

  Future<void> _fixar(String rev, {required bool fixa}) => _mudar(
    () => widget.fixar(
      baseDir: bibliotecaDir(),
      id: widget.evento.id,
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
        title: Text(l10n.eventoRevisaoApagarTitulo),
        content: Text(l10n.eventoRevisaoApagarCorpo),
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
      () => widget.apagar(
        baseDir: bibliotecaDir(),
        id: widget.evento.id,
        rev: rev,
      ),
      (l10n) => l10n.revisaoApagada,
    );
  }

  Future<void> _comparar(HistoricoDoEvento h, RevisaoDeEvento r) async {
    final atual = h.atualRevisao;
    if (atual == null) return;
    String data(String iso) => dataDoEventoPorExtenso(context, iso) ?? iso;
    final l10n = CoreL10n.of(context);
    final nomes = <String, String>{
      for (final e in widget.evento.execucoes) e.songId: e.titulo,
    };
    String legivel(String texto) =>
        linhasLegiveisDoEvento(l10n, texto, data: data, nomes: nomes).join('\n');
    final usar = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => ComparacaoDeRevisoesPage(
          titulo: widget.evento.nome,
          antes: legivel(atual.texto),
          depois: legivel(r.texto),
        ),
      ),
    );
    if (usar == true && mounted) await _usar(r.rev);
  }

  String _rotuloOrigem(CoreL10n l10n, OrigemDaRevisaoDeEvento origem) =>
      switch (origem) {
        OrigemDaRevisaoDeEvento.anterior => l10n.revisaoOrigemAnterior,
        OrigemDaRevisaoDeEvento.local => l10n.eventoRevisaoOrigemLocal,
        OrigemDaRevisaoDeEvento.banda => l10n.revisaoOrigemBanda,
      };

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
      appBar: KentronAppBar(titulo: l10n.eventoHistoricoTitulo),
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
    final h = _historico!;
    final cabecalho = Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(widget.evento.nome, style: KentronType.titleMd),
          const SizedBox(height: 4),
          Text(
            l10n.revisaoContagem(h.revisoes.length, limiteDeRevisoesDoEvento),
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
    if (h.revisoes.isEmpty) {
      return ListView(
        children: <Widget>[
          cabecalho,
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(l10n.eventoHistoricoVazio),
          ),
        ],
      );
    }
    final reversa = h.revisoes.reversed.toList();
    return ListView(
      children: <Widget>[
        cabecalho,
        for (final RevisaoDeEvento r in reversa) _linha(context, l10n, h, r),
      ],
    );
  }

  Widget _linha(
    BuildContext context,
    CoreL10n l10n,
    HistoricoDoEvento h,
    RevisaoDeEvento r,
  ) {
    final emUso = r.rev == h.atual;
    final podeApagar = !emUso && !r.fixa;
    final autor = (r.autor == null || r.autor!.trim().isEmpty)
        ? l10n.revisaoDesteAparelho
        : l10n.revisaoPorAutor(r.autor!);
    return ListTile(
      key: ValueKey<String>('evento-revisao-${r.rev}'),
      title: Wrap(
        spacing: 6,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: <Widget>[
          Text(
            _rotuloOrigem(l10n, r.origem),
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          if (emUso) _Etiqueta(l10n.revisaoEmUso, destaque: true),
          if (r.fixa) _Etiqueta(l10n.revisaoFixa),
          if (r.pendente) _Etiqueta(l10n.revisaoPendente),
        ],
      ),
      subtitle: Text('$autor · ${_quando(context, r.em)}'),
      trailing: PopupMenuButton<_Acao>(
        key: ValueKey<String>('evento-acoes-${r.rev}'),
        onSelected: (acao) => switch (acao) {
          _Acao.usar => _usar(r.rev),
          _Acao.comparar => _comparar(h, r),
          _Acao.fixar => _fixar(r.rev, fixa: true),
          _Acao.soltar => _fixar(r.rev, fixa: false),
          _Acao.apagar => _apagar(r.rev),
        },
        itemBuilder: (context) => <PopupMenuEntry<_Acao>>[
          if (!emUso)
            PopupMenuItem<_Acao>(
              value: _Acao.usar,
              child: Text(l10n.revisaoUsar),
            ),
          if (!emUso && h.atualRevisao != null)
            PopupMenuItem<_Acao>(
              value: _Acao.comparar,
              child: Text(l10n.eventoRevisaoComparar),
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
                      emUso
                          ? l10n.eventoRevisaoNaoApagaEmUso
                          : l10n.revisaoNaoApagaFixa,
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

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
