import 'package:core_l10n/core_l10n.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:kentron_app/src/rust/banda.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/banda_no_app.dart';
import 'package:kentron_app/src/stage/banda_scope.dart';
import 'package:kentron_app/src/stage/sessao_de_palco.dart';
import 'package:kentron_app/src/stage/sistemas_de_notacao.dart';
import 'package:kentron_app/src/stage/song_reader_page.dart';
import 'package:material_ui/material_ui.dart';

import 'suporte/banda_falsa.dart';

const _cifra = SongDetail(
  title: 'Santo',
  key: 'C',
  sections: <SongSection>[
    SongSection(
      name: 'Verse',
      lines: <SongLine>[SongLine(text: 'Santo, santo', chords: <ChordMark>[])],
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

SongReaderPage _leitor(SessaoDePalco sessao) => SongReaderPage(
  input: 'ignorado',
  ler: (String _) async => _cifra,
  transpor: (String _, String _) async => _cifra,
  tons: () async => const <String>['C', 'D'],
  carregarSistemaDeNotacao: () async => SistemaDeNotacao.common,
  sessao: sessao,
);

void main() {
  testWidgets('a leitura reflete condução transferida, devolvida e failover', (
    tester,
  ) async {
    final sessao = SessaoDePalco(musicas: const <String>['santo']);
    addTearDown(sessao.dispose);
    final banda = BandaFalsa()
      ..papel = PapelNaBanda.ancora
      ..minhaChave = 'host'
      ..possoPublicar = true
      ..membros = <MembroVisto>[
        membroDe('host', 'Ana', ehHost: true),
        membroDe('membro1', 'Bia'),
      ];
    addTearDown(banda.dispose);

    await tester.pumpWidget(
      _app(BandaScope(banda: banda, child: _leitor(sessao))),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('sessao-conducao')), findsOneWidget);
    expect(find.text('You conduct'), findsOneWidget);
    expect(find.byKey(const Key('sessao-failover')), findsNothing);

    // Transferida: a âncora passa a condução a Bia.
    banda.mudar(() {
      banda.possoPublicar = false;
      banda.condutor = 'membro1';
    });
    await tester.pump();
    expect(find.text('Conducting: Bia'), findsOneWidget);
    expect(find.text('You conduct'), findsNothing);

    // Devolvida: a âncora volta a conduzir.
    banda.mudar(() {
      banda.possoPublicar = true;
      banda.condutor = null;
    });
    await tester.pump();
    expect(find.text('You conduct'), findsOneWidget);

    // Failover automático: a vigília devolveu a condução à âncora.
    banda.mudar(() {
      banda.failovers = 1;
      banda.possoPublicar = true;
      banda.condutor = null;
    });
    await tester.pump();
    expect(find.text('You conduct'), findsOneWidget);
    expect(find.text('Failover: 1x'), findsOneWidget);
  });

  testWidgets('sem banda a leitura não inventa condutor', (tester) async {
    final sessao = SessaoDePalco(musicas: const <String>['santo']);
    addTearDown(sessao.dispose);
    await tester.pumpWidget(_app(_leitor(sessao)));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('sessao-conducao')), findsNothing);
    expect(find.byKey(const Key('sessao-failover')), findsNothing);
  });
}
