import 'dart:async';

import 'package:core_l10n/core_l10n.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/agenda_page.dart';
import 'package:kentron_app/src/stage/evento_da_agenda_page.dart';
import 'package:kentron_app/src/stage/importar_agenda_page.dart';
import 'package:kentron_app/src/stage/library_page.dart';
import 'package:kentron_app/src/stage/song_reader_page.dart';
import 'package:kentron_app/src/stage/evento_na_lista.dart';
import 'package:kentron_app/src/stage/uso_page.dart';
import 'package:material_ui/material_ui.dart';

import 'apoio_de_erro.dart';

/// Eventos de mentira: o teste não toca em FFI, só na lógica de tela. A prova
/// com o núcleo de verdade vive no teste Rust da ponte e em `bridge_test.dart`.
const _culto = EventoAgenda(
  id: 'culto-1',
  nome: 'Culto da manhã',
  data: '2026-11-22',
  tipo: 'culto',
  execucoes: <ExecucaoAgenda>[
    ExecucaoAgenda(
      songId: 'santo',
      titulo: 'Santo',
      atribuicoes: <AtribuicaoAgenda>[],
    ),
    ExecucaoAgenda(
      songId: 'arranjo-coral',
      titulo: 'Santo (arranjo do coral)',
      versao: 'versão do coral',
      tom: 'D',
      atribuicoes: <AtribuicaoAgenda>[],
    ),
  ],
  core: 'falso 0.0.0',

  participantes: <ParticipanteAgenda>[],
);

/// Evento sem data e sem tipo declarados: a tela diz o que falta.
const _ensaio = EventoAgenda(
  id: 'ensaio-0',
  nome: 'Ensaio de quinta',
  execucoes: <ExecucaoAgenda>[
    ExecucaoAgenda(
      songId: 'hino-3',
      titulo: 'Hino 3',
      atribuicoes: <AtribuicaoAgenda>[],
    ),
  ],
  core: 'falso 0.0.0',

  participantes: <ParticipanteAgenda>[],
);

/// Evento sem música: não há setlist a abrir no Modo Palco.
const _semMusica = EventoAgenda(
  id: 'vazio',
  nome: 'Evento sem música',
  data: '2026-12-01',
  tipo: 'evento',
  execucoes: <ExecucaoAgenda>[],
  core: 'falso 0.0.0',

  participantes: <ParticipanteAgenda>[],
);

const _ensaioComHora = EventoAgenda(
  id: 'ensaio-hora',
  nome: 'Ensaio',
  data: '2026-12-27',
  tipo: 'ensaio',
  horaInicio: '17:00',
  execucoes: <ExecucaoAgenda>[],
  participantes: <ParticipanteAgenda>[],
  core: 'falso 0.0.0',
);

const _cultoComHora = EventoAgenda(
  id: 'culto-hora',
  nome: 'Culto',
  data: '2026-12-27',
  tipo: 'culto',
  horaInicio: '18:00',
  execucoes: <ExecucaoAgenda>[],
  participantes: <ParticipanteAgenda>[],
  core: 'falso 0.0.0',
);

Future<List<EventoAgenda>> _agenda(List<EventoAgenda> eventos) async => eventos;

/// A tabela que o núcleo devolveria para [evento] — o teste da agenda não toca
/// em FFI.
TabelaDaAgenda _tabelaDe(EventoAgenda evento, {int semCifra = 0}) => TabelaDaAgenda(
  eventoId: evento.id,
  eventoNome: evento.nome,
  data: evento.data,
  tipo: evento.tipo,
  linhas: <LinhaDaTabelaAgenda>[
    for (var i = 0; i < evento.execucoes.length; i++)
      LinhaDaTabelaAgenda(
        indice: i + 1,
        songId: evento.execucoes[i].songId,
        titulo: evento.execucoes[i].titulo,
        versao: evento.execucoes[i].versao,
        tom: evento.execucoes[i].tom,
        temCifra: i >= semCifra,
        temGravacao: false,
        links: const LinksDaObra(),
      ),
  ],
  core: 'falso 0.0.0',
);

Future<TabelaDaAgenda> _carregarTabelaFake({
  required String baseDir,
  required String eventoId,
}) async {
  final evento = <EventoAgenda>[_culto, _ensaio, _semMusica].firstWhere(
    (EventoAgenda e) => e.id == eventoId,
  );
  return _tabelaDe(evento);
}

