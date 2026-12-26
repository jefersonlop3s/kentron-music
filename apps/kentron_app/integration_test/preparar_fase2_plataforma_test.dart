//! E-016, Fase 2 no aparelho, com o núcleo real e o disco do app: colar a cifra
//! como o site mostra, achar a música sem acento, responder à pergunta do título
//! repetido e montar o evento com ela. Tudo numa pasta própria, apagada no fim.
//!
//!   flutter test integration_test/preparar_fase2_plataforma_test.dart -d <device>
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kentron_app/main.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/rust/frb_generated.dart';
import 'package:kentron_app/src/rust/revisoes.dart';
import 'package:kentron_app/src/stage/agenda_editor_page.dart';
import 'package:kentron_app/src/stage/ajustes_page.dart';
import 'package:kentron_app/src/stage/library_page.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

/// Letra inventada, com o acorde em cima.
const _copiada = '''
Rua da Estação
Banda Inventada
Tom: G

[Verso 1]
G                D/F#
Eu deixei a janela aberta pra ouvir
Em7              C9
Cada vagão leva um pedaço do que fui
''';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(RustLib.init);

  late String pasta;

  setUp(() async {
    final docs = await getApplicationDocumentsDirectory();
    final raiz = Directory(
      '${docs.path}/prova-fase2-${DateTime.now().microsecondsSinceEpoch}',
    )..createSync(recursive: true);
    pasta = raiz.path;
    addTearDown(() => raiz.deleteSync(recursive: true));
  });

  Future<void> abrir(WidgetTester tester, Widget tela) async {
    await tester.pumpWidget(
      KentronApp(key: UniqueKey(), locale: const Locale('pt'), home: tela),
    );
    await tester.pumpAndSettle();
  }

  /// O núcleo responde fora do relógio do teste: espera o que se quer ver.
  Future<void> esperar(WidgetTester tester, Finder alvo) async {
    final fim = DateTime.now().add(const Duration(seconds: 20));
    while (alvo.evaluate().isEmpty) {
      if (DateTime.now().isAfter(fim)) {
        final naTela = find
            .byType(Text)
            .evaluate()
            .map((e) => (e.widget as Text).data);
        fail('não apareceu: $alvo\nna tela: ${naTela.join(' | ')}');
      }
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pumpAndSettle();
  }

  Future<void> tocar(WidgetTester tester, Finder alvo) async {
    await esperar(tester, alvo);
    await tester.ensureVisible(alvo.first);
    await tester.pumpAndSettle();
    await tester.tap(alvo.first);
    await tester.pumpAndSettle();
  }

  Future<void> encherABiblioteca() async {
    for (var i = 0; i < 40; i++) {
      await salvarNaBiblioteca(
        baseDir: pasta,
        id: 'musica-$i',
        chordpro: '{title: Música $i}\n{key: C}\n[C]la\n',
      );
    }
    await salvarNaBiblioteca(
      baseDir: pasta,
      id: 'estacao',
      chordpro: '{title: Última Estação}\n{key: G}\n[G]la\n',
    );
  }

  Widget biblioteca() => LibraryPage(
    listar: ({required String baseDir}) => listarBiblioteca(baseDir: pasta),
    carregarAgenda: ({required String baseDir}) => listarAgenda(baseDir: pasta),
    salvarCifra:
        ({
          required String baseDir,
          required String id,
          required String chordpro,
          OrigemDaCifra? origem,
        }) => salvarNaBiblioteca(
          baseDir: pasta,
          id: id,
          chordpro: chordpro,
          origem: origem,
        ),
  );

  Future<void> colar(WidgetTester tester) async {
    await Clipboard.setData(const ClipboardData(text: _copiada));
    await tocar(tester, find.byIcon(Icons.add));
    await tocar(tester, find.byKey(const Key('origem-copiada')));
    await esperar(tester, find.byKey(const Key('colar-texto')));
    // O sistema pode pedir licença para ler a área de transferência; o texto
    // entra pelo campo, como quem cola com o teclado.
    await tester.enterText(find.byKey(const Key('colar-texto')), _copiada);
    // Fecha o teclado, como quem vai conferir o resto da tela.
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    await esperar(tester, find.byKey(const Key('colar-reconheci')));
  }

  testWidgets('a cifra do site entra inteira, e o título repetido pergunta', (
    tester,
  ) async {
    await abrir(tester, biblioteca());
    await colar(tester);
    expect(find.text('Reconheci 4 acordes, tom G'), findsOneWidget);
    await tocar(tester, find.byKey(const Key('colar-salvar')));
    await esperar(tester, find.text('Rua da Estação'));

    final gravada = await carregarDaBiblioteca(
      baseDir: pasta,
      id: 'rua-da-estacao',
    );
    expect(gravada, contains('[G]Eu deixei a janel[D/F#]a aberta pra ouvir'));

    // De novo: pergunta, e “É outra música” não toca na primeira.
    await colar(tester);
    expect(find.text('Diga se é a mesma música ou outra.'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Você já tem “Rua da Estação”'),
      120,
      scrollable: find
          .descendant(
            of: find.byType(ListView).last,
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tocar(tester, find.byKey(const Key('colar-outra')));
    await tocar(tester, find.byKey(const Key('colar-salvar')));
    await esperar(tester, find.byKey(const Key('biblioteca-busca')));
    expect(
      (await listarBiblioteca(baseDir: pasta)).map((m) => m.id),
      unorderedEquals(<String>['rua-da-estacao', 'rua-da-estacao-2']),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('a busca da Biblioteca acha sem acento', (tester) async {
    await encherABiblioteca();
    await abrir(tester, biblioteca());
    await esperar(tester, find.byKey(const Key('biblioteca-busca')));
    await tester.enterText(
      find.byKey(const Key('biblioteca-busca')),
      'estacao',
    );
    await tester.pumpAndSettle();
    expect(find.text('Última Estação').hitTestable(), findsOneWidget);
    expect(find.text('Música 1'), findsNothing);

    expect(tester.takeException(), isNull);
  });

  testWidgets('o evento nasce com a música achada pela busca', (tester) async {
    await encherABiblioteca();
    await abrir(tester, AgendaEditorPage(diretorioBase: pasta));
    await tester.enterText(
      find.widgetWithText(TextField, 'Nome do evento'),
      'Culto da noite',
    );
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    await tocar(tester, find.byKey(const Key('agenda-domingo-0')));
    await tocar(tester, find.byKey(const Key('agenda-adicionar-musicas')));
    await tester.enterText(find.byType(TextField).last, 'estacao');
    await tester.pumpAndSettle();
    await tocar(tester, find.byKey(const Key('marcar-estacao')));
    await tocar(tester, find.byKey(const Key('escolher-adicionar')));
    await tocar(tester, find.byKey(const Key('agenda-salvar')));
    final fim = DateTime.now().add(const Duration(seconds: 20));
    var eventos = await listarAgenda(baseDir: pasta);
    while (eventos.isEmpty && DateTime.now().isBefore(fim)) {
      await tester.pump(const Duration(milliseconds: 100));
      eventos = await listarAgenda(baseDir: pasta);
    }
    expect(eventos.single.execucoes.single.songId, 'estacao');
    expect(eventos.single.data, isNotNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Ajustes abre no aparelho com as seções novas', (tester) async {
    await abrir(tester, const AjustesPage());
    await esperar(tester, find.text('Músicas e dados'));
    expect(tester.takeException(), isNull);
  });
}
