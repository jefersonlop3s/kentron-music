import 'package:core_l10n/core_l10n.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/horario_da_agenda.dart';
import 'package:material_ui/material_ui.dart';

EventoAgenda _evento({
  required String id,
  required String nome,
  String? data,
  String? tipo,
  String? inicio,
  String? fim,
}) => EventoAgenda(
  id: id,
  nome: nome,
  data: data,
  tipo: tipo,
  horaInicio: inicio,
  horaFim: fim,
  execucoes: const <ExecucaoAgenda>[],
  participantes: const <ParticipanteAgenda>[],
  core: 'teste',
);

void main() {
  final l10n = lookupCoreL10n(const Locale('pt'));
  const data = '2026-12-27';

  test('hora estrita: HH:MM 24 h', () {
    expect(minutosDeHora('00:00'), 0);
    expect(minutosDeHora('17:30'), 17 * 60 + 30);
    expect(minutosDeHora('23:59'), 23 * 60 + 59);
    for (final ruim in <String?>['', null, '7:00', '24:00', '17:60', '17:0']) {
      expect(minutosDeHora(ruim), isNull, reason: '$ruim');
      expect(horaValida(ruim), isFalse, reason: '$ruim');
    }
    expect(formatarHora(17 * 60 + 5), '17:05');
    expect(formatarHora(24 * 60 + 120), '02:00');
  });

  test('culto sem fim usa 4 h e aponta o motivo', () {
    final culto = _evento(
      id: 'culto',
      nome: 'Culto',
      data: data,
      tipo: 'culto',
      inicio: '18:00',
    );
    final h = horarioEfetivoDoEvento(culto, <EventoAgenda>[culto])!;
    expect(h.intervalo, '18:00–22:00');
    expect(h.fimPadrao, isTrue);
    expect(h.cortado, isFalse);
    expect(
      motivoDoFimEfetivo(l10n, h),
      isNull,
      reason: 'o intervalo já diz 22:00 (E-016 F2.5)',
    );
  });

  test('ensaio das 17h encerra às 18h quando há culto das 18h', () {
    final ensaio = _evento(
      id: 'ensaio',
      nome: 'Ensaio',
      data: data,
      tipo: 'ensaio',
      inicio: '17:00',
    );
    final culto = _evento(
      id: 'culto',
      nome: 'Culto',
      data: data,
      tipo: 'culto',
      inicio: '18:00',
    );
    final todos = <EventoAgenda>[ensaio, culto];
    final h = horarioEfetivoDoEvento(ensaio, todos)!;
    expect(h.intervalo, '17:00–18:00');
    expect(h.cortadoPor?.id, 'culto');
    expect(h.fimPadrao, isFalse);
    expect(motivoDoFimEfetivo(l10n, h), 'Termina às 18:00 — início de Culto');
    expect(horarioEfetivoDoEvento(culto, todos)!.intervalo, '18:00–22:00');
  });

  test('fim declarado maior é cortado pelo próximo; menor é respeitado', () {
    final ensaio = _evento(
      id: 'ensaio',
      nome: 'Ensaio',
      data: data,
      tipo: 'ensaio',
      inicio: '17:00',
      fim: '19:00',
    );
    final culto = _evento(
      id: 'culto',
      nome: 'Culto',
      data: data,
      tipo: 'culto',
      inicio: '18:00',
    );
    final cortado = horarioEfetivoDoEvento(ensaio, <EventoAgenda>[
      ensaio,
      culto,
    ])!;
    expect(cortado.intervalo, '17:00–18:00');
    expect(cortado.cortado, isTrue);

    final curto = _evento(
      id: 'ensaio',
      nome: 'Ensaio',
      data: data,
      tipo: 'ensaio',
      inicio: '17:00',
      fim: '17:45',
    );
    final semCorte = horarioEfetivoDoEvento(curto, <EventoAgenda>[
      curto,
      culto,
    ])!;
    expect(semCorte.intervalo, '17:00–17:45');
    expect(semCorte.cortado, isFalse);
    expect(motivoDoFimEfetivo(l10n, semCorte), isNull, reason: 'fim explícito');
  });

  test(
    'evento é livre: não recebe 4h nem corte, mas corta o ensaio anterior',
    () {
      final ensaio = _evento(
        id: 'ensaio',
        nome: 'Ensaio',
        data: data,
        tipo: 'ensaio',
        inicio: '17:00',
      );
      final evento = _evento(
        id: 'evento',
        nome: 'Evento',
        data: data,
        tipo: 'evento',
        inicio: '18:00',
        fim: '19:30',
      );
      final todos = <EventoAgenda>[ensaio, evento];
      expect(horarioEfetivoDoEvento(ensaio, todos)!.intervalo, '17:00–18:00');
      final livre = horarioEfetivoDoEvento(evento, todos)!;
      expect(livre.intervalo, '18:00–19:30');
      expect(livre.cortado, isFalse);

      final semFim = _evento(
        id: 'evento2',
        nome: 'Evento aberto',
        data: data,
        tipo: 'evento',
        inicio: '20:00',
      );
      final aberto = horarioEfetivoDoEvento(semFim, <EventoAgenda>[semFim])!;
      expect(aberto.fim, isNull);
      expect(aberto.intervalo, '20:00');
      expect(motivoDoFimEfetivo(l10n, aberto), isNull);
    },
  );

  test('sem hora, sem data, outro dia e sem hora não cortam', () {
    final semHora = _evento(id: 'a', nome: 'Dia inteiro', data: data);
    final comHora = _evento(
      id: 'b',
      nome: 'Culto',
      data: data,
      tipo: 'culto',
      inicio: '17:00',
    );
    expect(
      horarioEfetivoDoEvento(semHora, <EventoAgenda>[semHora, comHora]),
      isNull,
    );
    expect(
      horarioEfetivoDoEvento(comHora, <EventoAgenda>[semHora, comHora])!.fim,
      17 * 60 + 240,
    );

    final outroDia = _evento(
      id: 'c',
      nome: 'Outro dia',
      data: '2026-12-28',
      tipo: 'culto',
      inicio: '17:30',
    );
    expect(
      horarioEfetivoDoEvento(comHora, <EventoAgenda>[comHora, outroDia])!.fim,
      17 * 60 + 240,
      reason: 'outro dia não corta',
    );
    final semData = _evento(
      id: 'd',
      nome: 'Sem data',
      tipo: 'culto',
      inicio: '17:00',
    );
    expect(horarioEfetivoDoEvento(semData, <EventoAgenda>[semData]), isNull);
  });

  test('fim padrão atravessa a meia-noite', () {
    final culto = _evento(
      id: 'culto',
      nome: 'Culto',
      data: data,
      tipo: 'culto',
      inicio: '22:00',
    );
    final h = horarioEfetivoDoEvento(culto, <EventoAgenda>[culto])!;
    expect(h.fim, 24 * 60 + 120);
    expect(h.intervalo, '22:00–02:00');
  });
}
