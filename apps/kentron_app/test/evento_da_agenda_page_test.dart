import 'dart:convert';
import 'dart:io';

import 'package:core_l10n/core_l10n.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/ensaio_page.dart';
import 'package:kentron_app/src/stage/evento_da_agenda_page.dart';
import 'package:kentron_app/src/stage/quem_sou.dart';
import 'package:material_ui/material_ui.dart';

import 'apoio_de_erro.dart';

const _evento = EventoAgenda(
  id: 'culto-1',
  nome: 'Culto da manhã',
  data: '2026-11-22',
  tipo: 'culto',
  execucoes: <ExecucaoAgenda>[
    ExecucaoAgenda(
      songId: 'santo',
      titulo: 'Santo',
      tom: 'D',
      capo: 2,
      bpm: 72,
      compasso: '6/8',
      atribuicoes: <AtribuicaoAgenda>[],
    ),
    ExecucaoAgenda(
      songId: 'hino-3',
      titulo: 'Hino 3',
      versao: 'versão do coral',
      tom: 'E',
      atribuicoes: <AtribuicaoAgenda>[],
    ),
    ExecucaoAgenda(
      songId: 'nada',
      titulo: 'Nada Mais',
      atribuicoes: <AtribuicaoAgenda>[],
    ),
  ],
  participantes: <ParticipanteAgenda>[
    ParticipanteAgenda(nome: 'Ana', papeis: <String>['voz']),
  ],
  core: 'falso 0.0.0',
);

const _tabela = TabelaDaAgenda(
  eventoId: 'culto-1',
  eventoNome: 'Culto da manhã',
  data: '2026-11-22',
  tipo: 'culto',
  linhas: <LinhaDaTabelaAgenda>[
    LinhaDaTabelaAgenda(
      indice: 1,
      songId: 'santo',
      titulo: 'Santo',
      artista: 'Artista',
      tom: 'D',
      tomOriginal: 'G',
      temCifra: true,
      temGravacao: true,
      links: LinksDaObra(spotify: 'https://open.spotify.com/track/1'),
    ),
    LinhaDaTabelaAgenda(
      indice: 2,
      songId: 'hino-3',
      titulo: 'Hino 3',
      versao: 'versão do coral',
      tom: 'E',
      tomOriginal: 'C',
      temCifra: true,
      temGravacao: false,
      links: LinksDaObra(youtube: 'https://youtu.be/abc'),
    ),
    LinhaDaTabelaAgenda(
      indice: 3,
      songId: 'nada',
      titulo: 'Nada Mais',
      temCifra: false,
      temGravacao: false,
      links: LinksDaObra(),
    ),
  ],
  core: 'falso 0.0.0',
);

Widget _montar(Widget filho) => MaterialApp(
  locale: const Locale('en'),
  localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
    CoreL10n.delegate,
    ...GlobalMaterialLocalizations.delegates,
  ],
  supportedLocales: CoreL10n.supportedLocales,
  home: filho,
);

