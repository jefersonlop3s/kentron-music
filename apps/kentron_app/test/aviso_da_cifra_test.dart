//! O aviso depois de gravar uma cifra (ADR-0040, fatia 3): o que a tela diz e o
//! toque que desfaz, decididos **só** pelo `ResultadoDaCifra` do escritor.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/main.dart';
import 'package:kentron_app/src/rust/revisoes.dart';
import 'package:kentron_app/src/stage/aviso_da_cifra.dart';
import 'package:kentron_app/src/stage/biblioteca_dir.dart';
import 'package:material_ui/material_ui.dart';

import 'apoio_de_erro.dart';
import 'suporte/resultado_da_cifra.dart';

void main() {
  group('avisoDaGravacao (o que cada resultado quer dizer)', () {
    test('a primeira cifra da obra: nada a desfazer', () {
      expect(
        avisoDaGravacao(resultadoDaPrimeira('santo')),
        const AvisoDaCifra(SituacaoDaGravacao.primeira),
      );
    });

    test('a cifra trocada: o toque volta à anterior', () {
      expect(
        avisoDaGravacao(resultadoDaTroca('santo', anterior: 'rev-velha')),
        const AvisoDaCifra(SituacaoDaGravacao.trocada, 'rev-velha'),
      );
    });

    test('a gerada que ficou ao lado: o toque passa a usá-la', () {
      expect(
        avisoDaGravacao(resultadoAoLado('santo', rev: 'rev-g')),
        const AvisoDaCifra(SituacaoDaGravacao.aoLado, 'rev-g'),
      );
    });

    test('o texto que já era a em uso: nada mudou', () {
      expect(
        avisoDaGravacao(resultadoJaEmUso('santo')),
        const AvisoDaCifra(SituacaoDaGravacao.jaEmUso),
      );
    });

    test('sem cifra: só os dados mudaram', () {
      expect(
        avisoDaGravacao(resultadoSemCifra('santo')),
        const AvisoDaCifra(SituacaoDaGravacao.semCifra),
      );
    });

    test('voltar a uma revisão antiga que já existia também é "trocada"', () {
      // O texto colado era o de uma revisão guardada: o núcleo só a adota
      // (`repetida`), e a em uso de antes ainda tem de poder voltar.
      final r = ResultadoDaCifra(
        resumo: obraDeTeste('santo', 'Santo', secoes: 1),
        efeito: EfeitoDaGravacao.repetida,
        rev: 'rev-antiga',
        emUso: true,
        tinhaCifra: true,
        revAnterior: 'rev-que-estava',
      );
      expect(
        avisoDaGravacao(r),
        const AvisoDaCifra(SituacaoDaGravacao.trocada, 'rev-que-estava'),
      );
    });

    test(
      'a repetida que ficou ao lado continua "ao lado", não "já em uso"',
      () {
        final r = ResultadoDaCifra(
          resumo: obraDeTeste('santo', 'Santo', secoes: 1),
          efeito: EfeitoDaGravacao.repetida,
          rev: 'rev-g',
          emUso: false,
          tinhaCifra: true,
        );
        expect(
          avisoDaGravacao(r),
          const AvisoDaCifra(SituacaoDaGravacao.aoLado, 'rev-g'),
        );
      },
    );

    test('sem cifra vale antes de tudo, mesmo sem revisão em uso', () {
      // `emUso` é falso nesse efeito; sem a ordem certa viraria "ao lado".
      expect(
        avisoDaGravacao(resultadoSemCifra('santo')).situacao,
        SituacaoDaGravacao.semCifra,
      );
    });
  });

  group('mostrarAvisoDaGravacao (o rodapé e o toque)', () {
    late Directory temp;
    late List<({String baseDir, String id, String rev})> usos;
    late int recarregou;
    late bool? disse;

    setUp(() async {
      temp = await Directory.systemTemp.createTemp('kentron-aviso');
      definirBibliotecaDirParaTeste(temp.path);
      usos = <({String baseDir, String id, String rev})>[];
      recarregou = 0;
      disse = null;
    });

    tearDown(() async {
      definirBibliotecaDirParaTeste(null);
      if (temp.existsSync()) await temp.delete(recursive: true);
    });

    Future<HistoricoDaCifra> usar({
      required String baseDir,
      required String id,
      required String rev,
    }) async {
      usos.add((baseDir: baseDir, id: id, rev: rev));
      return const HistoricoDaCifra(revisoes: <RevisaoDaCifra>[], limite: 20);
    }

    Future<void> montar(
      WidgetTester tester,
      ResultadoDaCifra resultado, {
      UsarRevisaoDaCifra? usarFalso,
    }) async {
      await tester.pumpWidget(
        KentronApp(
          locale: const Locale('pt'),
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => disse = mostrarAvisoDaGravacao(
                  context,
                  resultado: resultado,
                  id: 'santo',
                  titulo: 'Santo',
                  aoMudar: () async => recarregou++,
                  usar: usarFalso ?? usar,
                ),
                child: const Text('avisar'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('avisar'));
      // A barra entra animando: o toque só acerta o botão depois de ela assentar.
      await tester.pumpAndSettle();
    }

    testWidgets('trocada: diz o que ficou guardado e o toque volta', (
      tester,
    ) async {
      await montar(tester, resultadoDaTroca('santo', anterior: 'rev-velha'));

      expect(disse, isTrue);
      expect(
        find.text('A cifra de Santo foi trocada. A anterior ficou guardada.'),
        findsOneWidget,
      );
      expect(usos, isEmpty, reason: 'avisar não move nada sozinho');

      await tester.tap(find.text('Voltar'));
      await tester.pumpAndSettle();

      expect(usos, hasLength(1));
      expect(usos.single.id, 'santo');
      expect(
        usos.single.rev,
        'rev-velha',
        reason: 'volta à revisão que estava em uso, não à nova',
      );
      expect(usos.single.baseDir, temp.path);
      expect(recarregou, 1, reason: 'a lista da biblioteca é recarregada');
      expect(find.text('Voltou à cifra anterior.'), findsOneWidget);
    });

    testWidgets('ao lado: diz que a sua continua em uso e o toque usa a gerada', (
      tester,
    ) async {
      await montar(tester, resultadoAoLado('santo', rev: 'rev-g'));

      expect(disse, isTrue);
      expect(
        find.text(
          'A cifra gerada de Santo ficou guardada ao lado. A sua continua em uso.',
        ),
        findsOneWidget,
      );
      expect(
        find.textContaining('foi trocada'),
        findsNothing,
        reason: 'a do músico não foi trocada',
      );

      await tester.tap(find.text('Usar a gerada'));
      await tester.pumpAndSettle();

      expect(usos.single.rev, 'rev-g');
      expect(recarregou, 1);
      expect(
        find.text(
          'A cifra gerada passou a ser a em uso. A sua ficou no histórico.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('já em uso: só diz, sem botão', (tester) async {
      await montar(tester, resultadoJaEmUso('santo'));

      expect(disse, isTrue);
      expect(find.text('Essa cifra já é a que Santo usa.'), findsOneWidget);
      expect(find.byType(SnackBarAction), findsNothing);
    });

    testWidgets(
      'a primeira cifra e a obra sem cifra não avisam: a tela segue',
      (tester) async {
        await montar(tester, resultadoDaPrimeira('santo'));
        expect(disse, isFalse);
        expect(find.byType(SnackBar), findsNothing);

        await montar(tester, resultadoSemCifra('santo'));
        expect(disse, isFalse);
        expect(find.byType(SnackBar), findsNothing);
      },
    );

    testWidgets('se voltar falha, o erro aparece e a lista não é recarregada', (
      tester,
    ) async {
      await montar(
        tester,
        resultadoDaTroca('santo'),
        usarFalso:
            ({
              required String baseDir,
              required String id,
              required String rev,
            }) async => throw StateError('revisão sumiu'),
      );
      await tester.tap(find.text('Voltar'));
      await tester.pumpAndSettle();

      await esperarDetalheDoErro(tester, 'revisão sumiu');
      expect(recarregou, 0);
      expect(find.text('Voltou à cifra anterior.'), findsNothing);
    });

    testWidgets('o toque chega depois de a tela que avisou ter fechado', (
      tester,
    ) async {
      // A tela de baixo tem o próprio `Scaffold`: é nele que a barra fica quando
      // a que avisou se vai (na biblioteca é assim).
      await tester.pumpWidget(
        KentronApp(
          locale: const Locale('pt'),
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => Scaffold(
                      body: Builder(
                        builder: (context) => TextButton(
                          onPressed: () {
                            mostrarAvisoDaGravacao(
                              context,
                              resultado: resultadoDaTroca(
                                'santo',
                                anterior: 'rev-velha',
                              ),
                              id: 'santo',
                              titulo: 'Santo',
                              usar: usar,
                            );
                            Navigator.of(context).pop();
                          },
                          child: const Text('avisar e fechar'),
                        ),
                      ),
                    ),
                  ),
                ),
                child: const Text('abrir'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('abrir'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('avisar e fechar'));
      await tester.pumpAndSettle();
      expect(find.text('avisar e fechar'), findsNothing);

      await tester.tap(find.text('Voltar'));
      await tester.pumpAndSettle();

      expect(usos.single.rev, 'rev-velha');
      expect(find.text('Voltou à cifra anterior.'), findsOneWidget);
    });
  });
}