Widget _montar(Widget filho) => MaterialApp(
  locale: const Locale('en'),
  localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
    CoreL10n.delegate,
    ...GlobalMaterialLocalizations.delegates,
  ],
  supportedLocales: CoreL10n.supportedLocales,
  home: filho,
);

/// Toca num item do menu da Agenda.
Future<void> _menu(WidgetTester tester, String chave) async {
  await tester.tap(find.byKey(const Key('agenda-mais')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(Key(chave)));
}

void main() {
  testWidgets('mostra o indicador enquanto o núcleo não responde', (
    tester,
  ) async {
    final resposta = Completer<List<EventoAgenda>>();
    await tester.pumpWidget(
      _montar(
        AgendaPage(
          diretorioBase: '/tmp/biblioteca',
          carregarAgenda: (String _) => resposta.future,
        ),
      ),
    );
    await tester.pump();

    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    resposta.complete(const <EventoAgenda>[]);
    await tester.pumpAndSettle();
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('vazio: biblioteca sem agenda é o estado sem eventos', (
    tester,
  ) async {
    await tester.pumpWidget(
      _montar(
        AgendaPage(
          diretorioBase: '/tmp/biblioteca',
          carregarAgenda: (String _) => _agenda(const <EventoAgenda>[]),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('No events in the agenda yet.'), findsOneWidget);
  });

  testWidgets('o erro do núcleo aparece na tela em vez de virar lista vazia', (
    tester,
  ) async {
    await tester.pumpWidget(
      _montar(
        AgendaPage(
          diretorioBase: '/tmp/biblioteca',
          carregarAgenda: (String _) async =>
              throw StateError('agenda corrompida em culto-1.json'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Could not load the agenda'), findsOneWidget);
    await esperarDetalheDaArea(tester, 'agenda corrompida em culto-1.json');
    // O estado vazio não pode aparecer no lugar do erro.
    expect(find.text('No events in the agenda yet.'), findsNothing);
  });

  testWidgets('lista os eventos com data, tipo e número de músicas', (
    tester,
  ) async {
    String? pedido;
    await tester.pumpWidget(
      _montar(
        AgendaPage(
          diretorioBase: '/tmp/biblioteca',
          carregarAgenda: (String baseDir) async {
            pedido = baseDir;
            return _agenda(const <EventoAgenda>[_culto, _ensaio]);
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(pedido, '/tmp/biblioteca');
    expect(find.text('Culto da manhã'), findsOneWidget);
    // O desenho de 2026-12-10 separa o que estava numa linha só: a **data** vira
    // bloco (dd/MM) e o tipo e a contagem viram etiquetas. A asserção segue o
    // desenho, não o texto concatenado de antes.
    expect(find.text('11/22'), findsOneWidget);
    expect(find.textContaining('Service'), findsOneWidget);
    expect(find.textContaining('2 songs'), findsWidgets);
    expect(find.text('Ensaio de quinta'), findsOneWidget);
    // Sem data, o bloco mostra o calendário vazio (não um texto); o tipo some e
    // fica só a contagem.
    expect(find.byIcon(Icons.event_busy_outlined), findsOneWidget);
    expect(find.textContaining('1 song'), findsWidgets);
  });

  testWidgets('o toque abre a tabela do evento; o palco parte da agenda, pelos ids', (
    tester,
  ) async {
    String? idsPedidos;
    String? diretorioPedido;
    await tester.pumpWidget(
      _montar(
        AgendaPage(
          diretorioBase: '/tmp/biblioteca',
          carregarAgenda: (String _) => _agenda(const <EventoAgenda>[_culto]),
          carregarTabela: _carregarTabelaFake,
          abrirSetlist: (List<String> ids, String diretorio, List<String?> _, {List<int?>? capos, List<int?>? bpms, List<String?>? compassos}) {
            idsPedidos = ids.join(',');
            diretorioPedido = diretorio;
            return const Scaffold(body: Text('Modo Palco'));
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Culto da manhã'));
    await tester.pumpAndSettle();
    expect(find.byType(EventoDaAgendaPage), findsOneWidget);
    expect(find.text('Santo'), findsOneWidget);
    expect(find.text('D'), findsOneWidget);

    await tester.tap(find.byKey(const Key('agenda-abrir-palco')));
    await tester.pumpAndSettle();

    // O setlist vai na ordem da agenda e pelos ids do núcleo (`santo`,
    // `arranjo-coral`), não pelo slug do título das obras.
    expect(idsPedidos, 'santo,arranjo-coral');
    expect(diretorioPedido, '/tmp/biblioteca');
    expect(find.text('Modo Palco'), findsOneWidget);
  });

  testWidgets('o tom que o evento declarou para cada música segue para o '
      'Modo Palco, na ordem da agenda (F5.2)', (tester) async {
    List<String?>? tonsPedidos;
    await tester.pumpWidget(
      _montar(
        AgendaPage(
          diretorioBase: '/tmp/biblioteca',
          carregarAgenda: (String _) => _agenda(const <EventoAgenda>[_culto]),
          carregarTabela: _carregarTabelaFake,
          abrirSetlist: (List<String> _, String __, List<String?> tons, {List<int?>? capos, List<int?>? bpms, List<String?>? compassos}) {
            tonsPedidos = tons;
            return const Scaffold(body: Text('Modo Palco'));
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Culto da manhã'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('agenda-abrir-palco')));
    await tester.pumpAndSettle();

    // `santo` não declarou tom no evento; `arranjo-coral` declarou D.
    expect(tonsPedidos, <String?>[null, 'D']);
  });

  test(
    'o palco de verdade abre o leitor com os ids e os tons do evento (F5.2)',
    () {
      final Widget palco = abrirSetlistNoPalco(
        const <String>['santo', 'arranjo-coral'],
        '/tmp/biblioteca',
        const <String?>[null, 'D'],
      );

      final SongReaderPage leitor = palco as SongReaderPage;
      expect(leitor.idsBiblioteca, <String>['santo', 'arranjo-coral']);
      expect(leitor.tonsDoEvento, <String?>[null, 'D']);
      expect(leitor.diretorioBase, '/tmp/biblioteca');
    },
  );

  testWidgets('abrir o setlist usa o diretório do app quando não é informado', (
    tester,
  ) async {
    String? diretorioPedido;
    await tester.pumpWidget(
      _montar(
        AgendaPage(
          carregarAgenda: (String _) => _agenda(const <EventoAgenda>[_culto]),
          carregarTabela: _carregarTabelaFake,
          abrirSetlist: (List<String> _, String diretorio, List<String?> __, {List<int?>? capos, List<int?>? bpms, List<String?>? compassos}) {
            diretorioPedido = diretorio;
            return const Scaffold(body: Text('Modo Palco'));
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Culto da manhã'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('agenda-abrir-palco')));
    await tester.pumpAndSettle();

    // O mesmo diretório que a LibraryPage usa (`bibliotecaDir()`).
    expect(diretorioPedido, bibliotecaDir());
    expect(diretorioPedido, isNot(''));
  });

  testWidgets('evento sem música não abre o leitor', (tester) async {
    var abriu = false;
    await tester.pumpWidget(
      _montar(
        AgendaPage(
          diretorioBase: '/tmp/biblioteca',
          carregarAgenda: (String _) =>
              _agenda(const <EventoAgenda>[_semMusica]),
          carregarTabela: _carregarTabelaFake,
          abrirSetlist: (List<String> _, String __, List<String?> ___, {List<int?>? capos, List<int?>? bpms, List<String?>? compassos}) {
            abriu = true;
            return const Scaffold(body: Text('Modo Palco'));
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Evento sem música'));
    await tester.pumpAndSettle();

    expect(find.byType(EventoDaAgendaPage), findsOneWidget);
    expect(find.text('No song in this event yet.'), findsOneWidget);
    // No lugar do palco, o botão que resolve o que falta (E-016 F2.5).
    expect(find.byKey(const Key('agenda-abrir-palco')), findsNothing);
    expect(find.byKey(const Key('agenda-montar')), findsOneWidget);
    expect(abriu, isFalse);
    expect(find.text('Modo Palco'), findsNothing);
  });

  testWidgets('a falha da agenda em português também aparece na tela', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('pt'),
        localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
          CoreL10n.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: CoreL10n.supportedLocales,
        home: AgendaPage(
          diretorioBase: '/tmp/biblioteca',
          carregarAgenda: (String _) async =>
              throw StateError('sem library.json'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Não foi possível carregar a agenda'), findsOneWidget);
    await esperarDetalheDaArea(tester, 'sem library.json');
  });

  // ── Montar a agenda: o editor e o atalho de repetir ─────────────────────

  testWidgets('o botão de novo evento abre o editor e a lista recarrega', (
    tester,
  ) async {
    var carregamentos = 0;
    EventoAgenda? pedidoAoEditor;
    await tester.pumpWidget(
      _montar(
        AgendaPage(
          diretorioBase: '/tmp/biblioteca',
          carregarAgenda: (String _) async {
            carregamentos++;
            return carregamentos == 1
                ? const <EventoAgenda>[]
                : const <EventoAgenda>[_culto];
          },
          abrirEditor: (EventoAgenda? evento, String _) {
            pedidoAoEditor = evento;
            return Scaffold(
              body: Builder(
                builder: (BuildContext contexto) => Center(
                  child: TextButton(
                    onPressed: () => Navigator.of(contexto).pop(_culto),
                    child: const Text('gravar o evento'),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('No events in the agenda yet.'), findsOneWidget);

    await tester.tap(find.text('New event'));
    await tester.pumpAndSettle();
    expect(pedidoAoEditor, isNull, reason: 'evento novo: nada a pré-preencher');

    await tester.tap(find.text('gravar o evento'));
    await tester.pumpAndSettle();

    // A agenda recarrega do núcleo e mostra o que foi salvo.
    expect(carregamentos, 2);
    expect(find.text('Event saved'), findsOneWidget);
    expect(find.text('Culto da manhã'), findsOneWidget);
  });

  testWidgets('editar, dentro do evento, abre o editor com ele preenchido', (
    tester,
  ) async {
    EventoAgenda? pedidoAoEditor;
    await tester.pumpWidget(
      _montar(
        AgendaPage(
          diretorioBase: '/tmp/biblioteca',
          carregarAgenda: (String _) => _agenda(const <EventoAgenda>[_culto]),
          abrirEditor: (EventoAgenda? evento, String _) {
            pedidoAoEditor = evento;
            return const Scaffold(body: Text('editor do evento'));
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    // O lápis saiu da lista: ícone sem nome, ao lado de uma linha que já abre o
    // evento (E-016 F2.5). A edição está no menu dele.
    expect(find.byTooltip('Edit event'), findsNothing);
    await tester.tap(find.text('Culto da manhã'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('agenda-editar-evento')));
    await tester.pumpAndSettle();

    expect(find.text('editor do evento'), findsOneWidget);
    expect(pedidoAoEditor?.id, 'culto-1');
    expect(
      pedidoAoEditor?.execucoes.map((ExecucaoAgenda e) => e.songId),
      <String>['santo', 'arranjo-coral'],
      reason: 'o editor recebe as execuções na ordem da agenda',
    );
  });

  testWidgets('o relatório de uso abre pela agenda', (tester) async {
    await tester.pumpWidget(
      _montar(
        AgendaPage(
          diretorioBase: '/tmp/biblioteca',
          carregarAgenda: (String _) => _agenda(const <EventoAgenda>[_culto]),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await _menu(tester, 'agenda-relatorio');
    await tester.pumpAndSettle();

    expect(find.byType(UsoPage), findsOneWidget);
  });

  EventoAgenda evento(String nome, String? data, {String? hora}) => EventoAgenda(
    id: '$nome-$data-$hora',
    nome: nome,
    data: data,
    tipo: 'culto',
    horaInicio: hora,
    execucoes: _culto.execucoes,
    participantes: const <ParticipanteAgenda>[],
    core: 'falso 0.0.0',
  );

  /// A ordem do nome do arquivo na foto da auditoria, com o casamento de 2027 em
  /// cima do culto de depois de amanhã.
  final daAuditoria = <EventoAgenda>[
    evento('Casamento', '2027-02-20'),
    evento('Culto', '2026-12-13'),
    evento('Culto', '2026-12-20'),
    evento('Culto', '2026-12-27'),
    evento('Ensaio', '2026-12-26'),
    evento('Ideias', null),
  ];
  DateTime vespera() => DateTime(2026, 12, 24, 18, 30);

  testWidgets('o próximo evento vem primeiro, e o que passou fica embaixo', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(393, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _montar(
        AgendaPage(
          diretorioBase: '/tmp/biblioteca',
          carregarAgenda: (String _) => _agenda(daAuditoria),
          relogio: vespera,
        ),
      ),
    );
    await tester.pumpAndSettle();
    double topo(Finder f) => tester.getTopLeft(f).dy;
    final emOrdem = <Finder>[
      find.text('Upcoming'),
      find.textContaining('Saturday, December 26'),
      find.text('12/27'),
      find.text('2/20'),
      find.text('No date yet'),
      find.text('Ideias'),
      find.text('Past'),
      find.text('12/20'),
      find.text('12/13'),
    ];
    for (var i = 1; i < emOrdem.length; i++) {
      expect(
        topo(emOrdem[i]),
        greaterThan(topo(emOrdem[i - 1])),
        reason: '${emOrdem[i]} depois de ${emOrdem[i - 1]}',
      );
    }
  });

  group('repetir um evento', () {
    late List<Map<String, String>> pedidos;
    late int carregamentos;
    setUp(() {
      pedidos = <Map<String, String>>[];
      carregamentos = 0;
    });

    Future<void> abrir(
      WidgetTester tester, {
      List<EventoAgenda>? eventos,
      Object? recusa,
      Size tela = const Size(393, 851),
      double letra = 1,
    }) async {
      tester.view.physicalSize = tela;
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = letra;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      await tester.pumpWidget(
        _montar(
          AgendaPage(
            diretorioBase: '/tmp/biblioteca',
            carregarAgenda: (String _) {
              carregamentos++;
              return _agenda(eventos ?? daAuditoria);
            },
            carregarTabela:
                ({required String baseDir, required String eventoId}) async =>
                    _tabelaDe(evento('Culto', '2027-01-03')),
            repetir:
                ({
                  required String baseDir,
                  required String origemId,
                  required String novoId,
                  required String nome,
                  required String data,
                }) async {
                  if (recusa != null) throw recusa;
                  pedidos.add(<String, String>{
                    'base': baseDir,
                    'origem': origemId,
                    'novo': novoId,
                    'nome': nome,
                    'data': data,
                  });
                  return evento(nome, data);
                },
            relogio: vespera,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await _menu(tester, 'agenda-repetir');
      await tester.pumpAndSettle();
    }

    testWidgets('pergunta qual e quando, já com o último e o próximo dia livre', (
      tester,
    ) async {
      await abrir(tester);
      expect(pedidos, isEmpty, reason: 'nada se cria antes da resposta');
      // O culto que passou por último; 27/12 já tem culto, então sugere 03/01.
      expect(find.text('last on Sun, Dec 20 · 2 songs'), findsOneWidget);
      expect(find.text('set for Sat, Dec 26 · 2 songs'), findsOneWidget);
      expect(find.text('Sun, Jan 3'), findsOneWidget);
      expect(find.text('Sun, Jan 10'), findsOneWidget);

      await tester.tap(find.text('Create for Jan 3'));
      await tester.pumpAndSettle();
      expect(pedidos.single, <String, String>{
        'base': '/tmp/biblioteca',
        'origem': 'Culto-2026-12-20-null',
        'novo': 'culto-2027-01-03-183000',
        'nome': 'Culto',
        'data': '2027-01-03',
      });
      expect(carregamentos, 2, reason: 'a lista recarrega depois de repetir');
      expect(
        find.text('Created for Sun, Jan 3. Check the songs and who plays.'),
        findsOneWidget,
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      expect(find.byType(EventoDaAgendaPage), findsOneWidget);
    });

    testWidgets('outro evento e outra data', (tester) async {
      await abrir(tester);
      await tester.tap(find.text('Ensaio').last);
      await tester.pumpAndSettle();
      // O ensaio é de sábado: a sugestão acompanha.
      expect(find.text('Sat, Jan 2'), findsOneWidget);

      await tester.tap(find.byKey(const Key('repetir-outra-data')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('15'));
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Create for Jan 15'));
      await tester.pumpAndSettle();
      expect(pedidos.single['origem'], 'Ensaio-2026-12-26-null');
      expect(pedidos.single['data'], '2027-01-15');
    });

    testWidgets('fechar a folha não cria nada', (tester) async {
      await abrir(tester);
      await tester.tapAt(const Offset(10, 60));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('repetir-evento')), findsNothing);
      expect(pedidos, isEmpty);
      expect(carregamentos, 1);
    });

    testWidgets('avisa quando o dia já tem um evento com o mesmo nome', (
      tester,
    ) async {
      await abrir(tester);
      expect(find.textContaining('This will be a second one'), findsNothing);
      await tester.tap(find.byKey(const Key('repetir-outra-data')));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Previous month'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('27'));
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(find.textContaining('This will be a second one'), findsOneWidget);
      expect(find.text('Create for Dec 27'), findsOneWidget);
    });

    testWidgets('sem evento na agenda avisa em vez de abrir a pergunta', (
      tester,
    ) async {
      await abrir(tester, eventos: const <EventoAgenda>[]);
      expect(find.text('There is no event to repeat.'), findsOneWidget);
      expect(find.byKey(const Key('repetir-evento')), findsNothing);
    });

    testWidgets('a recusa do núcleo aparece sem esvaziar a lista', (
      tester,
    ) async {
      await abrir(
        tester,
        recusa: StateError('já existe um evento com o id culto: não sobrescreve'),
      );
      await tester.tap(find.byKey(const Key('repetir-criar')));
      await tester.pumpAndSettle();
      expect(
        find.text('This event is already in the agenda on this date.'),
        findsOneWidget,
      );
      await esperarDetalheDoErro(tester, 'já existe um evento');
      // Falha de ação não é agenda vazia: a lista continua na tela.
      expect(find.text('Culto'), findsWidgets);
      expect(find.text('No events in the agenda yet.'), findsNothing);
    });

    for (final (tela, letra) in <(Size, double)>[
      (const Size(360, 640), 1),
      (const Size(360, 640), 2),
      (const Size(375, 667), 1),
      (const Size(393, 851), 2),
      (const Size(1280, 800), 1),
    ]) {
      testWidgets(
        'cabe com 12 nomes em ${tela.width.toInt()}×${tela.height.toInt()}, '
        'letra ${(letra * 100).round()}%',
        (tester) async {
          await abrir(
            tester,
            tela: tela,
            letra: letra,
            eventos: <EventoAgenda>[
              for (var i = 1; i <= 12; i++)
                evento(
                  'Celebração de domingo à noite $i',
                  '2026-11-${'$i'.padLeft(2, '0')}',
                ),
            ],
          );
          expect(tester.takeException(), isNull);
          final criar = find.byKey(const Key('repetir-criar'));
          expect(criar.hitTestable(), findsOneWidget);
          expect(tester.getRect(criar).bottom, lessThanOrEqualTo(tela.height));
          expect(tester.getRect(criar).height, greaterThanOrEqualTo(48));

          final mais = find.byKey(const Key('repetir-mais'));
          await tester.ensureVisible(mais);
          await tester.tap(mais);
          await tester.pumpAndSettle();
          final ultimo = find.text('Celebração de domingo à noite 1');
          await tester.ensureVisible(ultimo);
          await tester.pumpAndSettle();
          await tester.tap(ultimo);
          await tester.pumpAndSettle();
          await tester.tap(criar);
          await tester.pumpAndSettle();
          expect(pedidos.single['nome'], 'Celebração de domingo à noite 1');
        },
      );
    }
  });

  testWidgets('exporta a agenda em .ics e diz onde gravou', (tester) async {
    String? diretorioPedido;
    String? conteudoSalvo;
    await tester.pumpWidget(
      _montar(
        AgendaPage(
          diretorioBase: '/tmp/biblioteca',
          carregarAgenda: (String _) => _agenda(const <EventoAgenda>[_culto]),
          gerarIcs: (String base) async {
            diretorioPedido = base;
            return 'BEGIN:VCALENDAR\r\nEND:VCALENDAR\r\n';
          },
          salvarIcs: (String conteudo) async {
            conteudoSalvo = conteudo;
            return '/tmp/agenda.ics';
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    await _menu(tester, 'agenda-exportar');
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('agenda-exportar-dialog')), findsOneWidget);
    await tester.tap(find.byKey(const Key('agenda-exportar-confirmar')));
    await tester.pumpAndSettle();

    expect(diretorioPedido, '/tmp/biblioteca');
    expect(conteudoSalvo, contains('BEGIN:VCALENDAR'));
    expect(
      find.text('Schedule exported: agenda.ics'),
      findsOneWidget,
    );
  });

  testWidgets('cancelar o diálogo não grava nem mente', (tester) async {
    var salvou = false;
    await tester.pumpWidget(
      _montar(
        AgendaPage(
          diretorioBase: '/tmp/biblioteca',
          carregarAgenda: (String _) => _agenda(const <EventoAgenda>[_culto]),
          gerarIcs: (String _) async => 'BEGIN:VCALENDAR',
          salvarIcs: (String _) async {
            salvou = true;
            return null;
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    await _menu(tester, 'agenda-exportar');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('agenda-exportar-confirmar')));
    await tester.pumpAndSettle();

    expect(salvou, isTrue);
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('vazio orienta quem recebeu a agenda e oferece Importar agenda', (
    tester,
  ) async {
    var abriu = false;
    await tester.pumpWidget(
      _montar(
        AgendaPage(
          diretorioBase: '/tmp/biblioteca',
          carregarAgenda: (String _) => _agenda(const <EventoAgenda>[]),
          abrirPacote: () async {
            abriu = true;
            return null;
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.text('Received a schedule? Import the .zip or .ics file.'),
      findsOneWidget,
    );
    final botao = find.byKey(const Key('agenda-importar-visivel'));
    expect(botao, findsOneWidget);
    expect(find.text('Import schedule'), findsOneWidget);
    await tester.tap(botao);
    await tester.pumpAndSettle();
    expect(abriu, isTrue, reason: 'o botão visível abre o seletor de pacote');
  });

  testWidgets('com eventos, Importar agenda continua visível acima da lista', (
    tester,
  ) async {
    await tester.pumpWidget(
      _montar(
        AgendaPage(
          diretorioBase: '/tmp/biblioteca',
          carregarAgenda: (String _) => _agenda(const <EventoAgenda>[_culto]),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('agenda-importar-visivel')), findsOneWidget);
    expect(find.text('Import schedule'), findsOneWidget);
    expect(find.text('Culto da manhã'), findsOneWidget);
  });

  // ── Importar agenda: pacote do evento (E-012 B2) ─────────────────────────

  testWidgets('importar agenda: escolhe o pacote, confere, aplica e recarrega', (
    tester,
  ) async {
    var carregamentos = 0;
    List<String>? substituirPedido;
    await tester.pumpWidget(
      _montar(
        AgendaPage(
          diretorioBase: '/tmp/biblioteca',
          carregarAgenda: (String _) async {
            carregamentos++;
            return carregamentos == 1
                ? const <EventoAgenda>[]
                : const <EventoAgenda>[_culto];
          },
          abrirPacote: () async => '/tmp/pacote.zip',
          conferirPacote:
              ({required String baseDir, required String arquivo}) async {
                expect(baseDir, '/tmp/biblioteca');
                expect(arquivo, '/tmp/pacote.zip');
                return const PreviaDoPacoteAgenda(
                  eventoId: 'culto-1',
                  eventoNome: 'Culto da manhã',
                  eventoData: '2026-11-22',
                  eventoTipo: 'culto',
                  eventoEstado: EstadoDoEventoAgenda.novo,
                  obrasNovas: <String>['santo'],
                  musicas: <MusicaDoPacoteVista>[
                    MusicaDoPacoteVista(
                      id: 'santo',
                      titulo: 'Santo',
                      estado: EstadoDoEventoAgenda.novo,
                    ),
                  ],
                  obrasIguais: <String>[],
                  obrasConflito: <String>[],
                  obrasRecusadas: <ObraRecusadaVista>[],
                  obrasFaltantes: <String>[],
                  corrompidos: <String>[],
                  totalArquivos: 2,
                  podeAplicar: true,
                );
              },
          aplicarPacote:
              ({
                required String baseDir,
                required String arquivo,
                required List<String> substituir,
              }) async {
                substituirPedido = substituir;
                return const ResultadoDaImportacaoDaAgenda(
                  eventoGravado: true,
                  eventoMantido: false,
                  eventoIgual: false,
                  obrasEscritas: <String>['santo'],
                  obrasMantidas: <String>[],
                  obrasIguais: <String>[],
                  indexadas: <String>['santo'],
                );
              },
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('agenda-importar-visivel')));
    await tester.pumpAndSettle();
    expect(find.byType(ImportarAgendaPage), findsOneWidget);
    expect(find.text('Culto da manhã'), findsOneWidget);
    expect(find.text('Santo'), findsOneWidget);
    expect(find.text('new'), findsOneWidget);

    await tester.tap(find.byKey(const Key('agenda-importar-aplicar')));
    await tester.pumpAndSettle();

    expect(substituirPedido, isEmpty);
    expect(carregamentos, 2, reason: 'a agenda recarrega depois de importar');
    expect(find.text('Culto da manhã'), findsOneWidget);
    expect(find.text('Event received. 1 song received.'), findsOneWidget);
  });

  testWidgets('cancelar o seletor de pacote não abre a importação', (
    tester,
  ) async {
    var conferiu = false;
    await tester.pumpWidget(
      _montar(
        AgendaPage(
          diretorioBase: '/tmp/biblioteca',
          carregarAgenda: (String _) => _agenda(const <EventoAgenda>[_culto]),
          abrirPacote: () async => null,
          conferirPacote:
              ({required String baseDir, required String arquivo}) async {
                conferiu = true;
                throw StateError('não deveria conferir');
              },
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('agenda-importar-visivel')));
    await tester.pumpAndSettle();

    expect(conferiu, isFalse);
    expect(find.byType(ImportarAgendaPage), findsNothing);
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('icsInicial importa na abertura e diz o que entrou', (
    tester,
  ) async {
    String? recebido;
    var recargas = 0;
    await tester.pumpWidget(
      _montar(
        AgendaPage(
          diretorioBase: '/tmp/biblioteca',
          icsInicial: 'BEGIN:VCALENDAR',
          consumirIcsRecebido: () async {
            fail('não deve consultar o canal quando o texto já veio');
          },
          importarIcs: ({required String baseDir, required String texto}) async {
            recebido = '$baseDir::$texto';
            return const ResultadoImportacaoIcs(
              eventosImportados: <String>['ensaio-importado'],
              contatosImportados: 1,
            );
          },
          carregarAgenda: (String _) async {
            recargas += 1;
            return _agenda(const <EventoAgenda>[_culto]);
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(recebido, '/tmp/biblioteca::BEGIN:VCALENDAR');
    expect(find.text('Imported 1 event(s) and 1 contact(s).'), findsOneWidget);
    expect(recargas, 2, reason: 'carrega antes e recarrega depois de importar');
  });

  testWidgets('cartão mostra intervalo efetivo e motivo do corte', (
    tester,
  ) async {
    await tester.pumpWidget(
      _montar(
        AgendaPage(
          diretorioBase: '/tmp/biblioteca',
          carregarAgenda: (String _) =>
              _agenda(const <EventoAgenda>[_ensaioComHora, _cultoComHora]),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('17:00–18:00'), findsOneWidget);
    expect(find.text('Ends at 18:00 — start of Culto'), findsOneWidget);
    expect(find.textContaining('18:00–22:00'), findsOneWidget);
    expect(
      find.textContaining('Ends at'),
      findsOneWidget,
      reason: 'o fim já está no intervalo; só o corte se explica',
    );
  });

  testWidgets('o próximo evento é o maior cartão e diz o que falta', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(393, 851);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final abertos = <List<String>>[];
    final tabela = _tabelaDe(
      evento('Ensaio', '2026-12-26'),
      semCifra: 1,
    );
    await tester.pumpWidget(
      _montar(
        AgendaPage(
          diretorioBase: '/tmp/biblioteca',
          carregarAgenda: (String _) => _agenda(daAuditoria),
          carregarTabela:
              ({required String baseDir, required String eventoId}) async =>
                  tabela,
          abrirSetlist:
              (ids, diretorio, tons, {capos, bpms, compassos}) {
                abertos.add(ids);
                return const Scaffold(body: Text('palco'));
              },
          relogio: vespera,
        ),
      ),
    );
    await tester.pumpAndSettle();

    final cartao = find.byKey(const Key('agenda-proximo'));
    for (final outro in find.byType(EventoNaLista).evaluate()) {
      expect(
        tester.getSize(cartao).height,
        greaterThan(outro.size!.height),
      );
    }
    expect(find.text('1 chart missing'), findsOneWidget);
    for (final texto in tester.widgetList<Text>(find.byType(Text))) {
      final tamanho = texto.style?.fontSize;
      if (tamanho != null) expect(tamanho, greaterThanOrEqualTo(12));
    }

    await tester.tap(find.byKey(const Key('agenda-proximo-palco')));
    await tester.pumpAndSettle();
    expect(find.text('palco'), findsOneWidget);
    expect(abertos, hasLength(1));
  });
}
