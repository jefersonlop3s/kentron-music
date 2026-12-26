//! "Enviar à banda" nas telas (ADR-0039): a leitura manda a obra aberta, o editor
//! da agenda manda o evento com as obras dele, e a tela Banda mostra o que
//! chegou. A função de verdade é provada em `cifras_na_banda_test.dart`, com
//! dois aparelhos; aqui se prova o que a **tela** mostra e pede. Em inglês, o
//! idioma-modelo.
import 'package:core_l10n/core_l10n.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/main.dart';
import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:kentron_app/src/rust/banda.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/agenda_editor_page.dart';
import 'package:kentron_app/src/stage/banda_no_app.dart';
import 'package:kentron_app/src/stage/banda_page.dart';
import 'package:kentron_app/src/stage/banda_scope.dart';
import 'package:kentron_app/src/stage/bandas_no_app.dart';
import 'package:kentron_app/src/stage/cofre_da_banda.dart';
import 'package:kentron_app/src/stage/cifras_da_banda.dart';
import 'package:kentron_app/src/stage/cifras_recebidas.dart';
import 'package:kentron_app/src/stage/cifras_sincronizadas.dart';
import 'package:kentron_app/src/stage/sistemas_de_notacao.dart';
import 'package:kentron_app/src/stage/song_reader_page.dart';
import 'package:material_ui/material_ui.dart';

import 'suporte/banda_falsa.dart';
import 'suporte/cifras_falsas.dart';

const _cifra = SongDetail(
  title: 'Santo',
  key: 'C',
  artist: 'Autor',
  sections: <SongSection>[
    SongSection(
      name: 'Verse',
      lines: <SongLine>[
        SongLine(
          text: 'Santo, santo',
          chords: <ChordMark>[ChordMark(position: 0, chord: 'C')],
        ),
      ],
    ),
  ],
  core: 'falso 0.0.0',
);

const _evento = EventoAgenda(
  id: 'domingo',
  nome: 'Culto de domingo',
  execucoes: <ExecucaoAgenda>[
    ExecucaoAgenda(songId: 'santo', titulo: 'Santo', atribuicoes: []),
  ],
  participantes: <ParticipanteAgenda>[],
  core: 'falso 0.0.0',
);

Widget _app(BandaFalsa banda, Widget filho) => BandaScope(
  banda: banda,
  child: MaterialApp(
    theme: KentronTheme.dark(),
    locale: const Locale('en'),
    localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
      CoreL10n.delegate,
      ...GlobalMaterialLocalizations.delegates,
    ],
    supportedLocales: CoreL10n.supportedLocales,
    home: filho,
  ),
);

Widget _leitor() => SongReaderPage(
  input: '',
  ler: (String _) async => _cifra,
  transpor: (String _, String toKey) async => _cifra,
  tons: () async => const <String>['C', 'D'],
  idsBiblioteca: const <String>['santo'],
  diretorioBase: '/tmp/biblioteca',
  carregarCifra: (String _, String __) async => '{title: Santo}\n[C]x\n',
  carregarSistemaDeNotacao: () async => SistemaDeNotacao.common,
);

Widget _editor({
  EventoAgenda? evento,
  SalvarEvento salvar = salvarEventoNoNucleo,
}) => AgendaEditorPage(
  evento: evento,
  diretorioBase: '/tmp/biblioteca',
  carregarBiblioteca: (String _) async => const <SongSummary>[],
  tons: () async => const <String>['C'],
  salvar: salvar,
);

BandaFalsa _numaBanda(CifrasFalsas cifras) => BandaFalsa()
  ..papel = PapelNaBanda.membro
  ..nomeDaBanda = 'Louvor'
  ..minhaChave = 'aa11'
  ..membros = <MembroVisto>[
    membroDe('bb22', 'iPhone do líder', ehHost: true),
    membroDe('cc33', 'Teclado'),
  ]
  ..cifras = cifras;

