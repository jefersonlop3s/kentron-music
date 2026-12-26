import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/main.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/home_page.dart';
import 'package:kentron_app/src/stage/menu_principal.dart';
import 'package:material_ui/material_ui.dart';

/// A tela inicial deixou de ser uma **demonstração da ponte**: o dono pediu para
/// arrancar fora a cifra de exemplo (2026-12-01), e a navegação de topo foi para
/// um menu hambúrguer. Estes testes guardam as duas decisões.
void main() {
  /// O app aberto no Início, sem música nem evento.
  Future<void> abrirApp(WidgetTester tester, Locale idioma) async {
    await tester.pumpWidget(
      KentronApp(
        locale: idioma,
        home: HomePage(
          diretorioBase: '/sem/pasta',
          carregarBiblioteca: ({required String baseDir}) async =>
              const <SongSummary>[],
          carregarAgenda: ({required String baseDir}) async =>
              const <EventoAgenda>[],
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> abrirMenu(WidgetTester tester) async {
    await tester.tap(find.byType(DrawerButton));
    await tester.pumpAndSettle();
  }

  // O nome na barra é o da tela (E-016 F0.11); a marca mora no menu.
  testWidgets('a tela inicial diz o próprio nome, e o menu traz a marca', (
    tester,
  ) async {
    await abrirApp(tester, const Locale('en'));

    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Kentron'), findsNothing);

    await abrirMenu(tester);
    expect(find.text('Kentron'), findsOneWidget);
  });

  testWidgets('a saudação vem do core_l10n, não do widget', (tester) async {
    await abrirApp(tester, const Locale('en'));
    expect(find.text('Welcome to Kentron Music Hub'), findsOneWidget);

    await abrirApp(tester, const Locale('pt'));
    expect(find.text('Bem-vindo ao Kentron Music Hub'), findsOneWidget);

    await abrirApp(tester, const Locale('es'));
    expect(find.text('Bienvenido a Kentron Music Hub'), findsOneWidget);
  });

  testWidgets('variante regional cai no idioma base', (tester) async {
    await abrirApp(tester, const Locale('pt', 'PT'));
    expect(find.text('Bem-vindo ao Kentron Music Hub'), findsOneWidget);
  });

  testWidgets('a tela inicial não mostra mais cifra de exemplo', (tester) async {
    await abrirApp(tester, const Locale('pt'));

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
    await abrirApp(tester, const Locale('pt'));
    await abrirMenu(tester);

    Finder noMenu(String texto) => find.descendant(
      of: find.byType(MenuPrincipal),
      matching: find.text(texto),
    );
    expect(noMenu('Início'), findsOneWidget);
    expect(noMenu('Biblioteca'), findsOneWidget);
    expect(noMenu('Agenda'), findsOneWidget);
    expect(noMenu('Ajustes'), findsOneWidget);
    // Secundários: moram em **Ajustes** (decisão do dono, 2026-12-11).
    expect(noMenu('Importar áudio'), findsNothing);
    expect(noMenu('Backup'), findsNothing);
    // Ferramenta de desenvolvimento não entra no produto (0.1.0): o menu de
    // topo leva só às telas que funcionam com dado real.
    expect(noMenu('Prévia de telas'), findsNothing);
  });

  testWidgets('o item do destino atual só fecha o menu', (tester) async {
    await abrirApp(tester, const Locale('pt'));
    await abrirMenu(tester);

    await tester.tap(
      find.descendant(
        of: find.byType(MenuPrincipal),
        matching: find.text('Início'),
      ),
    );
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
