import 'package:core_l10n/core_l10n.dart';
import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:kentron_app/src/design/kentron_widgets.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/data_do_evento.dart';
import 'package:kentron_app/src/stage/horario_da_agenda.dart';
import 'package:kentron_app/src/stage/ordem_da_agenda.dart';
import 'package:material_ui/material_ui.dart';

/// O menor texto da Agenda (E-016 F2.5): lê-se com o aparelho no pedestal.
final TextStyle estiloDaAgenda = KentronType.bodyMd.copyWith(
  fontSize: 13,
  color: KentronColors.onSurfaceVariant,
);

/// Horário, músicas e tipo numa linha: “10:00–14:00 · 6 músicas · Culto”.
String resumoDoEvento(
  CoreL10n l10n,
  EventoAgenda evento,
  List<EventoAgenda> todos,
) => <String>[
  ?horarioEfetivoDoEvento(evento, todos)?.intervalo,
  l10n.setlistSongCount(evento.execucoes.length),
  ?nomeDoTipoDeEvento(l10n, evento.tipo),
].join(' · ');

String _pessoas(EventoAgenda evento) => evento.participantes
    .map((ParticipanteAgenda pessoa) => pessoa.nome)
    .join(' · ');

/// Um evento na lista, na Agenda e no Início: o dia à esquerda, o nome e o que a
/// pessoa precisa para se organizar. A linha inteira abre o evento.
class EventoNaLista extends StatelessWidget {
  const EventoNaLista({
    super.key,
    required this.evento,
    required this.todos,
    required this.agora,
    required this.aoTocar,
  });

  final EventoAgenda evento;
  final List<EventoAgenda> todos;
  final DateTime agora;
  final VoidCallback aoTocar;

  @override
  Widget build(BuildContext context) {
    final l10n = CoreL10n.of(context);
    final dia = diaDoEvento(evento);
    final perto = dia == null ? null : diaPerto(l10n, dia, agora);
    final horario = horarioEfetivoDoEvento(evento, todos);
    final corte = horario == null ? null : motivoDoFimEfetivo(l10n, horario);
    final pessoas = _pessoas(evento);
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: aoTocar,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
        child: Row(
          children: <Widget>[
            _BlocoDoDia(dia: dia, agora: agora),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 2,
                children: <Widget>[
                  Text(
                    evento.nome,
                    style: KentronType.titleMd,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    <String>[
                      ?perto,
                      resumoDoEvento(l10n, evento, todos),
                    ].join(' · '),
                    style: estiloDaAgenda,
                  ),
                  if (corte != null) Text(corte, style: estiloDaAgenda),
                  if (pessoas.isNotEmpty)
                    Text(
                      pessoas,
                      style: estiloDaAgenda,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                ],
              ),
            ),
            const Icon(
              Icons.chevron_right,
              size: 20,
              color: KentronColors.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }
}

/// `27/12` e o dia da semana; de outro ano, o ano no lugar do dia da semana. Sem
/// data, um calendário discreto — nunca um vazio que parece erro.
class _BlocoDoDia extends StatelessWidget {
  const _BlocoDoDia({required this.dia, required this.agora});

  final DateTime? dia;
  final DateTime agora;

  @override
  Widget build(BuildContext context) {
    final idioma = Localizations.localeOf(context).toString();
    return Container(
      constraints: const BoxConstraints(minWidth: 56),
      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 6),
      decoration: BoxDecoration(
        color: KentronColors.surfaceContainer,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: KentronColors.borderSubtle),
      ),
      child: switch (dia) {
        final dia? => Column(
          children: <Widget>[
            Text(
              diaEMes(dia, idioma),
              style: KentronType.notationMd.copyWith(fontSize: 15),
            ),
            Text(
              dia.year == agora.year
                  ? diaDaSemana(dia, idioma)
                  : '${dia.year}',
              style: estiloDaAgenda,
            ),
          ],
        ),
        null => const Icon(
          Icons.event_busy_outlined,
          size: 20,
          color: KentronColors.outline,
        ),
      },
    );
  }
}

/// O próximo evento, maior que os outros: quando é, o que falta e os dois botões
/// de quem vai tocar.
class CartaoDoProximoEvento extends StatelessWidget {
  const CartaoDoProximoEvento({
    super.key,
    required this.evento,
    required this.todos,
    required this.agora,
    required this.semCifra,
    required this.aoTocar,
    required this.aoAbrirNoPalco,
    required this.aoEnsaiar,
  });

  final EventoAgenda evento;
  final List<EventoAgenda> todos;
  final DateTime agora;

  /// Quantas músicas não têm cifra. Zero quando nenhuma falta ou quando o app
  /// ainda não sabe: ele só afirma o que leu.
  final int semCifra;
  final VoidCallback aoTocar;
  final VoidCallback aoAbrirNoPalco;
  final VoidCallback aoEnsaiar;

  @override
  Widget build(BuildContext context) {
    final l10n = CoreL10n.of(context);
    final dia = diaDoEvento(evento)!;
    final horario = horarioEfetivoDoEvento(evento, todos);
    final corte = horario == null ? null : motivoDoFimEfetivo(l10n, horario);
    final pessoas = _pessoas(evento);
    return KentronCard(
      padding: EdgeInsets.zero,
      destaque: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: aoTocar,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 8, 8),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 4,
                      children: <Widget>[
                        Text(
                          <String>[
                            ?diaPerto(l10n, dia, agora),
                            diaPorExtenso(context, dia, hoje: agora),
                          ].join(' · '),
                          style: KentronType.bodyMd.copyWith(
                            color: KentronColors.primary,
                          ),
                        ),
                        Text(evento.nome, style: KentronType.headlineSm),
                        Text(
                          resumoDoEvento(l10n, evento, todos),
                          style: estiloDaAgenda,
                        ),
                        if (corte != null) Text(corte, style: estiloDaAgenda),
                        if (pessoas.isNotEmpty)
                          Text(
                            pessoas,
                            style: estiloDaAgenda,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        if (semCifra > 0)
                          Text(
                            l10n.agendaFaltamCifras(semCifra),
                            key: const Key('agenda-faltam-cifras'),
                            style: estiloDaAgenda.copyWith(
                              color: KentronColors.secondary,
                            ),
                          ),
                      ],
                    ),
                  ),
                  const Icon(
                    Icons.chevron_right,
                    color: KentronColors.onSurfaceVariant,
                  ),
                ],
              ),
            ),
          ),
          if (evento.execucoes.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
              child: Wrap(
                spacing: 8,
                runSpacing: 4,
                children: <Widget>[
                  FilledButton.icon(
                    key: const Key('agenda-proximo-palco'),
                    onPressed: aoAbrirNoPalco,
                    icon: const Icon(Icons.play_arrow, size: 18),
                    label: Text(l10n.agendaOpenInStage),
                  ),
                  OutlinedButton(
                    key: const Key('agenda-proximo-ensaiar'),
                    onPressed: aoEnsaiar,
                    child: Text(l10n.agendaEnsaiar),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
