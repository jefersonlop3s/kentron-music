//! Remover uma obra leva a pasta dela inteira, e a anotação pessoal (ADR-0060)
//! mora nela: quem tem anotação confirma sabendo disso; quem não tem remove como
//! sempre.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/main.dart';
import 'package:kentron_app/src/rust/anotacao.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/library_page.dart';
import 'package:material_ui/material_ui.dart';

SongSummary _obra(String id) => SongSummary(
  id: id,
  title: id,
  titulo: id,
  core: 'kentron_ffi',
  sections: 0,
  chords: const <String>[],
  temGravacao: false,
);

void main() {
  late Directory temp;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('kentron-biblioteca-remocao');
    definirBibliotecaDirParaTeste(temp.path);
  });

  tearDown(() async {
    definirBibliotecaDirParaTeste(null);
    if (temp.existsSync()) await temp.delete(recursive: true);
  });

  /// Monta a Biblioteca com uma obra e devolve a lista do que foi removido.
  Future<List<String>> montar(
    WidgetTester tester,
    Future<AnotacaoDaObra> Function({
      required String baseDir,
      required String id,
    })
    ler,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final removidas = <String>[];
    await tester.pumpWidget(
      KentronApp(
        locale: const Locale('pt'),
        home: LibraryPage(
          listar: ({required String baseDir}) async => <SongSummary>[
            _obra('santo'),
          ],
          lerAnotacao: ler,
          remover: ({required String baseDir, required String id}) async =>
              removidas.add(id),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return removidas;
  }

  Future<void> tocarRemover(WidgetTester tester) async {
    await tester.tap(find.byTooltip('Ações').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remover'));
    await tester.pumpAndSettle();
  }

  AnotacaoDaObra anotacao(String texto, {bool ilegivel = false}) =>
      AnotacaoDaObra(
        texto: texto,
        atualizadoEm: texto.isEmpty ? null : '2026-12-19T20:00:00Z',
        arquivoIlegivel: ilegivel,
      );

  testWidgets('sem anotação, remove na hora, como sempre', (tester) async {
    final removidas = await montar(
      tester,
      ({required String baseDir, required String id}) async => anotacao(''),
    );
    await tocarRemover(tester);
    expect(
      find.byKey(const Key('biblioteca-remover-com-anotacao')),
      findsNothing,
    );
    expect(removidas, <String>['santo']);
  });

  testWidgets(
    'com anotação, confirma dizendo que ela vai junto; cancelar não remove',
    (tester) async {
      final removidas = await montar(
        tester,
        ({required String baseDir, required String id}) async =>
            anotacao('Entrada suave'),
      );
      await tocarRemover(tester);
      expect(
        find.byKey(const Key('biblioteca-remover-com-anotacao')),
        findsOneWidget,
      );
      expect(find.textContaining('anotação sua'), findsOneWidget);
      expect(find.textContaining('apagada junto'), findsOneWidget);
      expect(removidas, isEmpty, reason: 'nada some antes da confirmação');

      await tester.tap(find.byKey(const Key('biblioteca-remover-cancelar')));
      await tester.pumpAndSettle();
      expect(removidas, isEmpty);
    },
  );

  testWidgets('com anotação, confirmar remove', (tester) async {
    final removidas = await montar(
      tester,
      ({required String baseDir, required String id}) async =>
          anotacao('Entrada suave'),
    );
    await tocarRemover(tester);
    await tester.tap(find.byKey(const Key('biblioteca-remover-confirmar')));
    await tester.pumpAndSettle();
    expect(removidas, <String>['santo']);
  });

  testWidgets('arquivo ilegível ou leitura que falha também confirmam', (
    tester,
  ) async {
    final removidas = await montar(
      tester,
      ({required String baseDir, required String id}) async =>
          throw Exception('versão mais nova'),
    );
    await tocarRemover(tester);
    expect(
      find.byKey(const Key('biblioteca-remover-com-anotacao')),
      findsOneWidget,
    );
    expect(removidas, isEmpty, reason: 'sem ler, não apaga em silêncio');
  });
}
