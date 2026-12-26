import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/main.dart';
import 'package:kentron_app/src/design/kentron_widgets.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/rust/revisoes.dart';
import 'package:kentron_app/src/stage/editor_de_cifra.dart';
import 'package:kentron_app/src/stage/library_page.dart';
import 'package:kentron_app/src/stage/origens_da_musica.dart';
import 'package:kentron_app/src/stage/song_reader_page.dart';
import 'package:material_ui/material_ui.dart';

/// A **Biblioteca** é o núcleo do produto: lista as obras e abre a cifra delas.
///
/// O teste é **hermético**: injeta a lista (o disco não é tocado e a ponte não
/// é chamada) — a persistência real é provada no `bridge_test`, que grava e lê
/// com o `cdylib` de verdade. Aqui se prova a tela: o que ela mostra e para onde
/// leva.
SongSummary _obra(
  String id,
  String titulo, {
  String? artista,
  bool audio = false,
  String? cifraEstado,
}) => SongSummary(
  id: id,
  title: titulo,
  titulo: titulo,
  artist: artista,
  core: 'kentron_ffi',
  sections: 0,
  chords: const <String>[],
  temGravacao: audio,
  cifraEstado: cifraEstado,
);

void main() {
  late Directory temp;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('kentron-biblioteca');
    definirBibliotecaDirParaTeste(temp.path);
  });

  tearDown(() async {
    definirBibliotecaDirParaTeste(null);
    if (temp.existsSync()) await temp.delete(recursive: true);
  });

  Future<void> montar(WidgetTester tester, List<SongSummary> obras) async {
    await tester.pumpWidget(
      KentronApp(
        locale: const Locale('pt'),
        home: LibraryPage(listar: ({required String baseDir}) async => obras),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('lista as obras salvas na biblioteca', (tester) async {
    await montar(tester, [
      _obra('alfa', 'Alfa', artista: 'Banda'),
      _obra('beta', 'Beta'),
    ]);

    expect(find.text('Alfa'), findsWidgets);
    expect(find.text('Beta'), findsWidgets);
    expect(find.text('Banda'), findsWidgets);
  });

  testWidgets('no celular a obra em revisão fica marcada no cartão', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await montar(tester, [
      _obra('alfa', 'Alfa', cifraEstado: 'em_revisao'),
      _obra('beta', 'Beta'),
    ]);
    expect(find.textContaining('Cifra em revisão'), findsOneWidget);
  });

  testWidgets('a biblioteca vazia não quebra', (tester) async {
    await montar(tester, const <SongSummary>[]);

    expect(tester.takeException(), isNull);
    // As mesmas origens do “Adicionar”, com o áudio na frente.
    for (final origem in OrigemDaMusica.values) {
      expect(
        find.byKey(Key('origem-${origem.name}'), skipOffstage: false),
        findsOneWidget,
        reason: origem.name,
      );
    }
    expect(find.textContaining('ChordPro'), findsOneWidget);
  });

  testWidgets('tocar a obra abre o leitor de cifra', (tester) async {
    await montar(tester, [_obra('alfa', 'Alfa')]);

    await tester.tap(find.text('Alfa').first);
    await tester.pumpAndSettle();

    expect(find.byType(SongReaderPage), findsOneWidget);
  });

  testWidgets('▶ aceso quer dizer que a música tem gravação', (tester) async {
    await montar(tester, [
      _obra('com-audio', 'Com Áudio', audio: true),
      _obra('sem-audio', 'Sem Áudio'),
    ]);

    bool aceso(String id) =>
        tester
            .widget<IconButton>(find.byKey(Key('biblioteca-ouvir-$id')))
            .onPressed !=
        null;
    expect(aceso('com-audio'), isTrue);
    expect(aceso('sem-audio'), isFalse);
  });

  testWidgets('no celular a biblioteca vira cartões, não tabela', (tester) async {
    // Medido no aparelho (2026-12-06): a tabela de 10 colunas truncava título e
    // cabeçalho. Abaixo de 720 dp, cada obra vira um cartão.
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await montar(tester, [
      _obra('alfa', 'Alfa', artista: 'Banda'),
      _obra('beta', 'Beta'),
    ]);

    expect(find.byType(Table), findsNothing);
    expect(find.byType(ListTile), findsNWidgets(2));
    expect(find.text('Alfa'), findsOneWidget);
    expect(find.textContaining('Banda'), findsOneWidget);
    expect(find.text('Biblioteca'), findsOneWidget);
    expect(find.text('Buscar nas 2 músicas'), findsOneWidget);
    // Sem cifra está escrito na linha.
    expect(find.textContaining('sem cifra'), findsNWidgets(2));

    await tester.tap(find.text('Alfa'));
    await tester.pumpAndSettle();
    expect(find.byType(SongReaderPage), findsOneWidget);
  });

  testWidgets('a tabela larga também tem o cabeçalho e a contagem', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await montar(tester, [
      _obra('alfa', 'Alfa'),
      _obra('beta', 'Beta'),
      _obra('gama', 'Gama'),
    ]);
    expect(find.text('Buscar nas 3 músicas'), findsOneWidget);
  });

  testWidgets('em tela larga a navegação vira barra inferior', (tester) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await montar(tester, const <SongSummary>[]);

    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.text('Início'), findsOneWidget);
    expect(find.text('Agenda'), findsOneWidget);
  });

  testWidgets('em tela estreita não há barra inferior', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await montar(tester, const <SongSummary>[]);

    expect(find.byType(NavigationBar), findsNothing);
  });

  testWidgets('o "+" abre o importador do export .xlsx', (tester) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      KentronApp(
        locale: const Locale('pt'),
        home: LibraryPage(
          listar: ({required String baseDir}) async => const <SongSummary>[],
          abrirImportarExport: () => Scaffold(
            appBar: AppBar(),
            body: const Text('importar export fake'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(KentronAppBar),
        matching: find.byIcon(Icons.add),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Uma planilha').last);
    await tester.pumpAndSettle();
    expect(find.text('importar export fake'), findsOneWidget);
  });

  testWidgets('a busca acha a música sem acento e pelo artista', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(393, 851);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await montar(tester, <SongSummary>[
      for (var i = 0; i < 60; i++)
        _obra('o$i', 'Obra $i', artista: i == 47 ? 'Érica Luz' : 'Banda'),
      _obra('coracao', 'Coração Aberto', artista: 'Zeca'),
    ]);
    final campo = find.byKey(const Key('biblioteca-busca'));

    await tester.enterText(campo, 'coracao');
    await tester.pumpAndSettle();
    expect(find.text('Coração Aberto'), findsOneWidget);
    expect(find.text('1 de 61'), findsOneWidget);
    expect(find.text('Obra 0'), findsNothing);

    await tester.enterText(campo, 'erica');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Obra 47'));
    await tester.pumpAndSettle();
    final leitor = tester.widget<SongReaderPage>(find.byType(SongReaderPage));
    expect(leitor.biblioteca![leitor.indiceNaBiblioteca].id, 'o47');
    expect(
      leitor.biblioteca,
      hasLength(61),
      reason: 'a busca acha; virar de música segue pela biblioteca',
    );
  });

  testWidgets('busca sem resultado diz o que procurou e o campo fica', (
    tester,
  ) async {
    await montar(tester, [_obra('alfa', 'Alfa')]);
    await tester.enterText(find.byKey(const Key('biblioteca-busca')), 'zzz');
    await tester.pumpAndSettle();
    expect(find.textContaining('“zzz”'), findsOneWidget);
    await tester.tap(find.byKey(const Key('busca-limpar')));
    await tester.pumpAndSettle();
    expect(find.text('Alfa'), findsWidgets);
  });

  testWidgets('“Com áudio” mostra só as que têm gravação, e diz quantas são', (
    tester,
  ) async {
    await montar(tester, [
      _obra('a', 'Alfa', audio: true),
      _obra('b', 'Beta'),
    ]);
    await tester.tap(find.text('Com áudio · 1'));
    await tester.pumpAndSettle();
    expect(find.text('Alfa'), findsWidgets);
    expect(find.text('Beta'), findsNothing);
  });

  testWidgets('nova versão copia a harmonia e registra idioma, adaptador e obra original', (
    tester,
  ) async {
    const obra = SongSummary(
      id: 'santo',
      title: 'Santo',
      titulo: 'Santo',
      key: 'C',
      sections: 1,
      chords: <String>['C'],
      temGravacao: false,
      core: 'falso',
    );
    const fonte =
        '{title: Santo}\n{language: pt-BR}\n\n[Verse]\n[C]Santo, santo\n';
    String? idEditor;
    String? tituloEditor;
    String? textoEditor;
    String? salvoId;
    String? salvoTexto;
    ResultadoDaCifra resultado(String id, String titulo) => ResultadoDaCifra(
      resumo: SongSummary(
        id: id,
        title: titulo,
        titulo: titulo,
        sections: 1,
        chords: const <String>['C'],
        temGravacao: false,
        core: 'falso',
      ),
      efeito: EfeitoDaGravacao.criada,
      emUso: true,
      tinhaCifra: false,
    );

    await tester.pumpWidget(
      KentronApp(
        locale: const Locale('pt'),
        home: LibraryPage(
          listar: ({required String baseDir}) async => const <SongSummary>[obra],
          carregarCifra: ({required String baseDir, required String id}) async =>
              fonte,
          abrirEditor:
              (
                BuildContext context, {
                required String id,
                required String titulo,
                String? textoInicial,
                Future<ResultadoDaCifra> Function(String chordpro)? salvar,
              }) async {
                idEditor = id;
                tituloEditor = titulo;
                textoEditor = textoInicial;
                await salvar!(textoInicial!);
                return CifraEditada(
                  resultado: resultado(id, titulo),
                  texto: textoInicial,
                );
              },
          salvarCifra:
              ({
                required String baseDir,
                required String id,
                required String chordpro,
                OrigemDaCifra? origem,
              }) async {
                salvoId = id;
                salvoTexto = chordpro;
                return resultado(id, 'Holy');
              },
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Ações'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Nova versão (outra língua)'));
    await tester.pumpAndSettle();
    expect(find.text('Nova versão a partir da obra'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('derivada-titulo')), 'Holy');
    await tester.tap(find.byKey(const Key('derivada-criar')));
    await tester.pumpAndSettle();
    expect(find.text('Informe o idioma oficial da letra.'), findsOneWidget);
    expect(idEditor, isNull, reason: 'sem idioma não cria');

    await tester.enterText(find.byKey(const Key('derivada-idioma')), 'en');
    await tester.enterText(
      find.byKey(const Key('derivada-adaptador')),
      'Fulano',
    );
    await tester.tap(find.byKey(const Key('derivada-criar')));
    await tester.pumpAndSettle();

    expect(idEditor, 'holy');
    expect(tituloEditor, 'Holy');
    expect(textoEditor, contains('{title: Holy}'));
    expect(textoEditor, contains('{language: en}'));
    expect(textoEditor, contains('{obra_original: santo}'));
    expect(textoEditor, contains('{adaptador: Fulano}'));
    expect(textoEditor, contains('[C]Santo, santo'));
    expect(salvoId, 'holy');
    expect(salvoTexto, textoEditor);
    expect(find.text('Nova versão salva'), findsOneWidget);
  });
}
