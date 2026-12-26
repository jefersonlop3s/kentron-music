//! A tela de Stems guardados (Ajustes > Acesso rápido), hermética: a listagem
//! e a exclusão são injetadas (a ponte de verdade é provada no `bridge_test`).
//! O que se prova aqui é o que a pessoa vê e decide
//! (E-016 F5.4): liberar em dois toques, marcar várias e não perder nada.
import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/main.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/stems_page.dart';
import 'package:kentron_app/src/stage/uso_dos_stems.dart';
import 'package:material_ui/material_ui.dart';

import 'apoio_de_erro.dart';
import 'suporte/palco_de_teste.dart';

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

const _gb = 1024 * 1024 * 1024;
const _mb = 1024 * 1024;

void main() {
  late Directory temp;
  final hoje = DateTime(2026, 12, 26, 20);

  setUpAll(carregarFontesDoPalco);
  setUp(() => temp = Directory.systemTemp.createTempSync('kentron-stems-tela'));
  tearDown(() => temp.deleteSync(recursive: true));

  /// O registro de uso, que anota desde 1º de setembro.
  UsoDosStems uso(Map<String, DateTime> usos) {
    var agora = DateTime(2026, 9);
    final registro = UsoDosStems(agora: () => agora);
    for (final MapEntry(:key, :value) in usos.entries) {
      agora = value;
      registro.usou(key);
    }
    agora = hoje;
    return registro;
  }

  Future<void> montar(
    WidgetTester tester, {
    List<ItemDeBackupVisto> itens = const <ItemDeBackupVisto>[],
    Future<List<ItemDeBackupVisto>> Function({required String baseDir})?
    selecionar,
    Future<bool> Function({required String baseDir, required String caminho})?
    excluir,
    UsoDosStems? registro,
    String? dirDaBiblioteca,
    Size tamanho = const Size(393, 851),
  }) async {
    tester.view.physicalSize = tamanho;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      KentronApp(
        locale: const Locale('pt'),
        home: StemsPage(
          selecionar: selecionar ?? ({required baseDir}) async => itens,
          excluir: excluir ?? ({required baseDir, required caminho}) async => true,
          dirDaBiblioteca: dirDaBiblioteca ?? temp.path,
          uso: registro ?? uso(const <String, DateTime>{}),
          relogio: () => hoje,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder k(String chave) => find.byKey(Key(chave));

  final quatro = <ItemDeBackupVisto>[
    _item('texto', 'obra-a', 100, nome: 'Só texto'),
    _item('stem', 'stems/h1', 200 * _mb, nome: 'Rua da Estação'),
    _item('stem', 'stems/h2', 1 * _gb, nome: 'Noite de Papel'),
    _item('stem', 'stems/h3', 512 * _mb, nome: 'Maré de Terra'),
  ];
  final registroDosQuatro = <String, DateTime>{
    'h1': DateTime(2026, 12, 25, 23),
    'h2': DateTime(2026, 10, 1),
    'h3': DateTime(2026, 10, 27),
  };

  testWidgets('dois toques liberam o que está parado há 60 dias', (
    tester,
  ) async {
    final apagados = <String>[];
    await montar(
      tester,
      itens: quatro,
      registro: uso(registroDosQuatro),
      excluir: ({required baseDir, required caminho}) async {
        expect(baseDir, temp.path);
        apagados.add(caminho);
        return true;
      },
    );
    expect(find.text('1,7 GB em 3 músicas'), findsOneWidget);
    expect(find.text('Só texto'), findsNothing);
    expect(find.text('Liberar 1,5 GB parados há 60 dias'), findsOneWidget);
    expect(find.text('usados ontem'), findsOneWidget);
    expect(find.text('parados há 86 dias'), findsOneWidget);
    expect(find.text('parados há 60 dias'), findsOneWidget);
    // Do maior para o menor.
    double topo(String nome) => tester.getTopLeft(find.text(nome)).dy;
    expect(topo('Noite de Papel'), lessThan(topo('Maré de Terra')));
    expect(topo('Maré de Terra'), lessThan(topo('Rua da Estação')));

    await tester.tap(k('stems-liberar'));
    await tester.pumpAndSettle();
    expect(find.text('Excluir os stems de 2 músicas?'), findsOneWidget);
    await tester.tap(k('stems-confirmar-excluir'));
    await tester.pumpAndSettle();
    expect(apagados, <String>['stems/h2', 'stems/h3']);
    expect(find.text('1,5 GB liberados.'), findsOneWidget);
    expect(find.text('200 MB em 1 música'), findsOneWidget);
    expect(k('stems-liberar'), findsNothing);
  });

  testWidgets('o app não chama de parado o que nunca viu', (tester) async {
    // A separação é antiga, mas o app só anota o uso desde 1º de dezembro.
    final pasta = Directory('${temp.path}/stems/h1')
      ..createSync(recursive: true);
    File('${pasta.path}/manifest.json')
      ..writeAsStringSync('{}')
      ..setLastModifiedSync(DateTime(2026, 1, 10));
    var agora = DateTime(2026, 12);
    final registro = UsoDosStems(agora: () => agora);
    agora = hoje;
    await montar(tester, itens: quatro.sublist(1, 2), registro: registro);
    expect(find.text('separados há 350 dias'), findsOneWidget);
    expect(k('stems-liberar'), findsNothing);
  });

  testWidgets('marcar várias soma no rodapé e exclui juntas', (tester) async {
    final apagados = <String>[];
    await montar(
      tester,
      itens: quatro,
      excluir: ({required baseDir, required caminho}) async {
        apagados.add(caminho);
        return true;
      },
    );
    expect(k('stems-excluir-marcadas'), findsNothing);
    await tester.tap(k('stems-item-stems/h1'));
    await tester.tap(k('stems-item-stems/h3'));
    await tester.pumpAndSettle();
    expect(find.text('2 músicas · 712 MB'), findsOneWidget);
    await tester.tap(k('stems-item-stems/h1'));
    await tester.pumpAndSettle();
    expect(find.text('1 música · 512 MB'), findsOneWidget);

    await tester.tap(k('stems-excluir-marcadas'));
    await tester.pumpAndSettle();
    expect(find.text('Excluir os stems de Maré de Terra?'), findsOneWidget);
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(apagados, isEmpty);

    await tester.tap(k('stems-marcar-todas'));
    await tester.pumpAndSettle();
    expect(find.text('3 músicas · 1,7 GB'), findsOneWidget);
    await tester.tap(k('stems-excluir-marcadas'));
    await tester.pumpAndSettle();
    await tester.tap(k('stems-confirmar-excluir'));
    await tester.pumpAndSettle();
    expect(apagados, hasLength(3));
    expect(find.text('Nenhum stem guardado.'), findsOneWidget);
    expect(k('stems-excluir-marcadas'), findsNothing);
  });

  testWidgets('enquanto exclui, mostra e não deixa mexer', (tester) async {
    final controlador = Completer<bool>();
    await montar(
      tester,
      itens: quatro,
      excluir: ({required baseDir, required caminho}) => controlador.future,
    );
    await tester.tap(k('stems-item-stems/h1'));
    await tester.pumpAndSettle();
    await tester.tap(k('stems-excluir-marcadas'));
    await tester.pumpAndSettle();
    await tester.tap(k('stems-confirmar-excluir'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Excluindo…'), findsOneWidget);
    expect(
      tester.widget<CheckboxListTile>(k('stems-item-stems/h2')).onChanged,
      isNull,
    );
    controlador.complete(true);
    await tester.pumpAndSettle();
    expect(find.text('Rua da Estação'), findsNothing);
  });

  testWidgets('o que não saiu continua na lista, e a falha aparece', (
    tester,
  ) async {
    await montar(
      tester,
      itens: quatro,
      excluir: ({required baseDir, required caminho}) async =>
          caminho == 'stems/h2' ? throw StateError('disco cheio') : true,
    );
    await tester.tap(k('stems-marcar-todas'));
    await tester.pumpAndSettle();
    await tester.tap(k('stems-excluir-marcadas'));
    await tester.pumpAndSettle();
    await tester.tap(k('stems-confirmar-excluir'));
    await tester.pumpAndSettle();
    expect(
      find.text('Os stems de 1 música não saíram. Tente de novo.'),
      findsOneWidget,
    );
    expect(find.text('Noite de Papel'), findsOneWidget);
    expect(find.text('Maré de Terra'), findsNothing);
  });

  testWidgets('biblioteca ausente é vazio, não erro', (tester) async {
    await montar(
      tester,
      dirDaBiblioteca: '${temp.path}/ausente',
      selecionar: ({required baseDir}) async => throw StateError('não chame'),
    );
    expect(find.text('Nenhum stem guardado.'), findsOneWidget);
  });

  testWidgets('erro ao listar aparece e o tentar novamente recarrega', (
    tester,
  ) async {
    var chamadas = 0;
    await montar(
      tester,
      selecionar: ({required baseDir}) async {
        chamadas++;
        if (chamadas == 1) throw Exception('disco falhou');
        return quatro;
      },
    );
    expect(
      find.text('Não foi possível listar os stems guardados.'),
      findsOneWidget,
    );
    await esperarDetalheDaArea(tester, 'disco falhou');
    await tester.tap(find.text('Tentar novamente'));
    await tester.pumpAndSettle();
    expect(chamadas, 2);
    expect(find.text('Rua da Estação'), findsOneWidget);
  });

  testWidgets('cabe no menor celular, com a letra em 200%', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await montar(
      tester,
      itens: quatro,
      registro: uso(registroDosQuatro),
      tamanho: const Size(360, 640),
    );
    await tester.tap(k('stems-marcar-todas'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  test('o uso anotado volta quando o app reabre', () {
    var agora = DateTime(2026, 12, 1, 9);
    UsoDosStems(raiz: temp.path, agora: () => agora).usou('h1');
    agora = DateTime(2026, 12, 20, 8);
    final depois = UsoDosStems(raiz: temp.path, agora: () => agora);
    expect(depois.diasParado('h1'), 19);
    expect(depois.ultimoUso('h1'), DateTime(2026, 12, 1, 9));
    // Nunca visto: conta do começo da anotação, ou da separação se for depois.
    expect(depois.diasParado('h2'), 19);
    expect(depois.diasParado('h2', separadoEm: DateTime(2026, 12, 15)), 5);
    expect(depois.diasParado('h2', separadoEm: DateTime(2026)), 19);
  });
}
