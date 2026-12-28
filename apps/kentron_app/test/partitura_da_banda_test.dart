import 'dart:async';
import 'dart:io';

import 'package:core_l10n/core_l10n.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/abrir_em_outro_programa.dart';
import 'package:kentron_app/src/stage/partitura_da_banda.dart';
import 'package:kentron_app/src/stage/partitura_page.dart';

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

/// Um bloco de pauta no lugar do que o núcleo desenha.
const String _bloco =
    '<svg xmlns="http://www.w3.org/2000/svg" width="100" height="40" '
    'viewBox="0 0 100 40"><path d="M0 20H100" stroke="currentColor"/></svg>';

/// A partitura que cada música guardou durante o teste.
final guardadas = <String, String>{};

void main() {
  setUp(guardadas.clear);
  final botao = find.byKey(const Key('audio-import-partitura-banda'));

  testWidgets(
    'pergunta o compasso, guarda na música, abre com o aviso e entrega o arquivo',
    (tester) async {
      final pedidos = <String>[];
      final nomes = <String>{};
      String? entregue;
      await _abrir(
        tester,
        BotaoPartituraDaBanda(
          idDaMusica: () async => 'gloria',
          guardar: (id, musicxml) async => guardadas[id] = musicxml,
          ler: (id) async => guardadas[id],
          caminho: '/tmp/musica.mp3',
          titulo: 'Glória / Aleluia?',
          gerar: (_, compasso, titulo) async {
            pedidos.add(compasso);
            nomes.add(titulo);
            return compasso.isEmpty
                ? _resposta(compassoIncerto: true)
                : _resposta(
                    musicxml:
                        '<part-name>Voz</part-name><part-name>Baixo</part-name>',
                  );
          },
          entregar: (nome, bytes) async => entregue = nome,
        ),
      );
      await tester.tap(botao);
      // O indicador gira sem parar: `pumpAndSettle` não assentaria.
      await tester.pump(const Duration(milliseconds: 500));
      await tester.tap(find.byKey(const Key('partitura-banda-compasso-3/4')));
      await tester.pumpAndSettle();

      expect(guardadas.keys, <String>['gloria']);
      expect(find.byKey(const Key('partitura-aviso')), findsOneWidget);
      expect(find.textContaining('pode ter erros'), findsOneWidget);
      expect(find.byKey(const Key('partitura-parte')), findsOneWidget);
      expect(entregue, isNull, reason: 'o arquivo sai quando a pessoa pede');
      await tester.tap(find.byKey(const Key('partitura-salvar-arquivo')));
      await tester.pumpAndSettle();

      expect(pedidos, <String>['', '3/4']);
      expect(entregue, 'Glória - Aleluia-.musicxml');
      // Dentro da partitura vai o nome como a pessoa o escreveu.
      expect(nomes, <String>{'Glória / Aleluia?'});

      // De volta à importação, a partitura se abre de novo.
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('audio-import-ver-partitura')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('partitura-aviso')), findsOneWidget);
    },
  );

  testWidgets('sem o leitor de notas diz onde baixar e não entrega nada', (
    tester,
  ) async {
    var entregas = 0;
    await _abrir(
      tester,
      BotaoPartituraDaBanda(
        idDaMusica: () async => 'gloria',
        guardar: (id, musicxml) async => guardadas[id] = musicxml,
        ler: (id) async => guardadas[id],
        caminho: '/tmp/musica.mp3',
        titulo: 'Glória',
        gerar: (_, _, _) async => _resposta(faltaOLeitor: true),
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
        idDaMusica: () async => 'gloria',
        guardar: (id, musicxml) async => guardadas[id] = musicxml,
        ler: (id) async => guardadas[id],
        caminho: '/tmp/musica.mp3',
        titulo: 'Glória',
        gerar: (_, _, _) async => throw 'falta o stem drums',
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
        idDaMusica: () async => 'gloria',
        guardar: (id, musicxml) async => guardadas[id] = musicxml,
        ler: (id) async => guardadas[id],
        caminho: '/tmp/musica.mp3',
        titulo: 'Glória',
        gerar: (_, _, _) => resposta.future,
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

  testWidgets('sem música na biblioteca diz que não deu e não abre nada', (
    tester,
  ) async {
    await _abrir(
      tester,
      BotaoPartituraDaBanda(
        idDaMusica: () async => null,
        guardar: (id, musicxml) async => guardadas[id] = musicxml,
        caminho: '/tmp/musica.mp3',
        titulo: 'Glória',
        gerar: (_, _, _) async => _resposta(musicxml: '<score-partwise/>'),
      ),
    );
    await tester.tap(botao);
    await tester.pumpAndSettle();

    expect(find.textContaining('Não consegui montar'), findsOneWidget);
    expect(guardadas, isEmpty);
  });

  testWidgets('a tela da partitura cabe em 360 com a letra em 200%', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await _abrir(
      tester,
      PartituraPage(
        id: 'gloria',
        titulo: 'Glória',
        ler: (_) async => '<part-name>Voz</part-name>',
        desenhar: (_, _, _) async => <String>[_bloco],
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    for (final chave in <String>[
      'partitura-menor',
      'partitura-maior',
      'partitura-mais',
    ]) {
      expect(
        tester.getSize(find.byKey(Key(chave))).height,
        greaterThanOrEqualTo(48),
        reason: chave,
      );
    }
    // No celular as duas saídas ficam no menu, com o nome escrito.
    await tester.tap(find.byKey(const Key('partitura-mais')));
    await tester.pumpAndSettle();
    expect(find.text('Abrir em outro programa'), findsOneWidget);
    expect(find.text('Salvar arquivo da partitura'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'desenha a grade, a parte escolhida e o tamanho pedido, e lembra os dois',
    (tester) async {
      final raiz = Directory.systemTemp.createTempSync('kentron-partitura');
      addTearDown(() => raiz.deleteSync(recursive: true));
      final pedidos = <(int?, double)>[];
      Widget tela(String id) => PartituraPage(
        key: ValueKey<String>(id),
        id: id,
        titulo: 'Glória',
        raizDosAjustes: raiz.path,
        ler: (_) async =>
            '<part-name>Voz</part-name><part-name>Baixo</part-name>',
        desenhar: (_, parte, largura) async {
          pedidos.add((parte, largura));
          return <String>[_bloco, _bloco];
        },
      );
      await _abrir(tester, tela('gloria'));
      await tester.pumpAndSettle();
      expect(pedidos, hasLength(1));
      expect(pedidos.single.$1, isNull, reason: 'sem escolha vai a grade');
      expect(find.byKey(const Key('partitura-bloco-1')), findsOneWidget);

      await tester.tap(find.byKey(const Key('partitura-parte')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Baixo').last);
      await tester.pumpAndSettle();
      expect(pedidos.last.$1, 1);

      final antes = pedidos.last.$2;
      await tester.tap(find.byKey(const Key('partitura-maior')));
      await tester.pumpAndSettle();
      expect(pedidos.last.$2, lessThan(antes), reason: 'pauta maior');
      final quantos = pedidos.length;
      await tester.pump();
      expect(pedidos, hasLength(quantos), reason: 'não desenha de novo');

      // Outra música abre no mesmo instrumento e no mesmo tamanho.
      await tester.pumpWidget(const SizedBox.shrink());
      await _abrir(tester, tela('santo'));
      await tester.pumpAndSettle();
      expect(pedidos.last, (1, pedidos[quantos - 1].$2));
    },
  );

  testWidgets('se o desenho falha, diz o que fazer e o arquivo continua', (
    tester,
  ) async {
    await _abrir(
      tester,
      PartituraPage(
        id: 'gloria',
        titulo: 'Glória',
        ler: (_) async => '<part-name>Voz</part-name>',
        desenhar: (_, _, _) async => throw StateError('pauta'),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('Não consegui desenhar'), findsOneWidget);
    expect(find.byKey(const Key('partitura-aviso')), findsOneWidget);
    expect(find.byKey(const Key('partitura-abrir-fora')), findsOneWidget);
  });

  testWidgets('música sem partitura diz isso e não oferece arquivo', (
    tester,
  ) async {
    await _abrir(
      tester,
      PartituraPage(id: 'gloria', titulo: 'Glória', ler: (_) async => null),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('ainda não tem partitura'), findsOneWidget);
    expect(find.byKey(const Key('partitura-salvar-arquivo')), findsNothing);
  });

  testWidgets('abre em outro programa, e sem programa diz o que fazer', (
    tester,
  ) async {
    final abertos = <String>[];
    var ha = true;
    await _abrir(
      tester,
      PartituraPage(
        id: 'gloria',
        titulo: 'Glória / Aleluia',
        ler: (_) async => '<part-name>Voz</part-name>',
        abrirFora: (nome, bytes) async {
          abertos.add(nome);
          return ha;
        },
      ),
    );
    await tester.pumpAndSettle();
    final abrir = find.byKey(const Key('partitura-abrir-fora'));
    await tester.tap(abrir);
    await tester.pumpAndSettle();
    expect(abertos, <String>['Glória - Aleluia.musicxml']);
    expect(find.textContaining('Nenhum programa'), findsNothing);

    ha = false;
    await tester.tap(abrir);
    await tester.pumpAndSettle();
    expect(find.textContaining('Nenhum programa'), findsOneWidget);
  });

  testWidgets('no iPhone um botão só abre e salva', (tester) async {
    await _abrir(
      tester,
      PartituraPage(
        id: 'gloria',
        titulo: 'Glória',
        ler: (_) async => '<part-name>Voz</part-name>',
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('partitura-abrir-fora')), findsOneWidget);
    expect(find.byKey(const Key('partitura-salvar-arquivo')), findsNothing);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  test('abrir de novo não passa por cima do que a pessoa corrigiu', () {
    final pasta = Directory.systemTemp.createTempSync('kentron-abrir');
    addTearDown(() => pasta.deleteSync(recursive: true));
    final um = escreverSemPassarPorCima(pasta, 'a.musicxml', <int>[1, 2]);
    expect(
      escreverSemPassarPorCima(pasta, 'a.musicxml', <int>[1, 2]).path,
      um.path,
    );
    um.writeAsBytesSync(<int>[9, 9]);
    final dois = escreverSemPassarPorCima(pasta, 'a.musicxml', <int>[1, 2]);
    expect(dois.path, endsWith('a (2).musicxml'));
    expect(um.readAsBytesSync(), <int>[9, 9]);
  });
}
