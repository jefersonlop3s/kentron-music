//! O que a banda tocou (E-016 F5.4): por período, sem contar evento que ainda não
//! chegou, com a última vez e um toque para pôr no próximo evento. Hermético; a
//! conta do núcleo é provada em `bridge_test.dart`.

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/main.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/agenda_editor_page.dart';
import 'package:kentron_app/src/stage/biblioteca_dir.dart';
import 'package:kentron_app/src/stage/uso_page.dart';
import 'package:material_ui/material_ui.dart';

import 'apoio_de_erro.dart';
import 'suporte/palco_de_teste.dart';

ObraDoRelatorio _obra(
  String id,
  String titulo,
  List<String> datas, {
  int semData = 0,
  String? veredito,
  bool fichaDoUsuario = false,
  bool naBiblioteca = true,
  List<VersaoDaObra> versoes = const <VersaoDaObra>[],
}) => ObraDoRelatorio(
  id: id,
  titulo: titulo,
  execucoes: datas.length + semData,
  versoes: versoes,
  datas: datas,
  veredito: veredito,
  publica: false,
  fichaDoUsuario: fichaDoUsuario,
  naBiblioteca: naBiblioteca,
);

RelatorioDeUso _relatorio(List<ObraDoRelatorio> obras) => RelatorioDeUso(
  eventos: 9,
  execucoes: 9,
  obrasDistintas: obras.length,
  publicas: 0,
  semFicha: 0,
  obras: obras,
  core: 'falso 0.0.0',
);

/// Hoje é 26 de dezembro; o próximo evento é dia 27.
final _hoje = DateTime(2026, 12, 26, 9);

final _uso = _relatorio(<ObraDoRelatorio>[
  _obra(
    'mare',
    'Maré de Terra',
    <String>['2026-08-02', '2026-10-04', '2026-12-13', '2026-12-20'],
    veredito: 'domínio público desde 2018',
    versoes: const <VersaoDaObra>[
      VersaoDaObra(versao: 'versão do coral', vezes: 1),
      VersaoDaObra(versao: '(versão não declarada)', vezes: 3),
    ],
  ),
  // Hoje e amanhã ainda não aconteceram.
  _obra('rio', 'Rio de Quinta', <String>[
    '2026-11-01',
    '2026-12-26',
    '2026-12-27',
  ]),
  _obra('porto', 'Porto do Sul', <String>['2026-10-04'], semData: 1),
  _obra('serra', 'Serra', <String>['2026-01-11']),
  _obra('nova', 'Nova', <String>['2026-12-27']),
]);

const _proximo = EventoAgenda(
  id: 'culto',
  nome: 'Culto de domingo',
  data: '2026-12-27',
  execucoes: <ExecucaoAgenda>[
    ExecucaoAgenda(
      songId: 'rio',
      titulo: 'Rio de Quinta',
      atribuicoes: <AtribuicaoAgenda>[],
    ),
  ],
  participantes: <ParticipanteAgenda>[],
  core: 'falso',
);

