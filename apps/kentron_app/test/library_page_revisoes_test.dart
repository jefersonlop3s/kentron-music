//! A biblioteca e o histórico da cifra (ADR-0040, fatia 3): colar sobre uma obra que
//! já existe guarda a cifra de antes e dá o toque para voltar; gerar a cifra da
//! gravação nunca troca a do músico; e o histórico abre pelo menu da obra.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/main.dart';
import 'package:kentron_app/src/design/kentron_widgets.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/rust/revisoes.dart';
import 'package:kentron_app/src/stage/banda_no_app.dart';
import 'package:kentron_app/src/stage/library_page.dart';
import 'package:material_ui/material_ui.dart';

import 'apoio_de_erro.dart';
import 'suporte/banda_falsa.dart';
import 'suporte/cifras_falsas.dart';
import 'suporte/leitor_de_cifra_falso.dart';
import 'suporte/resultado_da_cifra.dart';

const _botaoDaOferta = Key('oferta-enviar-a-banda');

void main() {
  late Directory temp;
  late List<String> usos;
  late int listagens;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('kentron-lib-revisoes');
    definirBibliotecaDirParaTeste(temp.path);
    usos = <String>[];
    listagens = 0;
  });

  tearDown(() async {
    definirBibliotecaDirParaTeste(null);
    if (temp.existsSync()) await temp.delete(recursive: true);
  });

  LibraryPage biblioteca({
    required List<SongSummary> atuais,
    required ResultadoDaCifra Function(String id) aoColar,
    Future<CifraDaGravacao> Function(String id)? gerar,
    Future<HistoricoDaCifra> Function({
      required String baseDir,
      required String id,
    })?
    listarRevisoes,
  }) => LibraryPage(
    listar: ({required String baseDir}) async {
      listagens++;
      return atuais;
    },
    escolherArquivo: () async => null,
    lerArquivo: (_) async => '',
    salvarCifra:
        ({
          required String baseDir,
          required String id,
          required String chordpro,
          OrigemDaCifra? origem,
        }) async => aoColar(id),
    salvarMusicXml:
        ({
          required String baseDir,
          required String id,
          required String fonte,
        }) async => resultadoDaPrimeira(id),
    leitor: leitorFalso(),
    tituloDe: (String _, {required bool musicXml}) async => 'Santo',
    usarRevisao:
        ({
          required String baseDir,
          required String id,
          required String rev,
        }) async {
          usos.add('$id:$rev');
          return const HistoricoDaCifra(
            revisoes: <RevisaoDaCifra>[],
            limite: 20,
          );
        },
    gerarCifraDaGravacao:
        gerar ??
        (_) async => (resultado: null, motivo: SemCifraDaGravacao.semAnalise),
    listarRevisoes:
        listarRevisoes ??
        ({required String baseDir, required String id}) async =>
            const HistoricoDaCifra(revisoes: <RevisaoDaCifra>[], limite: 20),
  );

  Future<void> montar(
    WidgetTester tester,
    Widget tela, {
    BandaDaTela? banda,
  }) async {
    await tester.pumpWidget(
      KentronApp(locale: const Locale('pt'), banda: banda, home: tela),
    );
    await tester.pumpAndSettle();
  }

  Future<void> colar(WidgetTester tester) async {
    await tester.tap(
      find.descendant(
        of: find.byType(KentronAppBar),
        matching: find.byIcon(Icons.add),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.text('Uma cifra copiada').last,
    );
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('colar-texto')),
      '{title: Santo}\n[C]Santo\n',
    );
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    // Já existe uma "Santo": a tela pergunta, e aqui é a mesma música.
    final mesma = find.byKey(const Key('colar-mesma'));
    if (mesma.evaluate().isNotEmpty) await tester.tap(mesma);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('colar-salvar')));
    await tester.pumpAndSettle();
  }

  Future<void> menuDaObra(WidgetTester tester, String item) async {
    await tester.tap(find.byTooltip('Ações').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text(item));
    await tester.pumpAndSettle();
  }

  BandaFalsa numaBanda() => BandaFalsa()
    ..papel = PapelNaBanda.membro
    ..nomeDaBanda = 'Louvor'
    ..minhaChave = 'aa11'
    ..cifras = CifrasFalsas();

  group('colar uma cifra sobre uma obra que já existe', () {
    testWidgets('a cifra de antes fica guardada, e o toque volta a ela', (
      tester,
    ) async {
      await montar(
        tester,
        biblioteca(
          atuais: <SongSummary>[obraDeTeste('santo', 'Santo', secoes: 1)],
          aoColar: (id) => resultadoDaTroca(id, anterior: 'rev-velha'),
        ),
      );
      final antes = listagens;
      await colar(tester);

      expect(
        find.text('A cifra de Santo foi trocada. A anterior ficou guardada.'),
        findsOneWidget,
      );
      expect(find.textContaining('importada'), findsNothing);
      expect(usos, isEmpty, reason: 'o aviso não move nada sozinho');

      await tester.tap(find.text('Voltar'));
      await tester.pumpAndSettle();

      expect(usos, <String>['santo:rev-velha']);
      expect(
        listagens,
        greaterThan(antes + 1),
        reason: 'a lista recarrega ao voltar',
      );
      expect(find.text('Voltou à cifra anterior.'), findsOneWidget);
    });

    testWidgets('o aviso vem uma vez só: depois dele não vem "importada"', (
      tester,
    ) async {
      await montar(
        tester,
        biblioteca(
          atuais: <SongSummary>[obraDeTeste('santo', 'Santo', secoes: 1)],
          aoColar: (id) => resultadoDaTroca(id),
        ),
      );
      await colar(tester);
      expect(find.textContaining('foi trocada'), findsOneWidget);

      // As barras entram uma de cada vez: se houvesse uma segunda, ela apareceria
      // quando a primeira se fosse (o relógio da barra só corre depois de ela entrar).
      await tester.pump(const Duration(seconds: 11));
      await tester.pump(const Duration(seconds: 11));
      await tester.pumpAndSettle();
      expect(find.textContaining('importada'), findsNothing);
      expect(find.byType(SnackBar), findsNothing);
    });

    testWidgets('colar o que já está em uso diz que já está, sem botão', (
      tester,
    ) async {
      await montar(
        tester,
        biblioteca(
          atuais: <SongSummary>[obraDeTeste('santo', 'Santo', secoes: 1)],
          aoColar: resultadoJaEmUso,
        ),
      );
      await colar(tester);
      expect(find.text('Essa cifra já é a que Santo usa.'), findsOneWidget);
      expect(find.byType(SnackBarAction), findsNothing);
    });

    testWidgets(
      'obra que só tinha a gravação: a cifra entra, a tela diz e a oferta '
      'segue a que passou a ser a em uso',
      (tester) async {
        final cifras = CifrasFalsas();
        await montar(
          tester,
          biblioteca(
            atuais: <SongSummary>[obraDeTeste('santo', 'Santo')],
            aoColar: resultadoDaPrimeira,
          ),
          banda: BandaFalsa()
            ..papel = PapelNaBanda.membro
            ..nomeDaBanda = 'Louvor'
            ..minhaChave = 'aa11'
            ..cifras = cifras,
        );
        await colar(tester);

        expect(find.text('Santo importada.'), findsOneWidget);
        expect(find.byKey(_botaoDaOferta), findsOneWidget);
        expect(cifras.chamadas, isEmpty, reason: 'oferecer não é enviar');
        await tester.tap(find.byKey(_botaoDaOferta));
        await tester.pumpAndSettle();
        expect(cifras.chamadas, <String>['obra:santo']);
      },
    );

    testWidgets('fora de uma banda, a obra que só tinha a gravação não ganha '
        'botão', (tester) async {
      await montar(
        tester,
        biblioteca(
          atuais: <SongSummary>[obraDeTeste('santo', 'Santo')],
          aoColar: resultadoDaPrimeira,
        ),
      );
      await colar(tester);
      expect(find.text('Santo importada.'), findsOneWidget);
      expect(find.byKey(_botaoDaOferta), findsNothing);
    });

    group('a oferta de enviar à banda segue a cifra em uso', () {
      testWidgets('trocar a cifra: o aviso leva o "Voltar" **e** a oferta, e '
          'cada toque faz só o seu', (tester) async {
        final cifras = CifrasFalsas();
        await montar(
          tester,
          biblioteca(
            atuais: <SongSummary>[obraDeTeste('santo', 'Santo', secoes: 1)],
            aoColar: (id) => resultadoDaTroca(id, anterior: 'rev-velha'),
          ),
          banda: BandaFalsa()
            ..papel = PapelNaBanda.membro
            ..nomeDaBanda = 'Louvor'
            ..minhaChave = 'aa11'
            ..cifras = cifras,
        );
        await colar(tester);

        expect(find.textContaining('foi trocada'), findsOneWidget);
        expect(find.text('Voltar'), findsOneWidget);
        expect(find.byKey(_botaoDaOferta), findsOneWidget);
        expect(cifras.chamadas, isEmpty);
        expect(usos, isEmpty);

        await tester.tap(find.byKey(_botaoDaOferta));
        await tester.pumpAndSettle();

        expect(cifras.chamadas, <String>['obra:santo']);
        expect(usos, isEmpty, reason: 'enviar não volta nada');
      });

      testWidgets('fora de uma banda a troca segue como sempre, sem oferta', (
        tester,
      ) async {
        await montar(
          tester,
          biblioteca(
            atuais: <SongSummary>[obraDeTeste('santo', 'Santo', secoes: 1)],
            aoColar: (id) => resultadoDaTroca(id),
          ),
        );
        await colar(tester);
        expect(find.textContaining('foi trocada'), findsOneWidget);
        expect(find.byKey(_botaoDaOferta), findsNothing);
      });

      testWidgets('o que já estava em uso não se oferece de novo', (
        tester,
      ) async {
        await montar(
          tester,
          biblioteca(
            atuais: <SongSummary>[obraDeTeste('santo', 'Santo', secoes: 1)],
            aoColar: resultadoJaEmUso,
          ),
          banda: numaBanda(),
        );
        await colar(tester);
        expect(find.text('Essa cifra já é a que Santo usa.'), findsOneWidget);
        expect(find.byKey(_botaoDaOferta), findsNothing);
      });
    });

    testWidgets('a obra nova segue como sempre: a frase e a oferta à banda', (
      tester,
    ) async {
      await montar(
        tester,
        biblioteca(atuais: const <SongSummary>[], aoColar: resultadoDaPrimeira),
        banda: numaBanda(),
      );
      await colar(tester);

      expect(find.text('Santo importada.'), findsOneWidget);
      expect(find.byKey(_botaoDaOferta), findsOneWidget);
      expect(find.byType(SnackBarAction), findsOneWidget);
    });
  });

  group('gerar a cifra da gravação', () {
    const obraSoComGravacao = SongSummary(
      id: 'santo',
      title: 'Santo',
      titulo: 'Santo',
      core: 'falso',
      sections: 0,
      chords: <String>[],
      temGravacao: true,
    );

    testWidgets('a primeira cifra da obra: a frase de sempre', (tester) async {
      await montar(
        tester,
        biblioteca(
          atuais: <SongSummary>[obraSoComGravacao],
          aoColar: resultadoDaPrimeira,
          gerar: (id) async =>
              (resultado: resultadoDaPrimeira(id), motivo: null),
        ),
      );
      await menuDaObra(tester, 'Gerar cifra da gravação');
      expect(find.text('Cifra gerada a partir da gravação'), findsOneWidget);
      expect(find.byType(SnackBarAction), findsNothing);
    });

    testWidgets('a gerada que ficou ao lado da do músico diz isso e dá o toque', (
      tester,
    ) async {
      await montar(
        tester,
        biblioteca(
          atuais: <SongSummary>[obraSoComGravacao],
          aoColar: resultadoDaPrimeira,
          gerar: (id) async =>
              (resultado: resultadoAoLado(id, rev: 'rev-g'), motivo: null),
        ),
      );
      await menuDaObra(tester, 'Gerar cifra da gravação');

      expect(
        find.text(
          'A cifra gerada de Santo ficou guardada ao lado. A sua continua em uso.',
        ),
        findsOneWidget,
      );
      expect(
        find.text('Cifra gerada a partir da gravação'),
        findsNothing,
        reason:
            'não diz que a cifra foi gerada para a obra como se fosse a dela',
      );
      await tester.tap(find.text('Usar a gerada'));
      await tester.pumpAndSettle();
      expect(usos, <String>['santo:rev-g']);
    });

    testWidgets('numa banda: a gerada ao lado não se oferece; ao passar a '
        'usá-la, a oferta aparece', (tester) async {
      final cifras = CifrasFalsas();
      await montar(
        tester,
        biblioteca(
          atuais: <SongSummary>[obraSoComGravacao],
          aoColar: resultadoDaPrimeira,
          gerar: (id) async =>
              (resultado: resultadoAoLado(id, rev: 'rev-g'), motivo: null),
        ),
        banda: BandaFalsa()
          ..papel = PapelNaBanda.membro
          ..nomeDaBanda = 'Louvor'
          ..minhaChave = 'aa11'
          ..cifras = cifras,
      );
      await menuDaObra(tester, 'Gerar cifra da gravação');
      expect(
        find.byKey(_botaoDaOferta),
        findsNothing,
        reason: 'a em uso é a do músico: nada novo a oferecer',
      );

      await tester.tap(find.text('Usar a gerada'));
      await tester.pumpAndSettle();

      expect(
        find.text(
          'A cifra gerada passou a ser a em uso. A sua ficou no histórico.',
        ),
        findsOneWidget,
      );
      expect(find.byKey(_botaoDaOferta), findsOneWidget);
      await tester.tap(find.byKey(_botaoDaOferta));
      await tester.pumpAndSettle();
      expect(cifras.chamadas, <String>['obra:santo']);
    });

    testWidgets('numa banda, a gerada que não deu em cifra não se oferece', (
      tester,
    ) async {
      final cifras = CifrasFalsas();
      await montar(
        tester,
        biblioteca(
          atuais: <SongSummary>[obraSoComGravacao],
          aoColar: resultadoDaPrimeira,
          gerar: (id) async => (resultado: resultadoSemCifra(id), motivo: null),
        ),
        banda: BandaFalsa()
          ..papel = PapelNaBanda.membro
          ..nomeDaBanda = 'Louvor'
          ..minhaChave = 'aa11'
          ..cifras = cifras,
      );
      await menuDaObra(tester, 'Gerar cifra da gravação');
      expect(find.text('Cifra gerada a partir da gravação'), findsOneWidget);
      expect(
        find.byKey(_botaoDaOferta),
        findsNothing,
        reason: 'não há cifra nova em uso para mandar',
      );
    });

    testWidgets('numa banda, a primeira cifra gerada (já em uso) se oferece', (
      tester,
    ) async {
      final cifras = CifrasFalsas();
      await montar(
        tester,
        biblioteca(
          atuais: <SongSummary>[obraSoComGravacao],
          aoColar: resultadoDaPrimeira,
          gerar: (id) async =>
              (resultado: resultadoDaPrimeira(id), motivo: null),
        ),
        banda: BandaFalsa()
          ..papel = PapelNaBanda.membro
          ..nomeDaBanda = 'Louvor'
          ..minhaChave = 'aa11'
          ..cifras = cifras,
      );
      await menuDaObra(tester, 'Gerar cifra da gravação');
      expect(find.text('Cifra gerada a partir da gravação'), findsOneWidget);
      expect(find.byKey(_botaoDaOferta), findsOneWidget);
    });

    testWidgets('sem gravação vinculada, a tela diz isso', (tester) async {
      await montar(
        tester,
        biblioteca(
          atuais: <SongSummary>[obraSoComGravacao],
          aoColar: resultadoDaPrimeira,
          gerar: (_) async =>
              (resultado: null, motivo: SemCifraDaGravacao.semGravacao),
        ),
      );
      await menuDaObra(tester, 'Gerar cifra da gravação');
      expect(
        find.text('Esta obra não tem gravação vinculada.'),
        findsOneWidget,
      );
      expect(find.text('Não há análise salva desta gravação'), findsNothing);
    });

    testWidgets('sem análise salva, a tela diz isso', (tester) async {
      await montar(
        tester,
        biblioteca(
          atuais: <SongSummary>[obraSoComGravacao],
          aoColar: resultadoDaPrimeira,
          gerar: (_) async =>
              (resultado: null, motivo: SemCifraDaGravacao.semAnalise),
        ),
      );
      await menuDaObra(tester, 'Gerar cifra da gravação');
      expect(find.text('Não há análise salva desta gravação'), findsOneWidget);
      expect(find.text('Esta obra não tem gravação vinculada.'), findsNothing);
    });

    testWidgets('se a geração falha, a falha aparece', (tester) async {
      await montar(
        tester,
        biblioteca(
          atuais: <SongSummary>[obraSoComGravacao],
          aoColar: resultadoDaPrimeira,
          gerar: (_) async => throw StateError('disco cheio'),
        ),
      );
      await menuDaObra(tester, 'Gerar cifra da gravação');
      expect(
        find.textContaining('Não foi possível gerar a cifra'),
        findsOneWidget,
      );
      await esperarDetalheDoErro(tester, 'disco cheio');
    });
  });

  group('o histórico no menu da obra', () {
    testWidgets(
      'abre a tela do histórico da obra e recarrega a lista ao voltar',
      (tester) async {
        String? idPedido;
        await montar(
          tester,
          biblioteca(
            atuais: <SongSummary>[obraDeTeste('santo', 'Santo', secoes: 2)],
            aoColar: resultadoDaPrimeira,
            listarRevisoes:
                ({required String baseDir, required String id}) async {
                  idPedido = id;
                  return const HistoricoDaCifra(
                    revisoes: <RevisaoDaCifra>[
                      RevisaoDaCifra(
                        rev: 'r1',
                        origem: OrigemDaCifra.colada,
                        fixa: false,
                        pendente: false,
                        emUso: true,
                      ),
                    ],
                    emUso: 'r1',
                    limite: 20,
                  );
                },
          ),
        );
        final antes = listagens;
        await menuDaObra(tester, 'Histórico da cifra');

        expect(idPedido, 'santo');
        expect(find.text('1 de 20 revisões guardadas'), findsOneWidget);
        expect(find.text('Colada'), findsOneWidget);

        await tester.tap(find.byIcon(Icons.arrow_back));
        await tester.pumpAndSettle();
        expect(
          listagens,
          greaterThan(antes),
          reason: 'usar outra revisão muda a obra',
        );
      },
    );

    testWidgets(
      'obra sem cifra não tem histórico a mostrar: o item não aparece',
      (tester) async {
        await montar(
          tester,
          biblioteca(
            atuais: <SongSummary>[obraDeTeste('santo', 'Santo')],
            aoColar: resultadoDaPrimeira,
          ),
        );
        await tester.tap(find.byTooltip('Ações').first);
        await tester.pumpAndSettle();
        expect(find.text('Histórico da cifra'), findsNothing);
        expect(find.text('Remover'), findsOneWidget, reason: 'o menu abriu');
      },
    );
  });
}
