//! E2E da sessão no leitor **na plataforma**: pausa, retoma, desliga o sync,
//! reSync e a barra da playlist — tudo com dados injetados (sem FFI), para
//! provar o comportamento em macOS, Android e iOS.
//!
//!   flutter test integration_test/sessao_plataforma_test.dart -d <device>
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kentron_app/main.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/sessao_de_palco.dart';
import 'package:kentron_app/src/stage/sistemas_de_notacao.dart';
import 'package:kentron_app/src/stage/song_reader_page.dart';
import 'package:material_ui/material_ui.dart';

const _cifra = SongDetail(
  title: 'Santo',
  key: 'C',
  artist: 'Autor',
  sections: <SongSection>[
    SongSection(
      name: 'Verso',
      lines: <SongLine>[
        SongLine(
          text: 'Santo, santo',
          chords: <ChordMark>[ChordMark(position: 0, chord: 'C')],
        ),
      ],
    ),
  ],
  core: 'falso',
);

Future<SongDetail> _ler(String _) async => _cifra;
Future<SongDetail> _transpor(String _, String tom) async => SongDetail(
  title: _cifra.title,
  key: tom,
  artist: _cifra.artist,
  sections: _cifra.sections,
  core: _cifra.core,
);

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('a sessão pausa, retoma, desliga e reSync', (tester) async {
    final sessao = SessaoDePalco(
      musicas: const <String>['santo', 'arranjo-coral'],
    );
    await tester.pumpWidget(
      KentronApp(
        locale: const Locale('pt'),
        home: SongReaderPage(
          input: '',
          ler: _ler,
          transpor: _transpor,
          tons: () async => const <String>['C', 'D'],
          idsBiblioteca: const <String>['santo', 'arranjo-coral'],
          diretorioBase: '/tmp/biblioteca',
          carregarCifra: (String _, String __) async =>
              '{title: Santo}\n[C]Santo\n',
          carregarSistemaDeNotacao: () async => SistemaDeNotacao.common,
          sessao: sessao,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Sincronizado'), findsOneWidget);
    await tester.tap(find.text('Pausar'));
    await tester.pumpAndSettle();
    expect(find.text('Pausado'), findsOneWidget);

    await tester.tap(find.text('Retomar com sync'));
    await tester.pumpAndSettle();
    expect(find.text('Sincronizado'), findsOneWidget);

    await tester.tap(find.text('Desligar sync'));
    await tester.pumpAndSettle();
    expect(find.text('Livre'), findsOneWidget);

    await tester.tap(find.widgetWithText(TextButton, 'Próxima'));
    await tester.pumpAndSettle();
    expect(sessao.local, 1);
    expect(sessao.canonico, 0, reason: 'a banda não se moveu');

    await tester.tap(find.text('ReSync com a banda'));
    await tester.pumpAndSettle();
    expect(sessao.local, 0);
    expect(find.text('Sincronizado'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
