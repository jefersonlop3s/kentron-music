//! O player da partitura/tablatura na plataforma: áudio real (`just_audio`)
//! abrindo um WAV temporário, o compasso ativo mudando com a posição e a tela
//! registrando a captura.
//!
//!   flutter drive --driver=test_driver/integration_test.dart \
//!     --target=integration_test/score_plataforma_test.dart -d <device>
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kentron_app/main.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/rust/frb_generated.dart';
import 'package:kentron_app/src/stage/score_page.dart';
import 'package:material_ui/material_ui.dart';

/// WAV PCM 16-bit mono com um tom de 440 Hz.
Uint8List _wav(double segundos, int taxa) {
  final total = (segundos * taxa).round();
  final bytes = ByteData(44 + total * 2);
  void texto(int offset, String valor) {
    for (var i = 0; i < valor.length; i++) {
      bytes.setUint8(offset + i, valor.codeUnitAt(i));
    }
  }

  texto(0, 'RIFF');
  bytes.setUint32(4, 36 + total * 2, Endian.little);
  texto(8, 'WAVE');
  texto(12, 'fmt ');
  bytes.setUint32(16, 16, Endian.little);
  bytes.setUint16(20, 1, Endian.little);
  bytes.setUint16(22, 1, Endian.little);
  bytes.setUint32(24, taxa, Endian.little);
  bytes.setUint32(28, taxa * 2, Endian.little);
  bytes.setUint16(32, 2, Endian.little);
  bytes.setUint16(34, 16, Endian.little);
  texto(36, 'data');
  bytes.setUint32(40, total * 2, Endian.little);
  for (var i = 0; i < total; i++) {
    final amostra = (math.sin(2 * math.pi * 440 * i / taxa) * 8000).round();
    bytes.setInt16(44 + i * 2, amostra, Endian.little);
  }
  return bytes.buffer.asUint8List();
}

NotacaoResumo _notacao() {
  const compasso = CompassoNotacao(
    eventos: <EventoNotacao>[
      EventoNotacao(
        inicioTicks: 0,
        duracaoTicks: 4,
        acorde: 'C',
        notas: <NotaNotacao>[
          NotaNotacao(midi: 43, nota: 'G2', corda: 1, traste: 0),
        ],
      ),
      EventoNotacao(
        inicioTicks: 8,
        duracaoTicks: 4,
        acorde: 'G',
        notas: <NotaNotacao>[
          NotaNotacao(midi: 47, nota: 'B2', corda: 2, traste: 2),
        ],
      ),
    ],
  );
  return NotacaoResumo(
    titulo: 'Player da partitura',
    tom: 'C',
    compassoNum: 4,
    compassoDen: 4,
    bpm: 120,
    instrumento: 'Contrabaixo (4 cordas)',
    afinacao: Uint8List.fromList(<int>[28, 33, 38, 43]),
    compassos: List<CompassoNotacao>.generate(4, (_) => compasso),
    notasForaDaAfinacao: 0,
    notasForaDaGrade: 0,
    notasCortadasNoCompasso: 0,
    notasBaixaConfianca: 0,
    polifonica: false,
  );
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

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
    fail('não apareceu: $procurado');
  }

  testWidgets('o player abre o áudio e o compasso ativo anda com a posição', (
    tester,
  ) async {
    final binding = IntegrationTestWidgetsFlutterBinding.instance;
    final pasta = await Directory.systemTemp.createTemp('kentron-score');
    addTearDown(() {
      if (pasta.existsSync()) pasta.deleteSync(recursive: true);
    });
    final arquivo = File('${pasta.path}/tom.wav')
      ..writeAsBytesSync(_wav(6.0, 44100));

    await tester.pumpWidget(
      KentronApp(
        locale: const Locale('pt'),
        home: ScorePage(
          raiz: pasta.path,
          caminho: arquivo.path,
          titulo: 'Player da partitura',
          carregar: (caminho, titulo) async => _notacao(),
        ),
      ),
    );
    await esperar(tester, find.byKey(const Key('score-play')));
    expect(
      find.byKey(const ValueKey<String>('score-cursor-0')),
      findsOneWidget,
    );
    if (Platform.isAndroid) {
      await binding.convertFlutterSurfaceToImage();
      await tester.pumpAndSettle();
    }
    await binding.takeScreenshot('score-01-inicio');

    await tester.tap(find.byKey(const Key('score-play')));
    await tester.pump();
    await esperar(tester, find.byKey(const ValueKey<String>('score-cursor-1')));
    expect(find.text('Compasso 2 de 4'), findsOneWidget);
    await binding.takeScreenshot('score-02-compasso-2');

    await tester.tap(find.byKey(const Key('score-play')));
    await tester.pump();
    await esperar(tester, find.byTooltip('Tocar'));

    // A velocidade escolhida grava no ajustes.json da raiz injetada e volta ao
    // reabrir a partitura.
    await tester.tap(find.byKey(const Key('score-velocidade')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('0.75×').last);
    await tester.pumpAndSettle();
    final ajustes = File('${pasta.path}/ajustes.json');
    expect(ajustes.existsSync(), isTrue);
    final gravado =
        jsonDecode(ajustes.readAsStringSync()) as Map<String, dynamic>;
    expect(gravado['score_velocidade'], 0.75);

    // Loop A-B marcado no áudio real e a contagem de um compasso antes de
    // retomar a reprodução.
    await tester.tap(find.byKey(const Key('score-loop-a')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('score-play')));
    await esperar(tester, find.byTooltip('Pausar'));
    await tester.tap(find.byKey(const Key('score-play')));
    await esperar(tester, find.byTooltip('Tocar'));
    // Busca para 3 s enquanto pausado: o B fica depois do A (2 s) mesmo que o
    // stream de posição do áudio real não tenha emitido um quadro novo.
    tester
        .widget<Slider>(find.byKey(const Key('score-progresso')))
        .onChanged!(3000);
    await esperar(tester, find.textContaining('0:03 /'));
    await tester.tap(find.byKey(const Key('score-loop-b')));
    await tester.pump();
    expect(find.textContaining('Loop A-B:'), findsOneWidget);

    await tester.tap(find.byKey(const Key('score-play')));
    await tester.pump();
    expect(find.byKey(const Key('score-contagem')), findsOneWidget);
    await esperar(tester, find.byTooltip('Pausar'));
    expect(find.byKey(const Key('score-contagem')), findsNothing);
    await tester.tap(find.byKey(const Key('score-play')));
    await esperar(tester, find.byTooltip('Tocar'));

    await tester.tap(find.byKey(const Key('score-loop-clear')));
    await tester.pump();
    expect(find.text('Loop A-B'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
      KentronApp(
        locale: const Locale('pt'),
        home: ScorePage(
          raiz: pasta.path,
          caminho: arquivo.path,
          titulo: 'Player da partitura',
          carregar: (caminho, titulo) async => _notacao(),
        ),
      ),
    );
    await esperar(tester, find.byKey(const Key('score-play')));
    expect(find.text('0.75×'), findsOneWidget);
  });
}
