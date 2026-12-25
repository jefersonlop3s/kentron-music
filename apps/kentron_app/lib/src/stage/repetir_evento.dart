import 'package:core_l10n/core_l10n.dart';
import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/ordem_da_agenda.dart';
import 'package:material_ui/material_ui.dart';

/// O que a pessoa escolheu repetir, e para quando.
typedef Repeticao = ({EventoAgenda origem, DateTime dia});

/// Quantos eventos a folha mostra antes de "Mostrar mais".
const int _naVista = 4;

/// Pergunta qual evento da [agenda] repetir e para quando (E-016 F0.4). Devolve
/// `null` quando a pessoa fecha a folha: nada é criado sem a resposta dela.
Future<Repeticao?> perguntarRepeticao(
  BuildContext context,
  AgendaEmOrdem agenda,
  DateTime agora,
) => showModalBottomSheet<Repeticao>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: true,
  constraints: const BoxConstraints(maxWidth: 560),
  builder: (_) => _FolhaDeRepetir(agenda: agenda, agora: agora),
);

class _FolhaDeRepetir extends StatefulWidget {
  const _FolhaDeRepetir({required this.agenda, required this.agora});

  final AgendaEmOrdem agenda;
  final DateTime agora;

  @override
  State<_FolhaDeRepetir> createState() => _FolhaDeRepetirState();
}

class _FolhaDeRepetirState extends State<_FolhaDeRepetir> {
  late final List<EventoAgenda> _eventos = widget.agenda.paraRepetir();
  late EventoAgenda _origem = _eventos.first;
  late List<DateTime> _dias = _livres();
  late DateTime _dia = _dias.first;
  bool _todos = false;

  List<DateTime> _livres() => widget.agenda.diasLivres(_origem, widget.agora);

  void _escolherEvento(EventoAgenda? evento) {
    if (evento == null) return;
    setState(() {
      _origem = evento;
      _dias = _livres();
      _dia = _dias.first;
    });
  }

  Future<void> _escolherOutraData() async {
    final hoje = widget.agora;
    final dia = await showDatePicker(
      context: context,
      initialDate: _dia,
      firstDate: DateTime(hoje.year, hoje.month, hoje.day),
      lastDate: DateTime(hoje.year + 5, 12, 31),
    );
    if (dia != null && mounted) setState(() => _dia = dia);
  }

  String _resumo(EventoAgenda evento, CoreL10n l10n) {
    final dia = diaDoEvento(evento);
    final data = dia == null
        ? null
        : MaterialLocalizations.of(context).formatMediumDate(dia);
    return <String>[
      if (data == null)
        l10n.agendaNoDate
      else if (widget.agenda.passados.contains(evento))
        l10n.agendaRepetirUltimo(data)
      else
        l10n.agendaRepetirMarcado(data),
      l10n.setlistSongCount(evento.execucoes.length),
    ].join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    final l10n = CoreL10n.of(context);
    final datas = MaterialLocalizations.of(context);
    final mostrados = _todos || _eventos.length <= _naVista + 1
        ? _eventos
        : _eventos.take(_naVista).toList(growable: false);
    final outra = !_dias.contains(_dia);
    return Column(
      key: const Key('repetir-evento'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Flexible(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                _Titulo(l10n.agendaRepeatPrevious),
                RadioGroup<EventoAgenda>(
                  groupValue: _origem,
                  onChanged: _escolherEvento,
                  child: Column(
                    children: <Widget>[
                      for (final evento in mostrados)
                        RadioListTile<EventoAgenda>(
                          key: Key('repetir-origem-${evento.id}'),
                          value: evento,
                          title: Text(evento.nome),
                          subtitle: Text(_resumo(evento, l10n)),
                        ),
                    ],
                  ),
                ),
                if (mostrados.length < _eventos.length)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: TextButton(
                      key: const Key('repetir-mais'),
                      onPressed: () => setState(() => _todos = true),
                      child: Text(
                        l10n.agendaRepetirMais(
                          _eventos.length - mostrados.length,
                        ),
                      ),
                    ),
                  ),
                _Titulo(l10n.agendaRepetirQuando),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Wrap(
                    spacing: 8,
                    children: <Widget>[
                      for (final (i, dia) in _dias.indexed)
                        ChoiceChip(
                          key: Key('repetir-dia-$i'),
                          label: Text(datas.formatMediumDate(dia)),
                          selected: dia == _dia,
                          onSelected: (_) => setState(() => _dia = dia),
                        ),
                      ChoiceChip(
                        key: const Key('repetir-outra-data'),
                        avatar: outra
                            ? null
                            : const Icon(Icons.calendar_month, size: 18),
                        label: Text(
                          outra
                              ? datas.formatMediumDate(_dia)
                              : l10n.agendaRepetirOutraData,
                        ),
                        selected: outra,
                        onSelected: (_) => _escolherOutraData(),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  child: Text(
                    widget.agenda.ocupado(_origem, _dia)
                        ? l10n.agendaRepetirJaExiste
                        : l10n.agendaRepetirOQueVem,
                    key: const Key('repetir-aviso'),
                    style: KentronType.bodyMd.copyWith(
                      color: KentronColors.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: FilledButton(
            key: const Key('repetir-criar'),
            onPressed: () => Navigator.of(
              context,
            ).pop<Repeticao>((origem: _origem, dia: _dia)),
            child: Text(
              l10n.agendaRepetirCriar(datas.formatShortMonthDay(_dia)),
            ),
          ),
        ),
      ],
    );
  }
}

class _Titulo extends StatelessWidget {
  const _Titulo(this.texto);

  final String texto;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
    child: Semantics(
      header: true,
      child: Text(texto, style: KentronType.titleLg),
    ),
  );
}
