//! A tela de Stems guardados (Ajustes > Acesso rápido), hermética: a listagem
//! e a exclusão são injetadas (a ponte de verdade é provada no `bridge_test`).
//! O que se prova aqui é o que o usuário vê e decide.
import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/main.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/stems_page.dart';
import 'package:material_ui/material_ui.dart';

import 'apoio_de_erro.dart';

ItemDeBackupVisto _item(
  String categoria,
  String caminho,
  int bytes, {
  String? nome,
}) => ItemDeBackupVisto(
  categoria: categoria,
  nome: nome ?? caminho,
  caminho: caminho,
  bytes: BigInt.from(bytes),
);

void main() {
  late Directory temp;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('kentron-stems-tela');
  });

  tearDown(() async {
    if (temp.existsSync()) await temp.delete(recursive: true);
  });

  Future<void> montar(
    WidgetTester tester, {
    required Future<List<ItemDeBackupVisto>> Function({required String baseDir})
    selecionar,
    Future<bool> Function({required String baseDir, required String caminho})?
    excluir,
    String? dirDaBiblioteca,
  }) async {
    tester.view.physicalSize = const Size(1000, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      KentronApp(
        locale: const Locale('pt'),
        home: StemsPage(
          selecionar: selecionar,
          excluir:
              excluir ??
              ({required String baseDir, required String caminho}) async =>
                  true,
          dirDaBiblioteca: dirDaBiblioteca ?? temp.path,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('lista só os stems, com nome legível, tamanho e total', (
    tester,
  ) async {
    await montar(
      tester,
      selecionar: ({required String baseDir}) async => <ItemDeBackupVisto>[
        _item('texto', 'obra-a', 100, nome: 'Faz Chover — Fernandinho'),
        _item('audio', 'audio/h1/mix.mp3', 4_000, nome: 'Mix'),
        _item('stem', 'stems/h1', 3_072, nome: 'Faz Chover — Fernandinho'),
        _item('stem', 'stems/h2', 1_024, nome: 'Outra — Artista'),
      ],
    );

    expect(find.text('Faz Chover — Fernandinho'), findsOneWidget);
    expect(find.text('Mix'), findsNothing);
    expect(find.text('Outra — Artista'), findsOneWidget);
    expect(find.text('3 KB'), findsOneWidget);
    expect(find.text('1 KB'), findsOneWidget);
    expect(find.text('Total de stems: 4 KB'), findsOneWidget);
    expect(find.text('stems/h1'), findsNothing);
  });

  testWidgets('biblioteca ausente é vazio, não erro', (tester) async {
    var chamadas = 0;
    await montar(
      tester,
      dirDaBiblioteca: '${temp.path}/ausente',
      selecionar: ({required String baseDir}) async {
        chamadas++;
        return const <ItemDeBackupVisto>[];
      },
    );

    expect(chamadas, 0);
    expect(find.text('Nenhum stem guardado.'), findsOneWidget);
  });

  testWidgets('sem stems mostra o vazio', (tester) async {
    await montar(
      tester,
      selecionar: ({required String baseDir}) async => <ItemDeBackupVisto>[
        _item('texto', 'obra-a', 100),
      ],
    );

    expect(find.text('Nenhum stem guardado.'), findsOneWidget);
    expect(find.textContaining('Total de stems'), findsNothing);
  });

  testWidgets('erro ao listar aparece e o tentar novamente recarrega', (
    tester,
  ) async {
    var chamadas = 0;
    await montar(
      tester,
      selecionar: ({required String baseDir}) async {
        chamadas++;
        if (chamadas == 1) throw Exception('disco falhou');
        return <ItemDeBackupVisto>[
          _item('stem', 'stems/h1', 1_024, nome: 'Faz Chover — Fernandinho'),
        ];
      },
    );

    expect(
      find.text('Não foi possível listar os stems guardados.'),
      findsOneWidget,
    );
    expect(find.textContaining('Total de stems'), findsNothing);

    await tester.tap(find.text('Tentar novamente'));
    await tester.pumpAndSettle();

    expect(chamadas, 2);
    expect(find.text('Faz Chover — Fernandinho'), findsOneWidget);
  });

  testWidgets('excluir confirma, mostra progresso e atualiza a lista', (
    tester,
  ) async {
    final chamadas = <Map<String, String>>[];
    final controlador = Completer<bool>();
    await montar(
      tester,
      selecionar: ({required String baseDir}) async => <ItemDeBackupVisto>[
        _item('stem', 'stems/h1', 3_072, nome: 'Faz Chover — Fernandinho'),
        _item('stem', 'stems/h2', 1_024, nome: 'Outra — Artista'),
      ],
      excluir: ({required String baseDir, required String caminho}) {
        chamadas.add(<String, String>{'baseDir': baseDir, 'caminho': caminho});
        return controlador.future;
      },
    );

    await tester.tap(find.byKey(const Key('stems-excluir-stems/h1')));
    await tester.pumpAndSettle();
    expect(
      find.text('Excluir os stems de Faz Chover — Fernandinho?'),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('stems-confirmar-excluir')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(chamadas, <Map<String, String>>[
      <String, String>{'baseDir': temp.path, 'caminho': 'stems/h1'},
    ]);
    expect(find.text('Excluindo…'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    controlador.complete(true);
    await tester.pumpAndSettle();

    expect(find.text('Faz Chover — Fernandinho'), findsNothing);
    expect(find.text('Outra — Artista'), findsOneWidget);
    expect(find.text('Total de stems: 1 KB'), findsOneWidget);
    expect(
      find.text('Stems excluídos: Faz Chover — Fernandinho'),
      findsOneWidget,
    );
  });

  testWidgets('excluir o último stem volta ao vazio', (tester) async {
    var chamadas = 0;
    await montar(
      tester,
      selecionar: ({required String baseDir}) async => <ItemDeBackupVisto>[
        _item('stem', 'stems/h1', 1_024, nome: 'Faz Chover — Fernandinho'),
      ],
      excluir: ({required String baseDir, required String caminho}) async {
        chamadas++;
        return true;
      },
    );

    await tester.tap(find.byKey(const Key('stems-excluir-stems/h1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('stems-confirmar-excluir')));
    await tester.pumpAndSettle();

    expect(chamadas, 1);
    expect(find.text('Faz Chover — Fernandinho'), findsNothing);
    expect(find.text('Nenhum stem guardado.'), findsOneWidget);
  });

  testWidgets('cancelar não chama o núcleo', (tester) async {
    var chamadas = 0;
    await montar(
      tester,
      selecionar: ({required String baseDir}) async => <ItemDeBackupVisto>[
        _item('stem', 'stems/h1', 1_024, nome: 'Faz Chover — Fernandinho'),
      ],
      excluir: ({required String baseDir, required String caminho}) async {
        chamadas++;
        return true;
      },
    );

    await tester.tap(find.byKey(const Key('stems-excluir-stems/h1')));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Cancelar'));
    await tester.pumpAndSettle();

    expect(chamadas, 0);
    expect(find.text('Faz Chover — Fernandinho'), findsOneWidget);
  });

  testWidgets('falha ao excluir mantém o stem e mostra o erro', (tester) async {
    await montar(
      tester,
      selecionar: ({required String baseDir}) async => <ItemDeBackupVisto>[
        _item('stem', 'stems/h1', 1_024, nome: 'Faz Chover — Fernandinho'),
      ],
      excluir: ({required String baseDir, required String caminho}) async =>
          throw Exception('sem permissão'),
    );

    await tester.tap(find.byKey(const Key('stems-excluir-stems/h1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('stems-confirmar-excluir')));
    await tester.pumpAndSettle();

    expect(find.text('Faz Chover — Fernandinho'), findsOneWidget);
    expect(
      find.textContaining('Não foi possível excluir os stems.'),
      findsOneWidget,
    );
    await esperarDetalheDoErro(tester, 'sem permissão');
  });
}
