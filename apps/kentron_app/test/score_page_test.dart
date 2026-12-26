//! A Partitura (R4, E-016 F5.1): três vistas a um toque, dois compassos por linha
//! no celular, as notas em dúvida a um toque e o player do Estudo embaixo.

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/main.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/score_page.dart';
import 'package:kentron_app/src/stage/score_renderer.dart';
import 'package:material_ui/material_ui.dart';

import 'suporte/motor_duble.dart';
import 'suporte/palco_de_teste.dart';

NotacaoResumo _notacao({
  bool comNotas = true,
  bool comAcordes = true,
  bool comEventos = true,
  int foraDaAfinacao = 0,
  int foraDaGrade = 0,
    bool duvida = false,
  double inicio = 0,
  bool polifonica = false,
}) {
  final eventosPrimeiro = <EventoNotacao>[
    if (comAcordes)
      const EventoNotacao(
        inicioTicks: 0,
        duracaoTicks: 0,
        acorde: 'G',
        notas: <NotaNotacao>[],
      ),
    if (comNotas)
      const EventoNotacao(
        inicioTicks: 0,
        duracaoTicks: 4,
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
    if (comNotas)
      EventoNotacao(
        inicioTicks: 8,
        duracaoTicks: 4,
        acorde: 'C',
        notas: <NotaNotacao>[
          NotaNotacao(
            midi: 36,
            nota: 'C2',
            corda: 3,
            traste: 3,
            conferir: duvida,
          ),
        ],
      ),
  ];
  final eventosSegundo = <EventoNotacao>[
    if (comAcordes)
      const EventoNotacao(
        inicioTicks: 0,
        duracaoTicks: 0,
        acorde: 'D',
        notas: <NotaNotacao>[],
      ),
    if (comNotas)
      EventoNotacao(
        inicioTicks: 8,
        duracaoTicks: 8,
        notas: <NotaNotacao>[
          NotaNotacao(
            midi: 33,
            nota: 'A1',
            corda: 3,
            traste: 0,
            conferir: duvida,
          ),
        ],
      ),
  ];
  return NotacaoResumo(
    titulo: 'Noite Feliz',
    tom: 'G',
    compassoNum: 4,
    compassoDen: 4,
    bpm: 120,
    instrumento: comNotas ? 'Contrabaixo (4 cordas)' : 'Cifra',
    afinacao: comNotas
        ? Uint8List.fromList(<int>[28, 33, 38, 43])
        : Uint8List(0),
    compassos: comEventos
        ? <CompassoNotacao>[
            CompassoNotacao(inicioS: inicio, eventos: eventosPrimeiro),
            CompassoNotacao(inicioS: inicio + 2, eventos: eventosSegundo),
          ]
        : <CompassoNotacao>[
            const CompassoNotacao(inicioS: 0, eventos: <EventoNotacao>[]),
            const CompassoNotacao(inicioS: 2, eventos: <EventoNotacao>[]),
          ],
    fimS: inicio + 4,
    notasForaDaAfinacao: foraDaAfinacao,
    notasForaDaGrade: foraDaGrade,
    notasCortadasNoCompasso: 0,
    notasBaixaConfianca: 0,
    polifonica: polifonica,
  );
}

NotacaoResumo _notacaoLonga(int quantidade) => NotacaoResumo(
  titulo: 'Longa',
  tom: 'C',
  compassoNum: 4,
  compassoDen: 4,
  bpm: 120,
  instrumento: 'Contrabaixo (4 cordas)',
  afinacao: Uint8List.fromList(<int>[28, 33, 38, 43]),
  compassos: List<CompassoNotacao>.generate(
    quantidade,
    (i) => CompassoNotacao(
      inicioS: i * 2.0,
      eventos: const <EventoNotacao>[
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
      ],
    ),
  ),
  fimS: quantidade * 2.0,
  notasForaDaAfinacao: 0,
  notasForaDaGrade: 0,
  notasCortadasNoCompasso: 0,
  notasBaixaConfianca: 0,
  polifonica: false,
);

class _MotorQueFalha extends MotorDuble {
  @override
  Future<void> abrir(String caminho) async => throw StateError('sem áudio');
}

void main() {
  late Directory raizTemp;
  late MotorDuble motor;
  setUpAll(carregarFontesDoPalco);
  setUp(() {
    raizTemp = Directory.systemTemp.createTempSync('kentron-score-test-');
    motor = MotorDuble();
  });
  tearDown(() {
    if (raizTemp.existsSync()) raizTemp.deleteSync(recursive: true);
  });

  Future<void> abrir(
    WidgetTester tester, {
    NotacaoResumo Function()? baixo,
    NotacaoResumo Function()? piano,
    String? caminho = '/tmp/noite.wav',
    String titulo = 'Noite Feliz',
    MotorDuble? outroMotor,
    String? raiz,
    VistaDaPartitura vista = VistaDaPartitura.partitura,
    Size tamanho = const Size(393, 851),
  }) async {
    tester.view.physicalSize = tamanho;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      KentronApp(
        locale: const Locale('pt'),
        home: ScorePage(
          raiz: raiz ?? raizTemp.path,
          caminho: caminho,
          titulo: titulo,
          vistaInicial: vista,
          carregar: caminho == null
              ? null
              : (_, _) async => (baixo ?? _notacao)(),
          carregarPolifonica: (_, _) async =>
              (piano ?? () => throw StateError('peso ausente'))(),
          criarEngine: (_) => outroMotor ?? motor,
        ),
      ),
    );
    await tester.pumpAndSettle();
    motor.publicarDuracao(const Duration(seconds: 30));
    await tester.pumpAndSettle();
  }

  Finder k(String chave) => find.byKey(Key(chave));
  ScoreRenderer desenho(WidgetTester tester) =>
      tester.widget<ScoreRenderer>(find.byType(ScoreRenderer));
  Future<void> tocar(WidgetTester tester, String chave) async {
    await tester.tap(k(chave));
    await tester.pumpAndSettle();
  }

  Future<void> irPara(WidgetTester tester, int ms) async {
    motor.publicarPosicao(Duration(milliseconds: ms));
    await tester.pumpAndSettle();
  }

  test('dois compassos por linha em pé, quatro deitado', () {
    expect(ticksDaBarra(4, 4), 16);
    expect(ticksDaBarra(3, 4), 12);
    expect(ticksDaBarra(6, 8), 12);
    expect(ticksDaBarra(5, 4), 20);
    expect(ticksDaBarra(0, 4), 16);
    for (final emPe in <double>[320, 336, 351, 369]) {
      expect(compassosPorSistema(emPe), 2, reason: '$emPe');
    }
    for (final deitado in <double>[643, 827, 1256]) {
      expect(compassosPorSistema(deitado), 4, reason: '$deitado');
    }
    expect(compassosPorSistema(240), 1);
  });

  test('o compasso aceso é o que soa, mesmo com introdução antes', () {
    final resumo = _notacao(inicio: 1.5);
    Duration em(double s) => Duration(milliseconds: (s * 1000).round());
    expect(compassoEm(resumo, em(1)), isNull);
    expect(compassoEm(resumo, em(1.5)), 0);
    expect(fracaoNoCompassoEm(resumo, em(2)), closeTo(.25, 1e-9));
    expect(compassoEm(resumo, em(3.6)), 1);
    expect(compassoEm(resumo, em(5.5)), isNull);
    expect(fracaoNoCompassoEm(resumo, em(5.5)), isNull);
  });

  testWidgets('as três vistas têm 48 px e trocam com um toque', (tester) async {
    await abrir(tester, piano: () => _notacao(comAcordes: false));
    expect(find.text('Noite Feliz'), findsOneWidget);
    expect(find.text('Contrabaixo · G · 4/4'), findsOneWidget);
    expect(k('score-staff'), findsOneWidget);
    expect(
      tester.getSize(find.byType(SegmentedButton<VistaDaPartitura>)).height,
      greaterThanOrEqualTo(48),
    );
    await tocar(tester, 'score-vista-tablatura');
    expect(k('score-tab'), findsOneWidget);
    expect(k('score-staff'), findsNothing);
    await tocar(tester, 'score-vista-piano');
    expect(k('score-staff'), findsOneWidget);
    expect(find.text('Piano · G · 4/4'), findsOneWidget);
    await tocar(tester, 'score-vista-partitura');
    expect(find.text('Contrabaixo · G · 4/4'), findsOneWidget);
  });

  testWidgets('abre direto na tablatura quando pedem', (tester) async {
    await abrir(tester, vista: VistaDaPartitura.tablatura);
    expect(k('score-tab'), findsOneWidget);
  });

  testWidgets('sem linha do baixo não oferece a tablatura', (tester) async {
    await abrir(
      tester,
      vista: VistaDaPartitura.tablatura,
      baixo: () => _notacao(comNotas: false),
    );
    expect(k('score-vista-tablatura'), findsNothing);
    expect(k('score-staff'), findsOneWidget);
  });

  testWidgets('sem compasso confiável diz isso, e o piano continua à mão', (
    tester,
  ) async {
    await abrir(
      tester,
      baixo: () => throw StateError('sem grade confiável'),
      piano: () => _notacao(comAcordes: false),
    );
    expect(
      find.text('A partitura não está disponível para esta gravação.'),
      findsOneWidget,
    );
    expect(find.textContaining('onde começa cada compasso'), findsOneWidget);
    expect(find.textContaining('grade'), findsNothing);
    await tocar(tester, 'score-vista-piano');
    expect(k('score-staff'), findsOneWidget);
    expect(k('estudo-tocar'), findsOneWidget);
  });

  testWidgets('piano que falha se explica, tenta de novo e não perde o baixo', (
    tester,
  ) async {
    var tentativas = 0;
    await abrir(
      tester,
      piano: () {
        if (++tentativas == 1) throw StateError('peso ausente');
        return _notacao(comAcordes: false);
      },
    );
    await tocar(tester, 'score-vista-piano');
    expect(
      find.text('Não deu para escrever a partitura de piano desta gravação.'),
      findsOneWidget,
    );
    expect(find.textContaining('peso'), findsNothing);
    await tocar(tester, 'score-vista-partitura');
    expect(k('score-staff'), findsOneWidget);
    await tocar(tester, 'score-vista-piano');
    expect(tentativas, 2);
    expect(k('score-staff'), findsOneWidget);
  });

  testWidgets('sem gravação explica como abrir a partitura', (tester) async {
    await abrir(tester, caminho: null, titulo: '');
    expect(
      find.text('Abra a partitura a partir da análise de uma gravação.'),
      findsOneWidget,
    );
  });

  testWidgets('sem eventos avisa em vez de desenhar compassos vazios', (
    tester,
  ) async {
    await abrir(tester, baixo: () => _notacao(comEventos: false));
    expect(
      find.text('Nenhuma nota ou acorde foi encontrado nesta gravação.'),
      findsOneWidget,
    );
    expect(k('score-staff'), findsNothing);
  });

  testWidgets('o toque leva às notas em dúvida, uma a uma', (tester) async {
    await abrir(tester, baixo: () => _notacao(duvida: true, foraDaGrade: 2));
    expect(find.text('2 notas para você conferir'), findsOneWidget);
    expect(
      find.text('2 notas não couberam nesta partitura'),
      findsOneWidget,
    );
    expect(tester.getSize(k('score-conferir')).height, greaterThanOrEqualTo(48));
    expect(desenho(tester).foco, isNull);
    await tocar(tester, 'score-conferir');
    expect(find.text('1 de 2: C2, compasso 1'), findsOneWidget);
    expect(desenho(tester).foco, 0);
    expect(motor.chamadas.last, 'buscar:0');
    await tocar(tester, 'score-conferir');
    expect(find.text('2 de 2: A1, compasso 2'), findsOneWidget);
    expect(desenho(tester).foco, 1);
    expect(motor.chamadas.last, 'buscar:2000');
    await tocar(tester, 'score-conferir');
    expect(desenho(tester).foco, 0);
  });

  testWidgets('sem dúvida e sem sobra, nenhum aviso ocupa a tela', (
    tester,
  ) async {
    await abrir(tester);
    expect(k('score-conferir'), findsNothing);
    expect(k('score-de-fora'), findsNothing);
  });

  testWidgets('o player acende o compasso que soa e busca', (tester) async {
    await abrir(tester);
    expect(desenho(tester).compassoAtivo, 0);
    await tocar(tester, 'estudo-tocar');
    expect(motor.tocando, isTrue);
    await irPara(tester, 2500);
    expect(desenho(tester).compassoAtivo, 1);
    expect(desenho(tester).fracaoNoCompasso, closeTo(.25, 1e-9));
    await tocar(tester, 'estudo-avancar-5');
    expect(motor.chamadas.last, 'buscar:7500');
  });

  testWidgets('a partitura rola até a linha do compasso que toca', (
    tester,
  ) async {
    await abrir(tester, baixo: () => _notacaoLonga(24));
    final rolagem = tester
        .widget<SingleChildScrollView>(k('score-scroll'))
        .controller!;
    await irPara(tester, 3000);
    expect(rolagem.offset, 0, reason: 'já está à vista');
    await irPara(tester, 33000);
    expect(desenho(tester).compassoAtivo, 16);
    expect(rolagem.offset, greaterThan(0));
  });

  testWidgets('falha ao abrir o áudio aparece embaixo', (tester) async {
    await abrir(tester, outroMotor: _MotorQueFalha());
    expect(
      find.textContaining('Não foi possível abrir a gravação'),
      findsOneWidget,
    );
    expect(k('score-staff'), findsOneWidget);
  });

  testWidgets('o andamento volta como a pessoa deixou, e a troca grava', (
    tester,
  ) async {
    final arquivo = File('${raizTemp.path}/ajustes.json')
      ..writeAsStringSync(
        jsonEncode(<String, Object?>{'idioma': 'pt', 'score_velocidade': .75}),
      );
    await abrir(tester);
    expect(find.text('75%'), findsOneWidget);
    expect(find.text('90 BPM'), findsOneWidget);
    await tocar(tester, 'estudo-andamento');
    expect(k('estudo-clique'), findsNothing);
    await tocar(tester, 'estudo-metade');
    expect(motor.ultimaVelocidade, .375);
    final gravado =
        jsonDecode(arquivo.readAsStringSync()) as Map<String, dynamic>;
    expect(gravado['score_velocidade'], .375);
    expect(gravado['idioma'], 'pt');
    await tocar(tester, 'estudo-original');
    expect(motor.ultimaVelocidade, 1);
  });

  testWidgets('falha ao gravar o andamento avisa e mantém a escolha', (
    tester,
  ) async {
    // Um arquivo onde deveria haver a pasta: gravar falha de verdade.
    final bloqueio = File('${raizTemp.path}/bloqueio')..writeAsStringSync('x');
    await abrir(tester, raiz: bloqueio.path);
    await tocar(tester, 'estudo-andamento');
    await tocar(tester, 'estudo-metade');
    expect(motor.ultimaVelocidade, .5);
    expect(find.text('50%'), findsOneWidget);
    expect(
      find.textContaining('Não foi possível guardar o andamento'),
      findsOneWidget,
    );
  });

  testWidgets('o trecho repete, conta um compasso e se desliga', (
    tester,
  ) async {
    File('${raizTemp.path}/ajustes.json').writeAsStringSync(
      jsonEncode(<String, Object?>{'score_velocidade': .5}),
    );
    await abrir(tester);
    await irPara(tester, 1000);
    await tocar(tester, 'estudo-trecho');
    await irPara(tester, 3000);
    await tocar(tester, 'estudo-trecho');
    expect(motor.chamadas, contains('loop:0:00:01.000000-0:00:03.000000'));
    await tester.tap(k('estudo-tocar'));
    await tester.pump();
    String falta() => tester.widget<Text>(k('estudo-contagem')).data!;
    expect(falta(), '4');
    expect(motor.tocando, isFalse);
    // 120 BPM a 50% = 60 BPM: cada batida dura 1 s.
    await tester.pump(const Duration(milliseconds: 500));
    expect(falta(), '4');
    await tester.pump(const Duration(milliseconds: 500));
    expect(falta(), '3');
    for (var i = 0; i < 3; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
    expect(motor.tocando, isTrue);
    expect(k('estudo-contagem'), findsNothing);
    await tocar(tester, 'estudo-trecho');
    expect(motor.chamadas.last, 'loop:null-null');
  });

  testWidgets('cabe no menor celular, com a letra em 200%', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await abrir(
      tester,
      baixo: () => _notacao(duvida: true, foraDaGrade: 2),
      tamanho: const Size(360, 640),
    );
    expect(tester.takeException(), isNull);
    expect(k('estudo-tocar'), findsOneWidget);
    expect(
      tester.getSize(find.byType(ScoreRenderer)).height,
      greaterThan(640 * .35),
      reason: 'a partitura é o principal',
    );
  });
}
