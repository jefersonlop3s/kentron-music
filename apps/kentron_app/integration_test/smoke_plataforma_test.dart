//! Fumaça **por plataforma**: o app abre, a navegação responde (barra em tela
//! larga, menu na estreita) e os secundários estão em Ajustes.
//!
//! Roda em macOS, Android e iOS sem escrever arquivo — é a prova de que o
//! comportamento não depende da plataforma:
//!
//!   flutter test integration_test/smoke_plataforma_test.dart -d <device>
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kentron_app/main.dart'
    show KentronApp, telaInicialComRestauracao;
import 'package:kentron_app/src/rust/frb_generated.dart';
import 'package:kentron_app/src/stage/ajustes_page.dart';
import 'package:kentron_app/src/stage/biblioteca_dir.dart';
import 'package:kentron_app/src/stage/ensaio_page.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await RustLib.init();
    await inicializarBibliotecaDir();
  });

  testWidgets('abre, navega e encontra os secundários em Ajustes', (
    tester,
  ) async {
    final inicial = await telaInicialComRestauracao();
    await tester.pumpWidget(
      KentronApp(locale: const Locale('pt'), home: inicial),
    );
    await tester.pumpAndSettle();

    final larga = find.byType(NavigationBar).evaluate().isNotEmpty;
    debugPrint('SMOKE navegação: ${larga ? 'barra' : 'menu'}');

    Future<void> irParaAjustes() async {
      if (larga) {
        await tester.tap(find.text('Ajustes').last);
      } else {
        await tester.tap(find.byIcon(Icons.menu).first);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Ajustes').last);
      }
      await tester.pumpAndSettle();
    }

    await irParaAjustes();
    expect(find.byType(AjustesPage), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Músicas e dados'), 300);
    // ListView é preguiçosa: no aparelho físico os dois tiles abaixo da seção
    // ainda não estavam montados quando só o título apareceu.
    await tester.scrollUntilVisible(find.text('Importar áudio'), 300);
    expect(find.text('Importar áudio'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Backup'), 300);
    expect(find.text('Backup'), findsOneWidget);

    // O ensaio é alcançado pela Agenda (ação de topo) — a sessão pode ser
    // avulsa ou partir de um evento.
    if (larga) {
      await tester.tap(find.text('Agenda').last);
    } else {
      await tester.tap(find.byIcon(Icons.menu).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Agenda').last);
    }
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('agenda-mais')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('agenda-ensaio')));
    await tester.pumpAndSettle();
    expect(find.byType(EnsaioPage), findsOneWidget);
    expect(find.textContaining('ensaio'), findsWidgets);
  });
}
