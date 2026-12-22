import 'package:core_l10n/core_l10n.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/sistemas_de_notacao.dart';
import 'package:kentron_app/src/stage/song_reader_page.dart';
import 'package:material_ui/material_ui.dart';

const _cifra = SongDetail(
  title: 'Santo',
  key: 'C',
  time: '4/4',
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
  locale: const Locale('pt'),
  localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
    CoreL10n.delegate,
    ...GlobalMaterialLocalizations.delegates,
  ],
  supportedLocales: CoreL10n.supportedLocales,
  home: filho,
);

SongReaderPage _leitor({
  List<int?> capos = const <int?>[],
  List<int?> bpms = const <int?>[],
  List<String?> compassos = const <String?>[],
}) => SongReaderPage(
  input: 'ignorado',
  ler: (String _) async => _cifra,
  transpor: (String _, String _) async => _cifra,
  tons: () async => const <String>['C', 'D'],
  carregarSistemaDeNotacao: () async => SistemaDeNotacao.common,
  caposDoEvento: capos,
  bpmsDoEvento: bpms,
  compassosDoEvento: compassos,
);

void main() {
  testWidgets('mostra capo, BPM e compasso declarados pelo evento', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        _leitor(
          capos: const <int?>[2],
          bpms: const <int?>[72],
          compassos: const <String?>['6/8'],
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('leitura-compasso')), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(const Key('leitura-compasso'))).data,
      '6/8',
    );
    expect(tester.widget<Text>(find.byKey(const Key('leitura-bpm'))).data, '72');
    expect(tester.widget<Text>(find.byKey(const Key('leitura-capo'))).data, '2');
  });

  testWidgets('sem dados do evento usa o compasso da cifra e não inventa BPM/capo', (
    tester,
  ) async {
    await tester.pumpWidget(_app(_leitor()));
    await tester.pumpAndSettle();

    expect(
      tester.widget<Text>(find.byKey(const Key('leitura-compasso'))).data,
      '4/4',
    );
    expect(find.byKey(const Key('leitura-bpm')), findsNothing);
    expect(find.byKey(const Key('leitura-capo')), findsNothing);
  });
}
