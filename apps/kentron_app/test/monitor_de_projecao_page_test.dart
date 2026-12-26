import 'package:core_l10n/core_l10n.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/foh_telemetria.dart';
import 'package:kentron_app/src/stage/monitor_de_projecao_page.dart';
import 'package:kentron_app/src/stage/sessao_de_palco.dart';
import 'package:kentron_app/src/stage/sistemas_de_notacao.dart';
import 'package:kentron_app/src/stage/song_reader_page.dart';
import 'package:material_ui/material_ui.dart';

const _cifra = SongDetail(
  title: 'Santo',
  key: 'C',
  sections: <SongSection>[
    SongSection(
      name: 'Verse',
      lines: <SongLine>[
        SongLine(text: 'Santo, santo', chords: <ChordMark>[]),
        SongLine(text: 'Santo é o Senhor', chords: <ChordMark>[]),
      ],
    ),
    SongSection(
      name: 'Chorus',
      lines: <SongLine>[
        SongLine(text: 'Aleluia, aleluia', chords: <ChordMark>[]),
      ],
    ),
    SongSection(
      name: 'Solo',
      lines: <SongLine>[
        SongLine(
          text: '',
          chords: <ChordMark>[ChordMark(position: 0, chord: 'C')],
        ),
      ],
    ),
  ],
  core: 'falso 0.0.0',
);

Widget _app(Widget filho, {String idioma = 'en'}) => MaterialApp(
  theme: KentronTheme.dark(),
  locale: Locale(idioma),
  localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
    CoreL10n.delegate,
    ...GlobalMaterialLocalizations.delegates,
  ],
  supportedLocales: CoreL10n.supportedLocales,
  home: filho,
);

