//! A Início com acervo: widgets da Biblioteca e da Agenda, falhas fail-loud e
//! o estado vazio preservado (Importar áudio continua sendo a ação principal).
import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/main.dart';
import 'package:kentron_app/src/rust/banda.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/evento_da_agenda_page.dart';
import 'package:kentron_app/src/stage/home_page.dart';
import 'package:kentron_app/src/stage/ultimas_abertas.dart';
import 'package:material_ui/material_ui.dart';

import 'apoio_de_erro.dart';
import 'suporte/banda_falsa.dart';

SongSummary _obra(
  String id,
  String titulo, {
  String? artista,
  String? tom,
  double? bpm,
  bool audio = false,
}) => SongSummary(
  id: id,
  title: titulo,
  titulo: titulo,
  artist: artista,
  key: tom,
  bpm: bpm,
  sections: 2,
  chords: const <String>['C', 'G'],
  core: 'kentron_ffi',
  temGravacao: audio,
);

EventoAgenda _evento(
  String id,
  String nome,
  String? data, {
  String? tipo,
  int musicas = 2,
  List<ParticipanteAgenda> participantes = const <ParticipanteAgenda>[],
}) => EventoAgenda(
  id: id,
  nome: nome,
  data: data,
  tipo: tipo,
  execucoes: List<ExecucaoAgenda>.generate(
    musicas,
    (i) => ExecucaoAgenda(
      songId: 's$i',
      titulo: 'Música $i',
      atribuicoes: const <AtribuicaoAgenda>[],
    ),
  ),
  participantes: participantes,
  core: 'kentron_ffi',
);

Widget _app({
  Future<List<SongSummary>> Function({required String baseDir})? biblioteca,
  Future<List<EventoAgenda>> Function({required String baseDir})? agenda,
  Widget Function()? abrirImportar,
  DateTime Function()? relogio,
  BandaFalsa? banda,
  UltimasAbertas? abertas,
  int semCifra = 0,
}) => KentronApp(
  locale: const Locale('pt'),
  banda: banda,
  home: HomePage(
    diretorioBase: '/tmp',
    relogio: relogio ?? () => DateTime(2026, 12, 10, 9),
    carregarBiblioteca:
        biblioteca ??
        ({required String baseDir}) async => const <SongSummary>[],
    carregarAgenda:
        agenda ?? ({required String baseDir}) async => const <EventoAgenda>[],
    abrirBiblioteca: () => const Scaffold(body: Text('tela biblioteca fake')),
    abrirAgenda: () => const Scaffold(body: Text('tela agenda fake')),
    abrirImportar:
        abrirImportar ?? () => const Scaffold(body: Text('tela importar fake')),
    abrirBackup: () => const Scaffold(body: Text('tela backup fake')),
    abrirBanda: () => const Scaffold(body: Text('tela banda fake')),
    abrirCifra: (musicas, id, _) =>
        Scaffold(body: Text('cifra $id de ${musicas.length}')),
    abrirEstudo:
        (
          context, {
          required String id,
          required String titulo,
          Duration comecarEm = Duration.zero,
        }) => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) =>
                Scaffold(body: Text('estudo $id em ${comecarEm.inSeconds}')),
          ),
        ),
    abertas: abertas ?? UltimasAbertas(),
    carregarTabela:
        ({required String baseDir, required String eventoId}) async =>
            TabelaDaAgenda(
              eventoId: eventoId,
              eventoNome: eventoId,
              linhas: <LinhaDaTabelaAgenda>[
                for (var i = 0; i < 2; i++)
                  LinhaDaTabelaAgenda(
                    indice: i + 1,
                    songId: 's$i',
                    titulo: 'Música $i',
                    temCifra: i >= semCifra,
                    temGravacao: false,
                    links: const LinksDaObra(),
                  ),
              ],
              core: 'kentron_ffi',
            ),
  ),
);

