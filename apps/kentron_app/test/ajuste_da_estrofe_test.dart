import 'dart:async';
import 'dart:io';

import 'package:core_l10n/core_l10n.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/ajuste_da_estrofe.dart';
import 'package:kentron_app/src/stage/projection_page.dart';
import 'package:material_ui/material_ui.dart';

/// Estrofe inventada, com versos do comprimento de uma canção de verdade.
const _versos = <String>[
  'Eu deixei a janela aberta pra ouvir o trem passar',
  'Cada vagão leva um pedaço do que eu não soube falar',
  'Na calçada a chuva fina foi lavando a minha pressa',
  'Quem espera na estação já conhece essa conversa',
];

SongDetail _cifra(List<String> versos) => SongDetail(
  title: 'Rua da Estação',
  key: 'C',
  sections: <SongSection>[
    SongSection(
      name: 'Verso 1',
      lines: <SongLine>[
        for (final v in versos) SongLine(text: v, chords: const <ChordMark>[]),
      ],
    ),
  ],
  core: 'falso',
);

Future<void> _projetar(
  WidgetTester tester,
  List<String> versos,
  Size tamanho, {
  double letraDoAparelho = 1,
  bool porCima = false,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = tamanho;
  tester.platformDispatcher.textScaleFactorTestValue = letraDoAparelho;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearAllTestValues);
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
        CoreL10n.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      supportedLocales: CoreL10n.supportedLocales,
      home: porCima ? const SizedBox() : ProjectionPage(song: _cifra(versos)),
    ),
  );
  if (!porCima) return;
  unawaited(
    tester.state<NavigatorState>(find.byType(Navigator)).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => ProjectionPage(song: _cifra(versos)),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));
}

/// Todos os versos à vista, entre a borda de cima e os botões, sem rolar.
void _esperarInteira(WidgetTester tester, List<String> versos, Size tela) {
  expect(tester.takeException(), isNull);
  expect(find.byType(Scrollable), findsNothing);
  final rodape = tester.getRect(find.byKey(const Key('projecao-depois')));
  var fim = 0.0;
  for (final verso in versos) {
    final r = tester.getRect(find.text(verso));
    expect(r.top, greaterThanOrEqualTo(fim), reason: verso);
    expect(r.left, greaterThanOrEqualTo(0), reason: verso);
    expect(r.right, lessThanOrEqualTo(tela.width), reason: verso);
    fim = r.bottom;
  }
  expect(fim, lessThanOrEqualTo(rodape.top));
}

double _letra(WidgetTester tester, String verso) =>
    tester.widget<Text>(find.text(verso)).style!.fontSize!;

