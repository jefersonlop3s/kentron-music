//! A tela do histórico da cifra (ADR-0040, fatia 3): lista as revisões e deixa o
//! músico usar uma, compará-la com a em uso, fixá-la e apagá-la. A ponte é um
//! dublê em memória; o que se prova é o que a **tela** mostra e pede.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/main.dart';
import 'package:kentron_app/src/rust/revisoes.dart';
import 'package:kentron_app/src/stage/biblioteca_dir.dart';
import 'package:kentron_app/src/stage/revisoes_da_cifra_page.dart';
import 'package:material_ui/material_ui.dart';

import 'apoio_de_erro.dart';

RevisaoDaCifra _rev(
  String rev, {
  OrigemDaCifra origem = OrigemDaCifra.colada,
  String? autor,
  String? em = '2026-12-15T12:30:00Z',
  String? rotulo,
  bool fixa = false,
  bool pendente = false,
  bool emUso = false,
  String? pai,
}) => RevisaoDaCifra(
  rev: rev,
  pai: pai,
  origem: origem,
  autor: autor,
  em: em,
  rotulo: rotulo,
  fixa: fixa,
  pendente: pendente,
  emUso: emUso,
);

/// A ponte em memória: guarda as revisões e responde como a de verdade.
class _Ponte {
  _Ponte(this.revisoes, {this.textos = const <String, String>{}});

  List<RevisaoDaCifra> revisoes;
  final Map<String, String> textos;
  final List<String> chamadas = <String>[];
  Object? falhaAoListar;
  Object? falhaAoMudar;
  String? baseDirVisto;
  String? idVisto;

  String? get emUso {
    for (final r in revisoes) {
      if (r.emUso) return r.rev;
    }
    return null;
  }

  HistoricoDaCifra get historico =>
      HistoricoDaCifra(revisoes: revisoes, emUso: emUso, limite: 20);

  Future<HistoricoDaCifra> listar({
    required String baseDir,
    required String id,
  }) async {
    baseDirVisto = baseDir;
    idVisto = id;
    if (falhaAoListar != null) throw falhaAoListar!;
    return historico;
  }

  Future<String> ler({
    required String baseDir,
    required String id,
    required String rev,
  }) async {
    chamadas.add('ler:$rev');
    return textos[rev] ?? '';
  }

  void _falhar() {
    if (falhaAoMudar != null) throw falhaAoMudar!;
  }

  Future<HistoricoDaCifra> usar({
    required String baseDir,
    required String id,
    required String rev,
  }) async {
    chamadas.add('usar:$rev');
    _falhar();
    revisoes = <RevisaoDaCifra>[
      for (final r in revisoes)
        _rev(
          r.rev,
          origem: r.origem,
          autor: r.autor,
          em: r.em,
          rotulo: r.rotulo,
          fixa: r.fixa,
          pendente: r.pendente,
          emUso: r.rev == rev,
          pai: r.pai,
        ),
    ];
    return historico;
  }

  Future<HistoricoDaCifra> manter({
    required String baseDir,
    required String id,
    required String rev,
  }) async {
    chamadas.add('manter:$rev');
    _falhar();
    revisoes = <RevisaoDaCifra>[
      for (final r in revisoes)
        _rev(
          r.rev,
          origem: r.origem,
          autor: r.autor,
          em: r.em,
          rotulo: r.rotulo,
          fixa: r.fixa,
          pendente: r.rev == rev ? false : r.pendente,
          emUso: r.emUso,
          pai: r.pai,
        ),
    ];
    return historico;
  }

  Future<HistoricoDaCifra> fixar({
    required String baseDir,
    required String id,
    required String rev,
    required bool fixa,
  }) async {
    chamadas.add('fixar:$rev:$fixa');
    _falhar();
    revisoes = <RevisaoDaCifra>[
      for (final r in revisoes)
        _rev(
          r.rev,
          origem: r.origem,
          autor: r.autor,
          em: r.em,
          rotulo: r.rotulo,
          fixa: r.rev == rev ? fixa : r.fixa,
          pendente: r.pendente,
          emUso: r.emUso,
          pai: r.pai,
        ),
    ];
    return historico;
  }