void main() {
  testWidgets('mostra a tabela: tom, cifra, áudio e o botão de ouvir', (
    tester,
  ) async {
    String? basePedida;
    String? eventoPedido;
    await tester.pumpWidget(
      _montar(
        EventoDaAgendaPage(
          evento: _evento,
          diretorioBase: '/tmp/biblioteca',
          carregarTabela:
              ({required String baseDir, required String eventoId}) async {
                basePedida = baseDir;
                eventoPedido = eventoId;
                return _tabela;
              },
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(basePedida, '/tmp/biblioteca');
    expect(eventoPedido, 'culto-1');
    expect(find.text('What will be played'), findsOneWidget);
    expect(find.text('Santo'), findsOneWidget);
    expect(find.text('D · capo 2 · 72 BPM · 6/8'), findsOneWidget);
    expect(find.text('E'), findsOneWidget);
    expect(find.text('versão do coral'), findsOneWidget);
    expect(find.text('no chart'), findsOneWidget, reason: 'só Nada Mais');
    expect(find.byTooltip('Listen · recording'), findsOneWidget);
    expect(find.byKey(const Key('agenda-ouvir-santo')), findsOneWidget);
    expect(find.byKey(const Key('agenda-ouvir-hino-3')), findsOneWidget);

    await tester.tap(find.byKey(const Key('agenda-ouvir-santo')));
    await tester.pumpAndSettle();
    expect(find.text('YouTube'), findsOneWidget);
    expect(find.text('Spotify'), findsOneWidget);
  });

  testWidgets('abrir no palco repassa os ids e os tons do evento', (
    tester,
  ) async {
    List<String>? idsPedidos;
    List<String?>? tonsPedidos;
    List<int?>? caposPedidos;
    List<int?>? bpmsPedidos;
    List<String?>? compassosPedidos;
    String? diretorioPedido;
    await tester.pumpWidget(
      _montar(
        EventoDaAgendaPage(
          evento: _evento,
          diretorioBase: '/tmp/biblioteca',
          carregarTabela:
              ({required String baseDir, required String eventoId}) async =>
                  _tabela,
          abrirSetlist: (List<String> ids, String diretorio, List<String?> tons, {List<int?>? capos, List<int?>? bpms, List<String?>? compassos}) {
            idsPedidos = ids;
            tonsPedidos = tons;
            caposPedidos = capos;
            bpmsPedidos = bpms;
            compassosPedidos = compassos;
            diretorioPedido = diretorio;
            return const Scaffold(body: Text('Modo Palco'));
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('agenda-abrir-palco')));
    await tester.pumpAndSettle();

    expect(idsPedidos, <String>['santo', 'hino-3', 'nada']);
    expect(tonsPedidos, <String?>['D', 'E', null]);
    expect(caposPedidos, <int?>[2, null, null]);
    expect(bpmsPedidos, <int?>[72, null, null]);
    expect(compassosPedidos, <String?>['6/8', null, null]);
    expect(diretorioPedido, '/tmp/biblioteca');
    expect(find.text('Modo Palco'), findsOneWidget);
  });

  testWidgets('compartilhar agenda gera o pacote no destino e diz o nome dele', (
    tester,
  ) async {
    String? nomePedido;
    String? textoPedido;
    String? basePedida;
    String? eventoPedido;
    String? destinoPedido;
    await tester.pumpWidget(
      _montar(
        EventoDaAgendaPage(
          evento: _evento,
          diretorioBase: '/tmp/biblioteca',
          relogio: () => DateTime.utc(2026, 11, 29, 20, 0, 0),
          carregarTabela:
              ({required String baseDir, required String eventoId}) async =>
                  _tabela,
          salvarPacote:
              ({
                required String nome,
                required Future<void> Function(String destino) gerar,
                String? texto,
              }) async {
                nomePedido = nome;
                textoPedido = texto;
                await gerar('/tmp/pacote.zip');
                return '/tmp/pacote.zip';
              },
          gerarPacote:
              ({
                required String baseDir,
                required String eventoId,
                required String destino,
              }) async {
                basePedida = baseDir;
                eventoPedido = eventoId;
                destinoPedido = destino;
                return ResumoDoPacoteAgenda(
                  eventoId: 'culto-1',
                  eventoNome: 'Culto da manhã',
                  obras: 3,
                  arquivos: 6,
                  bytes: BigInt.from(1234),
                  criadoEm: '2026-11-29T20:00:00Z',
                );
              },
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('agenda-compartilhar')));
    await tester.pumpAndSettle();

    expect(nomePedido, 'agenda-culto-da-manha-2026-11-22.zip');
    expect(
      textoPedido,
      'To import in Kentron Music Hub: open the app, tap Agenda › Import schedule and choose this file.',
    );
    expect(basePedida, '/tmp/biblioteca');
    expect(eventoPedido, 'culto-1');
    expect(destinoPedido, '/tmp/pacote.zip');
    expect(find.text('Schedule shared: pacote.zip'), findsOneWidget);
  });

  testWidgets('cancelar o diálogo não gera o pacote nem mente', (tester) async {
    var gerou = false;
    await tester.pumpWidget(
      _montar(
        EventoDaAgendaPage(
          evento: _evento,
          diretorioBase: '/tmp/biblioteca',
          carregarTabela:
              ({required String baseDir, required String eventoId}) async =>
                  _tabela,
          salvarPacote:
              ({
                required String nome,
                required Future<void> Function(String destino) gerar,
                String? texto,
              }) async => null,
          gerarPacote:
              ({
                required String baseDir,
                required String eventoId,
                required String destino,
              }) async {
                gerou = true;
                throw StateError('não deveria gerar');
              },
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('agenda-compartilhar')));
    await tester.pumpAndSettle();

    expect(gerou, isFalse);
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('o erro do núcleo na tabela aparece na tela', (tester) async {
    await tester.pumpWidget(
      _montar(
        EventoDaAgendaPage(
          evento: _evento,
          diretorioBase: '/tmp/biblioteca',
          carregarTabela:
              ({required String baseDir, required String eventoId}) async =>
                  throw StateError('agenda corrompida'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Could not load the event table.'), findsOneWidget);
    await esperarDetalheDaArea(tester, 'agenda corrompida');
  });

  testWidgets('o erro ao compartilhar aparece sem apagar a tabela', (
    tester,
  ) async {
    await tester.pumpWidget(
      _montar(
        EventoDaAgendaPage(
          evento: _evento,
          diretorioBase: '/tmp/biblioteca',
          carregarTabela:
              ({required String baseDir, required String eventoId}) async =>
                  _tabela,
          salvarPacote:
              ({
                required String nome,
                required Future<void> Function(String destino) gerar,
                String? texto,
              }) async {
                await gerar('/tmp/pacote.zip');
                return '/tmp/pacote.zip';
              },
          gerarPacote:
              ({
                required String baseDir,
                required String eventoId,
                required String destino,
              }) async => throw StateError('disco cheio'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('agenda-compartilhar')));
    await tester.pumpAndSettle();

    expect(find.textContaining('Could not share the schedule.'), findsOneWidget);
    await esperarDetalheDoErro(tester, 'disco cheio');
    expect(find.text('Santo'), findsOneWidget);
  });

  testWidgets('excluir evento pede confirmação, chama o núcleo e volta', (
    tester,
  ) async {
    String? basePedida;
    String? eventoPedido;
    await tester.pumpWidget(
      _montar(
        Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: FilledButton(
                key: const Key('abrir-evento-teste'),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => EventoDaAgendaPage(
                      evento: _evento,
                      diretorioBase: '/tmp/biblioteca',
                      carregarTabela:
                          ({
                            required String baseDir,
                            required String eventoId,
                          }) async => _tabela,
                      excluirEvento:
                          ({
                            required String baseDir,
                            required String eventoId,
                          }) async {
                            basePedida = baseDir;
                            eventoPedido = eventoId;
                          },
                    ),
                  ),
                ),
                child: const Text('abrir-evento-teste'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('abrir-evento-teste')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('agenda-excluir-evento')));
    await tester.pumpAndSettle();
    expect(find.text('Delete this event?'), findsOneWidget);
    await tester.tap(find.byKey(const Key('agenda-excluir-cancelar')));
    await tester.pumpAndSettle();
    expect(basePedida, isNull);
    expect(find.byKey(const Key('agenda-excluir-evento')), findsOneWidget);

    await tester.tap(find.byKey(const Key('agenda-excluir-evento')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('agenda-excluir-confirmar')));
    await tester.pumpAndSettle();
    expect(basePedida, '/tmp/biblioteca');
    expect(eventoPedido, 'culto-1');
    expect(find.byKey(const Key('abrir-evento-teste')), findsOneWidget);
    expect(find.text('Event deleted.'), findsOneWidget);
  });

  testWidgets('erro ao excluir mostra o motivo e mantém o evento aberto', (
    tester,
  ) async {
    await tester.pumpWidget(
      _montar(
        EventoDaAgendaPage(
          evento: _evento,
          diretorioBase: '/tmp/biblioteca',
          carregarTabela:
              ({required String baseDir, required String eventoId}) async =>
                  _tabela,
          excluirEvento:
              ({required String baseDir, required String eventoId}) async =>
                  throw StateError('disco travado'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('agenda-excluir-evento')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('agenda-excluir-confirmar')));
    await tester.pumpAndSettle();

    expect(find.textContaining('Could not delete the event.'), findsOneWidget);
    await esperarDetalheDoErro(tester, 'disco travado');
    expect(find.text('Culto da manhã'), findsOneWidget);
  });

  testWidgets('mostra o que cada pessoa toca e filtra só as músicas dela', (
    tester,
  ) async {
    const evento = EventoAgenda(
      id: 'culto-1',
      nome: 'Culto da manhã',
      data: '2026-11-22',
      tipo: 'culto',
      execucoes: <ExecucaoAgenda>[
        ExecucaoAgenda(
          songId: 'santo',
          titulo: 'Santo',
          atribuicoes: <AtribuicaoAgenda>[
            AtribuicaoAgenda(papel: 'voz', nomes: <String>['Ana']),
          ],
        ),
        ExecucaoAgenda(
          songId: 'hino-3',
          titulo: 'Hino 3',
          atribuicoes: <AtribuicaoAgenda>[],
        ),
        ExecucaoAgenda(
          songId: 'nada',
          titulo: 'Nada Mais',
          atribuicoes: <AtribuicaoAgenda>[
            AtribuicaoAgenda(papel: 'teclado', nomes: <String>['Bia']),
          ],
        ),
      ],
      participantes: <ParticipanteAgenda>[
        ParticipanteAgenda(nome: 'Ana', papeis: <String>['voz', 'violão']),
        ParticipanteAgenda(nome: 'Bia', papeis: <String>['teclado']),
      ],
      core: 'falso 0.0.0',
    );
    final raiz = Directory.systemTemp.createTempSync('kentron_quem_sou_');
    addTearDown(() => raiz.deleteSync(recursive: true));
    File('${raiz.path}/ajustes.json').writeAsStringSync('{"idioma": "en"}');
    Widget pagina() => _montar(
        EventoDaAgendaPage(
          key: UniqueKey(),
          evento: evento,
          raiz: raiz.path,
          diretorioBase: '/tmp/biblioteca',
          carregarTabela:
              ({required String baseDir, required String eventoId}) async =>
                  _tabela,
        ),
      );
    await tester.pumpWidget(pagina());
    await tester.pumpAndSettle();

    expect(find.text('Who are you?'), findsOneWidget);
    await tester.tap(find.byKey(const Key('agenda-voce-Ana')));
    await tester.pumpAndSettle();
    expect(find.text('At this service you play…'), findsOneWidget);
    // Só Santo e Hino 3 têm o papel de Ana; Nada Mais é de Bia.
    expect(find.text('you: voz'), findsOneWidget);
    expect(find.text('you: voz, violão'), findsOneWidget);
    expect(find.textContaining('you: '), findsNWidgets(2));

    await tester.tap(find.byKey(const Key('agenda-voce-so-minhas')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('agenda-ouvir-santo')), findsOneWidget);
    expect(find.byKey(const Key('agenda-ouvir-hino-3')), findsOneWidget);
    expect(find.byKey(const Key('agenda-ouvir-nada')), findsNothing);

    // Aberto de novo, o evento já sabe quem é (E-016 F2.6).
    await tester.pumpWidget(pagina());
    await tester.pumpAndSettle();
    expect(find.text('Who are you?'), findsNothing);
    expect(find.text('Ana · voz, violão'), findsWidgets);

    await tester.tap(find.byKey(const Key('agenda-voce-trocar')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('agenda-voce-Bia')));
    await tester.pumpAndSettle();
    final ajustes =
        jsonDecode(File('${raiz.path}/ajustes.json').readAsStringSync())
            as Map<String, dynamic>;
    expect(ajustes[chaveDeQuemSou], <String>['Bia'], reason: 'trocou de nome');
    expect(ajustes['idioma'], 'en', reason: 'as outras escolhas ficam');
  });

  testWidgets('em 360 px, tudo cabe sem rolar de lado e os botões não saem', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _montar(
        EventoDaAgendaPage(
          evento: _evento,
          raiz: '/tmp/kentron-sem-ajustes',
          diretorioBase: '/tmp/biblioteca',
          carregarTabela:
              ({required String baseDir, required String eventoId}) async =>
                  _tabela,
        ),
      ),
    );
    await tester.pumpAndSettle();

    for (final chave in <String>['agenda-abrir-palco', 'agenda-evento-ensaiar']) {
      expect(find.byKey(Key(chave)).hitTestable(), findsOneWidget);
    }
    for (final rolagem in tester.stateList<ScrollableState>(
      find.byType(Scrollable),
    )) {
      expect(rolagem.position.axis, Axis.vertical);
    }
    final como = find.byKey(const Key('agenda-como-santo'));
    await tester.ensureVisible(como);
    expect(tester.getRect(como).right, lessThanOrEqualTo(360));

    await tester.tap(find.byKey(const Key('agenda-evento-ensaiar')));
    await tester.pumpAndSettle();
    expect(find.byType(EnsaioPage), findsOneWidget);
  });
}
