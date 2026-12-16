//! O histórico da cifra com a **ponte de verdade** (ADR-0040, fatia 3): a tela
//! lista, compara, usa e apaga revisões que o núcleo gravou no disco. O dublê da
//! tela (`revisoes_da_cifra_page_test.dart`) prova o que a tela faz com o que
//! recebe; este prova que o que o núcleo devolve é o que a tela espera.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/main.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/rust/revisoes.dart';
import 'package:kentron_app/src/stage/biblioteca_dir.dart';
import 'package:kentron_app/src/stage/revisoes_da_cifra_page.dart';
import 'package:material_ui/material_ui.dart';

import 'suporte/ponte_real.dart';

const _primeira = '{title: Santo}\n{key: C}\n\n[Verso]\n[C]Santo\n';
const _segunda = '{title: Santo}\n{key: D}\n\n[Verso]\n[D]Santo\n';

void main() {
  setUpAll(abrirPonteReal);

  late Directory temp;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('kentron-revisoes-real');
    definirBibliotecaDirParaTeste(temp.path);
  });

  tearDown(() async {
    definirBibliotecaDirParaTeste(null);
    if (temp.existsSync()) await temp.delete(recursive: true);
  });

  /// A ponte é de verdade (uma fila de threads); o relógio do teste não a espera.
  Future<void> esperarPor(WidgetTester tester, Finder procurado) async {
    for (var i = 0; i < 200; i++) {
      await tester.pump();
      if (procurado.evaluate().isNotEmpty) return;
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 25)),
      );
    }
    final visiveis = find
        .byType(Text)
        .evaluate()
        .map((e) => (e.widget as Text).data)
        .whereType<String>()
        .join(' | ');
    fail('não apareceu: $procurado\nna tela: $visiveis');
  }

  testWidgets('lista, compara, usa e apaga revisões gravadas pelo núcleo', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    // Duas gravações reais da mesma obra: a primeira colada, a segunda de arquivo.
    late HistoricoDaCifra antes;
    await tester.runAsync(() async {
      await salvarNaBiblioteca(
        baseDir: temp.path,
        id: 'santo',
        chordpro: _primeira,
        origem: OrigemDaCifra.colada,
      );
      final r = await salvarNaBiblioteca(
        baseDir: temp.path,
        id: 'santo',
        chordpro: _segunda,
        origem: OrigemDaCifra.arquivo,
      );
      expect(r.efeito, EfeitoDaGravacao.criada);
      expect(r.emUso, isTrue);
      antes = await listarRevisoesDaCifra(baseDir: temp.path, id: 'santo');
    });
    expect(antes.revisoes, hasLength(2));
    final velha = antes.revisoes.first.rev;
    final nova = antes.revisoes.last.rev;
    expect(antes.emUso, nova);

    await tester.pumpWidget(
      const KentronApp(
        locale: Locale('pt'),
        home: RevisoesDaCifraPage(obraId: 'santo', titulo: 'Santo'),
      ),
    );
    await esperarPor(tester, find.text('2 de 20 revisões guardadas'));

    // O que o núcleo devolve é o que a tela mostra: origem, data de verdade e "em uso".
    expect(find.text('Colada'), findsOneWidget);
    expect(find.text('Importada de arquivo'), findsOneWidget);
    expect(find.text('Em uso'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(ValueKey<String>('revisao-$nova')),
        matching: find.text('Em uso'),
      ),
      findsOneWidget,
    );
    expect(find.textContaining('sem data'), findsNothing);
    expect(find.textContaining('este aparelho'), findsNWidgets(2));

    // Comparar: a tela lê os dois textos pela ponte e mostra o que muda.
    await tester.tap(find.byKey(ValueKey<String>('acoes-$velha')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Comparar com a em uso'));
    await esperarPor(tester, find.text('O que muda'));
    await esperarPor(tester, find.textContaining('[D]Santo'));
    expect(find.text('− [D]Santo'), findsOneWidget, reason: 'sai a em uso');
    expect(find.text('+ [C]Santo'), findsOneWidget, reason: 'entra a velha');

    // Usar a velha a partir da comparação: o disco muda de verdade.
    await tester.tap(find.widgetWithText(FilledButton, 'Usar esta'));
    await esperarPor(
      tester,
      find.text(
        'A revisão escolhida passou a ser a em uso. A anterior continua no histórico.',
      ),
    );
    late HistoricoDaCifra depois;
    await tester.runAsync(() async {
      depois = await listarRevisoesDaCifra(baseDir: temp.path, id: 'santo');
    });
    expect(depois.emUso, velha);
    final cifraAgora = await tester.runAsync(
      () => carregarDaBiblioteca(baseDir: temp.path, id: 'santo'),
    );
    expect(cifraAgora, contains('[C]Santo'));
    expect(cifraAgora, isNot(contains('[D]Santo')));

    // O aviso anterior sai da frente (as barras entram uma de cada vez): o relógio
    // da barra só corre depois de ela entrar, então são dois passos.
    await tester.pump(const Duration(seconds: 6));
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();

    // Apagar a que não está em uso: confirma, e o núcleo a tira.
    await tester.tap(find.byKey(ValueKey<String>('acoes-$nova')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Apagar').last);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Apagar'));
    await esperarPor(tester, find.text('Revisão apagada.'));
    late HistoricoDaCifra fim;
    await tester.runAsync(() async {
      fim = await listarRevisoesDaCifra(baseDir: temp.path, id: 'santo');
    });
    expect(fim.revisoes.map((r) => r.rev), <String>[velha]);
    expect(find.text('1 de 20 revisões guardadas'), findsOneWidget);
  });
}