void main() {
  setUpAll(carregarFontesDoPalco);

  Future<void> abrir(
    WidgetTester tester, {
    RelatorioDeUso? relatorio,
    CarregarRelatorio? carregar,
    List<EventoAgenda>? agenda,
    Future<List<SongSummary>> Function(String)? biblioteca,
    Future<void> Function(String, Rect?)? compartilhar,
    AbrirFichaDeDireitos? fichaPagina,
    Size tamanho = const Size(393, 1100),
  }) async {
    tester.view.physicalSize = tamanho;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      KentronApp(
        locale: const Locale('pt'),
        home: UsoPage(
          diretorioBase: '/tmp/biblioteca',
          carregar: carregar ?? (_, _) async => relatorio ?? _uso,
          carregarAgenda: ({required baseDir}) async =>
              agenda ?? <EventoAgenda>[_proximo],
          carregarBiblioteca: biblioteca ?? (_) async => const <SongSummary>[],
          compartilhar: compartilhar ?? (_, _) async {},
          relogio: () => _hoje,
          fichaPagina: fichaPagina,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder k(String chave) => find.byKey(Key(chave));
  Finder chaveDeValor(String chave) => find.byKey(ValueKey<String>(chave));

  test('o período corta pela data, e evento que não passou não conta', () {
    Map<String, int> vezes(PeriodoDeUso periodo) => <String, int>{
      for (final musica in musicasTocadas(_uso, periodo, _hoje))
        musica.obra.id: musica.vezes,
    };
    expect(vezes(PeriodoDeUso.trintaDias), <String, int>{'mare': 2});
    expect(vezes(PeriodoDeUso.tresMeses), <String, int>{
      'mare': 3,
      'porto': 1,
      'rio': 1,
    });
    expect(vezes(PeriodoDeUso.tudo), <String, int>{
      'mare': 4,
      'porto': 2,
      'rio': 1,
      'serra': 1,
    });
    final rio = musicasTocadas(
      _uso,
      PeriodoDeUso.tudo,
      _hoje,
    ).firstWhere((musica) => musica.obra.id == 'rio');
    expect(rio.ultima, DateTime(2026, 11));
  });

  testWidgets('uma linha por música, com as vezes e a última data', (
    tester,
  ) async {
    await abrir(tester);
    expect(find.text('O que a banda tocou'), findsOneWidget);
    expect(find.text('3 músicas, 5 vezes no total'), findsOneWidget);
    expect(find.text('3× · 20/12'), findsOneWidget);
    expect(find.text('1× · 01/11'), findsOneWidget);
    expect(find.text('Nova'), findsNothing);
    expect(find.textContaining('não declarada'), findsNothing);
    expect(
      tester.getSize(find.byType(SegmentedButton<PeriodoDeUso>)).height,
      greaterThanOrEqualTo(48),
    );
    final barras = tester
        .widgetList<LinearProgressIndicator>(
          find.byType(LinearProgressIndicator),
        )
        .map((barra) => barra.value)
        .toList();
    expect(barras, <double>[1, 1 / 3, 1 / 3]);

    await tester.tap(k('uso-trintaDias'));
    await tester.pumpAndSettle();
    expect(find.text('2× · 20/12'), findsOneWidget);
    expect(find.text('1 música, 2 vezes no total'), findsOneWidget);
  });

  testWidgets('a versão e os direitos ficam a um toque', (tester) async {
    await abrir(tester);
    expect(find.text('domínio público desde 2018'), findsNothing);
    await tester.tap(chaveDeValor('uso-musica-mare'));
    await tester.pumpAndSettle();
    expect(find.text('domínio público desde 2018'), findsOneWidget);
    expect(find.text('1× versão do coral'), findsOneWidget);
    expect(find.textContaining('não declarada'), findsNothing);
    await tester.tap(chaveDeValor('uso-musica-porto'));
    await tester.pumpAndSettle();
    expect(find.text('domínio público desde 2018'), findsNothing);
    expect(find.text('Sem ficha de direitos'), findsOneWidget);
  });

  testWidgets('as fichas que faltam cabem numa linha', (tester) async {
    await abrir(tester);
    expect(find.text('3 músicas sem ficha de direitos'), findsOneWidget);
    expect(k('uso-sem-ficha-lista'), findsNothing);
    await tester.ensureVisible(k('uso-sem-ficha'));
    await tester.tap(k('uso-sem-ficha'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('uso-sem-ficha-lista')), findsOneWidget);
    expect(k('uso-sem-ficha-porto'), findsOneWidget);
    expect(k('uso-sem-ficha-rio'), findsOneWidget);
    expect(k('uso-sem-ficha-mare'), findsNothing);
    expect(k('uso-completar-porto'), findsOneWidget);
  });

  testWidgets('Completar abre a ficha e recarrega depois de salvar', (
    tester,
  ) async {
    var cargas = 0;
    String? recebeuId;
    String? recebeuTitulo;
    await abrir(
      tester,
      carregar: (_, _) async {
        cargas++;
        return _uso;
      },
      fichaPagina: ({required baseDir, required id, required titulo}) {
        recebeuId = id;
        recebeuTitulo = titulo;
        return Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                key: const Key('ficha-fake-salvar'),
                onPressed: () => Navigator.of(context).pop(true),
                child: const Text('salvar'),
              ),
            ),
          ),
        );
      },
    );
    await tester.ensureVisible(k('uso-sem-ficha'));
    await tester.tap(k('uso-sem-ficha'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(k('uso-completar-porto'));
    await tester.tap(k('uso-completar-porto'));
    await tester.pumpAndSettle();
    expect(recebeuId, 'porto');
    expect(recebeuTitulo, 'Porto do Sul');
    expect(cargas, 1);
    await tester.tap(k('ficha-fake-salvar'));
    await tester.pumpAndSettle();
    expect(cargas, 2);
  });

  testWidgets('música removida fica no histórico e não oferece Completar', (
    tester,
  ) async {
    await abrir(
      tester,
      relatorio: _relatorio(<ObraDoRelatorio>[
        _obra('porto', 'Porto do Sul', <String>[
          '2026-12-20',
        ], naBiblioteca: false),
      ]),
    );
    await tester.ensureVisible(k('uso-sem-ficha'));
    await tester.tap(k('uso-sem-ficha'));
    await tester.pumpAndSettle();
    expect(k('uso-sem-ficha-porto'), findsOneWidget);
    expect(find.text('Removida da biblioteca'), findsOneWidget);
    expect(k('uso-completar-porto'), findsNothing);
  });

  testWidgets('ficha preenchida pelo usuário mostra o veredito e Editar', (
    tester,
  ) async {
    await abrir(
      tester,
      relatorio: _relatorio(<ObraDoRelatorio>[
        _obra(
          'porto',
          'Porto do Sul',
          <String>['2026-12-20'],
          veredito: 'domínio público (vida de Fulano (1900) + 70 anos)',
          fichaDoUsuario: true,
        ),
      ]),
    );
    await tester.tap(chaveDeValor('uso-musica-porto'));
    await tester.pumpAndSettle();
    expect(
      find.text('domínio público (vida de Fulano (1900) + 70 anos)'),
      findsOneWidget,
    );
    expect(k('uso-editar-ficha-porto'), findsOneWidget);
    expect(find.text('Sem ficha de direitos'), findsNothing);
  });

  testWidgets('paradas há mais tempo, da mais antiga, com a data por extenso', (
    tester,
  ) async {
    await abrir(tester);
    expect(find.text('última vez em 11 de janeiro'), findsOneWidget);
    expect(find.text('última vez em 4 de outubro'), findsOneWidget);
    // “Rio de Quinta” está parada, mas já entrou no próximo evento.
    expect(chaveDeValor('uso-parada-rio'), findsNothing);
    expect(chaveDeValor('uso-parada-mare'), findsNothing);
    expect(
      tester.getTopLeft(chaveDeValor('uso-parada-serra')).dy,
      lessThan(tester.getTopLeft(chaveDeValor('uso-parada-porto')).dy),
    );
  });

  testWidgets('“Pôr na próxima” abre o evento com a música, por salvar', (
    tester,
  ) async {
    await abrir(
      tester,
      biblioteca: (_) async => <SongSummary>[
        const SongSummary(
          id: 'porto',
          title: 'Porto do Sul',
          titulo: 'Porto do Sul',
          key: 'G',
          sections: 1,
          chords: <String>[],
          temGravacao: false,
          core: 'falso',
        ),
      ],
    );
    await tester.tap(chaveDeValor('uso-por-porto'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    final editor = tester.widget<AgendaEditorPage>(
      find.byType(AgendaEditorPage),
    );
    expect(editor.evento!.id, 'culto');
    expect(editor.acrescentar!.id, 'porto');
  });

  testWidgets('sem próximo evento, o botão não aparece', (tester) async {
    await abrir(tester, agenda: const <EventoAgenda>[]);
    expect(find.text('última vez em 4 de outubro'), findsOneWidget);
    expect(find.text('Pôr na próxima'), findsNothing);
  });

  testWidgets('música que sumiu da biblioteca avisa em vez de calar', (
    tester,
  ) async {
    await abrir(tester);
    await tester.tap(chaveDeValor('uso-por-porto'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Não deu para abrir o próximo evento.'), findsOneWidget);
  });

  testWidgets('compartilha o que está na tela', (tester) async {
    String? mensagem;
    await abrir(tester, compartilhar: (texto, _) async => mensagem = texto);
    await tester.tap(k('uso-compartilhar'));
    await tester.pumpAndSettle();
    expect(
      mensagem,
      'O que a banda tocou (3 meses)\n'
      '3× Maré de Terra\n1× Porto do Sul\n1× Rio de Quinta',
    );
  });

  testWidgets('muitas músicas: dez primeiro, as outras a um toque', (
    tester,
  ) async {
    await abrir(
      tester,
      relatorio: _relatorio(<ObraDoRelatorio>[
        for (var i = 10; i < 25; i++)
          _obra('m$i', 'Música $i', <String>['2026-12-20']),
      ]),
    );
    expect(find.text('Música 19'), findsOneWidget);
    expect(find.text('Música 20'), findsNothing);
    await tester.tap(k('uso-ver-todas'));
    await tester.pumpAndSettle();
    expect(find.text('Música 20'), findsOneWidget);
    expect(k('uso-ver-todas'), findsNothing);
  });

  testWidgets('período sem nada diz isso e deixa trocar', (tester) async {
    await abrir(
      tester,
      relatorio: _relatorio(<ObraDoRelatorio>[
        _obra('porto', 'Porto do Sul', <String>['2026-01-04']),
      ]),
    );
    expect(
      find.text('A banda não tocou nenhuma música neste período.'),
      findsOneWidget,
    );
    expect(k('uso-compartilhar'), findsNothing);
    await tester.tap(k('uso-tudo'));
    await tester.pumpAndSettle();
    expect(find.text('1× · 04/01'), findsOneWidget);
  });

  testWidgets('agenda só com o que vem é o vazio, e diz por quê', (
    tester,
  ) async {
    await abrir(
      tester,
      relatorio: _relatorio(<ObraDoRelatorio>[
        _obra('nova', 'Nova', <String>['2026-12-27']),
      ]),
    );
    expect(find.textContaining('Nenhum evento passou ainda.'), findsOneWidget);
  });

  testWidgets('pede ao núcleo com o diretório e o ano do relógio', (
    tester,
  ) async {
    final resposta = Completer<RelatorioDeUso>();
    final pedidos = <(String, int)>[];
    tester.view.physicalSize = const Size(393, 851);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      KentronApp(
        locale: const Locale('pt'),
        home: UsoPage(
          carregar: (dir, ano) {
            pedidos.add((dir, ano));
            return resposta.future;
          },
          carregarAgenda: ({required baseDir}) async => throw StateError('x'),
          relogio: () => _hoje,
        ),
      ),
    );
    await tester.pump();
    expect(pedidos, <(String, int)>[(bibliotecaDir(), 2026)]);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    resposta.complete(_uso);
    await tester.pumpAndSettle();
    // A agenda falhou: o relatório aparece igual, sem o botão.
    expect(find.text('Maré de Terra'), findsOneWidget);
    expect(find.text('Pôr na próxima'), findsNothing);
  });

  testWidgets('o erro do núcleo aparece em vez de virar relatório vazio', (
    tester,
  ) async {
    await abrir(
      tester,
      carregar: (_, _) async => throw StateError('missing file: library.json'),
    );
    expect(
      find.text('Não foi possível ler o que a banda tocou.'),
      findsOneWidget,
    );
    await esperarDetalheDaArea(tester, 'missing file: library.json');
    expect(find.textContaining('Nenhum evento passou'), findsNothing);
  });

  testWidgets('cabe no menor celular, com a letra em 200%', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await abrir(tester, tamanho: const Size(360, 640));
    await tester.drag(find.byType(ListView), const Offset(0, -900));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