void main() {
  testWidgets('sem acervo nem agenda, mantém a saudação e Importar áudio', (
    tester,
  ) async {
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();
    expect(find.text('Bem-vindo ao Kentron Music Hub'), findsOneWidget);
    expect(find.text('Importar áudio'), findsOneWidget);
    expect(find.byKey(const Key('home-biblioteca')), findsNothing);
    expect(find.byKey(const Key('home-agenda')), findsNothing);
  });

  Future<List<SongSummary>> tresObras({required String baseDir}) async =>
      <SongSummary>[
        _obra('a', 'Rua da Estação', audio: true),
        _obra('b', 'Rio de Quinta'),
        _obra('c', 'Maré de Terra'),
      ];

  Future<List<EventoAgenda>> tresEventos({required String baseDir}) async =>
      <EventoAgenda>[
        _evento('ev1', 'Culto de domingo', '2026-12-20', tipo: 'culto'),
        _evento('ev2', 'Ensaio de quarta', '2026-12-16', tipo: 'ensaio'),
        _evento('ev3', 'Vigília', '2026-12-31', tipo: 'evento'),
      ];

  Future<void> tocarEm(WidgetTester tester, Finder alvo) async {
    await tester.ensureVisible(alvo);
    await tester.pumpAndSettle();
    await tester.tap(alvo);
    await tester.pumpAndSettle();
  }

  Future<void> voltar(WidgetTester tester) async {
    tester.state<NavigatorState>(find.byType(Navigator).first).pop();
    await tester.pumpAndSettle();
  }

  testWidgets('o próximo evento em destaque, o seguinte embaixo', (
    tester,
  ) async {
    await tester.pumpWidget(_app(biblioteca: tresObras, agenda: tresEventos));
    await tester.pumpAndSettle();

    expect(
      find.descendant(
        of: find.byKey(const Key('home-proximo')),
        matching: find.text('Ensaio de quarta'),
      ),
      findsOneWidget,
      reason: 'o próximo é o de data mais perto, não o primeiro da lista',
    );
    expect(find.byKey(const Key('home-evento-ev1')), findsOneWidget);
    expect(find.text('Vigília'), findsNothing);
    expect(find.byKey(const Key('agenda-proximo-palco')), findsOneWidget);
  });

  testWidgets('o toque no evento abre aquele evento', (tester) async {
    await tester.pumpWidget(_app(agenda: tresEventos));
    await tester.pumpAndSettle();
    for (final (alvo, id) in <(Finder, String)>[
      (find.text('Ensaio de quarta'), 'ev2'),
      (find.byKey(const Key('home-evento-ev1')), 'ev1'),
    ]) {
      await tocarEm(tester, alvo);
      final tela = tester.widget<EventoDaAgendaPage>(
        find.byType(EventoDaAgendaPage),
      );
      expect(tela.evento.id, id);
      await voltar(tester);
    }
  });

  testWidgets('Continuar: as últimas abertas, e o toque abre a música', (
    tester,
  ) async {
    final abertas = UltimasAbertas()
      ..abriu('a', quando: DateTime(2026, 12, 7))
      ..abriu('sumiu', quando: DateTime(2026, 12, 9))
      ..abriu('c', quando: DateTime(2026, 12, 9))
      ..abriu(
        'b',
        quando: DateTime(2026, 12, 10),
        estudoEm: const Duration(seconds: 72),
      );
    await tester.pumpWidget(_app(biblioteca: tresObras, abertas: abertas));
    await tester.pumpAndSettle();

    double topo(String id) =>
        tester.getTopLeft(find.byKey(ValueKey<String>('home-obra-$id'))).dy;
    expect(topo('b'), lessThan(topo('c')));
    expect(topo('c'), lessThan(topo('a')));
    expect(find.byKey(const Key('home-obra-sumiu')), findsNothing);
    expect(find.text('Estudo parado em 1:12'), findsOneWidget);
    expect(find.text('Aberta ontem'), findsOneWidget);
    expect(find.text('Aberta há 3 dias'), findsOneWidget);

    await tocarEm(tester, find.text('Maré de Terra'));
    expect(find.text('cifra c de 3'), findsOneWidget);
    await voltar(tester);
    await tocarEm(tester, find.text('Rio de Quinta'));
    expect(find.text('estudo b em 72'), findsOneWidget);
  });

  testWidgets('“Esperando por você” leva a quem resolve', (tester) async {
    final banda = BandaFalsa()
      ..pedidos = const <PedidoVisto>[
        PedidoVisto(id: 'p1', nome: 'Edu', codigo: '4321', chave: 'cc33'),
      ];
    await tester.pumpWidget(
      _app(agenda: tresEventos, banda: banda, semCifra: 2),
    );
    await tester.pumpAndSettle();

    await tocarEm(tester, find.text('Edu quer entrar na banda'));
    expect(find.text('tela banda fake'), findsOneWidget);
    await voltar(tester);
    await tocarEm(tester, find.text('2 músicas sem cifra'));
    expect(find.byType(EventoDaAgendaPage), findsOneWidget);
    await voltar(tester);
    await tocarEm(tester, find.text('Nenhum backup ainda'));
    expect(find.text('tela backup fake'), findsOneWidget);
    await voltar(tester);

    banda.mudar(() => banda.pedidos = const <PedidoVisto>[]);
    await tester.pumpAndSettle();
    expect(find.text('Edu quer entrar na banda'), findsNothing);
  });

  testWidgets('evento que passou não conta como próximo', (tester) async {
    Future<List<EventoAgenda>> agenda({required String baseDir}) async =>
        <EventoAgenda>[
          _evento('a', 'Culto de domingo', '2026-12-20', tipo: 'culto'),
          _evento('b', 'Vigília', '2026-12-31', tipo: 'evento'),
        ];
    await tester.pumpWidget(
      _app(agenda: agenda, relogio: () => DateTime(2026, 12, 21)),
    );
    await tester.pumpAndSettle();
    expect(find.text('Culto de domingo'), findsNothing);
    expect(find.text('Vigília'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(
      _app(agenda: agenda, relogio: () => DateTime(2027)),
    );
    await tester.pumpAndSettle();
    expect(find.text('Nenhum evento daqui para a frente.'), findsOneWidget);
    expect(find.byKey(const Key('home-abrir-agenda')), findsOneWidget);
  });

  testWidgets('sem nenhuma aberta, leva à biblioteca inteira', (tester) async {
    await tester.pumpWidget(_app(biblioteca: tresObras));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('home-agenda')), findsNothing);
    expect(find.byKey(const Key('home-continuar')), findsNothing);
    await tocarEm(tester, find.text('3 músicas'));
    expect(find.text('tela biblioteca fake'), findsOneWidget);
  });

  testWidgets('“Abrir agenda” leva à agenda inteira', (tester) async {
    await tester.pumpWidget(_app(agenda: tresEventos));
    await tester.pumpAndSettle();
    await tocarEm(tester, find.byKey(const Key('home-abrir-agenda')));
    expect(find.text('tela agenda fake'), findsOneWidget);
  });

  testWidgets(
    'falha ao carregar biblioteca aparece na tela e Tentar de novo recupera',
    (tester) async {
      var tentativas = 0;
      await tester.pumpWidget(
        _app(
          biblioteca: ({required String baseDir}) async {
            tentativas++;
            if (tentativas == 1) throw StateError('disco indisponível');
            return <SongSummary>[_obra('a', 'Eu Sou Livre')];
          },
          agenda: ({required String baseDir}) async => <EventoAgenda>[
            _evento('ev1', 'Culto de domingo', '2026-12-20', tipo: 'culto'),
          ],
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('home-erro-biblioteca')), findsOneWidget);
      expect(
        find.text('Não foi possível carregar a biblioteca'),
        findsOneWidget,
      );
      await esperarDetalheDoErro(tester, 'disco indisponível');
      expect(
        find.byKey(const Key('home-agenda')),
        findsOneWidget,
        reason: 'a agenda que carregou continua visível',
      );

      await tester.tap(find.text('Tentar novamente'));
      await tester.pumpAndSettle();
      expect(tentativas, 2);
      expect(find.byKey(const Key('home-erro-biblioteca')), findsNothing);
      expect(find.text('1 música'), findsOneWidget);
    },
  );

  testWidgets('ao voltar de uma tela, a Início relê a biblioteca', (
    tester,
  ) async {
    final obras = <SongSummary>[_obra('a', 'Rua da Estação')];
    var leituras = 0;
    await tester.pumpWidget(
      _app(
        biblioteca: ({required String baseDir}) async {
          leituras++;
          return List<SongSummary>.of(obras);
        },
      ),
    );
    await tester.pumpAndSettle();
    expect(leituras, 1);
    await tocarEm(tester, find.text('1 música'));
    obras.add(_obra('b', 'Rio de Quinta'));
    await voltar(tester);
    expect(find.text('2 músicas'), findsOneWidget);
    expect(leituras, 2);
  });
}
