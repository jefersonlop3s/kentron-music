//! A anotação pessoal por obra no Estudo (ADR-0060): grava sozinha, só com obra,
//! nunca corta o que passou do limite e nunca escreve por cima do que não leu.
import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/main.dart';
import 'package:kentron_app/src/rust/anotacao.dart';
import 'package:kentron_app/src/stage/anotacao_da_obra.dart';
import 'package:kentron_app/src/stage/player_engine.dart';
import 'package:kentron_app/src/stage/study_page.dart';
import 'package:material_ui/material_ui.dart';

/// Um disco de mentira: o que foi gravado e o que a próxima leitura devolve.
class _Disco {
  String texto = '';
  bool ilegivel = false;
  Object? falhaAoLer;
  Object? falhaAoGravar;
  final List<String> gravacoes = <String>[];

  Future<AnotacaoDaObra> ler({
    required String baseDir,
    required String id,
  }) async {
    if (falhaAoLer != null) throw falhaAoLer!;
    return AnotacaoDaObra(
      texto: texto,
      atualizadoEm: texto.isEmpty ? null : '2026-12-19T20:00:00Z',
      arquivoIlegivel: ilegivel,
    );
  }

  Future<void> salvar({
    required String baseDir,
    required String id,
    required String texto,
  }) async {
    if (falhaAoGravar != null) throw falhaAoGravar!;
    gravacoes.add(texto);
    this.texto = texto;
  }
}

Widget _cartao(
  _Disco disco, {
  Duration atraso = const Duration(milliseconds: 800),
}) => KentronApp(
  locale: const Locale('pt'),
  home: Scaffold(
    body: SingleChildScrollView(
      child: AnotacaoDaObraCard(
        obraId: 'obra-a',
        baseDir: '/tmp/biblioteca',
        ler: disco.ler,
        salvar: disco.salvar,
        atraso: atraso,
      ),
    ),
  ),
);

Future<void> _abrir(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('anotacao-cabecalho')));
  await tester.pumpAndSettle();
}

String _estado(WidgetTester tester) =>
    tester.widget<Text>(find.byKey(const Key('anotacao-estado'))).data!;

