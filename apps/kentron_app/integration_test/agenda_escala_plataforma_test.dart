//! E2E da escala por música da agenda **na plataforma**, com o núcleo real:
//! gravar o evento com atribuição, reler da agenda e conferir o recorte.
//!
//!   flutter test integration_test/agenda_escala_plataforma_test.dart -d macos
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/rust/frb_generated.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async => RustLib.init());

  testWidgets('a escala desta música grava e volta da agenda real', (
    tester,
  ) async {
    final temp = await Directory.systemTemp.createTemp('kentron-agenda-e2e');
    addTearDown(() async {
      if (temp.existsSync()) await temp.delete(recursive: true);
    });
    final base = temp.path;
    await salvarNaBiblioteca(
      baseDir: base,
      id: 'santo',
      chordpro: '{title: Santo}\n{key: C}\n\n[Verso]\n[C]Santo\n',
    );

    final evento = await salvarEventoAgenda(
      baseDir: base,
      id: 'culto',
      nome: 'Culto',
      data: '2026-12-13',
      tipo: 'culto',
      execucoes: const <EntradaAgenda>[
        EntradaAgenda(
          songId: 'santo',
          atribuicoes: <AtribuicaoAgenda>[
            AtribuicaoAgenda(papel: 'voz', nomes: <String>['Ana']),
          ],
        ),
      ],
      participantes: const <ParticipanteAgenda>[
        ParticipanteAgenda(nome: 'Ana', papeis: <String>['voz']),
        ParticipanteAgenda(nome: 'Bia', papeis: <String>['voz']),
      ],
    );
    expect(evento.execucoes.single.atribuicoes.single.nomes, <String>['Ana']);

    final lista = await listarAgenda(baseDir: base);
    final salva = lista.single.execucoes.single.atribuicoes.single;
    expect(salva.papel, 'voz');
    expect(salva.nomes, <String>['Ana'], reason: 'o recorte sobrevive ao disco');

    // Nome fora da escala é recusado pelo núcleo de verdade.
    await expectLater(
      salvarEventoAgenda(
        baseDir: base,
        id: 'culto-2',
        nome: 'Culto 2',
        execucoes: const <EntradaAgenda>[
          EntradaAgenda(
            songId: 'santo',
            atribuicoes: <AtribuicaoAgenda>[
              AtribuicaoAgenda(papel: 'voz', nomes: <String>['Ninguém']),
            ],
          ),
        ],
        participantes: const <ParticipanteAgenda>[
          ParticipanteAgenda(nome: 'Ana', papeis: <String>['voz']),
        ],
      ),
      throwsA(anything),
    );
  });
}
