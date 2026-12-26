//! O **estudo guiado** na plataforma: diagramas vindos do **motor real**
//! (dicionário de acordes pela ponte Rust), acorde ativo destacado e a forma
//! do capotraste. Usa um player sem som e diretório nenhum de obra: o que se
//! prova aqui é a tela + a ponte, não o áudio.
//!
//!   flutter drive --driver=test_driver/integration_test.dart \
//!     --target=integration_test/estudo_guiado_plataforma_test.dart -d <device>
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kentron_app/main.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/rust/frb_generated.dart';
import 'package:kentron_app/src/stage/chord_dictionary_page.dart'
    show DiagramaDoBraco;
import 'package:kentron_app/src/stage/player_engine.dart';
import 'package:kentron_app/src/stage/study_page.dart';
import 'package:kentron_app/src/stage/teclado_do_acorde.dart';
import 'package:material_ui/material_ui.dart';

/// Player mudo: o estudo guiado só precisa da posição para acender o acorde.
class MotorMudo implements PlayerEngine {
  final StreamController<Duration> _posicao =
      StreamController<Duration>.broadcast();
  final StreamController<Duration?> _duracao =
      StreamController<Duration?>.broadcast();
  final StreamController<EstadoPlayer> _estado =
      StreamController<EstadoPlayer>.broadcast();

  @override
  Future<void> abrir(String caminho) async {}

  @override
  Future<void> tocar() async => _estado.add(EstadoPlayer.tocando);

  @override
  Future<void> pausar() async => _estado.add(EstadoPlayer.pausado);

  @override
  Future<void> buscar(Duration posicao) async {}

  @override
  Future<void> definirVelocidade(double fator) async {}

  @override
  Future<void> definirVolume(double volume) async {}

  @override
  Future<void> definirLoop(Duration? inicio, Duration? fim) async {}

  @override
  Future<bool> definirPresenca({
    required bool ativa,
    required double db,
  }) async => false;

  @override
  Stream<Duration> get posicao => _posicao.stream;

  @override
  Stream<Duration?> get duracao => _duracao.stream;

  @override
  Stream<EstadoPlayer> get estado => _estado.stream;

  @override
  Future<void> liberar() async {
    await _posicao.close();
    await _duracao.close();
    await _estado.close();
  }

  void publicar(Duration posicao) => _posicao.add(posicao);
}

TrechoAcorde _trecho(double inicio, double fim, String acorde) => TrechoAcorde(
  inicioS: inicio,
  fimS: fim,
  acorde: acorde,
  confianca: 1,
  origemTerca: 'template',
  diatonico: true,
  acordeAvancado: acorde,
  extensoes: const <ExtensaoResumo>[],
  micro: false,
);

