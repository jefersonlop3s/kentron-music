//! A tela do histórico da cifra (ADR-0040, fatia 3): lista as revisões e deixa o
//! músico usar uma, compará-la com a em uso, fixá-la e apagá-la. A ponte é um
//! dublê em memória; o que se prova é o que a **tela** mostra e pede.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/main.dart';
import 'package:kentron_app/src/rust/revisoes.dart';
import 'package:kentron_app/src/stage/biblioteca_dir.dart';
import 'package:kentron_app/src/stage/linha_da_cifra.dart';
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
  String? falhaAoLer;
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
    if (falhaAoLer == rev) throw StateError('não abre: $rev');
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
          agora: () => DateTime(2026, 12, 17, 12),
        ),
      ),
    );
    await tester.pumpAndSettle();
    // A tela lê todas as versões para dizer o que mudou em cada uma.
    ponte.chamadas.clear();
  }

  Future<void> tocar(WidgetTester tester, String chave) async {
    await tester.ensureVisible(find.byKey(ValueKey<String>(chave)));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ValueKey<String>(chave)));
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
      'mostra a música e cada versão com quando, origem e quem',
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
        expect(find.text('Versões da cifra'), findsOneWidget);
        expect(
          find.textContaining('O app guarda as 20 últimas versões.'),
          findsOneWidget,
        );
        expect(find.textContaining('3 de 20'), findsNothing);
        expect(find.text('A que já existia'), findsOneWidget);
        expect(find.textContaining('Importada de arquivo · '), findsOneWidget);
        expect(find.textContaining('Digitada · '), findsOneWidget);
        expect(find.text('domingo de manhã'), findsOneWidget);
        expect(find.textContaining('por ana'), findsOneWidget);
        expect(
          find.textContaining('este aparelho'),
          findsNWidgets(2),
          reason: 'sem autor declarado, a revisão é deste aparelho',
        );
        // 15 de dezembro de 2026 foi uma terça-feira, dois dias antes.
        expect(find.textContaining('Terça-feira, '), findsNWidgets(2));
        expect(find.textContaining('2026'), findsNothing);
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
      expect(find.text('Usar esta'), findsNWidgets(2));
      expect(find.text('Comparar'), findsNothing);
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
      expect(find.text('Recebida da banda · por bb22'), findsOneWidget);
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
        'A que já existia',
        'Digitada',
        'Colada',
        'Importada de arquivo',
        'Gerada da gravação',
        'Recebida da banda',
        'Importada do MusicXML',
      ]) {
        expect(find.text('$nome · este aparelho'), findsOneWidget, reason: nome);
      }
    });

    testWidgets('sem histórico ainda: diz quando ele começa, sem contagem', (
      tester,
    ) async {
      await abrir(tester, _Ponte(<RevisaoDaCifra>[]));
      expect(
        find.text(
          'As versões desta cifra aparecem aqui na próxima vez que você a trocar.',
        ),
        findsOneWidget,
      );
      expect(find.textContaining('últimas versões'), findsNothing);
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
      await tocar(tester, 'usar-r1');

      expect(ponte.chamadas, <String>['usar:r1']);
      expect(
        find.text(
          'Pronto: esta versão está em uso. A anterior continua guardada.',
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
      expect(find.byKey(const ValueKey<String>('usar-r3')), findsNothing);
      expect(find.byKey(const ValueKey<String>('comparar-r3')), findsNothing);
      // As outras duas têm os dois à vista, sem abrir menu.
      expect(find.text('Voltar para esta'), findsNWidgets(2));
      expect(find.text('Comparar'), findsNWidgets(2));
      await tester.tap(find.byKey(const ValueKey<String>('acoes-r3')));
      await tester.pumpAndSettle();
      expect(find.text('Fixar'), findsOneWidget);
    });

    testWidgets(
      'se a ponte recusa, o erro aparece e a lista fica como estava',
      (tester) async {
        final ponte = _Ponte(tres())
          ..falhaAoMudar = StateError('revisão sumiu');
        await abrir(tester, ponte);
        await tocar(tester, 'usar-r1');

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

        await tocar(tester, 'manter-r2');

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
          find.text('Mantive a sua. A da banda continua nas versões.'),
          findsOneWidget,
        );
      },
    );

    testWidgets('a revisão que não está pendente não oferece manter', (
      tester,
    ) async {
      await abrir(tester, _Ponte(tres()));
      expect(find.text('Manter a minha'), findsNothing);
    });
  });

  group('fixar e soltar', () {
    testWidgets('fixar pede fixa = true e a etiqueta aparece', (tester) async {
      final ponte = _Ponte(tres());
      await abrir(tester, ponte);
      await menu(tester, 'r1', 'Fixar');
      expect(ponte.chamadas, <String>['fixar:r1:true']);
      expect(find.text('Versão fixada.'), findsOneWidget);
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
      expect(find.text('Versão solta.'), findsOneWidget);
      expect(find.text('Fixada'), findsNothing);
    });
  });

  group('apagar', () {
    testWidgets('pede confirmação, e cancelar não apaga', (tester) async {
      final ponte = _Ponte(tres());
      await abrir(tester, ponte);
      await menu(tester, 'r1', 'Apagar');

      expect(find.text('Apagar esta versão?'), findsOneWidget);
      expect(
        find.text(
          'Não dá para recuperar depois. A cifra em uso não muda.',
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
      expect(find.text('Versão apagada.'), findsOneWidget);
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
      expect(find.text('Apagar esta versão?'), findsNothing);
      expect(ponte.chamadas, isEmpty);
    });

    testWidgets('a fixa não se apaga e diz por quê', (tester) async {
      final ponte = _Ponte(tres());
      await abrir(tester, ponte);
      await tester.tap(find.byKey(const ValueKey<String>('acoes-r2')));
      await tester.pumpAndSettle();
      expect(find.text('Solte a versão antes de apagá-la.'), findsOneWidget);
      await tester.tap(find.text('Apagar'));
      await tester.pumpAndSettle();
      expect(find.text('Apagar esta versão?'), findsNothing);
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

  const emUso =
      '{key: G}\n{title: Santo}\n\n[Refrão]\n[C]Santo é o [G]dia\n[G]Vem ver\n';
  const velha =
      '{key: G}\n{title: Santo}\n\n[Refrão]\n[D]Santo é o [G]dia\n[G]Vem ver\n';
  _Ponte comTextos() => _Ponte(
    tres(),
    textos: <String, String>{
      'r1': velha,
      'r2': velha.replaceFirst('key: G', 'key: A'),
      'r3': emUso,
    },
  );

  group('o que mudou, em palavras', () {
    testWidgets('cada versão diz o que mudou em relação à anterior', (
      tester,
    ) async {
      await abrir(tester, comTextos());
      Finder na(String rev, String frase) => find.descendant(
        of: find.byKey(ValueKey<String>('revisao-$rev')),
        matching: find.text(frase),
      );
      expect(na('r1', 'Primeira versão'), findsOneWidget);
      expect(na('r2', 'Tom de G para A'), findsOneWidget);
      expect(
        na('r3', 'Tom de A para G · Refrão: 1 acorde trocado'),
        findsOneWidget,
      );
      expect(find.textContaining('['), findsNothing);
      expect(find.textContaining('{'), findsNothing);
    });

    testWidgets('mais de duas mudanças: duas frases e quantas faltam', (
      tester,
    ) async {
      await abrir(
        tester,
        _Ponte(
          <RevisaoDaCifra>[_rev('r1'), _rev('r2', pai: 'r1', emUso: true)],
          textos: <String, String>{
            'r1': '{key: G}\n{tempo: 90}\n[Verso]\num\n\n[Refrão]\ndois\n',
            'r2': '{key: A}\n{tempo: 80}\n[Verso]\n[C]um\n\n[Refrão]\n[D]dois\n',
          },
        ),
      );
      expect(
        find.text('Tom de G para A · Andamento de 90 para 80 · e mais 2 mudanças'),
        findsOneWidget,
      );
    });

    testWidgets('a versão que não se lê fica sem a frase, e a lista aparece', (
      tester,
    ) async {
      // A r3 partiu da r1, não da vizinha: a r2 ilegível não a atrapalha.
      final ponte = comTextos()
        ..falhaAoLer = 'r2'
        ..revisoes = <RevisaoDaCifra>[
          ...tres().take(2),
          _rev('r3', emUso: true, pai: 'r1'),
        ];
      await abrir(tester, ponte);
      expect(find.byType(Card), findsNWidgets(3));
      expect(find.text('Primeira versão'), findsOneWidget);
      expect(find.text('Refrão: 1 acorde trocado'), findsOneWidget);
      expect(find.textContaining('Tom de'), findsNothing);
      await tocar(tester, 'comparar-r2');
      await esperarDetalheDoErro(tester, 'não abre: r2');
    });
  });

  group('comparar', () {
    testWidgets('diz em frases e desenha só a linha que mudou', (tester) async {
      await abrir(tester, comTextos());
      await tocar(tester, 'comparar-r1');

      expect(find.text('O que muda'), findsOneWidget);
      expect(find.text('Refrão: 1 acorde trocado'), findsOneWidget);
      expect(find.byKey(const ValueKey<String>('linha-saiu-0-0')), findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('linha-entrou-0-0')),
        findsOneWidget,
      );
      LinhasDaCifra em(String chave) => tester.widget<LinhasDaCifra>(
        find.descendant(
          of: find.byKey(ValueKey<String>(chave)),
          matching: find.byType(LinhasDaCifra),
        ),
      );
      expect(em('linha-saiu-0-0').linhas.single.chords.first.chord, 'C');
      expect(em('linha-entrou-0-0').linhas.single.chords.first.chord, 'D');

      await tester.tap(find.text('Ver a cifra inteira'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<LinhasDaCifra>(find.byType(LinhasDaCifra)).linhas,
        hasLength(2),
      );
      await tester.tap(find.text('Ver só o que muda'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey<String>('linha-saiu-0-0')), findsOneWidget);
    });

    testWidgets('várias linhas e partes mudadas aparecem todas', (
      tester,
    ) async {
      await abrir(
        tester,
        _Ponte(
          tres(),
          textos: <String, String>{
            'r3': emUso,
            'r1':
                '[Refrão]\n[D]Santo é o [G]dia\n[A]Vem ver\n\n[Ponte]\n[C]Ô ô\n',
          },
        ),
      );
      await tocar(tester, 'comparar-r1');
      expect(tester.takeException(), isNull);
      expect(find.byIcon(Icons.remove), findsNWidgets(2));
      expect(find.byIcon(Icons.add), findsNWidgets(3));
      expect(find.text('Parte nova: Ponte'), findsOneWidget);
    });

    testWidgets('duas versões iguais dizem isso', (tester) async {
      await abrir(
        tester,
        _Ponte(tres(), textos: <String, String>{'r3': emUso, 'r1': emUso}),
      );
      await tocar(tester, 'comparar-r1');
      expect(find.text('As duas versões são iguais.'), findsOneWidget);
    });

    testWidgets('“Voltar para esta” na comparação usa a versão e volta', (
      tester,
    ) async {
      final ponte = comTextos();
      await abrir(tester, ponte);
      await tocar(tester, 'comparar-r1');
      await tester.tap(find.widgetWithText(FilledButton, 'Voltar para esta'));
      await tester.pumpAndSettle();

      expect(ponte.chamadas, <String>['usar:r1']);
      expect(find.text('O que muda'), findsNothing);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey<String>('revisao-r1')),
          matching: find.text('Em uso'),
        ),
        findsOneWidget,
      );
      // A que ficou para a frente não se “volta” a ela.
      expect(find.text('Usar esta'), findsNWidgets(2));
    });

    testWidgets('voltar da comparação sem usar não move nada', (tester) async {
      final ponte = comTextos();
      await abrir(tester, ponte);
      await tocar(tester, 'comparar-r1');
      await tester.tap(find.byIcon(Icons.arrow_back));
      await tester.pumpAndSettle();

      expect(ponte.chamadas, isEmpty);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey<String>('revisao-r3')),
          matching: find.text('Em uso'),
        ),
        findsOneWidget,
      );
    });

    for (final (tamanho, letra) in <(Size, double)>[
      (const Size(360, 640), 1),
      (const Size(375, 667), 2),
      (const Size(1440, 900), 1),
    ]) {
      testWidgets('cabe em $tamanho, letra a $letra', (tester) async {
        final ponte = comTextos();
        await abrir(tester, ponte);
        tester.view.physicalSize = tamanho;
        tester.platformDispatcher.textScaleFactorTestValue = letra;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.byKey(const ValueKey<String>('comparar-r1')),
          200,
        );
        await tocar(tester, 'comparar-r1');
        expect(
          find.byKey(const Key('comparacao-usar')).hitTestable(),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      });
    }
  });
}
