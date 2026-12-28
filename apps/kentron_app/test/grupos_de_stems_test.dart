import 'package:core_l10n/core_l10n.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/grupos_de_stems.dart';
import 'package:kentron_app/src/stage/player_engine.dart';
import 'package:material_ui/material_ui.dart';

Grupos _grupos({String? aviso}) => Grupos(
      drums: '/cache/drums.wav',
      baixo: '/cache/bass.wav',
      voz: '/cache/vocals.wav',
      teclado: '/cache/teclado.wav',
      cordas: '/cache/cordas.wav',
      avisoCordas: aviso,
      presencaTecladoDb: 6,
      ganhos: const Ganhos(
        drums: 0,
        baixo: 3.5,
        voz: 0,
        teclado: 10,
        cordas: 0,
      ),
    );

Widget _montar(Widget filho) => MaterialApp(
      locale: const Locale('pt'),
      localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
        CoreL10n.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      supportedLocales: CoreL10n.supportedLocales,
      home: Scaffold(body: filho),
    );

void main() {
  testWidgets('mostra os cinco stems do produto', (tester) async {
    await tester.pumpWidget(_montar(GruposDeStems(grupos: _grupos())));
    await tester.pumpAndSettle();
    for (final rotulo in <String>['Bateria', 'Baixo', 'Voz', 'Teclado', 'Cordas']) {
      expect(find.textContaining(rotulo), findsOneWidget, reason: 'faltou "$rotulo"');
    }
    // O ganho de escuta medido aparece no stem que precisa subir.
    expect(find.textContaining('+10,0 dB'), findsOneWidget);
    expect(find.textContaining('+3,5 dB'), findsOneWidget);
    expect(find.byIcon(Icons.warning_amber_rounded), findsNothing);
    // O caminho do arquivo no aparelho não diz nada a quem toca.
    expect(find.textContaining('/cache/'), findsNothing);
  });

  testWidgets('teclado incerto avisa e continua tocando', (tester) async {
    const grupos = Grupos(
      drums: '/c/drums.wav',
      baixo: '/c/bass.wav',
      voz: '/c/vocals.wav',
      teclado: '/c/teclado.wav',
      cordas: '/c/cordas.wav',
      avisoTeclado: 'vazamento',
      presencaTecladoDb: 0,
      ganhos: Ganhos(drums: 0, baixo: 0, voz: 0, teclado: 0, cordas: 0),
    );
    final motor = _MotorFake();
    await tester.pumpWidget(
      _montar(GruposDeStems(grupos: grupos, motor: () => motor)),
    );
    await tester.pumpAndSettle();
    // A tela avisa a dúvida: não afirma que falta teclado nem o emudece.
    expect(find.textContaining('Não ficou claro'), findsOneWidget);
    expect(find.textContaining('mudo'), findsNothing);
    expect(find.byType(Checkbox), findsNothing);
    await tester.tap(find.byIcon(Icons.play_circle_outline).at(3));
    await tester.pumpAndSettle();
    expect(motor.chamadas.first, 'abrir:/c/teclado.wav');
    expect(motor.chamadas, contains('tocar'));
  });

  testWidgets('tocar o baixo abre o arquivo e aplica o volume relativo', (tester) async {
    final motor = _MotorFake();
    await tester.pumpWidget(
      _montar(GruposDeStems(grupos: _grupos(), motor: () => motor)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.play_circle_outline).at(1));
    await tester.pumpAndSettle();
    expect(motor.chamadas.first, 'abrir:/cache/bass.wav');
    expect(motor.chamadas, contains('tocar'));
    // Baixo +3,5 dB com o mais forte em +10 dB: 10^((3,5−10)/20) ≈ 0,47.
    expect(motor.volume, closeTo(0.473, 0.01));
  });

  testWidgets('com presença ligada, o teclado toca o render do núcleo', (
    tester,
  ) async {
    final motor = _MotorFake();
    final render = <(String, String, double)>[];
    await tester.pumpWidget(
      _montar(
        GruposDeStems(
          grupos: _grupos(),
          motor: () => motor,
          renderPresenca: (entrada, saida, db) async {
            render.add((entrada, saida, db));
            return saida;
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byType(SwitchListTile));
    await tester.pumpAndSettle();
    // O teclado é o quarto botão de play.
    await tester.tap(find.byIcon(Icons.play_circle_outline).at(3));
    await tester.pumpAndSettle();
    expect(render, hasLength(1), reason: 'só o teclado tem presença');
    expect(render.single.$1, '/cache/teclado.wav');
    expect(render.single.$2, '/cache/teclado_presenca.wav');
    expect(render.single.$3, 6.0);
    expect(motor.chamadas.first, 'abrir:/cache/teclado_presenca.wav');
  });

  testWidgets('avisa quando o stem de cordas contém teclado', (tester) async {
    // O aviso vem medido da ponte; a tela o apresenta em vez de prometer corda.
    await tester.pumpWidget(
      _montar(GruposDeStems(grupos: _grupos(aviso: 'teclado no stem de cordas'))),
    );
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.warning_amber_rounded), findsOneWidget);
    expect(find.textContaining('contém conteúdo de teclado'), findsOneWidget);
  });
}


/// Dublê do motor: registra o que a tela pediu, sem tocar som.
class _MotorFake implements PlayerEngine {
  final chamadas = <String>[];
  double? volume;

  @override
  Future<void> abrir(String caminho) async => chamadas.add('abrir:$caminho');

  @override
  Future<void> tocar() async => chamadas.add('tocar');

  @override
  Future<void> pausar() async => chamadas.add('pausar');

  @override
  Future<void> buscar(Duration posicao) async {}

  @override
  Future<void> definirVelocidade(double fator) async {}

  @override
  Future<void> definirVolume(double v) async {
    volume = v;
    chamadas.add('volume:$v');
  }

  @override
  Future<void> definirLoop(Duration? inicio, Duration? fim) async {}

  @override
  Future<bool> definirPresenca({required bool ativa, required double db}) async {
    chamadas.add('presenca:$ativa:$db');
    return false;
  }

  @override
  Stream<Duration> get posicao => const Stream.empty();

  @override
  Stream<Duration?> get duracao => const Stream.empty();

  @override
  Stream<EstadoPlayer> get estado => const Stream.empty();

  @override
  Future<void> liberar() async {}
}

void mainMotor() {}
