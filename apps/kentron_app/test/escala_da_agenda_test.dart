import 'package:core_l10n/core_l10n.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/escala_da_agenda.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  final l10n = lookupCoreL10n(const Locale('pt'));

  test('escala do evento por papel, sem duplicar nem vazio', () {
    final escala = escalaDoEvento(const <ParticipanteAgenda>[
      ParticipanteAgenda(nome: 'Ana', papeis: <String>['voz', 'violão']),
      ParticipanteAgenda(nome: 'Bia', papeis: <String>['voz']),
      ParticipanteAgenda(nome: ' ', papeis: <String>['voz']),
    ]);
    expect(escala['voz'], <String>['Ana', 'Bia']);
    expect(escala['violão'], <String>['Ana']);
  });

  test('substituto aparece só quando entra alguém e sai alguém da escala', () {
    expect(
      resumoDoPapelNaMusica(
        papel: 'voz',
        nomes: const <String>['Bia'],
        evento: const <String>['Ana'],
        l10n: l10n,
      ),
      'voz: Bia (substitui Ana)',
    );
    // Reduzir (só Ana canta nesta música) não é substituição.
    expect(
      resumoDoPapelNaMusica(
        papel: 'voz',
        nomes: const <String>['Ana'],
        evento: const <String>['Ana', 'Bia'],
        l10n: l10n,
      ),
      'voz: Ana',
    );
    // Acrescentar um segundo nome (dois violões) não é substituição.
    expect(
      resumoDoPapelNaMusica(
        papel: 'voz',
        nomes: const <String>['Ana', 'Bia'],
        evento: const <String>['Ana'],
        l10n: l10n,
      ),
      'voz: Ana, Bia',
    );
  });

  test('resumo da música usa a escala do evento como referência', () {
    final resumo = resumoDaEscalaDaMusica(
      atribuicoes: const <String, Set<String>>{
        'voz': <String>{'Bia'},
        'teclado': <String>{'Ana'},
      },
      participantes: const <ParticipanteAgenda>[
        ParticipanteAgenda(nome: 'Ana', papeis: <String>['voz', 'teclado']),
        ParticipanteAgenda(nome: 'Bia', papeis: <String>['teclado']),
      ],
      l10n: l10n,
    );
    expect(resumo, <String>['voz: Bia (substitui Ana)', 'teclado: Ana']);
  });
}