void main() {
  group('na leitura', () {
    testWidgets('com banda, o botão manda a obra aberta e diz que foi', (
      tester,
    ) async {
      final cifras = CifrasFalsas();
      await tester.pumpWidget(_app(_numaBanda(cifras), _leitor()));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('leitura-enviar-a-banda')));
      await tester.pumpAndSettle();

      expect(cifras.chamadas, <String>['obra:santo']);
      expect(find.text('Sent to the band.'), findsOneWidget);
    });

    testWidgets(
      'com vários grupos, escolhe um ou mais destinos e envia a cada um',
      (tester) async {
        final cifrasA = CifrasFalsas();
        final cifrasB = CifrasFalsas();
        final bandas = BandasFalsa()
          ..papel = PapelNaBanda.membro
          ..nomeDaBanda = 'Louvor'
          ..minhaChave = 'aa11'
          ..cifras = cifrasA
          ..grupoAtivoId = 'a' * 32
          ..grupos = const <GrupoDaTela>[
            GrupoDaTela(
              bandaId: 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa',
              nome: 'Louvor',
              tipo: TipoDeGrupo.banda,
              papel: PapelGuardado.membro,
              ativa: true,
              membros: 3,
            ),
            GrupoDaTela(
              bandaId: 'bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb',
              nome: 'Coral',
              tipo: TipoDeGrupo.coral,
              papel: PapelGuardado.ancora,
              ativa: false,
              membros: 12,
            ),
          ]
          ..cifrasPorGrupo['a' * 32] = cifrasA
          ..cifrasPorGrupo['b' * 32] = cifrasB;
        await tester.pumpWidget(_app(bandas, _leitor()));
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('leitura-enviar-a-banda')));
        await tester.pumpAndSettle();
        expect(find.text('Send to which bands?'), findsOneWidget);
        await tester.tap(
          find.byKey(Key('enviar-grupo-${'b' * 32}')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('enviar-grupos-confirmar')));
        await tester.pumpAndSettle();

        expect(cifrasA.chamadas, <String>['obra:santo']);
        expect(cifrasB.chamadas, <String>['obra:santo']);
        expect(find.text('Sent to 2 bands.'), findsOneWidget);
      },
    );

    testWidgets(
      'a banda que volta do cofre depois da tela aberta traz o botão',
      (tester) async {
        final banda = BandaFalsa();
        await tester.pumpWidget(_app(banda, _leitor()));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('leitura-enviar-a-banda')), findsNothing);

        banda.mudar(() {
          banda.papel = PapelNaBanda.membro;
          banda.cifras = CifrasFalsas();
        });
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('leitura-enviar-a-banda')), findsOneWidget);
      },
    );

    testWidgets('sem banda, ou sem a função, não há botão', (tester) async {
      await tester.pumpWidget(_app(BandaFalsa(), _leitor()));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('leitura-enviar-a-banda')), findsNothing);

      final semFuncao = _numaBanda(CifrasFalsas())..cifras = null;
      await tester.pumpWidget(_app(semFuncao, _leitor()));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('leitura-enviar-a-banda')), findsNothing);
    });

    testWidgets('a banda recusa por tamanho: a tela diz o limite', (
      tester,
    ) async {
      final cifras = CifrasFalsas()
        ..respostaDaObra = const RespostaDoEnvio.recusado(
          MotivoDaRecusa.grandeDemais,
        );
      await tester.pumpWidget(_app(_numaBanda(cifras), _leitor()));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('leitura-enviar-a-banda')));
      await tester.pumpAndSettle();
      expect(
        find.text('Too large for the band (up to 12 KiB of text).'),
        findsOneWidget,
      );
    });

    testWidgets('a banda recusa por outro motivo: diz que não aceitou', (
      tester,
    ) async {
      final cifras = CifrasFalsas()
        ..respostaDaObra = const RespostaDoEnvio.recusado(
          MotivoDaRecusa.conteudoInvalido,
        );
      await tester.pumpWidget(_app(_numaBanda(cifras), _leitor()));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('leitura-enviar-a-banda')));
      await tester.pumpAndSettle();
      expect(find.text('The band did not accept it.'), findsOneWidget);
    });

    testWidgets('sem contato com a âncora, a tela não estoura: avisa', (
      tester,
    ) async {
      final cifras = CifrasFalsas()..falharCom = StateError('sem rede');
      await tester.pumpWidget(_app(_numaBanda(cifras), _leitor()));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('leitura-enviar-a-banda')));
      await tester.pumpAndSettle();
      expect(
        find.text("No contact with the band's main device right now."),
        findsOneWidget,
      );
    });
  });

  group('no editor da agenda', () {
    testWidgets('o evento que existe se envia com as obras dele', (
      tester,
    ) async {
      final cifras = CifrasFalsas();
      await tester.pumpWidget(
        _app(_numaBanda(cifras), _editor(evento: _evento)),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('agenda-enviar-a-banda')));
      await tester.pumpAndSettle();

      expect(cifras.chamadas, <String>['evento:domingo']);
      expect(find.text('Event and charts sent to the band.'), findsOneWidget);
    });

    testWidgets('com mudança por salvar, grava antes: a banda recebe a nova', (
      tester,
    ) async {
      final cifras = CifrasFalsas();
      await tester.pumpWidget(
        _app(
          _numaBanda(cifras),
          _editor(
            evento: _evento,
            salvar:
                ({
                  required String baseDir,
                  required String id,
                  required String nome,
                  String? data,
                  String? tipo,
                  String? horaInicio,
                  String? horaFim,
                  String? linksReuniao,
                  String? ancora,
                  String? substitutos,
                  required List<EntradaAgenda> execucoes,
                  required List<ParticipanteAgenda> participantes,
                }) async {
                  cifras.chamadas.add('gravou:$nome');
                  return _evento;
                },
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'Culto de Natal');
      await tester.pump();

      await tester.tap(find.byKey(const Key('agenda-enviar-a-banda')));
      await tester.pumpAndSettle();
      expect(cifras.chamadas, <String>[
        'gravou:Culto de Natal',
        'evento:domingo',
      ]);
      expect(find.byType(AgendaEditorPage), findsOneWidget);
    });

    testWidgets('o evento novo ainda não está salvo: não há o que enviar', (
      tester,
    ) async {
      await tester.pumpWidget(_app(_numaBanda(CifrasFalsas()), _editor()));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('agenda-enviar-a-banda')), findsNothing);
    });

    testWidgets('sem contato com a âncora, o editor também só avisa', (
      tester,
    ) async {
      final cifras = CifrasFalsas()..falharCom = StateError('sem rede');
      await tester.pumpWidget(
        _app(_numaBanda(cifras), _editor(evento: _evento)),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('agenda-enviar-a-banda')));
      await tester.pumpAndSettle();
      expect(
        find.text("No contact with the band's main device right now."),
        findsOneWidget,
      );
    });

    testWidgets('a banda recusa o evento: a tela diz que não aceitou', (
      tester,
    ) async {
      final cifras = CifrasFalsas()
        ..resultadoDoEvento = const ResultadoDoEvento(
          obrasEnviadas: 2,
          obrasRecusadas: <String, MotivoDaRecusa>{},
          evento: RespostaDoEnvio.recusado(MotivoDaRecusa.conteudoInvalido),
        );
      await tester.pumpWidget(
        _app(_numaBanda(cifras), _editor(evento: _evento)),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('agenda-enviar-a-banda')));
      await tester.pumpAndSettle();
      expect(find.text('The band did not accept it.'), findsOneWidget);
      expect(find.text('Event and charts sent to the band.'), findsNothing);
    });

    testWidgets('as cifras que não couberam ficam ditas', (tester) async {
      final cifras = CifrasFalsas()
        ..resultadoDoEvento = const ResultadoDoEvento(
          obrasEnviadas: 1,
          obrasRecusadas: <String, MotivoDaRecusa>{
            'enorme': MotivoDaRecusa.grandeDemais,
            'outra': MotivoDaRecusa.grandeDemais,
          },
          evento: RespostaDoEnvio.guardado(4),
        );
      await tester.pumpWidget(
        _app(_numaBanda(cifras), _editor(evento: _evento)),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('agenda-enviar-a-banda')));
      await tester.pumpAndSettle();
      expect(
        find.text('Event sent, but 2 charts were too large and stayed out.'),
        findsOneWidget,
      );
    });
  });

  group('na tela Banda', () {
    Future<void> montar(WidgetTester tester, BandaFalsa banda) async {
      tester.view.physicalSize = const Size(600, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        KentronApp(
          locale: const Locale('en'),
          home: BandaPage(
            banda: banda,
            lerQr: (_) async => null,
            cameraDisponivel: false,
            nomeDoAparelhoPadrao: 'iPhone',
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('sem nada recebido diz isso, e o botão busca na hora', (
      tester,
    ) async {
      final cifras = CifrasFalsas();
      await montar(tester, _numaBanda(cifras));
      expect(find.text('From the band'), findsOneWidget);
      expect(find.text('Nothing received yet.'), findsOneWidget);

      await tester.tap(find.byKey(const Key('banda-cifras-buscar')));
      await tester.pumpAndSettle();
      expect(cifras.chamadas, <String>['buscar']);
    });

    testWidgets('mostra o que chegou, de quem, e o que ficou como estava', (
      tester,
    ) async {
      final cifras = CifrasFalsas()
        ..mostrar(
          novas: <Recebido>[recebidoDe('santo', DestinoDoRecebido.nova)],
          retidas: <Recebido>[
            recebidoDe('quao-grande', DestinoDoRecebido.retida, autor: 'bb22'),
          ],
          aguardando: 2,
        );
      await montar(tester, _numaBanda(cifras));

      expect(find.text('1 chart or event received'), findsOneWidget);
      expect(find.text('santo'), findsOneWidget);
      expect(find.text('Chart, from Teclado'), findsOneWidget);
      expect(
        find.text('1 received item differs from yours and was not applied'),
        findsOneWidget,
      );
      expect(
        find.text('Chart, from iPhone do líder'),
        findsOneWidget,
        reason: 'a retida diz de quem veio, pelo nome do músico',
      );
      expect(find.text('2 events waiting for their charts'), findsOneWidget);
      expect(find.text('Nothing received yet.'), findsNothing);
    });

    testWidgets('cifra em revisão que chega da banda vem marcada', (
      tester,
    ) async {
      final cifras = CifrasFalsas()
        ..mostrar(
          novas: <Recebido>[
            recebidoDe(
              'santo',
              DestinoDoRecebido.nova,
              conteudo:
                  '{title: santo}\n{cifra_estado: em_revisao}\n{key: C}\n[C]x\n',
            ),
          ],
        );
      await montar(tester, _numaBanda(cifras));
      expect(
        find.text('Chart, from Teclado · Chart under review'),
        findsOneWidget,
      );
    });

    testWidgets('só um evento esperando as cifras também não é "nada"', (
      tester,
    ) async {
      final cifras = CifrasFalsas()..mostrar(aguardando: 1);
      await montar(tester, _numaBanda(cifras));
      expect(find.text('1 event waiting for its charts'), findsOneWidget);
      expect(find.text('Nothing received yet.'), findsNothing);
    });

    testWidgets('a tela acompanha o que chega depois de aberta', (
      tester,
    ) async {
      final cifras = CifrasFalsas();
      await montar(tester, _numaBanda(cifras));
      expect(find.text('Nothing received yet.'), findsOneWidget);

      cifras.mostrar(
        novas: <Recebido>[recebidoDe('santo', DestinoDoRecebido.nova)],
      );
      await tester.pumpAndSettle();
      expect(find.text('1 chart or event received'), findsOneWidget);
    });

    testWidgets('sem contato com a âncora, a tela avisa', (tester) async {
      final cifras = CifrasFalsas()..erro = 'sem rede';
      await montar(tester, _numaBanda(cifras));
      expect(find.byKey(const Key('banda-cifras-erro')), findsOneWidget);
    });

    testWidgets('a âncora também vê o cartão; sem a função, não há cartão', (
      tester,
    ) async {
      final lider = _numaBanda(CifrasFalsas())..papel = PapelNaBanda.ancora;
      await montar(tester, lider);
      expect(find.byKey(const Key('banda-cifras')), findsOneWidget);

      final semFuncao = _numaBanda(CifrasFalsas())..cifras = null;
      await montar(tester, semFuncao);
      expect(find.byKey(const Key('banda-cifras')), findsNothing);
    });
  });
}
