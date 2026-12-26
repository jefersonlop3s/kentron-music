import 'package:core_l10n/core_l10n.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/projection_page.dart';
import 'package:material_ui/material_ui.dart';

/// Cifra de 2 seções, 1 linha cada — sem paginação intra-seção.
const _cifra = SongDetail(
  title: 'Santo',
  key: 'C',
  sections: <SongSection>[
    SongSection(
      name: 'Verse',
      lines: <SongLine>[
        SongLine(
          text: 'Santo, santo',
          chords: <ChordMark>[ChordMark(position: 0, chord: 'C')],
        ),
      ],
    ),
    SongSection(
      name: 'Chorus',
      lines: <SongLine>[
        SongLine(
          text: 'Cantarei',
          chords: <ChordMark>[ChordMark(position: 0, chord: 'G')],
        ),
      ],
    ),
  ],
  core: 'falso 0.0.0',
);

/// Cifra com seção longa (20 linhas), que nem na menor letra cabe em 800×600.
const _cifraLonga = SongDetail(
  title: 'Longa',
  key: 'C',
  sections: <SongSection>[
    SongSection(
      name: 'Verse',
      lines: <SongLine>[
        SongLine(text: 'Linha 01', chords: <ChordMark>[]),
        SongLine(text: 'Linha 02', chords: <ChordMark>[]),
        SongLine(text: 'Linha 03', chords: <ChordMark>[]),
        SongLine(text: 'Linha 04', chords: <ChordMark>[]),
        SongLine(text: 'Linha 05', chords: <ChordMark>[]),
        SongLine(text: 'Linha 06', chords: <ChordMark>[]),
        SongLine(text: 'Linha 07', chords: <ChordMark>[]),
        SongLine(text: 'Linha 08', chords: <ChordMark>[]),
        SongLine(text: 'Linha 09', chords: <ChordMark>[]),
        SongLine(text: 'Linha 10', chords: <ChordMark>[]),
        SongLine(text: 'Linha 11', chords: <ChordMark>[]),
        SongLine(text: 'Linha 12', chords: <ChordMark>[]),
        SongLine(text: 'Linha 13', chords: <ChordMark>[]),
        SongLine(text: 'Linha 14', chords: <ChordMark>[]),
        SongLine(text: 'Linha 15', chords: <ChordMark>[]),
        SongLine(text: 'Linha 16', chords: <ChordMark>[]),
        SongLine(text: 'Linha 17', chords: <ChordMark>[]),
        SongLine(text: 'Linha 18', chords: <ChordMark>[]),
        SongLine(text: 'Linha 19', chords: <ChordMark>[]),
        SongLine(text: 'Linha 20', chords: <ChordMark>[]),
      ],
    ),
    SongSection(
      name: 'Chorus',
      lines: <SongLine>[
        SongLine(text: 'Refrão', chords: <ChordMark>[]),
      ],
    ),
  ],
  core: 'falso 0.0.0',
);

Widget _montar(Widget filho) => MaterialApp(
  locale: const Locale('en'),
  localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
    CoreL10n.delegate,
    ...GlobalMaterialLocalizations.delegates,
  ],
  supportedLocales: CoreL10n.supportedLocales,
  home: filho,
);

