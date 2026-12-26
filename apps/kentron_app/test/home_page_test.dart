//! A Início com acervo: widgets da Biblioteca e da Agenda, falhas fail-loud e
//! o estado vazio preservado (Importar áudio continua sendo a ação principal).
import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/main.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/home_page.dart';
import 'package:material_ui/material_ui.dart';

import 'apoio_de_erro.dart';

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
}) => KentronApp(
  locale: const Locale('pt'),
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

  testWidgets('com biblioteca e agenda, mostra os widgets de cada um', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        biblioteca: ({required String baseDir}) async => <SongSummary>[
          _obra(
            'a',
            'Eu Sou Livre',
            artista: 'David Quinlan',
            tom: 'G',
            bpm: 128,
            audio: true,
          ),
          _obra('b', 'Nada Mais', artista: 'David Quinlan'),
          _obra('c', 'Incondicional', artista: 'Oficina G3'),
          _obra('d', 'Ousado Amor', artista: 'David Quinlan'),
        ],
        agenda: ({required String baseDir}) async => <EventoAgenda>[
          _evento(
            'ev1',
            'Culto de domingo',
            '2026-12-20',
            tipo: 'culto',
            musicas: 3,
            participantes: const <ParticipanteAgenda>[
              ParticipanteAgenda(nome: 'Ana', papeis: <String>['voz']),
            ],
          ),
          _evento('ev2', 'Ensaio de quarta', '2026-12-16', tipo: 'ensaio'),
          _evento('ev3', 'Vigília', '2026-12-31', tipo: 'evento'),
        ],
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('home-biblioteca')), findsOneWidget);
    expect(find.text('4 músicas'), findsOneWidget);
    expect(find.text('Eu Sou Livre'), findsOneWidget);
    expect(find.textContaining('David Quinlan · 128 BPM · G'), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('home-obra-a')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('home-obra-b')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('home-obra-c')), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('home-obra-d')),
      findsNothing,
      reason: 'no máximo 3 obras no resumo; a contagem diz 4',
    );

    expect(find.byKey(const Key('home-agenda')), findsOneWidget);
    expect(find.text('3 eventos'), findsOneWidget);
    expect(find.text('Culto de domingo'), findsOneWidget);
    expect(find.text('20/12'), findsOneWidget);
    expect(find.textContaining('· Culto'), findsOneWidget);
    expect(find.textContaining('3 músicas'), findsOneWidget);
    expect(find.text('Ana'), findsOneWidget);
    expect(find.text('Ensaio de quarta'), findsOneWidget);
    expect(
      find.text('Vigília'),
      findsNothing,
      reason: 'no máximo 2 eventos no resumo; a contagem diz 3',
    );
    // O próximo é o primeiro, mesmo vindo depois na lista do núcleo.
    expect(
      tester.getTopLeft(find.text('Ensaio de quarta')).dy,
      lessThan(tester.getTopLeft(find.text('Culto de domingo')).dy),
    );
    // O importar continua disponível, agora como ação secundária.
    await tester.tap(find.byKey(const Key('home-importar-audio')));
    await tester.pumpAndSettle();
    expect(find.text('tela importar fake'), findsOneWidget);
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
    expect(find.text('2 eventos'), findsOneWidget);
    expect(find.byKey(const Key('home-abrir-agenda')), findsOneWidget);
  });

  testWidgets('só a biblioteca aparece quando a agenda está vazia', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        biblioteca: ({required String baseDir}) async => <SongSummary>[
          _obra('a', 'Eu Sou Livre'),
        ],
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('home-biblioteca')), findsOneWidget);
    expect(find.byKey(const Key('home-agenda')), findsNothing);
    expect(find.text('1 música'), findsOneWidget);
  });

  testWidgets('abrir biblioteca e agenda leva às telas injetadas', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        biblioteca: ({required String baseDir}) async => <SongSummary>[
          _obra('a', 'Eu Sou Livre'),
        ],
        agenda: ({required String baseDir}) async => <EventoAgenda>[
          _evento('ev1', 'Culto de domingo', '2026-12-20', tipo: 'culto'),
        ],
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey<String>('home-obra-a')));
    await tester.pumpAndSettle();
    expect(find.text('tela biblioteca fake'), findsOneWidget);
    tester.state<NavigatorState>(find.byType(Navigator).first).pop();
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('home-abrir-agenda')));
    await tester.pumpAndSettle();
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
      expect(find.text('Importar áudio'), findsOneWidget);

      await tester.tap(find.text('Tentar novamente'));
      await tester.pumpAndSettle();
      expect(tentativas, 2);
      expect(find.byKey(const Key('home-erro-biblioteca')), findsNothing);
      expect(find.text('Eu Sou Livre'), findsOneWidget);
    },
  );

  testWidgets('ao voltar pelo chevron a Início relê a biblioteca', (
    tester,
  ) async {
    final obras = <SongSummary>[_obra('a', 'Eu Sou Livre')];
    var leituras = 0;
    await tester.pumpWidget(
      _app(
        biblioteca: ({required String baseDir}) async {
          leituras++;
          return List<SongSummary>.of(obras);
        },
        abrirImportar: () => Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () {
                obras.add(_obra('b', 'Nada Mais'));
                Navigator.of(context).pop();
              },
              child: const Text('adicionar e voltar'),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('1 música'), findsOneWidget);
    expect(leituras, 1);

    await tester.tap(find.byKey(const Key('home-importar-audio')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('adicionar e voltar'));
    await tester.pumpAndSettle();

    expect(find.text('2 músicas'), findsOneWidget);
    expect(find.text('Nada Mais'), findsOneWidget);
    expect(leituras, 2, reason: 'a Início relê ao receber o pop da filha');
  });

  testWidgets(
    'o próximo evento vem antes da biblioteca; sem evento à frente, a '
    'biblioteca vem primeiro',
    (tester) async {
      for (final (data, agendaPrimeiro) in <(String, bool)>[
        ('2026-12-20', true),
        ('2026-11-01', false),
      ]) {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpWidget(
          _app(
            biblioteca: ({required String baseDir}) async => <SongSummary>[
              _obra('a', 'Eu Sou Livre'),
            ],
            agenda: ({required String baseDir}) async => <EventoAgenda>[
              _evento('ev1', 'Culto', data),
            ],
          ),
        );
        await tester.pumpAndSettle();
        double topo(String chave) =>
            tester.getTopLeft(find.byKey(Key(chave), skipOffstage: false)).dy;
        expect(topo('home-agenda') < topo('home-biblioteca'), agendaPrimeiro);
        expect(
          find.byKey(const Key('home-abrir-no-palco'), skipOffstage: false),
          agendaPrimeiro ? findsOneWidget : findsNothing,
        );
      }
    },
  );
}
