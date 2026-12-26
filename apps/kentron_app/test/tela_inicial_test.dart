//! Em que tela o app abre (ADR-0056, emenda 1).
import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/home_page.dart';
import 'package:kentron_app/src/stage/library_page.dart';
import 'package:kentron_app/src/stage/tela_inicial.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Future<Widget> abre({
    String? evento,
    int musicas = 1,
    bool agendaFalha = false,
    bool bibliotecaFalha = false,
  }) => telaInicialComRestauracao(
    diretorioBase: '/sem/pasta',
    relogio: () => DateTime(2026, 12, 20, 21),
    listarEventos: ({required String baseDir}) async => agendaFalha
        ? throw StateError('agenda ilegível')
        : <EventoAgenda>[
            if (evento != null)
              EventoAgenda(
                id: 'e',
                nome: 'Culto',
                data: evento,
                execucoes: const <ExecucaoAgenda>[],
                participantes: const <ParticipanteAgenda>[],
                core: '',
              ),
          ],
    listarMusicas: ({required String baseDir}) async => bibliotecaFalha
        ? throw StateError('biblioteca ilegível')
        : <SongSummary>[
            for (var i = 0; i < musicas; i++)
              SongSummary(
                id: '$i',
                title: 'Música $i',
                titulo: 'Música $i',
                sections: 1,
                chords: const <String>[],
                core: '',
                temGravacao: false,
              ),
          ],
  );

  test('nos sete dias antes de um evento, abre no Início', () async {
    for (final dia in <String>['2026-12-20', '2026-12-21', '2026-12-27']) {
      expect(await abre(evento: dia), isA<HomePage>(), reason: dia);
    }
  });

  test('fora disso, na Biblioteca', () async {
    for (final dia in <String?>[null, '2026-12-28', '2026-12-19']) {
      expect(await abre(evento: dia), isA<LibraryPage>(), reason: '$dia');
    }
  });

  test('sem nada, ou sem conseguir ler, abre no Início', () async {
    expect(await abre(musicas: 0), isA<HomePage>());
    expect(await abre(bibliotecaFalha: true), isA<HomePage>());
    expect(await abre(agendaFalha: true), isA<LibraryPage>());
  });
}