  Future<HistoricoDaCifra> apagar({
    required String baseDir,
    required String id,
    required String rev,
  }) async {
    chamadas.add('apagar:$rev');
    _falhar();
    revisoes = revisoes.where((r) => r.rev != rev).toList();
    return historico;
  }
}

void main() {
  late Directory temp;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('kentron-revisoes');
    definirBibliotecaDirParaTeste(temp.path);
  });

  tearDown(() async {
    definirBibliotecaDirParaTeste(null);
    if (temp.existsSync()) await temp.delete(recursive: true);
  });

  Future<void> abrir(WidgetTester tester, _Ponte ponte) async {
    tester.view.physicalSize = const Size(900, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      KentronApp(
        locale: const Locale('pt'),
        home: RevisoesDaCifraPage(
          obraId: 'santo',
          titulo: 'Santo',
          listar: ponte.listar,
          ler: ponte.ler,
          usar: ponte.usar,
          manter: ponte.manter,
          fixar: ponte.fixar,
          apagar: ponte.apagar,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> menu(WidgetTester tester, String rev, String item) async {
    await tester.tap(find.byKey(ValueKey<String>('acoes-$rev')));
    await tester.pumpAndSettle();
    await tester.tap(find.text(item));
    await tester.pumpAndSettle();
  }

  List<RevisaoDaCifra> tres() => <RevisaoDaCifra>[
    _rev('r1', origem: OrigemDaCifra.anterior, em: null),
    _rev(
      'r2',
      origem: OrigemDaCifra.arquivo,
      autor: 'ana',
      rotulo: 'domingo de manhã',
      fixa: true,
      pai: 'r1',
    ),
    _rev('r3', origem: OrigemDaCifra.digitada, emUso: true, pai: 'r2'),
  ];

  group('a lista', () {
    testWidgets(
      'mostra a obra, a contagem e cada revisão com origem, quem e quando',
      (tester) async {
        final ponte = _Ponte(tres());
        await abrir(tester, ponte);

        expect(
          ponte.idVisto,
          'santo',
          reason: 'pede o histórico da obra certa',
        );
        expect(ponte.baseDirVisto, temp.path);
        expect(find.text('Santo'), findsOneWidget);
        expect(find.text('3 de 20 revisões guardadas'), findsOneWidget);
        expect(find.text('De antes do histórico'), findsOneWidget);
        expect(find.text('Importada de arquivo'), findsOneWidget);
        expect(find.text('Digitada'), findsOneWidget);
        expect(find.text('domingo de manhã'), findsOneWidget);
        expect(find.textContaining('por ana'), findsOneWidget);
        expect(
          find.textContaining('este aparelho'),
          findsNWidgets(2),
          reason: 'sem autor declarado, a revisão é deste aparelho',
        );
        expect(
          find.textContaining('sem data'),
          findsOneWidget,
          reason: 'a de antes do histórico não tem data',
        );
        expect(find.textContaining('2026'), findsNWidgets(2));
      },
    );

    testWidgets('autor vazio ou em branco é este aparelho, não "por "', (
      tester,
    ) async {
      await abrir(
        tester,
        _Ponte(<RevisaoDaCifra>[
          _rev('r1', autor: ''),
          _rev('r2', autor: '   ', emUso: true),
        ]),
      );
      expect(find.textContaining('este aparelho'), findsNWidgets(2));
      expect(find.textContaining('por '), findsNothing);
    });

    testWidgets('sem revisão em uso não há com o que comparar', (tester) async {
      await abrir(tester, _Ponte(<RevisaoDaCifra>[_rev('r1'), _rev('r2')]));
      await tester.tap(find.byKey(const ValueKey<String>('acoes-r1')));
      await tester.pumpAndSettle();
      expect(find.text('Usar esta'), findsOneWidget);
      expect(find.text('Comparar com a em uso'), findsNothing);
    });

    testWidgets('a mais nova vem primeiro', (tester) async {
      await abrir(tester, _Ponte(tres()));
      final y3 = tester
          .getTopLeft(find.byKey(const ValueKey<String>('revisao-r3')))
          .dy;
      final y2 = tester
          .getTopLeft(find.byKey(const ValueKey<String>('revisao-r2')))
          .dy;
      final y1 = tester
          .getTopLeft(find.byKey(const ValueKey<String>('revisao-r1')))
          .dy;
      expect(y3, lessThan(y2));
      expect(y2, lessThan(y1));
    });

    testWidgets('etiquetas: em uso, fixada e a da banda que espera o músico', (
      tester,
    ) async {
      await abrir(
        tester,
        _Ponte(<RevisaoDaCifra>[
          _rev('r1', fixa: true),
          _rev(
            'r2',
            origem: OrigemDaCifra.banda,
            pendente: true,
            autor: 'bb22',
          ),
          _rev('r3', emUso: true),
        ]),
      );
      expect(find.text('Em uso'), findsOneWidget);
      expect(find.text('Fixada'), findsOneWidget);
      expect(find.text('Da banda, esperando você'), findsOneWidget);
      expect(find.text('Recebida da banda'), findsOneWidget);
      expect(find.textContaining('por bb22'), findsOneWidget);
    });

    testWidgets('cada origem tem o seu nome', (tester) async {
      await abrir(
        tester,
        _Ponte(<RevisaoDaCifra>[
          for (final (i, o) in OrigemDaCifra.values.indexed)
            _rev('r$i', origem: o, emUso: i == 0),
        ]),
      );
      for (final nome in <String>[
        'De antes do histórico',
        'Digitada',
        'Colada',
        'Importada de arquivo',
        'Gerada da gravação',
        'Recebida da banda',
        'Importada do MusicXML',
      ]) {
        expect(find.text(nome), findsOneWidget, reason: nome);
      }
    });

    testWidgets('sem histórico ainda: diz quando ele começa, sem contagem', (
      tester,
    ) async {
      await abrir(tester, _Ponte(<RevisaoDaCifra>[]));
      expect(
        find.text(
          'O histórico desta cifra começa na próxima vez que você a trocar.',
        ),
        findsOneWidget,
      );
      expect(find.textContaining('revisões guardadas'), findsNothing);
    });

    testWidgets('se a ponte falha, o erro aparece e dá para tentar de novo', (
      tester,
    ) async {
      final ponte = _Ponte(tres())..falhaAoListar = StateError('sem permissão');
      await abrir(tester, ponte);
      await esperarDetalheDoErro(tester, 'sem permissão');
      expect(find.byKey(const ValueKey<String>('revisao-r3')), findsNothing);

      ponte.falhaAoListar = null;
      await tester.tap(find.text('Tentar novamente'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey<String>('revisao-r3')), findsOneWidget);
    });
  });

  group('usar uma revisão', () {
    testWidgets('a escolhida passa a ser a em uso e a tela diz', (
      tester,
    ) async {
      final ponte = _Ponte(tres());
      await abrir(tester, ponte);
      await menu(tester, 'r1', 'Usar esta');

      expect(ponte.chamadas, <String>['usar:r1']);
      expect(
        find.text(
          'A revisão escolhida passou a ser a em uso. A anterior continua no histórico.',
        ),
        findsOneWidget,
      );
      // Só uma etiqueta "Em uso", agora na r1.
      expect(find.text('Em uso'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey<String>('revisao-r1')),
          matching: find.text('Em uso'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('a que já está em uso não oferece usar nem comparar', (
      tester,
    ) async {
      await abrir(tester, _Ponte(tres()));
      await tester.tap(find.byKey(const ValueKey<String>('acoes-r3')));
      await tester.pumpAndSettle();
      expect(find.text('Usar esta'), findsNothing);
      expect(find.text('Comparar com a em uso'), findsNothing);
      expect(find.text('Fixar'), findsOneWidget);
    });

    testWidgets(
      'se a ponte recusa, o erro aparece e a lista fica como estava',
      (tester) async {
        final ponte = _Ponte(tres())
          ..falhaAoMudar = StateError('revisão sumiu');
        await abrir(tester, ponte);
        await menu(tester, 'r1', 'Usar esta');

        await esperarDetalheDoErro(tester, 'revisão sumiu');
        expect(
          find.descendant(
            of: find.byKey(const ValueKey<String>('revisao-r3')),
            matching: find.text('Em uso'),
          ),
          findsOneWidget,
          reason: 'a r3 continua em uso',
        );
      },
    );
  });

  group('manter a minha', () {
    testWidgets(
      'a pendente oferece manter, tira a etiqueta e não troca a em uso',
      (tester) async {
        final ponte = _Ponte(<RevisaoDaCifra>[
          _rev('r1', origem: OrigemDaCifra.anterior),
          _rev(
            'r2',
            origem: OrigemDaCifra.banda,
            pendente: true,
            autor: 'bb22',
          ),
          _rev('r3', origem: OrigemDaCifra.digitada, emUso: true),
        ]);
        await abrir(tester, ponte);
        expect(
          find.descendant(
            of: find.byKey(const ValueKey<String>('revisao-r2')),
            matching: find.text('Da banda, esperando você'),
          ),
          findsOneWidget,
        );

        await menu(tester, 'r2', 'Manter a minha');

        expect(ponte.chamadas, <String>['manter:r2']);
        expect(
          find.descendant(
            of: find.byKey(const ValueKey<String>('revisao-r2')),
            matching: find.text('Da banda, esperando você'),
          ),
          findsNothing,
        );
        expect(
          find.descendant(
            of: find.byKey(const ValueKey<String>('revisao-r3')),
            matching: find.text('Em uso'),
          ),
          findsOneWidget,
          reason: 'a cifra do músico continua em uso',
        );
        expect(
          find.text('Mantive a sua. A da banda continua no histórico.'),
          findsOneWidget,
        );
      },
    );

    testWidgets('a revisão que não está pendente não oferece manter', (
      tester,
    ) async {
      await abrir(tester, _Ponte(tres()));
      await tester.tap(find.byKey(const ValueKey<String>('acoes-r1')));
      await tester.pumpAndSettle();
      expect(find.text('Manter a minha'), findsNothing);
    });
  });

  group('fixar e soltar', () {
    testWidgets('fixar pede fixa = true e a etiqueta aparece', (tester) async {
      final ponte = _Ponte(tres());
      await abrir(tester, ponte);
      await menu(tester, 'r1', 'Fixar');
      expect(ponte.chamadas, <String>['fixar:r1:true']);
      expect(find.text('Revisão fixada.'), findsOneWidget);
      expect(find.text('Fixada'), findsNWidgets(2));
    });

    testWidgets('a fixa oferece soltar, e soltar pede fixa = false', (
      tester,
    ) async {
      final ponte = _Ponte(tres());
      await abrir(tester, ponte);
      await tester.tap(find.byKey(const ValueKey<String>('acoes-r2')));
      await tester.pumpAndSettle();
      expect(find.text('Fixar'), findsNothing);
      await tester.tap(find.text('Soltar'));
      await tester.pumpAndSettle();
      expect(ponte.chamadas, <String>['fixar:r2:false']);
      expect(find.text('Revisão solta.'), findsOneWidget);
      expect(find.text('Fixada'), findsNothing);
    });
  });

  group('apagar', () {
    testWidgets('pede confirmação, e cancelar não apaga', (tester) async {
      final ponte = _Ponte(tres());
      await abrir(tester, ponte);
      await menu(tester, 'r1', 'Apagar');

      expect(find.text('Apagar esta revisão?'), findsOneWidget);
      expect(
        find.text(
          'Ela sai do histórico e não dá para recuperar. A cifra em uso não muda.',
        ),
        findsOneWidget,
      );
      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();

      expect(ponte.chamadas, isEmpty);
      expect(find.byKey(const ValueKey<String>('revisao-r1')), findsOneWidget);
    });

    testWidgets('confirmar apaga e a revisão some da lista', (tester) async {
      final ponte = _Ponte(tres());
      await abrir(tester, ponte);
      await menu(tester, 'r1', 'Apagar');
      await tester.tap(find.widgetWithText(FilledButton, 'Apagar'));
      await tester.pumpAndSettle();

      expect(ponte.chamadas, <String>['apagar:r1']);
      expect(find.byKey(const ValueKey<String>('revisao-r1')), findsNothing);
      expect(find.text('Revisão apagada.'), findsOneWidget);
      expect(find.text('2 de 20 revisões guardadas'), findsOneWidget);
    });

    testWidgets('a em uso não se apaga e diz por quê', (tester) async {
      final ponte = _Ponte(tres());
      await abrir(tester, ponte);
      await tester.tap(find.byKey(const ValueKey<String>('acoes-r3')));
      await tester.pumpAndSettle();
      expect(
        find.text('A cifra em uso não se apaga. Use outra antes.'),
        findsOneWidget,
      );
      await tester.tap(find.text('Apagar'));
      await tester.pumpAndSettle();
      expect(find.text('Apagar esta revisão?'), findsNothing);
      expect(ponte.chamadas, isEmpty);
    });

    testWidgets('a fixa não se apaga e diz por quê', (tester) async {
      final ponte = _Ponte(tres());
      await abrir(tester, ponte);
      await tester.tap(find.byKey(const ValueKey<String>('acoes-r2')));
      await tester.pumpAndSettle();
      expect(find.text('Solte a revisão antes de apagá-la.'), findsOneWidget);
      await tester.tap(find.text('Apagar'));
      await tester.pumpAndSettle();
      expect(find.text('Apagar esta revisão?'), findsNothing);
      expect(ponte.chamadas, isEmpty);
    });

    testWidgets('se a ponte recusa, o erro aparece e a revisão continua', (
      tester,
    ) async {
      final ponte = _Ponte(tres())..falhaAoMudar = StateError('está em uso');
      await abrir(tester, ponte);
      await menu(tester, 'r1', 'Apagar');
      await tester.tap(find.widgetWithText(FilledButton, 'Apagar'));
      await tester.pumpAndSettle();

      await esperarDetalheDoErro(tester, 'está em uso');
      expect(find.byKey(const ValueKey<String>('revisao-r1')), findsOneWidget);
    });
  });

  group('comparar', () {
    testWidgets('mostra o que sai e o que entra em relação à em uso', (
      tester,
    ) async {
      final ponte = _Ponte(
        tres(),
        textos: <String, String>{
          'r3': '{title: Santo}\n[C]Santo\n[G]Santo\n',
          'r1': '{title: Santo}\n[D]Santo\n[G]Santo\n',
        },
      );
      await abrir(tester, ponte);
      await menu(tester, 'r1', 'Comparar com a em uso');

      expect(ponte.chamadas, <String>[
        'ler:r3',
        'ler:r1',
      ], reason: 'lê a em uso (antes) e a escolhida (depois)');
      expect(find.text('O que muda'), findsOneWidget);
      expect(
        find.text(
          'O que sai (−) e o que entra (+) se você usar esta revisão no lugar da em uso.',
        ),
        findsOneWidget,
      );
      expect(find.text('− [C]Santo'), findsOneWidget);
      expect(find.text('+ [D]Santo'), findsOneWidget);
      expect(find.text('  {title: Santo}'), findsOneWidget);
      expect(find.text('  [G]Santo'), findsOneWidget);
    });

    testWidgets('duas cifras com as mesmas linhas dizem isso', (tester) async {
      final ponte = _Ponte(
        tres(),
        textos: <String, String>{'r3': 'a\nb\n', 'r1': 'a\nb\n'},
      );
      await abrir(tester, ponte);
      await menu(tester, 'r1', 'Comparar com a em uso');
      expect(find.text('As duas cifras têm as mesmas linhas.'), findsOneWidget);
    });

    testWidgets('"Usar esta" na comparação usa a revisão e volta à lista', (
      tester,
    ) async {
      final ponte = _Ponte(
        tres(),
        textos: <String, String>{'r3': 'a\n', 'r1': 'b\n'},
      );
      await abrir(tester, ponte);
      await menu(tester, 'r1', 'Comparar com a em uso');
      await tester.tap(find.widgetWithText(FilledButton, 'Usar esta'));
      await tester.pumpAndSettle();

      expect(ponte.chamadas, <String>['ler:r3', 'ler:r1', 'usar:r1']);
      expect(find.text('O que muda'), findsNothing);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey<String>('revisao-r1')),
          matching: find.text('Em uso'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('voltar da comparação sem usar não move nada', (tester) async {
      final ponte = _Ponte(
        tres(),
        textos: <String, String>{'r3': 'a\n', 'r1': 'b\n'},
      );
      await abrir(tester, ponte);
      await menu(tester, 'r1', 'Comparar com a em uso');
      await tester.tap(find.byIcon(Icons.arrow_back));
      await tester.pumpAndSettle();

      expect(ponte.chamadas, <String>['ler:r3', 'ler:r1']);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey<String>('revisao-r3')),
          matching: find.text('Em uso'),
        ),
        findsOneWidget,
      );
    });
  });
}