const SongDetail _cifra = SongDetail(
  title: 'Estudo guiado',
  key: 'C',
  time: '4/4',
  sections: <SongSection>[
    SongSection(
      name: 'Verso',
      lines: <SongLine>[
        SongLine(
          text: 'linha de exemplo da cifra',
          chords: <ChordMark>[
            ChordMark(position: 0, chord: 'C'),
            ChordMark(position: 8, chord: 'G'),
          ],
        ),
        SongLine(
          text: 'outra linha para a seção',
          chords: <ChordMark>[
            ChordMark(position: 0, chord: 'Am'),
            ChordMark(position: 9, chord: 'F'),
          ],
        ),
      ],
    ),
  ],
  core: 'teste',
);

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  late Directory raizTemp;
  setUpAll(() async {
    await RustLib.init();
    raizTemp = await Directory.systemTemp.createTemp('kentron-estudo-guiado-');
  });
  tearDownAll(() async {
    if (raizTemp.existsSync()) await raizTemp.delete(recursive: true);
  });

  Future<void> esperar(WidgetTester tester, Finder procurado) async {
    for (var i = 0; i < 400; i++) {
      await tester.pump();
      if (procurado.evaluate().isNotEmpty) return;
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 25)),
      );
    }
    fail('não apareceu: $procurado');
  }

  testWidgets('diagramas reais, acorde ativo e forma do capotraste', (
    tester,
  ) async {
    final binding = IntegrationTestWidgetsFlutterBinding.instance;
    late MotorMudo motor;
    await tester.pumpWidget(
      KentronApp(
        locale: const Locale('pt'),
        home: StudyPage(
          raiz: raizTemp.path,
          titulo: 'Estudo guiado',
          mix: '/tmp/nao-existe.wav',
          bpm: 96,
          cifra: _cifra,
          acordes: <TrechoAcorde>[
            _trecho(0, 4, 'C'),
            _trecho(4, 8, 'G'),
            _trecho(8, 12, 'Am'),
            _trecho(12, 16, 'F'),
          ],
          criarEngine: (_) {
            motor = MotorMudo();
            return motor;
          },
        ),
      ),
    );
    // No celular os diagramas abrem nos ajustes; a palhetada, só para quem a liga.
    await tester.tap(find.byKey(const Key('estudo-ajustes')));
    await esperar(tester, find.text('Diagramas dos acordes'));
    await esperar(tester, find.byType(DiagramaDoBraco));
    expect(find.byType(DiagramaDoBraco), findsNWidgets(4));
    expect(find.text('Diagramas dos acordes'), findsOneWidget);
    if (Platform.isAndroid) {
      await binding.convertFlutterSurfaceToImage();
      await tester.pumpAndSettle();
    }
    await binding.takeScreenshot('estudo-guiado-01-diagramas');

    final palhetada = find.byKey(const Key('estudo-palhetada-mostrar'));
    await tester.ensureVisible(palhetada);
    await tester.pumpAndSettle();
    await tester.tap(palhetada);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Tocar'));
    await tester.pumpAndSettle();
    motor.publicar(const Duration(seconds: 5));
    await tester.pump();
    await esperar(tester, find.byKey(const Key('estudo-diagrama-ativo')));
    expect(find.byKey(const Key('palhetada-ativa')), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('estudo-diagrama-ativo')),
        matching: find.text('G'),
      ),
      findsOneWidget,
    );
    await binding.takeScreenshot('estudo-guiado-02-acorde-ativo');

    await tester.ensureVisible(find.byKey(const Key('estudo-capotraste')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('estudo-capotraste')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('2').last);
    await tester.pumpAndSettle();
    await esperar(tester, find.text('forma Bb'));
    expect(find.text('forma Bb'), findsOneWidget);
    expect(find.text('forma F'), findsOneWidget);
    await binding.takeScreenshot('estudo-guiado-03-capotraste');

    // O teclado mostra as notas do acorde escrito (concert): o capo do violão
    // não se aplica e os seletores de afinação/capotraste somem.
    await tester.ensureVisible(find.byKey(const Key('estudo-visao')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('estudo-visao')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Teclado').last);
    await tester.pumpAndSettle();
    await esperar(tester, find.byType(TecladoDoAcorde));
    expect(find.byType(TecladoDoAcorde), findsNWidgets(4));
    expect(find.byType(DiagramaDoBraco), findsNothing);
    expect(find.text('C · E · G'), findsOneWidget);
    expect(find.byKey(const Key('estudo-afinacao')), findsNothing);
    await binding.takeScreenshot('estudo-guiado-04-teclado');

    // Ocultar esconde o desenho do acorde.
    await tester.ensureVisible(find.byKey(const Key('estudo-visao')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('estudo-visao')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ocultar').last);
    await tester.pumpAndSettle();
    expect(find.byType(TecladoDoAcorde), findsNothing);
    expect(find.byType(DiagramaDoBraco), findsNothing);
    expect(find.text('Diagramas dos acordes'), findsOneWidget);
    await binding.takeScreenshot('estudo-guiado-05-oculto');

    // De volta ao violão; Drop D e DADGAD refazem o desenho pelo motor real.
    await tester.ensureVisible(find.byKey(const Key('estudo-visao')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('estudo-visao')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Violão').last);
    await tester.pumpAndSettle();
    await esperar(tester, find.byType(DiagramaDoBraco));

    // Sem capotraste, para os acordes aparecerem na afinação pura.
    await tester.ensureVisible(find.byKey(const Key('estudo-capotraste')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('estudo-capotraste')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Não').last);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('estudo-afinacao')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('estudo-afinacao')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Drop D').last);
    await tester.pumpAndSettle();
    await esperar(tester, find.byType(DiagramaDoBraco));
    await binding.takeScreenshot('estudo-guiado-06-drop-d');
    await tester.ensureVisible(find.byKey(const Key('estudo-afinacao')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('estudo-afinacao')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('DADGAD / open').last);
    await tester.pumpAndSettle();
    await esperar(tester, find.byType(DiagramaDoBraco));
    await binding.takeScreenshot('estudo-guiado-07-dadgad');

    // As escolhas foram gravadas no ajustes.json da raiz injetada.
    final ajustes = File('${raizTemp.path}/ajustes.json');
    expect(ajustes.existsSync(), isTrue);
    final gravado =
        jsonDecode(ajustes.readAsStringSync()) as Map<String, dynamic>;
    expect(gravado['estudo_visao'], 'violao');
    expect(gravado['estudo_afinacao'], 'dadgad');
    expect(gravado['estudo_capotraste'], 0);
    expect(gravado['estudo_palhetada'], 'down');
    expect(gravado['estudo_mostrar_palhetada'], isTrue);
  });
}
