//! A linha do baixo com ritmo (E-016 F5.2): cada nota no seu compasso e no seu
//! tempo, o acorde em cima, e a gravação tocando junto.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/main.dart';
import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/linha_do_baixo_page.dart';
import 'package:kentron_app/src/stage/player_engine.dart';
import 'package:kentron_app/src/stage/score_page.dart';
import 'package:material_ui/material_ui.dart';

import 'suporte/analise_de_teste.dart';
import 'suporte/motor_duble.dart';

TrechoAcorde _acorde(double de, double ate, String nome) => TrechoAcorde(
  inicioS: de,
  fimS: ate,
  acorde: nome,
  confianca: .9,
  origemTerca: 'croma',
  acordeAvancado: nome,
  extensoes: const <ExtensaoResumo>[],
  micro: false,
);

SecaoAnalise _parte(double de, double ate, String rotulo) => SecaoAnalise(
  inicioS: de,
  fimS: ate,
  rotulo: rotulo,
  papel: 'verso',
  energiaRelativa: 1,
);

/// Introdução de meio segundo; compassos de 2 s. O primeiro tem uma nota longa,
/// silêncio e duas notas no último tempo; os outros, uma nota por tempo.
final _resumo = analiseDeTeste(
  inicioS: .5,
  acordes: <TrechoAcorde>[
    _acorde(.5, 2.5, 'G'),
    _acorde(2.5, 3.5, 'D/F#'),
    _acorde(3.5, 4.5, 'Em'),
    _acorde(4.5, 40, 'C'),
  ],
  secoes: <SecaoAnalise>[_parte(0, 8.5, 'A'), _parte(8.5, 40, 'B')],
  linhaBaixo: <NotaLinhaBaixo>[
    // Um fio antes do tempo 1: é do primeiro compasso.
    notaDoBaixo(.46, 1.4, 'G1'),
    notaDoBaixo(2, 2.2, 'A1'),
    notaDoBaixo(2.25, 2.45, 'B1'),
    for (var i = 0; i < 40; i++)
      notaDoBaixo(2.5 + i * .5, 2.9 + i * .5, 'F#$i'),
  ],
);

void main() {
  late Directory raiz;
  late MotorDuble motor;
  setUp(() {
    raiz = Directory.systemTemp.createTempSync('kentron-baixo-');
    motor = MotorDuble();
  });
  tearDown(() => raiz.deleteSync(recursive: true));

  Future<void> abrir(
    WidgetTester tester, {
    ResumoAnalise? resumo,
    Size tamanho = const Size(393, 851),
  }) async {
    tester.view.physicalSize = tamanho;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      KentronApp(
        locale: const Locale('pt'),
        home: LinhaDoBaixoPage(
          resumo: resumo ?? _resumo,
          caminho: '/tmp/noite.wav',
          titulo: 'Noite Feliz',
          raiz: raiz.path,
          criarEngine: (_) => motor,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder compasso(int n) => find.byKey(Key('baixo-compasso-$n'));

  test('cada nota cai no compasso e no tempo dela', () {
    final compassos = compassosDoBaixo(_resumo);
    expect(compassos, hasLength(11));
    final primeiro = compassos.first;
    expect(primeiro.acordes, <String>['G']);
    expect(
      <List<String>>[for (final t in primeiro.tempos) t.notas],
      <List<String>>[
        <String>['G1'],
        <String>[],
        <String>[],
        <String>['A1', 'B1'],
      ],
    );
    // A nota longa continua no segundo tempo; o terceiro é silêncio.
    expect(
      <bool>[for (final t in primeiro.tempos) t.segue],
      <bool>[false, true, false, false],
    );
    expect(compassos[1].acordes, <String>['D/F#', 'Em']);
    expect(compassos[1].tempos.first.notas, <String>['F#0']);
    expect(compassos.first.parte, 'A');
    expect(compassos[1].parte, isNull);
    expect(compassos[4].parte, 'B');
  });

  test('sem compasso confiável não inventa ritmo', () {
    expect(
      compassosDoBaixo(
        analiseDeTeste(
          confiavel: false,
          linhaBaixo: <NotaLinhaBaixo>[notaDoBaixo(0, 1, 'G1')],
        ),
      ),
      isEmpty,
    );
  });

  testWidgets('dois compassos por linha em pé, quatro deitado', (tester) async {
    double topo(int n) => tester.getTopLeft(compasso(n)).dy;
    await abrir(tester);
    expect(find.text('Noite Feliz'), findsOneWidget);
    expect(find.text('Linha do baixo · 4/4'), findsOneWidget);
    expect(find.text('Parte A'), findsOneWidget);
    expect(topo(1), topo(2));
    expect(topo(3), greaterThan(topo(2)));
    await abrir(tester, tamanho: const Size(851, 393));
    expect(topo(4), topo(1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('a nota que soa acende, e a tela acompanha a música', (
    tester,
  ) async {
    await abrir(tester, tamanho: const Size(375, 500));
    Color? fundo(String nota) =>
        (tester
                    .widget<Container>(
                      find.ancestor(
                        of: find.text(nota),
                        matching: find.byType(Container),
                      ).first,
                    )
                    .decoration!
                as BoxDecoration)
            .color;
    expect(fundo('F#1'), isNot(KentronColors.secondary));
    await tester.tap(find.byKey(const Key('estudo-tocar')));
    motor.publicarEstado(EstadoPlayer.tocando);
    motor.publicarPosicao(const Duration(milliseconds: 3100));
    await tester.pumpAndSettle();
    expect(fundo('F#1'), KentronColors.secondary);
    expect(fundo('F#0'), isNot(KentronColors.secondary));
    final antes = tester.getTopLeft(compasso(11)).dy;
    motor.publicarPosicao(const Duration(milliseconds: 21000));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(compasso(11)).dy, lessThan(antes));
  });

  testWidgets('tocar num compasso leva a gravação até ele', (tester) async {
    await abrir(tester);
    await tester.tap(compasso(2));
    await tester.pump();
    expect(motor.chamadas.last, 'buscar:2500');
  });

  testWidgets('a tablatura está a um toque', (tester) async {
    await abrir(tester);
    await tester.tap(find.byKey(const Key('linha-do-baixo-tablatura')));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    final pagina = tester.widget<ScorePage>(find.byType(ScorePage));
    expect(pagina.vistaInicial, VistaDaPartitura.tablatura);
    expect(pagina.caminho, '/tmp/noite.wav');
  });

  testWidgets('sem compasso, as notas em ordem e a explicação', (tester) async {
    await abrir(
      tester,
      resumo: analiseDeTeste(
        confiavel: false,
        linhaBaixo: <NotaLinhaBaixo>[
          notaDoBaixo(0, 1, 'G1'),
          notaDoBaixo(1, 2, 'A1'),
        ],
      ),
    );
    expect(find.textContaining('não ficou claro'), findsOneWidget);
    expect(find.text('G1'), findsOneWidget);
    expect(find.text('A1'), findsOneWidget);
    expect(find.byKey(const Key('estudo-tocar')), findsOneWidget);
    expect(find.byKey(const Key('linha-do-baixo-tablatura')), findsNothing);
  });

  testWidgets('cabe no menor celular, com a letra em 200%', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await abrir(tester, tamanho: const Size(360, 640));
    expect(tester.takeException(), isNull);
  });
}