void main() {
  testWidgets('mostra a primeira seção sem acorde', (tester) async {
    await tester.pumpWidget(_montar(const ProjectionPage(song: _cifra)));

    expect(find.text('Verse'), findsOneWidget);
    expect(find.text('Santo, santo'), findsOneWidget);
    expect(find.text('1 / 2'), findsOneWidget);
    // Projeção é para a congregação: acorde não aparece.
    expect(find.text('C'), findsNothing);
  });

  testWidgets('a projeção aberta por cima do app tem saída (botão e Esc)', (
    tester,
  ) async {
    // Defeito do uso real (2026-12-02): a projeção é tela cheia, sem AppBar —
    // e sem "voltar" o usuário ficava preso.
    await tester.pumpWidget(
      _montar(
        Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: FilledButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const ProjectionPage(song: _cifra),
                  ),
                ),
                child: const Text('projetar'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('projetar'));
    await tester.pumpAndSettle();
    expect(find.byType(ProjectionPage), findsOneWidget);

    await tester.tap(find.byTooltip('Cancel'));
    await tester.pumpAndSettle();
    expect(find.byType(ProjectionPage), findsNothing);

    // E com Esc também sai.
    await tester.tap(find.text('projetar'));
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byType(ProjectionPage), findsNothing);
  });

  testWidgets('como raiz (fonte do OBS) não mostra botão de sair', (tester) async {
    await tester.pumpWidget(_montar(const ProjectionPage(song: _cifra)));

    expect(find.byTooltip('Cancel'), findsNothing);
  });

  testWidgets('avança e volta por seção', (tester) async {
    await tester.pumpWidget(_montar(const ProjectionPage(song: _cifra)));

    await tester.tap(find.byTooltip('Next section'));
    await tester.pumpAndSettle();
    expect(find.text('Chorus'), findsOneWidget);
    expect(find.text('2 / 2'), findsOneWidget);

    await tester.tap(find.byTooltip('Previous section'));
    await tester.pumpAndSettle();
    expect(find.text('Verse'), findsOneWidget);
    expect(find.text('1 / 2'), findsOneWidget);
  });

  testWidgets('desabilita o avanço nos limites', (tester) async {
    await tester.pumpWidget(_montar(const ProjectionPage(song: _cifra)));

    final anterior = tester.widget<IconButton>(
      find.widgetWithIcon(IconButton, Icons.chevron_left),
    );
    expect(anterior.onPressed, isNull, reason: 'primeira seção não tem anterior');

    await tester.tap(find.byTooltip('Next section'));
    await tester.pumpAndSettle();

    final proxima = tester.widget<IconButton>(
      find.widgetWithIcon(IconButton, Icons.chevron_right),
    );
    expect(proxima.onPressed, isNull, reason: 'última seção não tem próxima');
  });

  testWidgets('toque na metade direita avança', (tester) async {
    await tester.pumpWidget(_montar(const ProjectionPage(song: _cifra)));

    await tester.tapAt(const Offset(700, 300));
    await tester.pumpAndSettle();
    expect(find.text('Chorus'), findsOneWidget);
  });

  testWidgets('seta do teclado avança', (tester) async {
    await tester.pumpWidget(_montar(const ProjectionPage(song: _cifra)));

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(find.text('Chorus'), findsOneWidget);
  });

  // ── Só a letra na tela (E-016 F2.10) ─────────────────────────────────

  double opacidade(WidgetTester tester) => tester
      .widget<AnimatedOpacity>(
        find.ancestor(
          of: find.byTooltip('Next section'),
          matching: find.byType(AnimatedOpacity),
        ),
      )
      .opacity;

  testWidgets('três segundos sem toque e só a letra fica', (tester) async {
    await tester.pumpWidget(_montar(const ProjectionPage(song: _cifra)));
    final letra = tester.getTopLeft(find.text('Santo, santo'));
    expect(opacidade(tester), 1);

    await tester.pump(const Duration(milliseconds: 2900));
    expect(opacidade(tester), 1);
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpAndSettle();
    expect(opacidade(tester), 0);
    expect(
      tester.getTopLeft(find.text('Santo, santo')),
      letra,
      reason: 'a letra não pode pular quando os botões somem',
    );

    // A seta vira sem mostrar os botões a quem assiste.
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(find.text('Chorus'), findsOneWidget);
    expect(opacidade(tester), 0);
  });

  testWidgets('tocar traz os botões; no lugar deles, sem virar a letra', (
    tester,
  ) async {
    await tester.pumpWidget(_montar(const ProjectionPage(song: _cifra)));
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();

    await tester.tapAt(const Offset(700, 580));
    await tester.pumpAndSettle();
    expect(opacidade(tester), 1);
    expect(find.text('Verse'), findsOneWidget);

    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(700, 300));
    await tester.pumpAndSettle();
    expect(find.text('Chorus'), findsOneWidget);
    expect(opacidade(tester), 1);
  });

  testWidgets('mover o cursor traz os botões', (tester) async {
    await tester.pumpWidget(_montar(const ProjectionPage(song: _cifra)));
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    expect(opacidade(tester), 0);

    final cursor = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await cursor.addPointer(location: const Offset(100, 100));
    addTearDown(cursor.removePointer);
    await cursor.moveTo(const Offset(140, 120));
    await tester.pumpAndSettle();
    expect(opacidade(tester), 1);
  });

  testWidgets('com leitor de tela os botões não somem', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(accessibleNavigation: true);
    addTearDown(
      tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
    );
    await tester.pumpWidget(_montar(const ProjectionPage(song: _cifra)));
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    expect(opacidade(tester), 1);
  });

  // ── Paginação intra-seção ─────────────────────────────────────────────

  testWidgets('seção longa divide em sub-páginas', (tester) async {
    await tester.pumpWidget(_montar(const ProjectionPage(song: _cifraLonga)));

    expect(find.text('Linha 01'), findsOneWidget);
    expect(find.text('Linha 10'), findsOneWidget);
    expect(find.text('Linha 11'), findsNothing);
    expect(find.text('Linha 20'), findsNothing);
    expect(find.text('1 / 2 · 1 / 2'), findsOneWidget);
  });

  testWidgets('avança sub-página dentro da mesma seção', (tester) async {
    await tester.pumpWidget(_montar(const ProjectionPage(song: _cifraLonga)));

    await tester.tap(find.byTooltip('Next section'));
    await tester.pumpAndSettle();

    expect(find.text('Linha 11'), findsOneWidget);
    expect(find.text('Linha 20'), findsOneWidget);
    expect(find.text('Linha 01'), findsNothing);
    expect(find.text('1 / 2 · 2 / 2'), findsOneWidget);
  });

  testWidgets('volta sub-página dentro da mesma seção', (tester) async {
    await tester.pumpWidget(_montar(const ProjectionPage(song: _cifraLonga)));

    await tester.tap(find.byTooltip('Next section'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Previous section'));
    await tester.pumpAndSettle();

    expect(find.text('Linha 01'), findsOneWidget);
    expect(find.text('1 / 2 · 1 / 2'), findsOneWidget);
  });

  testWidgets('avança para próxima seção após última sub-página', (tester) async {
    await tester.pumpWidget(_montar(const ProjectionPage(song: _cifraLonga)));

    await tester.tap(find.byTooltip('Next section'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Next section'));
    await tester.pumpAndSettle();

    expect(find.text('Refrão'), findsOneWidget);
    expect(find.text('2 / 2'), findsOneWidget);
  });

  testWidgets('volta para última sub-página da seção anterior', (tester) async {
    await tester.pumpWidget(_montar(const ProjectionPage(song: _cifraLonga)));

    await tester.tap(find.byTooltip('Next section'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Next section'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Previous section'));
    await tester.pumpAndSettle();

    expect(find.text('Linha 11'), findsOneWidget);
    expect(find.text('1 / 2 · 2 / 2'), findsOneWidget);
  });

  // ── Pseudolocalização: textos longos não quebram ──────────────────────

  testWidgets('seção com texto muito longo não quebra layout', (tester) async {

    const longa = SongDetail(
      title: 'Pseudoloc',
      key: 'C',
      sections: <SongSection>[
        SongSection(
          name: 'Longa seção com nome extenso para testar layout',
          lines: <SongLine>[
            SongLine(
              text: 'Texto extremamente longo que deve caber na projeção sem quebrar o layout ou causar overflow — esta é a pseudolocalização em ação para garantir que a UI suporta textos expandidos.',
              chords: <ChordMark>[],
            ),
          ],
        ),
      ],
      core: 'falso',
    );

    await tester.pumpWidget(_montar(const ProjectionPage(song: longa)));

    expect(find.textContaining('pseudolocalização'), findsOneWidget);
    expect(find.textContaining('quebrar'), findsOneWidget);
  });

  testWidgets('acentos na projeção são renderizados', (tester) async {

    const acentuada = SongDetail(
      title: 'Acentos',
      key: 'C',
      sections: <SongSection>[
        SongSection(
          name: 'Refrão',
          lines: <SongLine>[
            SongLine(text: 'Coração alegre canta', chords: <ChordMark>[]),
            SongLine(text: 'Louvor ao grande Rei', chords: <ChordMark>[]),
            SongLine(text: 'Alegría del Señor', chords: <ChordMark>[]),
            SongLine(text: 'Seine Güte währet ewiglich', chords: <ChordMark>[]),
          ],
        ),
      ],
      core: 'falso',
    );

    await tester.pumpWidget(_montar(const ProjectionPage(song: acentuada)));

    expect(find.text('Coração alegre canta'), findsOneWidget);
    expect(find.text('Alegría del Señor'), findsOneWidget);
    expect(find.text('Seine Güte währet ewiglich'), findsOneWidget);
  });

  // ── A estrofe inteira cabe (E-016 F4.6) ───────────────────────────────

  testWidgets('quem opera lê a seção de agora e a que vem', (tester) async {
    await tester.pumpWidget(_montar(const ProjectionPage(song: _cifraLonga)));
    Finder depois(String texto) => find.descendant(
      of: find.byKey(const Key('projecao-depois')),
      matching: find.text(texto),
    );
    expect(depois('Next'), findsOneWidget);
    expect(depois('Verse'), findsOneWidget, reason: 'a estrofe continua');

    await tester.tap(find.byTooltip('Next section'));
    await tester.pumpAndSettle();
    expect(depois('Chorus'), findsOneWidget);

    await tester.tap(find.byTooltip('Next section'));
    await tester.pumpAndSettle();
    expect(find.text('Chorus'), findsOneWidget);
    expect(depois('Next'), findsNothing, reason: 'é a última');
  });

  testWidgets('quem assiste vê só a letra', (tester) async {
    await tester.pumpWidget(_montar(const ProjectionPage(song: _cifra)));
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.ancestor(
          of: find.text('Verse'),
          matching: find.byType(AnimatedOpacity),
        ),
        matching: find.text('Verse'),
      ),
      findsOneWidget,
      reason: 'o nome da seção some junto com os botões',
    );
    expect(opacidade(tester), 0);
  });

  testWidgets('girar a tela no meio de uma estrofe dividida não quebra', (
    tester,
  ) async {
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(800, 600);
    await tester.pumpWidget(_montar(const ProjectionPage(song: _cifraLonga)));
    await tester.tap(find.byTooltip('Next section'));
    await tester.pumpAndSettle();
    expect(find.text('1 / 2 · 2 / 2'), findsOneWidget);

    tester.view.physicalSize = const Size(600, 1100);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Linha 01'), findsOneWidget);
    expect(find.text('Linha 20'), findsOneWidget);
    expect(find.text('1 / 2'), findsOneWidget);
  });
}
