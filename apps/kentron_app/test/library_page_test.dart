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

import 'suporte/palco_de_teste.dart';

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

SongSummary _naLista(
  String id,
  String titulo,
  String artista,
  String tom,
  double bpm, {
  bool cifra = true,
}) => SongSummary(
  id: id,
  title: titulo,
  titulo: titulo,
  artist: artista,
  key: tom,
  bpm: bpm,
  core: 'kentron_ffi',
  sections: cifra ? 1 : 0,
  chords: const <String>[],
  temGravacao: true,
);

void main() {
  late Directory temp;

  setUpAll(carregarFontesDoPalco);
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
    expect(find.textContaining('Banda'), findsWidgets);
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
    // cabeçalho. Cada obra são duas linhas.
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

  /// A tela grande, com a cifra de cada música dita pelo teste.
  Future<void> montarLargo(
    WidgetTester tester, {
    Size tamanho = const Size(1200, 800),
    List<SongSummary> Function()? obras,
    Future<String> Function(String id)? cifra,
    double letra = 1,
  }) async {
    tester.view.physicalSize = tamanho;
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = letra;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(
      KentronApp(
        locale: const Locale('pt'),
        home: LibraryPage(
          raiz: temp.path,
          listar: ({required String baseDir}) async =>
              obras?.call() ??
              <SongSummary>[
                _naLista('serra', 'Serra', 'Ana Lume', 'A', 94),
                _naLista('rio', 'Rio de Quinta', 'Banda Quintal', 'C', 76),
                _naLista('ceu', 'Céu', 'Zé Maré', 'G', 120, cifra: false),
              ],
          carregarCifra: ({required baseDir, required id}) =>
              cifra?.call(id) ?? Future<String>.value('letra de $id'),
          lerCifra: (texto) async => SongDetail(
            title: '',
            key: 'C',
            core: 'falso',
            sections: <SongSection>[
              SongSection(
                lines: <SongLine>[
                  SongLine(text: texto, chords: const <ChordMark>[]),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder k(String chave) => find.byKey(Key(chave));
  Finder letra(String id) => find.textContaining('letra de $id');
  String aoLado(WidgetTester tester) =>
      tester.widget<Text>(k('biblioteca-lado-nome')).data!;

  testWidgets('a partir de 1000 px, a lista e a música ficam lado a lado', (
    tester,
  ) async {
    await montarLargo(tester, tamanho: const Size(1000, 700));
    expect(find.text('Buscar nas 3 músicas'), findsOneWidget);
    // Abre com a primeira da lista.
    expect(aoLado(tester), 'Serra');
    expect(letra('serra'), findsOneWidget);

    await tester.tap(k('biblioteca-musica-rio'));
    await tester.pumpAndSettle();
    expect(find.byType(SongReaderPage), findsNothing);
    expect(aoLado(tester), 'Rio de Quinta');
    expect(find.text('Banda Quintal · C · 76 BPM'), findsOneWidget);
    expect(letra('rio'), findsOneWidget);
    expect(letra('serra'), findsNothing);
    expect(
      tester.widget<ListTile>(k('biblioteca-musica-rio')).selected,
      isTrue,
    );
    expect(
      tester.widget<ListTile>(k('biblioteca-musica-serra')).selected,
      isFalse,
    );
    expect(
      tester.getTopRight(k('biblioteca-musica-rio')).dx,
      lessThan(tester.getTopLeft(k('biblioteca-lado')).dx),
    );
    // Um botão cheio só, e o menu da música num lugar só.
    expect(find.byType(FilledButton), findsOneWidget);
    expect(find.byTooltip('Ações'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('abaixo de 1000 px o toque abre a música', (tester) async {
    await montarLargo(tester, tamanho: const Size(999, 700));
    expect(k('biblioteca-lado'), findsNothing);
    expect(find.byTooltip('Ações'), findsNWidgets(3));
    await tester.tap(k('biblioteca-musica-rio'));
    await tester.pumpAndSettle();
    expect(find.byType(SongReaderPage), findsOneWidget);
  });

  testWidgets('os nomes das colunas ordenam', (tester) async {
    await montarLargo(tester);
    List<String> ordem() => <String>[
      for (final linha in tester.widgetList<ListTile>(find.byType(ListTile)))
        (linha.title! as Text).data!,
    ];
    expect(ordem(), <String>['Serra', 'Rio de Quinta', 'Céu']);
    for (final (coluna, esperada) in <(String, List<String>)>[
      ('musica', <String>['Céu', 'Rio de Quinta', 'Serra']),
      ('andamento', <String>['Rio de Quinta', 'Serra', 'Céu']),
      ('tom', <String>['Serra', 'Rio de Quinta', 'Céu']),
      ('artista', <String>['Serra', 'Rio de Quinta', 'Céu']),
    ]) {
      await tester.tap(k('biblioteca-coluna-$coluna'));
      await tester.pumpAndSettle();
      expect(ordem(), esperada, reason: coluna);
      expect(
        find.descendant(
          of: k('biblioteca-coluna-$coluna'),
          matching: find.byIcon(Icons.arrow_drop_down),
        ),
        findsOneWidget,
      );
      expect(find.byIcon(Icons.arrow_drop_down), findsOneWidget);
    }
    // Só entra a coluna que tem o que mostrar.
    for (final vazia in <String>['—', 'Álbum/Gravação', 'Ano', 'Faixa']) {
      expect(find.text(vazia), findsNothing);
    }
  });

  testWidgets('a escolhida que some da busca dá lugar à primeira', (
    tester,
  ) async {
    await montarLargo(tester);
    await tester.tap(k('biblioteca-musica-rio'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'serra');
    await tester.pumpAndSettle();
    expect(aoLado(tester), 'Serra');
    await tester.enterText(find.byType(TextField), 'nada disso');
    await tester.pumpAndSettle();
    expect(k('biblioteca-lado'), findsNothing);
  });

  testWidgets('sem cifra, o painel diz isso e oferece o que dá para fazer', (
    tester,
  ) async {
    await montarLargo(tester);
    await tester.tap(k('biblioteca-musica-ceu'));
    await tester.pumpAndSettle();
    expect(find.text('Esta música ainda não tem cifra.'), findsOneWidget);
    expect(k('biblioteca-lado-palco'), findsNothing);
    expect(k('biblioteca-lado-gerar'), findsOneWidget);
    expect(
      tester.widget<ButtonStyleButton>(k('biblioteca-lado-estudar')),
      isA<FilledButton>(),
    );
  });

  testWidgets('cifra ilegível diz isso, e a lista continua', (tester) async {
    await montarLargo(
      tester,
      cifra: (id) async =>
          id == 'serra' ? throw StateError('arquivo cortado') : 'letra de $id',
    );
    expect(find.text('Não foi possível carregar a cifra'), findsOneWidget);
    await tester.tap(k('biblioteca-musica-rio'));
    await tester.pumpAndSettle();
    expect(letra('rio'), findsOneWidget);
    expect(find.text('Não foi possível carregar a cifra'), findsNothing);
  });

  testWidgets('reler a biblioteca mostra a cifra que mudou', (tester) async {
    var texto = 'letra de antes';
    await montarLargo(tester, cifra: (_) async => texto);
    expect(letra('antes'), findsOneWidget);
    texto = 'letra de depois';
    await tester.drag(k('biblioteca-musica-serra'), const Offset(0, 400));
    await tester.pumpAndSettle();
    expect(letra('depois'), findsOneWidget);
    expect(letra('antes'), findsNothing);
  });

  testWidgets('cabe com a letra do aparelho em 200%', (tester) async {
    for (final largura in <double>[720, 1000]) {
      await montarLargo(tester, tamanho: Size(largura, 700), letra: 2);
      expect(tester.takeException(), isNull, reason: '$largura');
    }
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
    expect(find.text('Nova versão desta música'), findsOneWidget);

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
