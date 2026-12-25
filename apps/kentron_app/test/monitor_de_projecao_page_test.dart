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
  ],
  core: 'falso 0.0.0',
);

Widget _app(Widget filho) => MaterialApp(
  theme: KentronTheme.dark(),
  locale: const Locale('en'),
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

    await tester.tap(find.byKey(const Key('monitor-blackout')));
    await tester.pumpAndSettle();
    expect(find.text('Black slide (blackout)'), findsWidgets);
    expect(find.text('Aleluia, aleluia'), findsNothing);
    await tester.tap(find.byKey(const Key('monitor-blackout')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('monitor-limpar')));
    await tester.pumpAndSettle();
    expect(find.text('Clear lyrics'), findsWidgets);
    expect(find.text('Aleluia, aleluia'), findsNothing);
  });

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

  testWidgets('telemetria FOH sem medição abstém em vez de inventar LUFS', (
    tester,
  ) async {
    await tester.pumpWidget(_app(const MonitorDeProjecaoPage(song: _cifra)));
    await tester.pumpAndSettle();
    final rolagem = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(
      find.byKey(const Key('monitor-foh-telemetria')),
      300,
      scrollable: rolagem,
    );
    expect(find.byKey(const Key('monitor-foh-telemetria')), findsOneWidget);
    expect(
      find.text('No stage audio measurement — LUFS abstains'),
      findsOneWidget,
    );
  });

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
