//! O **importador do export `.xlsx`** no aparelho físico: lê um `.xlsx` real
//! gerado no próprio dispositivo, planeja a prévia, confirma e grava na
//! Biblioteca com a **ponte Rust real** e o disco do app; depois reimporta e
//! prova que nada foi sobrescrito ou duplicado.
//!
//!   flutter drive --driver=test_driver/integration_test.dart \
//!     --target=integration_test/importar_export_plataforma_test.dart -d <device>
//!
//! Limite: a escolha do arquivo é injetada com o caminho do `.xlsx` no cache do
//! app; o diálogo nativo do seletor de arquivos não é exercitado aqui.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kentron_app/main.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/rust/frb_generated.dart';
import 'package:kentron_app/src/stage/importar_export_page.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import '../test/suporte/xlsx_sintetico.dart';

const _cabecalhos = <String>[
  'Song name',
  'Artist',
  'Song notes',
  'Album',
  'Version name',
  'Key',
  'BPM',
  'Duration',
  'Version notes',
  'Classifications',
  'Video',
  'Lyrics',
  'Chords',
  'Audio',
  'References',
];

List<int> _export() => xlsxSintetico(
  cabecalhos: _cabecalhos,
  linhas: <List<String>>[
    <String>[
      'Santo Deus',
      'Heloísa Rosa',
      'nota da obra',
      'Álbum',
      'Original',
      'c',
      '136',
      '4:28',
      'ao vivo',
      'Louvor',
      'https://youtu.be/abc',
      'https://www.letras.mus.br/x/',
      'https://www.cifraclub.com.br/x/',
      'https://open.spotify.com/track/123',
      'https://www.deezer.com/track/9',
    ],
    <String>['Já Existe', 'Banda'],
    <String>['Santo Deus', 'Heloísa Rosa'],
    <String>['', 'Sem Nome'],
  ],
);

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await RustLib.init();
  });

  Future<void> esperar(WidgetTester tester, Finder procurado) async {
    for (var i = 0; i < 500; i++) {
      await tester.pump();
      if (procurado.evaluate().isNotEmpty) return;
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 25)),
      );
    }
    final textos = find
        .byType(Text)
        .evaluate()
        .map((e) => (e.widget as Text).data)
        .join(' | ');
    fail('não apareceu: $procurado; textos: $textos');
  }

  testWidgets(
    'importa o .xlsx no núcleo e no disco reais e reimporta sem duplicar',
    (tester) async {
      final docs = await getApplicationDocumentsDirectory();
      final cache = await getTemporaryDirectory();
      final base = Directory('${docs.path}/biblioteca-prova-export');
      final arquivo = File('${cache.path}/export-prova.xlsx');
      if (base.existsSync()) base.deleteSync(recursive: true);
      base.createSync(recursive: true);
      arquivo.writeAsBytesSync(_export());
      addTearDown(() {
        if (base.existsSync()) base.deleteSync(recursive: true);
        if (arquivo.existsSync()) arquivo.deleteSync();
      });

      await salvarNaBiblioteca(
        baseDir: base.path,
        id: 'ja-existe',
        chordpro: '{title: Já Existe}\n{artist: Banda}\n',
      );

      Future<void> montar(String chave) async {
        await tester.pumpWidget(
          KentronApp(
            key: ValueKey<String>(chave),
            locale: const Locale('pt'),
            home: ImportarExportPage(
              diretorioBase: base.path,
              escolherArquivo: () async =>
                  (caminho: arquivo.path, nome: 'export-prova.xlsx'),
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      await montar('primeira');
      await tester.tap(find.byKey(const Key('export-importar-escolher')));
      await esperar(tester, find.text('Para importar: 1'));
      expect(find.text('Linhas lidas: 4'), findsOneWidget);
      expect(find.text('Para importar: 1'), findsOneWidget);
      expect(find.text('Já na biblioteca: 1'), findsOneWidget);
      expect(find.text('Repetidas na planilha: 1'), findsOneWidget);
      expect(find.text('Inválidas (sem nome): 1'), findsOneWidget);
      expect(
        find.text('Links — YouTube: 1 · Deezer: 1 · Spotify: 1 · ignorados: 2'),
        findsOneWidget,
      );
      expect(
        find.text('Campos ignorados — BPM: 0 · duração: 0 · tom: 0'),
        findsOneWidget,
      );
      expect(find.text('Santo Deus'), findsOneWidget);
      if (Platform.isAndroid) {
        await binding.convertFlutterSurfaceToImage();
        await tester.pumpAndSettle();
      }
      await binding.takeScreenshot('importar-export-01-previa');

      await tester.tap(find.byKey(const Key('export-importar-iniciar')));
      await esperar(tester, find.byKey(const Key('export-importar-confirmar')));
      await tester.tap(find.byKey(const Key('export-importar-confirmar')));
      await esperar(tester, find.text('Importadas: 1 · Falhas: 0'));
      await tester.pumpAndSettle();
      if (Platform.isAndroid) {
        await binding.takeScreenshot('importar-export-02-resultado');
      }

      final lista = await listarBiblioteca(baseDir: base.path);
      expect(lista.map((m) => m.id).toSet(), <String>{
        'ja-existe',
        'santo-deus',
      });
      final santo = lista.firstWhere((m) => m.id == 'santo-deus');
      expect(santo.titulo, 'Santo Deus');
      expect(santo.artist, 'Heloísa Rosa');
      expect(santo.album, 'Álbum');
      expect(santo.key, 'C');
      expect(santo.bpm, 136);
      expect(santo.sections, 0);
      expect(santo.temGravacao, isFalse);

      final links = await linksDaObra(baseDir: base.path, id: 'santo-deus');
      expect(links.youtube, 'https://youtu.be/abc');
      expect(links.deezer, 'https://www.deezer.com/track/9');
      expect(links.spotify, 'https://open.spotify.com/track/123');
      final cho = File('${base.path}/santo-deus/song.cho').readAsStringSync();
      expect(cho, contains('{version_name: Original}'));
      expect(cho, contains('{version_notes: ao vivo}'));
      expect(cho, contains('{song_notes: nota da obra}'));
      expect(cho, contains('{duration: 4:28}'));
      expect(cho, isNot(contains('classifications')));

      // Segunda passada: o mesmo arquivo não cria nem sobrescreve nada.
      await montar('segunda');
      await tester.tap(find.byKey(const Key('export-importar-escolher')));
      await esperar(tester, find.text('Para importar: 0'));
      expect(find.text('Linhas lidas: 4'), findsOneWidget);
      expect(find.text('Já na biblioteca: 2'), findsOneWidget);
      expect(find.text('Repetidas na planilha: 1'), findsOneWidget);
      expect(find.text('Inválidas (sem nome): 1'), findsOneWidget);
      expect(
        tester
            .widget<FilledButton>(
              find.byKey(const Key('export-importar-iniciar')),
            )
            .onPressed,
        isNull,
      );
      await tester.pumpAndSettle();
      await binding.takeScreenshot('importar-export-03-reimportacao');

      final depois = await listarBiblioteca(baseDir: base.path);
      expect(depois, hasLength(2));
    },
  );
}
