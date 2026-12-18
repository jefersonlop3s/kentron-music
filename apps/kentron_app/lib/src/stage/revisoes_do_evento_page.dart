/// O histórico de revisões do **evento** (ADR-0043): a lista das versões que o
/// evento já teve, com origem, autor, data e qual está em uso; o músico pode
/// voltar a uma delas sem cópia `-minha`.
library;

import 'package:core_l10n/core_l10n.dart';
import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:kentron_app/src/design/kentron_widgets.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/biblioteca_dir.dart';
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

class RevisoesDoEventoPage extends StatefulWidget {
  const RevisoesDoEventoPage({
    super.key,
    required this.evento,
    this.listar = listarHistoricoDoEvento,
    this.usar = usarRevisaoDoEvento,
  });

  final EventoAgenda evento;
  final ListarHistoricoDeEvento listar;
  final UsarRevisaoDeEvento usar;

  @override
  State<RevisoesDoEventoPage> createState() => _RevisoesDoEventoPageState();
}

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

  Future<void> _usar(String rev) async {
    final l10n = CoreL10n.of(context);
    try {
      final salvo = await widget.usar(
        baseDir: bibliotecaDir(),
        id: widget.evento.id,
        rev: rev,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.eventoRevisaoUsada)));
      Navigator.of(context).pop(salvo);
    } on Object catch (erro) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.comumErro('$erro'))));
    }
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
      appBar: KentronAppBar(subtitle: l10n.eventoHistoricoTitulo),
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
              Text(l10n.comumErro(erro), textAlign: TextAlign.center),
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
        for (final RevisaoDeEvento r in reversa)
          ListTile(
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
                if (r.rev == h.atual)
                  _Etiqueta(l10n.revisaoEmUso, destaque: true),
                if (r.pendente) _Etiqueta(l10n.revisaoPendente),
              ],
            ),
            subtitle: Text(
              '${r.autor == null || r.autor!.trim().isEmpty ? l10n.revisaoDesteAparelho : l10n.revisaoPorAutor(r.autor!)} · ${_quando(context, r.em)}',
            ),
            trailing: r.rev == h.atual
                ? null
                : TextButton(
                    key: ValueKey<String>('evento-usar-${r.rev}'),
                    onPressed: () => _usar(r.rev),
                    child: Text(l10n.revisaoUsar),
                  ),
          ),
      ],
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
