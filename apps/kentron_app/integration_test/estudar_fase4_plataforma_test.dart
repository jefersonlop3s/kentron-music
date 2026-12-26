//! E-016, Fase 4 no aparelho, com o núcleo real e o disco do app: trazer uma
//! pasta de áudios, corrigir uma palavra sem ver código e desfazer, abrir o
//! modelo de planilha com o próprio leitor e projetar a estrofe inteira. Tudo
//! numa pasta própria, apagada no fim.
//!
//!   flutter test integration_test/estudar_fase4_plataforma_test.dart -d <device>
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kentron_app/main.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/rust/frb_generated.dart';
import 'package:kentron_app/src/stage/editor_de_cifra.dart';
import 'package:kentron_app/src/stage/export_xlsx.dart';
import 'package:kentron_app/src/stage/importar_pasta_page.dart';
import 'package:kentron_app/src/stage/modelo_de_planilha.dart';
import 'package:kentron_app/src/stage/projection_page.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

/// Letra inventada.
const _versos = <String>[
  'Eu deixei a janela aberta pra ouvir o trem passar',
  'Cada vagão leva um pedaço do que eu não soube falar',
  'Na calçada a chuva fina foi lavando a minha pressa',
  'Quem espera na estação já conhece essa conversa',
];

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(RustLib.init);

  late Directory raiz;
  late String biblioteca;

  setUp(() async {
    final docs = await getApplicationDocumentsDirectory();
    raiz = Directory(
      '${docs.path}/prova-fase4-${DateTime.now().microsecondsSinceEpoch}',
    )..createSync(recursive: true);
    biblioteca = (Directory('${raiz.path}/library')..createSync()).path;
    await garantirBiblioteca(baseDir: biblioteca);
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

  Future<void> tocar(WidgetTester tester, String chave) async {
    final alvo = find.byKey(Key(chave));
    await esperar(tester, alvo);
    await tester.ensureVisible(alvo);
    await tester.pumpAndSettle();
    await tester.tap(alvo);
    await tester.pumpAndSettle();
  }

  testWidgets('a pasta entra, e o repetido não entra duas vezes', (
    tester,
  ) async {
    final origem = Directory('${raiz.path}/Ensaios')..createSync();
    for (final (nome, conteudo) in <(String, String)>[
      ('Rio de Quinta', 'a'),
      ('Rua da Estação', 'b'),
      ('Rua da Estação (cópia)', 'b'),
    ]) {
      File('${origem.path}/$nome.mp3').writeAsStringSync(conteudo);
    }
    await abrir(
      tester,
      ImportarPastaPage(
        diretorioBase: biblioteca,
        escolherPasta: () async => origem.path,
      ),
    );
    await tocar(tester, 'importar-pasta-escolher');
    await esperar(tester, find.text('Ensaios'));
    expect(find.text('3 áudios'), findsOneWidget);
    await tocar(tester, 'importar-pasta-iniciar');
    await esperar(tester, find.byKey(const Key('importar-pasta-resumo')));

    expect(await listarBiblioteca(baseDir: biblioteca), hasLength(2));
    // Os arquivos ficam onde estavam, e nenhum caminho aparece.
    expect(origem.listSync(), hasLength(3));
    expect(find.textContaining(raiz.path), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('corrige uma palavra sem ver código, e o acorde fica nela', (
    tester,
  ) async {
    const antes = '{title: Rua}\n{key: G}\n\n[Verso]\n[G]Eu guardo a [Em]janela\n';
    await salvarNaBiblioteca(baseDir: biblioteca, id: 'rua', chordpro: antes);
    await abrir(
      tester,
      EditorDeCifraPage(id: 'rua', titulo: 'Rua', baseDir: biblioteca),
    );
    await tocar(tester, 'editor-editar-letra');
    await esperar(tester, find.byKey(const Key('editor-parte-0-letra')));
    await tester.enterText(
      find.byKey(const Key('editor-parte-0-letra')),
      'Eu guardei a janela',
    );
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    await tocar(tester, 'editor-desfazer');
    await tocar(tester, 'editor-refazer');
    await tocar(tester, 'editor-modo-toque');
    await tocar(tester, 'editor-salvar');

    final fim = DateTime.now().add(const Duration(seconds: 20));
    var gravada = '';
    while (!gravada.contains('guardei') && DateTime.now().isBefore(fim)) {
      await tester.pump(const Duration(milliseconds: 100));
      gravada = await carregarDaBiblioteca(baseDir: biblioteca, id: 'rua');
    }
    expect(gravada, contains('[G]Eu guardei a [Em]janela'));
    expect(tester.takeException(), isNull);
  });

  testWidgets('o modelo de planilha abre com o leitor do app', (tester) async {
    const colunas = <String>['Música', 'Artista', 'Tom'];
    final arquivo = File('${raiz.path}/modelo.xlsx')
      ..writeAsBytesSync(modeloDePlanilha(colunas));
    final lida = lerPlanilhaXlsx(arquivo.readAsBytesSync());
    expect(lida.cabecalhos, colunas);
  });

  testWidgets('a estrofe inteira cabe na tela deste aparelho', (tester) async {
    await abrir(
      tester,
      ProjectionPage(
        song: SongDetail(
          title: 'Rua da Estação',
          key: 'G',
          sections: <SongSection>[
            SongSection(
              name: 'Verso 1',
              lines: <SongLine>[
                for (final v in _versos)
                  SongLine(text: v, chords: const <ChordMark>[]),
              ],
            ),
          ],
          core: '',
        ),
      ),
    );
    final rodape = tester.getRect(find.byKey(const Key('projecao-depois')));
    for (final v in _versos) {
      expect(find.text(v).hitTestable(), findsOneWidget);
      expect(tester.getRect(find.text(v)).bottom, lessThan(rodape.top));
    }
    expect(tester.takeException(), isNull);
  });
}