void main() {
  testWidgets('mostra as três saídas lendo a seção e o estado do palco', (
    tester,
  ) async {
    final sessao = SessaoDePalco(musicas: const <String>['santo'])
      ..mudarRede(ligada: true);
    addTearDown(sessao.dispose);
    await tester.pumpWidget(
      _app(MonitorDeProjecaoPage(song: _cifra, sessao: sessao)),
    );
    await tester.pumpAndSettle();

    expect(find.text('Projection monitor'), findsOneWidget);
    expect(find.byKey(const Key('monitor-secao')), findsOneWidget);
    expect(find.textContaining('Verse'), findsWidgets);
    expect(find.text('Santo, santo'), findsWidgets);
    expect(find.byKey(const Key('monitor-telao')), findsOneWidget);
    expect(find.byKey(const Key('monitor-lower-third')), findsOneWidget);
    expect(find.byKey(const Key('monitor-stage-return')), findsOneWidget);
    expect(find.textContaining('Synced'), findsWidgets);

    await tester.tap(find.byKey(const Key('monitor-secao-proxima')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Chorus'), findsWidgets);
    expect(find.text('Aleluia, aleluia'), findsWidgets);
    expect(find.text('Santo, santo'), findsNothing);

    // O retorno de palco traz a letra e, ao lado do nome, o estado.
    final retorno = find.byKey(const Key('monitor-stage-return'));
    Finder noRetorno(String texto) =>
        find.descendant(of: retorno, matching: find.text(texto));
    expect(noRetorno('Aleluia, aleluia'), findsOneWidget);
    expect(noRetorno('Synced'), findsOneWidget);
  });

  testWidgets('agora e depois, um embaixo do outro', (tester) async {
    await tester.pumpWidget(_app(const MonitorDeProjecaoPage(song: _cifra)));
    await tester.pumpAndSettle();
    final agora = find.byKey(const Key('monitor-telao'));
    final depois = find.byKey(const Key('monitor-depois'));
    Finder em(Finder onde, String texto) =>
        find.descendant(of: onde, matching: find.text(texto));

    expect(em(agora, 'On screen now'), findsOneWidget);
    expect(em(agora, 'Santo, santo'), findsOneWidget);
    expect(em(depois, 'Next'), findsOneWidget);
    expect(em(depois, 'Chorus'), findsOneWidget);
    expect(em(depois, 'Aleluia, aleluia'), findsOneWidget);
    expect(find.text('Next: Chorus'), findsOneWidget);
    expect(tester.getRect(depois).top, greaterThan(tester.getRect(agora).top));

    for (var i = 0; i < 2; i++) {
      await tester.tap(find.byKey(const Key('monitor-secao-proxima')));
      await tester.pumpAndSettle();
    }
    expect(em(depois, 'This is the last section'), findsOneWidget);
    expect(em(depois, 'This section has no lyrics.'), findsNothing);
    expect(
      tester
          .widget<FilledButton>(find.byKey(const Key('monitor-secao-proxima')))
          .onPressed,
      isNull,
    );
  });

  testWidgets('os nomes são os da banda, não os da emissora', (tester) async {
    await tester.pumpWidget(
      _app(const MonitorDeProjecaoPage(song: _cifra), idioma: 'pt'),
    );
    await tester.pumpAndSettle();
    final textos = <String>[
      for (final t in tester.widgetList<Text>(
        find.byType(Text, skipOffstage: false),
      ))
        t.data ?? '',
    ];
    for (final nome in <String>[
      'Agora na tela',
      'Depois',
      'Faixa para transmissão',
      'Retorno do palco',
    ]) {
      expect(textos, contains(nome));
    }
    for (final termo in <String>['lower', 'broadcast', 'live', 'telemetr']) {
      expect(
        textos.where((t) => t.toLowerCase().contains(termo)),
        isEmpty,
        reason: termo,
      );
    }
  });

  testWidgets('nada na tela parece mandar no telão', (tester) async {
    await tester.pumpWidget(_app(const MonitorDeProjecaoPage(song: _cifra)));
    await tester.pumpAndSettle();
    expect(find.textContaining('not the main screen'), findsOneWidget);
    expect(find.textContaining('Black slide'), findsNothing);
    expect(find.textContaining('Clear lyrics'), findsNothing);

    // Tudo o que se toca aqui muda o que se vê aqui: só as duas setas.
    final tocaveis = find.byWidgetPredicate(
      (w) =>
          w is IconButton ||
          w is TextButton ||
          w is FilledButton ||
          w is OutlinedButton ||
          w is Switch ||
          w is RawChip,
    );
    expect(
      tester.widgetList(tocaveis).map((w) => w.key),
      const <Key>[Key('monitor-secao-anterior'), Key('monitor-secao-proxima')],
    );
    String secao() =>
        tester.widget<Text>(find.byKey(const Key('monitor-secao'))).data!;
    expect(secao(), contains('1 / 3'));
    await tester.tap(find.byKey(const Key('monitor-secao-proxima')));
    await tester.pumpAndSettle();
    expect(secao(), contains('2 / 3'));
    await tester.tap(find.byKey(const Key('monitor-secao-anterior')));
    await tester.pumpAndSettle();
    expect(secao(), contains('1 / 3'));
  });

  testWidgets('seção sem letra diz isso, e não que falta a sessão', (
    tester,
  ) async {
    final sessao = SessaoDePalco(musicas: const <String>['santo'])
      ..mudarRede(ligada: true);
    addTearDown(sessao.dispose);
    await tester.pumpWidget(
      _app(
        MonitorDeProjecaoPage(song: _cifra, sessao: sessao, secaoInicial: 2),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('This section has no lyrics.'), findsNWidgets(3));
    expect(find.textContaining('No stage session'), findsNothing);
  });

  for (final idioma in const <String>['pt', 'en', 'es']) {
    testWidgets('cabe no celular estreito com letra a 200% ($idioma)', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      await tester.pumpWidget(
        _app(const MonitorDeProjecaoPage(song: _cifra), idioma: idioma),
      );
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.byKey(const Key('monitor-stage-return')),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('acompanha pausa e contagem da sessão de palco', (tester) async {
    final sessao = SessaoDePalco(musicas: const <String>['santo'])
      ..mudarRede(ligada: true);
    addTearDown(sessao.dispose);
    await tester.pumpWidget(
      _app(MonitorDeProjecaoPage(song: _cifra, sessao: sessao)),
    );
    await tester.pumpAndSettle();

    sessao.aplicarRemoto(0, contagem: 3);
    await tester.pump();
    expect(find.textContaining('Paused'), findsWidgets);
    expect(find.textContaining('Count-in 3'), findsWidgets);
  });

  testWidgets('sem sessão o monitor diz que não há palco e não inventa estado', (
    tester,
  ) async {
    await tester.pumpWidget(_app(const MonitorDeProjecaoPage(song: _cifra)));
    await tester.pumpAndSettle();
    expect(find.textContaining('No stage session'), findsWidgets);
    expect(find.text('Santo, santo'), findsWidgets);
  });

  testWidgets('sem rede o monitor diz que é só este aparelho', (tester) async {
    final sessao = SessaoDePalco(musicas: const <String>['santo']);
    addTearDown(sessao.dispose);
    await tester.pumpWidget(
      _app(MonitorDeProjecaoPage(song: _cifra, sessao: sessao)),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('On this device only'), findsWidgets);
    expect(find.textContaining('Synced'), findsNothing);
  });

  testWidgets('o leitor abre o monitor de projeção', (tester) async {
    await tester.pumpWidget(
      _app(
        SongReaderPage(
          input: 'ignorado',
          ler: (String _) async => _cifra,
          transpor: (String _, String _) async => _cifra,
          tons: () async => const <String>['C', 'D'],
          carregarSistemaDeNotacao: () async => SistemaDeNotacao.common,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('leitura-monitor-projecao')));
    await tester.pumpAndSettle();
    expect(find.byType(MonitorDeProjecaoPage), findsOneWidget);
  });

  for (final (nome, medida) in <(String, FohTelemetria?)>[
    ('ausente', null),
    ('sem linhas', FohTelemetria()),
  ]) {
    testWidgets('telemetria FOH $nome não vira cartão vazio', (tester) async {
      tester.view.physicalSize = const Size(400, 3000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        _app(MonitorDeProjecaoPage(song: _cifra, fohTelemetria: medida)),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('monitor-stage-return')), findsOneWidget);
      expect(find.byKey(const Key('monitor-foh-telemetria')), findsNothing);
      expect(find.textContaining('LUFS'), findsNothing);
    });
  }

  testWidgets('telemetria FOH mostra LUFS, abstenção por linha, mute e cena', (
    tester,
  ) async {
    final foh = FohTelemetria(
      linhas: <LinhaFoh>[
        LinhaFoh(nome: 'Voz', lufs: -14.0),
        LinhaFoh(nome: 'Teclado', lufs: null),
      ],
      cenas: const <String>['principal', 'alternativa'],
      cena: 'principal',
    );
    await tester.pumpWidget(
      _app(MonitorDeProjecaoPage(song: _cifra, fohTelemetria: foh)),
    );
    await tester.pumpAndSettle();
    final rolagem = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(
      find.byKey(const Key('monitor-foh-telemetria')),
      300,
      scrollable: rolagem,
    );

    expect(find.text('-14.0 LUFS'), findsOneWidget);
    expect(find.text('abstains'), findsOneWidget);
    expect(find.text('Voz'), findsOneWidget);
    expect(find.text('Teclado'), findsOneWidget);

    await tester.ensureVisible(find.byKey(const Key('monitor-foh-mudo-0')));
    await tester.tap(find.byKey(const Key('monitor-foh-mudo-0')));
    await tester.pumpAndSettle();
    expect(foh.linhas[0].mudo, isTrue);
    await tester.tap(find.byKey(const Key('monitor-foh-mudo-0')));
    await tester.pumpAndSettle();
    expect(foh.linhas[0].mudo, isFalse);

    await tester.ensureVisible(
      find.byKey(const Key('monitor-foh-cena-alternativa')),
    );
    await tester.tap(find.byKey(const Key('monitor-foh-cena-alternativa')));
    await tester.pumpAndSettle();
    expect(foh.cena, 'alternativa');
  });
}
