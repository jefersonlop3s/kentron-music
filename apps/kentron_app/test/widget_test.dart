import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/main.dart';
import 'package:kentron_app/src/preview/preview_root.dart';
import 'package:kentron_app/src/stage/home_page.dart';
import 'package:kentron_app/src/stage/menu_principal.dart';
import 'package:material_ui/material_ui.dart';

/// A tela inicial deixou de ser uma **demonstração da ponte**: o dono pediu para
/// arrancar fora a cifra de exemplo (2026-12-01), e a navegação de topo foi para
/// um menu hambúrguer. Estes testes guardam as duas decisões.
void main() {
  Future<void> abrirMenu(WidgetTester tester) async {
    await tester.tap(find.byType(DrawerButton));
    await tester.pumpAndSettle();
  }

  testWidgets('a tela inicial tem o nome do app e o menu hambúrguer', (
    tester,
  ) async {
    await tester.pumpWidget(const KentronApp(locale: Locale('en')));

    expect(find.text('Kentron'), findsOneWidget);
    expect(find.byType(DrawerButton), findsOneWidget);
  });

  testWidgets('a saudação vem do core_l10n, não do widget', (tester) async {
    await tester.pumpWidget(const KentronApp(locale: Locale('en')));
    expect(find.text('Welcome to Kentron Music Hub'), findsOneWidget);

    await tester.pumpWidget(const KentronApp(locale: Locale('pt')));
    expect(find.text('Bem-vindo ao Kentron Music Hub'), findsOneWidget);

    await tester.pumpWidget(const KentronApp(locale: Locale('es')));
    expect(find.text('Bienvenido a Kentron Music Hub'), findsOneWidget);
  });

  testWidgets('variante regional cai no idioma base', (tester) async {
    await tester.pumpWidget(
      const KentronApp(locale: Locale('pt', 'PT')),
    );
    expect(find.text('Bem-vindo ao Kentron Music Hub'), findsOneWidget);
  });

  testWidgets('a tela inicial não mostra mais cifra de exemplo', (tester) async {
    await tester.pumpWidget(const KentronApp(locale: Locale('pt')));

    // O que a demonstração exibia: título/artista de fixture, acordes soltos e o
    // botão do leitor. Nada disso é conteúdo real — não deve aparecer.
    expect(find.text('Exemplo'), findsNothing);
    expect(find.text('Abrir cifra'), findsNothing);
    expect(find.textContaining('tom '), findsNothing);
    expect(find.byType(Chip), findsNothing);

    // O estado real é dito, com a ação que o enche.
    expect(find.text('Importar áudio'), findsOneWidget);
  });

  testWidgets('o menu hambúrguer traz os destinos de topo', (tester) async {
    await tester.pumpWidget(const KentronApp(locale: Locale('pt')));
    await abrirMenu(tester);

    Finder noMenu(String texto) => find.descendant(
      of: find.byType(MenuPrincipal),
      matching: find.text(texto),
    );
    expect(noMenu('Início'), findsOneWidget);
    expect(noMenu('Biblioteca'), findsOneWidget);
    expect(noMenu('Importar áudio'), findsOneWidget);
    expect(noMenu('Agenda'), findsOneWidget);
    expect(noMenu('Ajustes'), findsOneWidget);
    expect(noMenu('Prévia de telas'), findsOneWidget);
  });

  testWidgets('o menu abre a prévia de telas por cima', (tester) async {
    await tester.pumpWidget(const KentronApp(locale: Locale('pt')));
    await abrirMenu(tester);

    await tester.tap(
      find.descendant(
        of: find.byType(MenuPrincipal),
        matching: find.text('Prévia de telas'),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(PreviewRoot), findsOneWidget);
    // Por cima: a home continua na pilha (a prévia é ferramenta, não destino).
    expect(find.byType(HomePage, skipOffstage: false), findsOneWidget);
  });

  testWidgets('o item do destino atual só fecha o menu', (tester) async {
    await tester.pumpWidget(const KentronApp(locale: Locale('pt')));
    await abrirMenu(tester);

    await tester.tap(find.text('Início'));
    await tester.pumpAndSettle();

    expect(find.byType(MenuPrincipal), findsNothing);
    expect(find.text('Importar áudio'), findsOneWidget, reason: 'segue na home');
  });

  testWidgets('o menu é o mesmo em toda tela de topo', (tester) async {
    // A biblioteca é o outro destino que não toca FFI ao abrir o menu; aqui só
    // interessa o contrato do widget: cada tela declara onde está.
    await tester.pumpWidget(
      KentronApp(
        locale: const Locale('pt'),
        home: Scaffold(
          appBar: AppBar(title: const Text('Biblioteca')),
          drawer: const MenuPrincipal(telaAtual: TelaPrincipal.biblioteca),
          body: const SizedBox.shrink(),
        ),
      ),
    );

    await abrirMenu(tester);
    final selecionado = tester.widget<ListTile>(
      find.ancestor(
        of: find.text('Biblioteca'),
        matching: find.byType(ListTile),
      ),
    );
    expect(selecionado.selected, isTrue, reason: 'o menu marca onde está');
    expect(find.text('Início'), findsOneWidget);
  });
}
