// A ordem da agenda para quem olha agora (E-016 F0.4).
import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/ordem_da_agenda.dart';

EventoAgenda _ev(
  String nome, {
  String? data,
  String? hora,
  String? fim,
  String tipo = 'culto',
  String? id,
}) => EventoAgenda(
  id: id ?? '$nome-$data-$hora',
  nome: nome,
  data: data,
  tipo: tipo,
  horaInicio: hora,
  horaFim: fim,
  execucoes: const <ExecucaoAgenda>[],
  participantes: const <ParticipanteAgenda>[],
  core: 'teste',
);

List<String> _nomes(Iterable<EventoAgenda> eventos) => <String>[
  for (final e in eventos) '${e.nome} ${e.data ?? '—'}',
];

void main() {
  final natal = DateTime(2026, 12, 24, 10);

  test('o que vem, o que não tem data e o que passou, cada um na sua ordem', () {
    // A ordem de entrada é a do nome do arquivo, como o núcleo entrega: a da foto
    // da auditoria, com o casamento de fevereiro em cima.
    final agenda = AgendaEmOrdem(<EventoAgenda>[
      _ev('Casamento', data: '2027-02-20', tipo: 'evento'),
      _ev('Culto', data: '2026-11-29'),
      _ev('Culto', data: '2026-12-13'),
      _ev('Culto', data: '2026-12-27'),
      _ev('Ensaio', data: '2026-12-26', tipo: 'ensaio'),
      _ev('Ideias'),
    ], natal);
    expect(_nomes(agenda.todos), <String>[
      'Ensaio 2026-12-26',
      'Culto 2026-12-27',
      'Casamento 2027-02-20',
      'Ideias —',
      'Culto 2026-12-13',
      'Culto 2026-11-29',
    ]);
    expect(
      <ParteDaAgenda>[for (var i = 0; i < 6; i++) agenda.parteDe(i)],
      <ParteDaAgenda>[
        ParteDaAgenda.proximos,
        ParteDaAgenda.proximos,
        ParteDaAgenda.proximos,
        ParteDaAgenda.semData,
        ParteDaAgenda.passados,
        ParteDaAgenda.passados,
      ],
    );
  });

  group('o evento de hoje fica em cima até acabar', () {
    String primeiro(List<EventoAgenda> eventos, DateTime agora) =>
        AgendaEmOrdem(eventos, agora).todos.first.nome;
    final amanha = _ev('Amanhã', data: '2026-12-25');

    test('com hora de fim', () {
      final hoje = _ev('Hoje', data: '2026-12-24', hora: '09:00', fim: '11:00');
      final dois = <EventoAgenda>[amanha, hoje];
      expect(primeiro(dois, DateTime(2026, 12, 24, 10, 59)), 'Hoje');
      expect(primeiro(dois, DateTime(2026, 12, 24, 11)), 'Amanhã');
    });

    test('com o fim de 4 horas, que passa da meia-noite', () {
      final hoje = _ev('Hoje', data: '2026-12-24', hora: '22:00');
      final dois = <EventoAgenda>[amanha, hoje];
      expect(primeiro(dois, DateTime(2026, 12, 25, 1, 59)), 'Hoje');
      expect(primeiro(dois, DateTime(2026, 12, 25, 2)), 'Amanhã');
    });

    test('sem hora, o dia inteiro', () {
      final dois = <EventoAgenda>[amanha, _ev('Hoje', data: '2026-12-24')];
      expect(primeiro(dois, DateTime(2026, 12, 24, 23, 59)), 'Hoje');
      expect(primeiro(dois, DateTime(2026, 12, 25)), 'Amanhã');
    });

    test('o ensaio sai quando o culto do mesmo dia começa', () {
      final dois = <EventoAgenda>[
        _ev('Culto', data: '2026-12-24', hora: '18:00'),
        _ev('Ensaio', data: '2026-12-24', hora: '17:00', tipo: 'ensaio'),
      ];
      expect(primeiro(dois, DateTime(2026, 12, 24, 17, 30)), 'Ensaio');
      expect(primeiro(dois, DateTime(2026, 12, 24, 18)), 'Culto');
    });
  });

  test('no mesmo dia vale a hora, e sem hora vem depois', () {
    final agenda = AgendaEmOrdem(<EventoAgenda>[
      _ev('Sem hora', data: '2026-12-27'),
      _ev('Noite', data: '2026-12-27', hora: '19:00'),
      _ev('Manhã', data: '2026-12-27', hora: '09:00'),
    ], natal);
    expect(
      <String>[for (final e in agenda.todos) e.nome],
      <String>['Manhã', 'Noite', 'Sem hora'],
    );
  });

  test('data que não existe não some nem vira outro dia', () {
    final agenda = AgendaEmOrdem(<EventoAgenda>[
      _ev('Torto', data: '2027-02-30'),
      _ev('Rabisco', data: 'domingo'),
    ], natal);
    expect(agenda.semData, hasLength(2));
  });

  group('repetir', () {
    test('um de cada nome: o último que aconteceu ou, sem ele, o próximo', () {
      final agenda = AgendaEmOrdem(<EventoAgenda>[
        _ev('Casamento', data: '2027-02-20'),
        _ev('Culto', data: '2026-12-13'),
        _ev('culto ', data: '2026-12-20'),
        _ev('Culto', data: '2026-12-27'),
        _ev('Ensaio', data: '2026-12-19'),
      ], natal);
      expect(_nomes(agenda.paraRepetir()), <String>[
        'culto  2026-12-20',
        'Ensaio 2026-12-19',
        'Casamento 2027-02-20',
      ]);
    });

    test('sugere o mesmo dia da semana e pula o que já está marcado', () {
      final culto = _ev('Culto', data: '2026-12-20');
      final agenda = AgendaEmOrdem(<EventoAgenda>[
        culto,
        _ev('Culto', data: '2026-12-27'),
        _ev('Ensaio', data: '2027-01-03'),
      ], natal);
      expect(agenda.diasLivres(culto, natal).map(dataIso), <String>[
        '2027-01-03',
        '2027-01-10',
      ]);
    });

    test('hoje entra na conta, e sem data vale o domingo', () {
      final domingo = DateTime(2026, 12, 27, 8);
      final passado = _ev('Culto', data: '2026-12-20');
      expect(
        AgendaEmOrdem(<EventoAgenda>[
          passado,
        ], domingo).diasLivres(passado, domingo).map(dataIso).first,
        '2026-12-27',
      );
      final solto = _ev('Roda');
      expect(
        AgendaEmOrdem(<EventoAgenda>[
          solto,
        ], natal).diasLivres(solto, natal).map(dataIso).first,
        '2026-12-27',
      );
    });
  });
}
