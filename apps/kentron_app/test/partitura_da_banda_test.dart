import 'dart:async';

import 'package:core_l10n/core_l10n.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/partitura_da_banda.dart';

PartituraDaBanda _resposta({
  String musicxml = '',
  bool faltaOLeitor = false,
  bool compassoIncerto = false,
}) => PartituraDaBanda(
  musicxml: musicxml,
  faltaOLeitor: faltaOLeitor,
  compassoIncerto: compassoIncerto,
);

Future<void> _abrir(WidgetTester tester, Widget botao) => tester.pumpWidget(
  MaterialApp(
    locale: const Locale('pt'),
    localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
      CoreL10n.delegate,
      ...GlobalMaterialLocalizations.delegates,
    ],
    supportedLocales: CoreL10n.supportedLocales,
    home: Scaffold(body: Center(child: botao)),
  ),
);

void main() {
  final botao = find.byKey(const Key('audio-import-partitura-banda'));

  testWidgets(
    'pergunta o compasso quando o motor não sabe e entrega o arquivo',
    (tester) async {
      final pedidos = <String>[];
      String? entregue;
      await _abrir(
        tester,
        BotaoPartituraDaBanda(
          caminho: '/tmp/musica.mp3',
          titulo: 'Glória / Aleluia?',
          gerar: (_, compasso) async {
            pedidos.add(compasso);
            return compasso.isEmpty
                ? _resposta(compassoIncerto: true)
                : _resposta(musicxml: '<score-partwise/>');
          },
          entregar: (nome, bytes) async => entregue = nome,
        ),
      );
      await tester.tap(botao);
      // O indicador gira sem parar: `pumpAndSettle` não assentaria.
      await tester.pump(const Duration(milliseconds: 500));
      await tester.tap(find.byKey(const Key('partitura-banda-compasso-3/4')));
      await tester.pump(const Duration(milliseconds: 500));

      expect(pedidos, <String>['', '3/4']);
      expect(entregue, 'Glória - Aleluia-.musicxml');
    },
  );

  testWidgets('sem o leitor de notas diz onde baixar e não entrega nada', (
    tester,
  ) async {
    var entregas = 0;
    await _abrir(
      tester,
      BotaoPartituraDaBanda(
        caminho: '/tmp/musica.mp3',
        titulo: 'Glória',
        gerar: (_, _) async => _resposta(faltaOLeitor: true),
        entregar: (_, _) async => entregas++,
      ),
    );
    await tester.tap(botao);
    await tester.pumpAndSettle();

    expect(find.textContaining('Falta o leitor de notas'), findsOneWidget);
    expect(entregas, 0);
  });

  testWidgets('a falha do motor vira frase para o músico', (tester) async {
    await _abrir(
      tester,
      BotaoPartituraDaBanda(
        caminho: '/tmp/musica.mp3',
        titulo: 'Glória',
        gerar: (_, _) async => throw 'falta o stem drums',
        entregar: (_, _) async {},
      ),
    );
    await tester.tap(botao);
    await tester.pumpAndSettle();

    expect(find.textContaining('Não consegui montar'), findsOneWidget);
    expect(find.textContaining('falta o stem'), findsNothing);
  });

  testWidgets('cabe no celular estreito com a letra em 200%, também montando', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final resposta = Completer<PartituraDaBanda>();
    await _abrir(
      tester,
      BotaoPartituraDaBanda(
        caminho: '/tmp/musica.mp3',
        titulo: 'Glória',
        gerar: (_, _) => resposta.future,
        entregar: (_, _) async {},
      ),
    );
    expect(tester.getSize(botao).height, greaterThanOrEqualTo(48));
    await tester.tap(botao);
    await tester.pump();

    expect(find.textContaining('Montando a partitura'), findsOneWidget);
    expect(tester.takeException(), isNull);
    resposta.complete(_resposta(musicxml: '<score-partwise/>'));
    await tester.pumpAndSettle();
  });
}
