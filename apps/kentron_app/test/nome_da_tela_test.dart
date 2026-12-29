// O aceite da F0.11 do E-016: em 360 px, toda tela diz o próprio nome, inteiro, nas
// três línguas; e o Voltar do Android passa pelo Início antes de sair do app.
import 'dart:io';

import 'package:core_l10n/core_l10n.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/main.dart';
import 'package:kentron_app/src/design/kentron_widgets.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/agenda_editor_page.dart';
import 'package:kentron_app/src/stage/agenda_page.dart';
import 'package:kentron_app/src/stage/ajustes_page.dart';
import 'package:kentron_app/src/stage/audio_import_page.dart';
import 'package:kentron_app/src/stage/backup_page.dart';
import 'package:kentron_app/src/stage/banda_page.dart';
import 'package:kentron_app/src/stage/casar_lote_page.dart';
import 'package:kentron_app/src/stage/chord_dictionary_page.dart';
import 'package:kentron_app/src/stage/comunidade_page.dart';
import 'package:kentron_app/src/stage/dados_da_musica_page.dart';
import 'package:kentron_app/src/stage/editor_de_cifra.dart';
import 'package:kentron_app/src/stage/ensaio_page.dart';
import 'package:kentron_app/src/stage/evento_da_agenda_page.dart';
import 'package:kentron_app/src/stage/glossario_page.dart';
import 'package:kentron_app/src/stage/home_page.dart';
import 'package:kentron_app/src/stage/importar_agenda_page.dart';
import 'package:kentron_app/src/stage/importar_export_page.dart';
import 'package:kentron_app/src/stage/importar_pasta_page.dart';
import 'package:kentron_app/src/stage/library_page.dart';
import 'package:kentron_app/src/stage/linha_do_baixo_page.dart';
import 'package:kentron_app/src/stage/monitor_de_projecao_page.dart';
import 'package:kentron_app/src/stage/revisoes_da_cifra_page.dart';
import 'package:kentron_app/src/stage/revisoes_do_evento_page.dart';
import 'package:kentron_app/src/stage/score_page.dart';
import 'package:kentron_app/src/stage/song_reader_page.dart';
import 'package:kentron_app/src/stage/stems_page.dart';
import 'package:kentron_app/src/stage/study_page.dart';
import 'package:kentron_app/src/stage/uso_page.dart';
import 'package:material_ui/material_ui.dart';

import 'suporte/analise_de_teste.dart';

const _musica = 'Quando a Manhã Chegar Outra Vez na Cidade';

const _evento = EventoAgenda(
  id: 'culto-1',
  nome: 'Culto de Ação de Graças da Juventude',
  data: '2026-11-22',
  tipo: 'culto',
  execucoes: <ExecucaoAgenda>[],
  participantes: <ParticipanteAgenda>[],
  core: 'falso 0.0.0',
);

const _cifra = SongDetail(
  title: _musica,
  key: 'C',
  sections: <SongSection>[],
  core: 'falso 0.0.0',
);

/// Cada tela do app, pelo arquivo que a desenha. A câmera do QR fica de fora
/// porque o plugin não roda aqui; o nome dela entra no teste das barras.
final Map<String, Widget Function(CoreL10n)> _telas =
    <String, Widget Function(CoreL10n)>{
      'inicio': (_) => const HomePage(),
      'biblioteca': (_) => const LibraryPage(),
      'agenda': (_) => const AgendaPage(),
      'banda': (_) => const BandaPage(),
      'ajustes': (_) => const AjustesPage(),
      'ensaio': (_) => const EnsaioPage(),
      'backup': (_) => const BackupPage(),
      'restaurar': (_) => const BackupPage(focarRestaurar: true),
      'comunidade': (_) => const ComunidadePage(),
      'stems': (_) => const StemsPage(),
      'glossario': (_) => const GlossarioPage(),
      'importar-audio': (_) => const AudioImportPage(),
      'historico-da-cifra': (_) =>
          const RevisoesDaCifraPage(obraId: 'x', titulo: _musica),
      'comparar-cifras': (_) => const ComparacaoDeRevisoesPage(
        titulo: _musica,
        antes: 'a',
        depois: 'b',
      ),
      'historico-do-evento': (_) => const RevisoesDoEventoPage(evento: _evento),
      'editor-da-cifra': (_) =>
          const EditorDeCifraPage(id: 'x', titulo: _musica),
      'partitura': (_) => const ScorePage(),
      'estudo': (_) => const StudyPage(titulo: _musica, mix: '/tmp/mix.wav'),
      'evento': (_) => const EventoDaAgendaPage(evento: _evento),
      'monitor': (_) => const MonitorDeProjecaoPage(song: _cifra),
      'linha-do-baixo': (_) => LinhaDoBaixoPage(resumo: analiseDeTeste()),
      'importar-export': (_) => const ImportarExportPage(),
      'editor-de-evento': (_) => const AgendaEditorPage(),
      'importar-agenda': (_) => const ImportarAgendaPage(arquivo: '/x'),
      'uso': (_) => const UsoPage(),
      'importar-pasta': (_) => const ImportarPastaPage(),
      'dados-da-musica': (_) => DadosDaMusicaPage(
        dados: const DadosDaObra(titulo: _musica),
        salvar: (_) async {},
      ),
      'dicionario': (_) => const ChordDictionaryPage(acordes: <String>['C']),
      'casar-lote': (_) => const CasarLotePage(),
      'palco': (_) => SongReaderPage(input: 'x', ler: (_) async => _cifra),
    };

