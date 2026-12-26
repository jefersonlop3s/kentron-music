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
import 'package:kentron_app/src/stage/score_renderer.dart';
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
    inicioS: 0,
    eventos: <EventoNotacao>[
      EventoNotacao(
        inicioTicks: 0,
        duracaoTicks: 4,
        acorde: 'C',
        notas: <NotaNotacao>[
          NotaNotacao(
            midi: 43,
            nota: 'G2',
            corda: 1,
            traste: 0,
            conferir: false,
          ),
        ],
      ),
      EventoNotacao(
        inicioTicks: 8,
        duracaoTicks: 4,
        acorde: 'G',
        notas: <NotaNotacao>[
          NotaNotacao(
            midi: 47,
            nota: 'B2',
            corda: 2,
            traste: 2,
            conferir: false,
          ),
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
    compassos: List<CompassoNotacao>.generate(
      4,
      (i) => CompassoNotacao(inicioS: i * 2.0, eventos: compasso.eventos),
    ),
    fimS: 8,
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
    final tocar = find.byKey(const Key('estudo-tocar'));
    final trecho = find.byKey(const Key('estudo-trecho'));
    int? aceso() =>
        tester.widget<ScoreRenderer>(find.byType(ScoreRenderer)).compassoAtivo;
    Future<void> esperarCompasso(int n) async {
      for (var i = 0; i < 500 && aceso() != n; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 25)),
        );
        await tester.pump();
      }
      expect(aceso(), n);
    }

    await esperar(tester, tocar);
    expect(aceso(), 0);
    if (Platform.isAndroid) {
      await binding.convertFlutterSurfaceToImage();
      await tester.pumpAndSettle();
    }
    await binding.takeScreenshot('score-01-inicio');

    await tester.tap(tocar);
    await esperarCompasso(1);
    await binding.takeScreenshot('score-02-compasso-2');
    await tester.tap(tocar);
    await esperar(tester, find.byTooltip('Tocar'));

    // O andamento escolhido grava no ajustes.json da raiz injetada e volta ao
    // reabrir a partitura.
    await tester.tap(find.byKey(const Key('estudo-andamento')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('estudo-metade')));
    await tester.pumpAndSettle();
    final gravado =
        jsonDecode(File('${pasta.path}/ajustes.json').readAsStringSync())
            as Map<String, dynamic>;
    expect(gravado['score_velocidade'], 0.5);
    await tester.tap(find.byKey(const Key('estudo-painel-fechar')));
    await tester.pumpAndSettle();

    // Um trecho marcado no áudio real, e a contagem antes de ele tocar.
    void buscar(double ms) =>
        tester.widget<Slider>(find.byType(Slider)).onChanged!(ms);
    buscar(1000);
    await esperar(tester, find.text('0:01'));
    await tester.tap(trecho);
    await tester.pump();
    buscar(3000);
    await esperar(tester, find.text('0:03'));
    await tester.tap(trecho);
    await tester.pump();
    expect(find.text('0:01–0:03'), findsOneWidget);
    await tester.tap(tocar);
    await tester.pump();
    expect(find.byKey(const Key('estudo-contagem')), findsOneWidget);
    await esperar(tester, find.byTooltip('Pausar'));
    expect(find.byKey(const Key('estudo-contagem')), findsNothing);
    await tester.tap(tocar);
    await esperar(tester, find.byTooltip('Tocar'));
    await tester.tap(trecho);
    await tester.pump();
    expect(find.text('Trecho'), findsOneWidget);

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
    await esperar(tester, tocar);
    expect(find.text('50%'), findsOneWidget);
  });
}