void main() {
  testWidgets(
    'obra sem anotação abre recolhida e vazia; ao abrir, só neste aparelho',
    (tester) async {
      final disco = _Disco();
      await tester.pumpWidget(_cartao(disco));
      await tester.pumpAndSettle();

      expect(find.text('Minhas anotações'), findsOneWidget);
      expect(
        find.byKey(const Key('anotacao-campo')),
        findsNothing,
        reason: 'recolhida',
      );

      await _abrir(tester);
      expect(find.byKey(const Key('anotacao-campo')), findsOneWidget);
      expect(
        find.text('Só neste aparelho. Não vai para a banda.'),
        findsOneWidget,
      );
      expect(_estado(tester), 'Salvo neste aparelho');
    },
  );

  testWidgets('obra com anotação abre aberta, com o texto', (tester) async {
    final disco = _Disco()..texto = 'Entrada suave no verso 2';
    await tester.pumpWidget(_cartao(disco));
    await tester.pumpAndSettle();
    expect(find.text('Entrada suave no verso 2'), findsOneWidget);
  });

  testWidgets('grava sozinha depois do atraso, uma vez só, com o texto final', (
    tester,
  ) async {
    final disco = _Disco();
    await tester.pumpWidget(_cartao(disco));
    await tester.pumpAndSettle();
    await _abrir(tester);

    await tester.enterText(find.byKey(const Key('anotacao-campo')), 'a');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.enterText(find.byKey(const Key('anotacao-campo')), 'ab');
    await tester.pump(const Duration(milliseconds: 300));
    expect(disco.gravacoes, isEmpty, reason: 'ainda dentro do atraso');
    expect(_estado(tester), 'Salvando…');

    await tester.pump(const Duration(milliseconds: 900));
    expect(disco.gravacoes, <String>[
      'ab',
    ], reason: 'uma gravação, com o texto final');
    expect(_estado(tester), 'Salvo neste aparelho');
  });

  testWidgets('sair da tela com texto pendente grava na saída', (tester) async {
    final disco = _Disco();
    await tester.pumpWidget(
      _cartao(disco, atraso: const Duration(seconds: 30)),
    );
    await tester.pumpAndSettle();
    await _abrir(tester);
    await tester.enterText(
      find.byKey(const Key('anotacao-campo')),
      'virada no 2º refrão',
    );
    await tester.pump();
    expect(disco.gravacoes, isEmpty);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    expect(disco.gravacoes, <String>['virada no 2º refrão']);
  });

  testWidgets('ir para segundo plano grava na hora', (tester) async {
    final disco = _Disco();
    await tester.pumpWidget(
      _cartao(disco, atraso: const Duration(seconds: 30)),
    );
    await tester.pumpAndSettle();
    await _abrir(tester);
    await tester.enterText(
      find.byKey(const Key('anotacao-campo')),
      'antes de minimizar',
    );
    await tester.pump();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();
    expect(disco.gravacoes, <String>['antes de minimizar']);
  });

  testWidgets('falha ao gravar avisa e o texto continua na tela', (
    tester,
  ) async {
    final disco = _Disco()..falhaAoGravar = Exception('disco cheio');
    await tester.pumpWidget(_cartao(disco));
    await tester.pumpAndSettle();
    await _abrir(tester);
    await tester.enterText(
      find.byKey(const Key('anotacao-campo')),
      'não pode sumir',
    );
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();

    // Duas vezes: a linha de estado do cartão E o SnackBar.
    expect(
      find.text('Não foi possível salvar a anotação. O texto continua aqui.'),
      findsNWidgets(2),
    );
    expect(
      _estado(tester),
      'Não foi possível salvar a anotação. O texto continua aqui.',
    );
    expect(
      find.text('não pode sumir'),
      findsOneWidget,
      reason: 'o texto fica na sessão',
    );
  });

  testWidgets('acima do limite não grava, não corta e diz quanto passou', (
    tester,
  ) async {
    final disco = _Disco();
    await tester.pumpWidget(_cartao(disco));
    await tester.pumpAndSettle();
    await _abrir(tester);
    final longo = 'x' * (limiteDaAnotacao + 5);
    await tester.enterText(find.byKey(const Key('anotacao-campo')), longo);
    await tester.pump(const Duration(seconds: 2));

    expect(disco.gravacoes, isEmpty, reason: 'recusada, não truncada');
    expect(
      _estado(tester),
      'Longa demais: 20005 de 20000 caracteres. Não foi salva.',
    );
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('anotacao-campo')))
          .controller!
          .text
          .length,
      limiteDaAnotacao + 5,
      reason: 'o texto colado não é cortado em silêncio',
    );
  });

  testWidgets('o limite conta pontos de código, não unidades UTF-16 (emoji)', (
    tester,
  ) async {
    final disco = _Disco();
    await tester.pumpWidget(_cartao(disco));
    await tester.pumpAndSettle();
    await _abrir(tester);
    // 20 000 emojis = 40 000 unidades UTF-16, mas só 20 000 caracteres.
    final noTeto = '🎸' * limiteDaAnotacao;
    await tester.enterText(find.byKey(const Key('anotacao-campo')), noTeto);
    await tester.pump(const Duration(seconds: 2));
    expect(disco.gravacoes.length, 1, reason: 'no teto, grava');
    expect(_estado(tester), 'Salvo neste aparelho');
  });

  testWidgets('se a leitura falha, o campo trava e nada é gravado por cima', (
    tester,
  ) async {
    final disco = _Disco()..falhaAoLer = Exception('versão mais nova');
    await tester.pumpWidget(
      _cartao(disco, atraso: const Duration(milliseconds: 10)),
    );
    await tester.pumpAndSettle();

    expect(
      find.text('Não foi possível abrir a anotação desta música.'),
      findsOneWidget,
    );
    expect(
      tester.widget<TextField>(find.byKey(const Key('anotacao-campo'))).enabled,
      isFalse,
    );
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    expect(disco.gravacoes, isEmpty, reason: 'nem na saída');
  });

  testWidgets('arquivo que estava ilegível: avisa que foi guardado ao lado', (
    tester,
  ) async {
    final disco = _Disco()..ilegivel = true;
    await tester.pumpWidget(_cartao(disco));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('anotacao-ilegivel')), findsOneWidget);
    expect(find.textContaining('guardado ao lado'), findsOneWidget);
  });

  group('no Estudo', () {
    late Directory raiz;
    setUp(
      () => raiz = Directory.systemTemp.createTempSync('kentron-anot-estudo-'),
    );
    tearDown(() {
      if (raiz.existsSync()) raiz.deleteSync(recursive: true);
    });

    Widget estudo({String? obraId, required _Disco disco}) => KentronApp(
      locale: const Locale('pt'),
      home: StudyPage(
        raiz: raiz.path,
        titulo: 'Espelhos Mágicos',
        mix: '/tmp/mix.wav',
        obraId: obraId,
        lerAnotacao: disco.ler,
        salvarAnotacao: disco.salvar,
        criarEngine: (_) => _MotorMudo(),
      ),
    );

    testWidgets('com obra, o cartão aparece', (tester) async {
      await tester.pumpWidget(estudo(obraId: 'obra-a', disco: _Disco()));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('anotacao-da-obra')), findsOneWidget);
    });

    testWidgets('sem obra, o cartão não aparece', (tester) async {
      await tester.pumpWidget(estudo(disco: _Disco()));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('anotacao-da-obra')), findsNothing);
    });
  });
}

/// Um motor que não toca nada: o Estudo só precisa dele para abrir.
class _MotorMudo implements PlayerEngine {
  @override
  Future<void> abrir(String caminho) async {}
  @override
  Future<void> tocar() async {}
  @override
  Future<void> pausar() async {}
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
  Stream<Duration> get posicao => const Stream<Duration>.empty();
  @override
  Stream<Duration?> get duracao => const Stream<Duration?>.empty();
  @override
  Stream<EstadoPlayer> get estado => const Stream<EstadoPlayer>.empty();
  @override
  Future<void> liberar() async {}
}
