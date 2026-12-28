import 'dart:io';

import 'package:kentron_app/main.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/library_page.dart';
import 'package:kentron_app/src/stage/sistemas_de_notacao.dart';
import 'package:kentron_app/src/stage/song_reader_page.dart';
import 'package:kentron_app/src/stage/study_page.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'suporte/motor_duble.dart';

/// O botão “Ver partitura” só aparece na música que tem partitura guardada.
bool _soAlfa(String id) => id == 'alfa';

SongSummary _musica(String id) => SongSummary(
  id: id,
  title: id,
  titulo: id,
  core: 'kentron_ffi',
  sections: 1,
  chords: const <String>[],
  temGravacao: true,
);

const _cifra = SongDetail(
  title: 'alfa',
  key: 'C',
  sections: <SongSection>[
    SongSection(
      name: 'Verse',
      lines: <SongLine>[SongLine(text: 'alfa', chords: <ChordMark>[])],
    ),
  ],
  core: 'falso 0.0.0',
);

void main() {
  late Directory temp;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('kentron-partitura-telas');
    definirBibliotecaDirParaTeste(temp.path);
  });

  tearDown(() async {
    definirBibliotecaDirParaTeste(null);
    if (temp.existsSync()) await temp.delete(recursive: true);
  });

  testWidgets('na Biblioteca, só o menu de quem tem partitura a oferece', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      KentronApp(
        locale: const Locale('pt'),
        home: LibraryPage(
          listar: ({required String baseDir}) async => <SongSummary>[
            _musica('alfa'),
            _musica('beta'),
          ],
          temPartitura: _soAlfa,
        ),
      ),
    );
    await tester.pumpAndSettle();

    final menus = find.byType(PopupMenuButton<String>);
    await tester.tap(menus.first);
    await tester.pumpAndSettle();
    expect(find.text('Ver partitura'), findsOneWidget);
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();

    await tester.tap(menus.at(1));
    await tester.pumpAndSettle();
    expect(find.text('Ver partitura'), findsNothing);
  });

  testWidgets('no Estudo, a partitura fica no menu da música que a tem', (
    tester,
  ) async {
    for (final (id, esperado) in <(String, Matcher)>[
      ('alfa', findsOneWidget),
      ('beta', findsNothing),
    ]) {
      // Sem desmontar, o app segue na tela da música anterior.
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        KentronApp(
          locale: const Locale('pt'),
          home: StudyPage(
            raiz: temp.path,
            titulo: id,
            mix: '/tmp/mix.wav',
            obraId: id,
            temPartitura: _soAlfa,
            criarEngine: (_) => MotorDuble(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final menu = find.byKey(const Key('estudo-mais'));
      if (menu.evaluate().isNotEmpty) {
        await tester.tap(menu);
        await tester.pumpAndSettle();
      }
      expect(find.byKey(const Key('estudo-partitura')), esperado, reason: id);
    }
  });

  testWidgets('no Palco, a partitura fica no menu da música que a tem', (
    tester,
  ) async {
    for (final (id, esperado) in <(String, Matcher)>[
      ('alfa', findsOneWidget),
      ('beta', findsNothing),
    ]) {
      // Sem desmontar, o app segue na tela da música anterior.
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        KentronApp(
          locale: const Locale('pt'),
          home: SongReaderPage(
            input: 'ignorado',
            ler: (String _) async => _cifra,
            transpor: (String _, String _) async => _cifra,
            tons: () async => const <String>['C'],
            carregarSistemaDeNotacao: () async => SistemaDeNotacao.common,
            idsBiblioteca: <String>[id],
            temPartitura: _soAlfa,
          ),
        ),
      );
      await tester.pumpAndSettle();
      final menu = find.byKey(const Key('leitura-mais'));
      if (menu.evaluate().isNotEmpty) {
        await tester.tap(menu);
        await tester.pumpAndSettle();
      }
      expect(find.byKey(const Key('leitura-partitura')), esperado, reason: id);
    }
  });
}
