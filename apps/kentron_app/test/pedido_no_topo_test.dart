// O aceite da F0.8 do E-016: aprovar quem pede entrada sem rolar, com o QR aberto,
// em 393×851 e em 375×667.
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/main.dart';
import 'package:kentron_app/src/rust/banda.dart';
import 'package:kentron_app/src/stage/banda_no_app.dart';
import 'package:kentron_app/src/stage/banda_page.dart';
import 'package:kentron_app/src/stage/bandas_no_app.dart';
import 'package:kentron_app/src/stage/cofre_da_banda.dart';
import 'package:material_ui/material_ui.dart';

import 'suporte/banda_falsa.dart';

const _codigos = <String>['4821', '9034', '1177', '5560', '3098'];

List<PedidoVisto> _pedidos(int quantos) => <PedidoVisto>[
  for (var i = 1; i <= quantos; i++)
    PedidoVisto(
      id: 'p$i',
      nome: i.isEven ? 'Celular da Fernanda Aparecida' : 'Tablet do Eduardo $i',
      codigo: _codigos[i - 1],
      chave: 'k$i',
    ),
];

/// Quem criou a banda, com dois grupos e o QR aberto: o caso que empurrava o pedido.
BandasFalsa _lider() => BandasFalsa()
  ..papel = PapelNaBanda.ancora
  ..nomeDaBanda = 'Banda Quintal'
  ..minhaChave = 'aa'
  ..possoPublicar = true
  ..grupoAtivoId = 'a' * 64
  ..grupos = <GrupoDaTela>[
    for (final (id, nome) in <(String, String)>[
      ('a', 'Banda Quintal'),
      ('b', 'Coral da Praça'),
    ])
      GrupoDaTela(
        bandaId: id * 64,
        nome: nome,
        tipo: TipoDeGrupo.banda,
        papel: PapelGuardado.ancora,
        ativa: id == 'a',
        membros: 4,
      ),
  ]
  ..membros = <MembroVisto>[
    membroDe('aa', 'Notebook da Ana', ehHost: true),
    for (final m in <String>['bb', 'cc', 'dd']) membroDe(m, 'Celular $m'),
  ]
  ..convite = ConviteGerado(
    texto: 'kentron://banda/entrar?c=${'exemplo-' * 20}',
    expiraEm: 1893456000,
  );

Future<void> _montar(
  WidgetTester tester,
  BandasFalsa banda,
  Size tela, {
  double letra = 1,
}) async {
  tester.view
    ..devicePixelRatio = 1
    ..physicalSize = tela;
  tester.platformDispatcher.textScaleFactorTestValue = letra;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearAllTestValues);
  addTearDown(banda.dispose);
  await tester.pumpWidget(
    KentronApp(
      locale: const Locale('pt'),
      home: BandaPage(
        banda: banda,
        lerQr: (_) async => null,
        cameraDisponivel: false,
        nomeDoAparelhoPadrao: 'iPhone',
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// Inteiro na tela, com alvo de dedo e nada por cima.
void _aVista(WidgetTester tester, Key chave, Size tela, String onde) {
  final alvo = find.byKey(chave);
  expect(alvo.hitTestable(), findsOneWidget, reason: '$onde: coberto ou fora');
  final caixa = tester.getRect(alvo);
  expect(caixa.bottom, lessThanOrEqualTo(tela.height), reason: onde);
  expect(caixa.height, greaterThanOrEqualTo(48), reason: onde);
}

void main() {
  setUpAll(() async {
    for (final (familia, arquivo) in <(String, String)>[
      ('IBMPlexSans', 'IBMPlexSans-Regular'),
      ('JetBrainsMono', 'JetBrainsMono-Regular'),
    ]) {
      await (FontLoader(
        familia,
      )..addFont(rootBundle.load('assets/fonts/$arquivo.ttf'))).load();
    }
  });

  for (final tela in const <Size>[
    Size(360, 640),
    Size(375, 667),
    Size(393, 851),
    Size(1280, 800),
  ]) {
    for (final letra in <double>[1, 2]) {
      final onde =
          '${tela.width.toInt()}×${tela.height.toInt()}, '
          'letra ${(letra * 100).round()}%';
      testWidgets('aprovar sem rolar em $onde', (tester) async {
        for (final quantos in <int>[1, 2, 5]) {
          final banda = _lider()..pedidos = _pedidos(quantos);
          await _montar(tester, banda, tela, letra: letra);
          expect(tester.takeException(), isNull, reason: onde);
          final caso = '$onde, $quantos pedidos';
          final direitas = <double>{
            for (final p in banda.pedidos)
              tester
                  .getRect(find.byKey(Key('banda-pedido-codigo-${p.id}')))
                  .right,
          };
          if (letra == 1) {
            expect(direitas, hasLength(1), reason: '$caso: números sem prumo');
          }
          expect(find.text('4821').hitTestable(), findsOneWidget, reason: caso);
          _aVista(tester, const Key('banda-aprovar-p1'), tela, caso);
          _aVista(tester, const Key('banda-recusar-p1'), tela, caso);
          await tester.tap(find.byKey(const Key('banda-aprovar-p1')));
          await tester.pumpAndSettle();
          expect(banda.chamadas, <String>['aprovar(p1)'], reason: caso);
          await tester.pumpWidget(const SizedBox.shrink());
        }
      });
    }
  }

  for (final tela in const <Size>[Size(375, 667), Size(393, 851)]) {
    testWidgets(
      'o pedido que chega com a página rolada aparece, e o QR continua '
      'na tela em ${tela.width.toInt()} px',
      (tester) async {
        final banda = _lider();
        await _montar(tester, banda, tela);
        final qr = find.byKey(const Key('banda-qr'));
        await tester.scrollUntilVisible(
          qr,
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('banda-aprovar-p1')), findsNothing);

        banda.mudar(() => banda.pedidos = _pedidos(1));
        await tester.pumpAndSettle();
        _aVista(tester, const Key('banda-aprovar-p1'), tela, 'pedido novo');

        // Outro músico pode estar com a câmera no QR.
        await tester.ensureVisible(qr);
        await tester.pumpAndSettle();
        expect(qr.hitTestable(), findsOneWidget);
        expect(tester.getRect(qr).bottom, lessThanOrEqualTo(tela.height));
        _aVista(
          tester,
          const Key('banda-aprovar-p1'),
          tela,
          'com o QR à vista',
        );

        banda.mudar(() => banda.pedidos = const <PedidoVisto>[]);
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('banda-aprovar-p1')), findsNothing);
      },
    );
  }

  testWidgets('o código é o maior texto do pedido e se lê algarismo por '
      'algarismo', (tester) async {
    final leitor = tester.ensureSemantics();
    await _montar(
      tester,
      _lider()..pedidos = _pedidos(1),
      const Size(393, 851),
    );
    final codigo = find.byKey(const Key('banda-pedido-codigo-p1'));
    final letra = tester.widget<Text>(codigo);
    expect(letra.data, '4821');
    expect(letra.style!.fontSize, greaterThanOrEqualTo(28));
    expect(letra.style!.fontFamily, 'JetBrainsMono');
    expect(letra.semanticsLabel, contains('4 8 2 1'));
    expect(find.text('Tablet do Eduardo 1 quer entrar'), findsOneWidget);
    // Quem usa leitor de tela ouve o pedido quando ele chega.
    final no = tester.getSemantics(codigo);
    expect(no.flagsCollection.isLiveRegion, isTrue);
    expect(no.label, contains('4 8 2 1'));
    leitor.dispose();
  });
}
