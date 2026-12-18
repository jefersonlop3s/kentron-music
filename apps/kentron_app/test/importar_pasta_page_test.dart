import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/main.dart';
import 'package:kentron_app/src/rust/acervo.dart';
import 'package:kentron_app/src/stage/importar_pasta_page.dart';
import 'package:material_ui/material_ui.dart';

ResumoDaImportacao _resumo({
  int importadas = 0,
  int repetidas = 0,
  int copiadas = 0,
  int movidas = 0,
  int falhas = 0,
  List<String> erros = const <String>[],
}) => ResumoDaImportacao(
  pastaPadrao: '/tmp/kentron-app/acervo',
  importadas: importadas,
  repetidas: repetidas,
  copiadas: copiadas,
  movidas: movidas,
  falhas: falhas,
  erros: erros,
);

void main() {
  testWidgets('pasta padrão, escolher pasta e manter só metadados', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    ModoDeImportacao? modoRecebido;
    String? origemRecebida;
    await tester.pumpWidget(
      KentronApp(
        locale: const Locale('pt'),
        home: ImportarPastaPage(
          diretorioBase: '/tmp/kentron-app/library',
          escolherPasta: () async => '/tmp/minha-biblioteca',
          pastaPadrao: ({required String baseDir}) async =>
              '/tmp/kentron-app/acervo',
          importar:
              ({
                required String baseDir,
                required String origem,
                required ModoDeImportacao modo,
              }) async {
                modoRecebido = modo;
                origemRecebida = origem;
                return _resumo(importadas: 12, repetidas: 3);
              },
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('/tmp/kentron-app/acervo'), findsOneWidget);
    expect(find.text('Nenhuma pasta escolhida'), findsOneWidget);
    expect(
      tester
          .widget<FilledButton>(find.byKey(const Key('importar-pasta-iniciar')))
          .onPressed,
      isNull,
    );

    await tester.tap(find.byKey(const Key('importar-pasta-escolher')));
    await tester.pumpAndSettle();
    expect(find.text('/tmp/minha-biblioteca'), findsOneWidget);

    await tester.tap(find.byKey(const Key('importar-pasta-iniciar')));
    await tester.pumpAndSettle();
    expect(origemRecebida, '/tmp/minha-biblioteca');
    expect(modoRecebido, ModoDeImportacao.manter);
    expect(find.byKey(const Key('importar-pasta-resumo')), findsOneWidget);
    expect(find.textContaining('Novas: 12'), findsOneWidget);
    expect(find.textContaining('Repetidas: 3'), findsOneWidget);
  });

  testWidgets('copiar avisa duplicação e só importa depois de confirmar', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    var chamadas = 0;
    ModoDeImportacao? modoRecebido;
    await tester.pumpWidget(
      KentronApp(
        locale: const Locale('pt'),
        home: ImportarPastaPage(
          diretorioBase: '/tmp/kentron-app/library',
          escolherPasta: () async => '/tmp/origem',
          pastaPadrao: ({required String baseDir}) async =>
              '/tmp/kentron-app/acervo',
          importar:
              ({
                required String baseDir,
                required String origem,
                required ModoDeImportacao modo,
              }) async {
                chamadas++;
                modoRecebido = modo;
                return _resumo(importadas: 2, copiadas: 2);
              },
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('importar-pasta-escolher')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('importar-modo-copiar')));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('serão duplicados na pasta padrão'),
      findsWidgets,
    );

    await tester.tap(find.byKey(const Key('importar-pasta-iniciar')));
    await tester.pumpAndSettle();
    expect(find.text('Confirmar importação'), findsOneWidget);
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(chamadas, 0);

    await tester.tap(find.byKey(const Key('importar-pasta-iniciar')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('importar-pasta-confirmar')));
    await tester.pumpAndSettle();
    expect(chamadas, 1);
    expect(modoRecebido, ModoDeImportacao.copiar);
    expect(find.textContaining('Copiadas: 2'), findsOneWidget);
  });

  testWidgets('mover avisa que outros players podem perder o arquivo', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      KentronApp(
        locale: const Locale('pt'),
        home: ImportarPastaPage(
          diretorioBase: '/tmp/kentron-app/library',
          escolherPasta: () async => '/tmp/origem',
          pastaPadrao: ({required String baseDir}) async =>
              '/tmp/kentron-app/acervo',
          importar:
              ({
                required String baseDir,
                required String origem,
                required ModoDeImportacao modo,
              }) async => _resumo(movidas: 1, importadas: 1),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('importar-modo-mover')));
    await tester.pumpAndSettle();
    expect(find.textContaining('outros players'), findsOneWidget);
  });
}