void main() {
  setUpAll(() async {
    final fonte = FontLoader('IBMPlexSans');
    for (final peso in <String>['Regular', 'Medium', 'SemiBold', 'Bold']) {
      fonte.addFont(
        File('assets/fonts/IBMPlexSans-$peso.ttf').readAsBytes().then(
          ByteData.sublistView,
        ),
      );
    }
    await fonte.load();
  });

  const telas = <Size>[
    Size(320, 568),
    Size(375, 667),
    Size(393, 851),
    Size(851, 393),
    Size(800, 1280),
    Size(1280, 800),
    Size(1440, 900),
    Size(1920, 1080),
  ];

  for (final tela in telas) {
    final nome = '${tela.width.round()}×${tela.height.round()}';
    testWidgets('a estrofe inteira cabe em $nome', (tester) async {
      await _projetar(tester, _versos, tela);
      _esperarInteira(tester, _versos, tela);
      expect(find.text('1 / 1'), findsOneWidget, reason: 'uma página só');
    });

    testWidgets('oito versos com letra do aparelho a 200% em $nome', (
      tester,
    ) async {
      final oito = <String>[
        for (final (i, v) in <String>[..._versos, ..._versos].indexed)
          '$v ${i + 1}',
      ];
      await _projetar(tester, oito, tela, letraDoAparelho: 2);
      final visiveis = oito
          .where((v) => find.text(v).evaluate().isNotEmpty)
          .toList();
      _esperarInteira(tester, visiveis, tela);
      if (tela.shortestSide > 393) expect(visiveis, oito);
    });
  }

  for (final tela in telas) {
    testWidgets('o botão de fechar não cobre verso em ${tela.width.round()}', (
      tester,
    ) async {
      final cheia = <String>[
        for (var i = 0; i < 9; i++) 'Eu deixei a janela aberta pra ouvir o $i',
      ];
      await _projetar(tester, cheia, tela, porCima: true);
      final fechar = tester.getRect(find.byIcon(Icons.close));
      for (final v in cheia) {
        final verso = find.text(v);
        if (verso.evaluate().isEmpty) continue;
        expect(tester.getRect(verso).overlaps(fechar), isFalse, reason: v);
      }
    });
  }

  testWidgets('a letra cresce com a tela e ocupa o telão', (tester) async {
    const telao = Size(1920, 1080);
    await _projetar(tester, _versos, telao);
    expect(_letra(tester, _versos.first), greaterThan(60));
    final letra = tester.getRect(find.byKey(const Key('projecao-letra')));
    expect(letra.width, greaterThan(telao.width * 0.8));

    await _projetar(tester, _versos, const Size(393, 851));
    expect(_letra(tester, _versos.first), inInclusiveRange(22, 48));
  });

  testWidgets('deitado no celular, cada verso fica numa linha só', (
    tester,
  ) async {
    await _projetar(tester, _versos, const Size(851, 393));
    final altura = _letra(tester, _versos.first) * 1.24;
    for (final v in _versos) {
      expect(tester.getSize(find.text(v)).height, lessThan(altura * 1.5));
    }
  });

  test('é a maior que cabe: um ponto a mais já não caberia', () {
    // Estreita e alta: aqui os versos quebram de qualquer jeito.
    const area = Size(354, 690);
    final a = ajustarEstrofe(_versos, area, ladoMenor: 393);
    double altura(double t) {
      var soma = (_versos.length - 1) * kEntreVersos * t;
      for (final v in _versos) {
        final p = TextPainter(
          text: TextSpan(text: v, style: estiloDaProjecao(t)),
          textDirection: TextDirection.ltr,
        )..layout(maxWidth: area.width);
        soma += p.height;
        p.dispose();
      }
      return soma;
    }

    expect(a.paginas, hasLength(1));
    expect(altura(a.tamanho), lessThanOrEqualTo(area.height));
    expect(altura(a.tamanho + 1), greaterThan(area.height));
  });

  test('um verso curto não toma o telão', () {
    final a = ajustarEstrofe(
      const <String>['Vem'],
      const Size(1728, 984),
      ladoMenor: 1080,
    );
    expect(a.tamanho, (1080 * 0.12).floor());
  });

  test('nenhuma palavra se parte no meio', () {
    const area = Size(300, 400);
    const palavra = 'Extraordinariamente';
    final a = ajustarEstrofe(const <String>[palavra], area, ladoMenor: 900);
    final p = TextPainter(
      text: TextSpan(text: palavra, style: estiloDaProjecao(a.tamanho)),
      textDirection: TextDirection.ltr,
    )..layout();
    expect(p.width, lessThanOrEqualTo(area.width));
    p.dispose();
  });

  test('só a estrofe que não cabe nem na menor letra se divide, por igual', () {
    final vinte = <String>[for (var i = 0; i < 20; i++) 'Verso número $i'];
    final a = ajustarEstrofe(vinte, const Size(720, 500), ladoMenor: 600);
    expect(a.paginas.map((p) => p.length), <int>[10, 10]);
    expect(a.tamanho, greaterThanOrEqualTo(28));
    expect(a.paginas.expand((p) => p), vinte);
  });
}
