import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/horario_da_agenda.dart';

/// As partes da agenda, para quem olha agora.
enum ParteDaAgenda { proximos, semData, passados }

const int _umDia = 24 * 60;

/// [data] como `AAAA-MM-DD`.
String dataIso(DateTime data) => <String>[
  data.year.toString().padLeft(4, '0'),
  data.month.toString().padLeft(2, '0'),
  data.day.toString().padLeft(2, '0'),
].join('-');

/// O dia do evento, à meia-noite daqui. `null` sem data ou com uma que não existe.
DateTime? diaDoEvento(EventoAgenda evento) =>
    diaDoTexto((evento.data ?? '').trim());

/// O dia de um texto `AAAA-MM-DD`, à meia-noite daqui, ou `null`.
DateTime? diaDoTexto(String texto) {
  final dia = DateTime.tryParse(texto);
  return dia != null && dataIso(dia) == texto ? dia : null;
}

/// A agenda na ordem de quem vai tocar (E-016 F0.4): primeiro o que vem, do mais
/// perto ao mais longe; depois o que ainda não tem data; por fim o que passou, do
/// mais recente ao mais antigo. O núcleo lista pelo nome do arquivo.
///
/// O evento de agora fica em cima até terminar, pelo horário efetivo (ADR-0066).
/// Sem hora de fim, vale até o dia acabar.
class AgendaEmOrdem {
  AgendaEmOrdem(Iterable<EventoAgenda> eventos, DateTime agora) {
    final lista = eventos.toList(growable: false);
    for (final evento in lista) {
      final dia = diaDoEvento(evento);
      if (dia == null) {
        semData.add(evento);
        continue;
      }
      final minutos = horarioEfetivoDoEvento(evento, lista)?.fim ?? _umDia;
      final fim = DateTime(dia.year, dia.month, dia.day, 0, minutos);
      (fim.isAfter(agora) ? proximos : passados).add(evento);
    }
    proximos.sort(_porInicio);
    semData.sort(_porInicio);
    passados.sort((a, b) => _porInicio(b, a));
  }

  final List<EventoAgenda> proximos = <EventoAgenda>[];
  final List<EventoAgenda> semData = <EventoAgenda>[];
  final List<EventoAgenda> passados = <EventoAgenda>[];

  late final List<EventoAgenda> todos = <EventoAgenda>[
    ...proximos,
    ...semData,
    ...passados,
  ];

  /// Em que parte está o evento de [indice] em [todos].
  ParteDaAgenda parteDe(int indice) => indice < proximos.length
      ? ParteDaAgenda.proximos
      : indice < proximos.length + semData.length
      ? ParteDaAgenda.semData
      : ParteDaAgenda.passados;

  /// Um evento de cada nome, para repetir: o mais recente que já aconteceu ou, na
  /// falta dele, o próximo.
  List<EventoAgenda> paraRepetir() {
    final vistos = <String>{};
    return <EventoAgenda>[
      for (final evento in <EventoAgenda>[...passados, ...proximos, ...semData])
        if (vistos.add(_nome(evento))) evento,
    ];
  }

  /// `true` quando já existe um evento com o nome de [origem] em [dia].
  bool ocupado(EventoAgenda origem, DateTime dia) => todos.any(
    (evento) => _nome(evento) == _nome(origem) && evento.data == dataIso(dia),
  );

  /// Os próximos dias livres para repetir [origem], contando hoje: no mesmo dia da
  /// semana dela, ou no domingo quando ela não tem data.
  List<DateTime> diasLivres(
    EventoAgenda origem,
    DateTime agora, {
    int quantos = 2,
  }) {
    final semana = diaDoEvento(origem)?.weekday ?? DateTime.sunday;
    final dias = <DateTime>[];
    var dia = DateTime(agora.year, agora.month, agora.day);
    while (dias.length < quantos) {
      if (dia.weekday == semana && !ocupado(origem, dia)) dias.add(dia);
      dia = DateTime(dia.year, dia.month, dia.day + 1);
    }
    return dias;
  }

  static String _nome(EventoAgenda evento) => evento.nome.trim().toLowerCase();

  /// No mesmo dia, quem não tem hora vem depois de quem tem.
  static int _porInicio(EventoAgenda a, EventoAgenda b) {
    final dia = (a.data ?? '').compareTo(b.data ?? '');
    if (dia != 0) return dia;
    final hora = (minutosDeHora(a.horaInicio) ?? _umDia).compareTo(
      minutosDeHora(b.horaInicio) ?? _umDia,
    );
    if (hora != 0) return hora;
    final nome = _nome(a).compareTo(_nome(b));
    return nome != 0 ? nome : a.id.compareTo(b.id);
  }
}
