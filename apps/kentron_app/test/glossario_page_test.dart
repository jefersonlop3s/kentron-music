import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/stage/ajustes_page.dart';
import 'package:kentron_app/main.dart';
import 'package:kentron_app/src/stage/glossario_page.dart';
import 'package:material_ui/material_ui.dart';

import 'apoio_de_erro.dart';

const String _markdown = '''# Glossário

## 1. Harmonia

* **Voicing:** Como as notas de um acorde são distribuídas.
* **Divisi:** Um naipe se divide em *grupos*.

## 2. Cordas

* **Pizzicato:** Cordas beliscadas com os dedos.
''';

Widget _app(GlossarioPage pagina) =>
    KentronApp(locale: const Locale('pt'), home: pagina);

void main() {
  testWidgets('mostra termos, busca sem acento e conta os resultados', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(GlossarioPage(carregar: () async => _markdown)),
    );
    await tester.pumpAndSettle();
    expect(find.text('Glossário musical'), findsWidgets);
    expect(find.text('3 termos'), findsOneWidget);
    expect(find.text('Voicing'), findsOneWidget);
    expect(find.text('Pizzicato'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('glossario-busca')), 'divisi');
    await tester.pumpAndSettle();
    expect(find.text('1 termo'), findsOneWidget);
    expect(find.text('Divisi'), findsOneWidget);
    expect(find.text('Voicing'), findsNothing);

    await tester.enterText(find.byKey(const Key('glossario-busca')), 'zzz');
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('glossario-vazio')), findsOneWidget);
    expect(find.text('Nenhum termo'), findsOneWidget);
  });

  testWidgets('as categorias filtram no topo e não se repetem nos termos', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(GlossarioPage(carregar: () async => _markdown)),
    );
    await tester.pumpAndSettle();
    expect(find.text('Harmonia'), findsNothing);
    final categoria = find.byKey(const Key('glossario-categoria-2'));
    expect(tester.getSize(categoria).height, greaterThanOrEqualTo(48));
    await tester.tap(categoria);
    await tester.pumpAndSettle();
    expect(find.text('Pizzicato'), findsOneWidget);
    expect(find.text('Divisi'), findsNothing);

    // Busca sem resposta na categoria: um toque procura em todas.
    await tester.enterText(find.byKey(const Key('glossario-busca')), 'divisi');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('glossario-em-todos')));
    await tester.pumpAndSettle();
    expect(find.text('Divisi'), findsOneWidget);
  });

  testWidgets('o que tem asterisco no documento sai em itálico', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(GlossarioPage(carregar: () async => _markdown)),
    );
    await tester.pumpAndSettle();
    final texto = find.text('Um naipe se divide em grupos.');
    expect(texto, findsOneWidget);
    final italicos = <String>[];
    tester.widget<Text>(texto).textSpan!.visitChildren((trecho) {
      if (trecho is TextSpan && trecho.style?.fontStyle == FontStyle.italic) {
        italicos.add(trecho.text!);
      }
      return true;
    });
    expect(italicos, <String>['grupos']);
  });

  testWidgets('abre já filtrado pelo termo do contexto', (tester) async {
    await tester.pumpWidget(
      _app(
        GlossarioPage(termoInicial: 'Voicing', carregar: () async => _markdown),
      ),
    );
    await tester.pumpAndSettle();
    final campo = tester.widget<TextField>(
      find.byKey(const Key('glossario-busca')),
    );
    expect(campo.controller!.text, 'Voicing');
    expect(find.text('1 termo'), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('glossario-termo-Voicing')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('glossario-termo-Divisi')),
      findsNothing,
    );
  });

  testWidgets('falha ao carregar aparece na tela (fail-loud)', (tester) async {
    await tester.pumpWidget(
      _app(
        GlossarioPage(carregar: () async => throw StateError('asset ausente')),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('glossario-erro')), findsOneWidget);
    await esperarDetalheDoErro(tester, 'asset ausente');
  });

  testWidgets('Ajustes abre o glossário real e o busca o termo do contexto', (
    tester,
  ) async {
    final raiz = Directory.systemTemp.createTempSync('kentron-glossario-');
    addTearDown(() => raiz.deleteSync(recursive: true));
    await tester.pumpWidget(
      KentronApp(
        locale: const Locale('pt'),
        home: AjustesPage(raiz: raiz.path),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const Key('ajustes-glossario')),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    // `scrollUntilVisible` termina num `ensureVisible` sem redesenhar.
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('ajustes-glossario')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('glossario-busca')), findsOneWidget);
    expect(find.text('307 termos'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('glossario-busca')), 'zzzz');
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('glossario-vazio')), findsOneWidget);

    // O dicionário abre o glossário já no termo do contexto (Voicing).
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
      const KentronApp(
        locale: Locale('pt'),
        home: GlossarioPage(termoInicial: 'Voicing'),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey<String>('glossario-termo-Voicing')),
      findsOneWidget,
    );
  });
}