/// As cinco áreas do menu. As outras abrem por cima de uma delas.
const _deTopo = <String>['inicio', 'biblioteca', 'agenda', 'banda', 'ajustes'];

/// Leva `~/.kentron` para uma pasta descartável: as telas leem ajustes ao abrir.
final class _SemCasa extends IOOverrides {
  _SemCasa(this._casa, this._pasta);
  final String _casa, _pasta;
  String _fora(String p) =>
      p.startsWith(_casa) ? p.replaceFirst(_casa, _pasta) : p;
  @override
  File createFile(String path) => super.createFile(_fora(path));
  @override
  Directory createDirectory(String path) => super.createDirectory(_fora(path));
}

void main() {
  late Directory temp;
  late List<String> sistema;
  // Sem as fontes do app, o teste mede com letras quadradas, bem mais largas.
  setUpAll(() async {
    for (final (familia, arquivo) in const <(String, String)>[
      ('IBMPlexSans', 'IBMPlexSans-Regular'),
      ('IBMPlexSans', 'IBMPlexSans-SemiBold'),
      ('IBMPlexSerif', 'IBMPlexSerif-SemiBold'),
      ('JetBrainsMono', 'JetBrainsMono-Regular'),
    ]) {
      await (FontLoader(
        familia,
      )..addFont(rootBundle.load('assets/fonts/$arquivo.ttf'))).load();
    }
  });
  setUp(() {
    temp = Directory.systemTemp.createTempSync('kentron_nome_da_tela_');
    definirBibliotecaDirParaTeste('${temp.path}/library');
    IOOverrides.global = _SemCasa(raizDoApp(), temp.path);
    sistema = <String>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (chamada) async {
          sistema.add(chamada.method);
          return null;
        });
  });
  tearDown(() {
    IOOverrides.global = null;
    definirBibliotecaDirParaTeste(null);
    temp.deleteSync(recursive: true);
  });

  for (final idioma in const <String>['pt', 'en', 'es']) {
    for (final MapEntry(key: tela, value: abrir) in _telas.entries) {
      testWidgets('$tela diz o próprio nome em 360 px ($idioma)', (
        tester,
      ) async {
        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final l10n = await CoreL10n.delegate.load(Locale(idioma));
        final deTopo = _deTopo.contains(tela);
        await tester.pumpWidget(
          KentronApp(
            locale: Locale(idioma),
            home: deTopo ? abrir(l10n) : const SizedBox.shrink(),
          ),
        );
        if (!deTopo) {
          kentronNavegadorKey.currentState!.push(
            MaterialPageRoute<void>(builder: (_) => abrir(l10n)),
          );
          await tester.pump();
          await tester.pump(const Duration(seconds: 1));
        }
        await tester.pump();
        final barra = find.byWidgetPredicate(
          (w) => w is KentronAppBar || w is AppBar,
        );
        final paragrafos = find
            .descendant(of: barra.first, matching: find.byType(RichText))
            .evaluate()
            .where((e) => e.findAncestorWidgetOfExactType<Icon>() == null)
            .map((e) => e.renderObject! as RenderParagraph)
            .toList();
        expect(paragrafos, isNotEmpty, reason: 'a barra não diz o nome');
        final nome = paragrafos.first;
        final texto = nome.text.toPlainText();
        final area = MatrixUtils.transformRect(
          nome.getTransformTo(null),
          Offset.zero & nome.size,
        );
        final fonte =
            (nome.text.style?.fontSize ?? 0) * area.height / nome.size.height;
        expect(nome.didExceedMaxLines, isFalse, reason: '“$texto” cortado');
        expect(area.height, lessThanOrEqualTo(kToolbarHeight), reason: texto);
        expect(fonte, greaterThanOrEqualTo(14), reason: '“$texto” miúdo');
        if (!texto.contains(' ')) {
          expect(nome.size.height, lessThan(30), reason: '“$texto” partido');
        }
      });
    }
  }

  for (final escala in const <double>[1, 2]) {
    testWidgets('nome de evento muito longo encolhe e não sai da barra '
        '(letra a ${(escala * 100).toInt()}%)', (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = escala;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      const nome =
          'Culto de Ação de Graças da Juventude com Santa Ceia, Batismo e '
          'Apresentação de Crianças';
      await tester.pumpWidget(
        KentronApp(
          locale: const Locale('pt'),
          home: Scaffold(
            appBar: AppBar(
              title: const NomeDaTela(nome),
              actions: const <Widget>[SizedBox(width: 96)],
            ),
          ),
        ),
      );
      final texto = tester.renderObject<RenderParagraph>(find.text(nome));
      expect(texto.didExceedMaxLines, isFalse);
      final area = tester.getRect(find.text(nome));
      final barra = tester.getRect(find.byType(AppBar));
      expect(area.top, greaterThanOrEqualTo(barra.top));
      expect(area.bottom, lessThanOrEqualTo(barra.bottom));
    });
  }

  // Sem o `required` do `KentronAppBar`, uma tela nova voltaria a nascer sem
  // nome; os `AppBar` são conferidos no código.
  test('toda barra do app usa o nome que não se corta', () {
    final sem = <String>[
      for (final arquivo in Directory('lib/src/stage').listSync())
        if (arquivo is File && arquivo.path.endsWith('.dart'))
          for (final barra in RegExp(
            r'[^n]AppBar\((.{0,120})',
            dotAll: true,
          ).allMatches(arquivo.readAsStringSync()))
            if (!barra.group(1)!.contains('NomeDaTela('))
              arquivo.path.replaceAll('\\', '/'),
    ];
    // O Palco tem barra própria: nome da música em duas linhas e o estado.
    expect(sem, <String>['lib/src/stage/song_reader_page.dart']);
  });

  group('Voltar do Android', () {
    Future<void> voltar(WidgetTester tester) async {
      await tester.binding.handlePopRoute();
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
    }

    bool saiu() => sistema.contains('SystemNavigator.pop');

    Future<void> abrir(WidgetTester tester, Widget tela, Size tamanho) async {
      tester.view.physicalSize = tamanho;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        KentronApp(locale: const Locale('pt'), home: tela),
      );
      await tester.pump();
    }

    for (final (tela, area) in const <(String, Widget)>[
      ('Biblioteca', LibraryPage()),
      ('Agenda', AgendaPage()),
      ('Banda', BandaPage()),
      ('Ajustes', AjustesPage()),
    ]) {
      for (final tamanho in const <Size>[Size(393, 851), Size(1280, 800)]) {
        testWidgets('em $tela passa pelo Início antes de sair '
            '(${tamanho.width.toInt()} px)', (tester) async {
          await abrir(tester, area, tamanho);
          expect(find.byType(HomePage), findsNothing);
          await voltar(tester);
          expect(find.byType(HomePage), findsOneWidget);
          expect(saiu(), isFalse);
          await voltar(tester);
          expect(saiu(), isTrue);
        });
      }
    }

    testWidgets('com o menu aberto, fecha o menu e fica na área', (
      tester,
    ) async {
      await abrir(tester, const LibraryPage(), const Size(393, 851));
      await tester.tap(find.byType(DrawerButton));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(Drawer), findsOneWidget);
      await voltar(tester);
      expect(find.byType(Drawer), findsNothing);
      expect(find.byType(LibraryPage), findsOneWidget);
      expect(saiu(), isFalse);
    });

    testWidgets('área aberta por cima de outra volta para a de baixo', (
      tester,
    ) async {
      await abrir(tester, const LibraryPage(), const Size(393, 851));
      kentronNavegadorKey.currentState!.push(
        MaterialPageRoute<void>(builder: (_) => const AgendaPage()),
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await voltar(tester);
      expect(find.byType(LibraryPage), findsOneWidget);
      expect(find.byType(HomePage), findsNothing);
    });

    testWidgets('girar o aparelho com um aviso aberto não troca o menu por '
        'uma seta', (tester) async {
      await abrir(tester, const LibraryPage(), const Size(393, 851));
      showDialog<void>(
        context: tester.element(find.byType(LibraryPage)),
        builder: (_) => const AlertDialog(title: Text('aviso')),
      ).ignore();
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      tester.view.physicalSize = const Size(851, 393);
      // Girar, ou reler a lista, redesenha a barra com o aviso ainda aberto.
      tester.element(find.byType(KentronAppBar)).markNeedsBuild();
      await tester.pump();
      await voltar(tester);
      expect(find.text('aviso'), findsNothing);
      expect(find.byType(DrawerButton), findsOneWidget);
      expect(find.byTooltip('Voltar'), findsNothing);
      // E o Voltar seguinte continua passando pelo Início.
      await voltar(tester);
      expect(find.byType(HomePage), findsOneWidget);
      expect(saiu(), isFalse);
    });
  });
}
