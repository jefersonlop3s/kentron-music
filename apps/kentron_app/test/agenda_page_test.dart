import 'dart:async';

import 'package:core_l10n/core_l10n.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/agenda_page.dart';
import 'package:kentron_app/src/stage/evento_da_agenda_page.dart';
import 'package:kentron_app/src/stage/importar_agenda_page.dart';
import 'package:kentron_app/src/stage/library_page.dart';
import 'package:kentron_app/src/stage/song_reader_page.dart';
import 'package:kentron_app/src/stage/uso_page.dart';
import 'package:material_ui/material_ui.dart';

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
TabelaDaAgenda _tabelaDe(EventoAgenda evento) => TabelaDaAgenda(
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
        temCifra: true,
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
    expect(
      find.textContaining('agenda corrompida em culto-1.json'),
      findsOneWidget,
    );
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
    expect(find.text('22/11'), findsOneWidget);
    expect(find.text('culto'), findsOneWidget);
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
    final botao = tester.widget<FilledButton>(
      find.byKey(const Key('agenda-abrir-palco')),
    );
    expect(botao.onPressed, isNull, reason: 'sem música não há setlist');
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
    expect(find.textContaining('sem library.json'), findsOneWidget);
  });

  // ── Montar a agenda: o editor e o atalho de repetir ─────────────────────

  /// O evento que o atalho de repetir cria, como o núcleo o devolveria.
  const repetido = EventoAgenda(
    id: 'ensaio-de-quinta-20261129-200000',
    nome: 'Ensaio de quinta',
    data: '2026-11-29',
    tipo: 'ensaio',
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

  testWidgets('a lápide do evento abre o editor com ele preenchido', (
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

    await tester.tap(find.byTooltip('Edit event'));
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

    await tester.tap(find.byTooltip('Usage report'));
    await tester.pumpAndSettle();

    expect(find.byType(UsoPage), findsOneWidget);
  });

  testWidgets('repetir a agenda anterior manda o id do nome e do relógio', (
    tester,
  ) async {
    var carregamentos = 0;
    String? basePedida;
    String? idPedido;
    String? nomePedido;
    await tester.pumpWidget(
      _montar(
        AgendaPage(
          diretorioBase: '/tmp/biblioteca',
          carregarAgenda: (String _) async {
            carregamentos++;
            return carregamentos == 1
                ? const <EventoAgenda>[_culto, _ensaio]
                : const <EventoAgenda>[_culto, _ensaio, repetido];
          },
          repetir:
              ({
                required String baseDir,
                required String novoId,
                required String nome,
                String? data,
              }) async {
                basePedida = baseDir;
                idPedido = novoId;
                nomePedido = nome;
                return repetido;
              },
          relogio: () => DateTime.utc(2026, 11, 29, 20, 0, 0),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Repeat the previous event'));
    await tester.pumpAndSettle();

    // O anterior é o último evento da lista — a mesma ordem do núcleo.
    expect(nomePedido, 'Ensaio de quinta');
    expect(idPedido, 'ensaio-de-quinta-20261129-200000');
    expect(basePedida, '/tmp/biblioteca');
    expect(carregamentos, 2, reason: 'a lista recarrega depois de repetir');
    expect(
      find.text('Event copied from the previous one: check the versions.'),
      findsOneWidget,
    );
  });

  testWidgets('repetir sem evento anterior avisa em vez de chamar o núcleo', (
    tester,
  ) async {
    var chamou = false;
    await tester.pumpWidget(
      _montar(
        AgendaPage(
          diretorioBase: '/tmp/biblioteca',
          carregarAgenda: (String _) => _agenda(const <EventoAgenda>[]),
          repetir:
              ({
                required String baseDir,
                required String novoId,
                required String nome,
                String? data,
              }) async {
                chamou = true;
                return repetido;
              },
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Repeat the previous event'));
    await tester.pumpAndSettle();

    expect(find.text('There is no previous event to repeat.'), findsOneWidget);
    expect(chamou, isFalse, reason: 'sem anterior não há o que repetir');
  });

  testWidgets('a recusa do núcleo ao repetir aparece sem esvaziar a lista', (
    tester,
  ) async {
    await tester.pumpWidget(
      _montar(
        AgendaPage(
          diretorioBase: '/tmp/biblioteca',
          carregarAgenda: (String _) => _agenda(const <EventoAgenda>[_culto]),
          repetir:
              ({
                required String baseDir,
                required String novoId,
                required String nome,
                String? data,
              }) async => throw StateError(
                'já existe um evento com o id culto-da-manha-20261129: repetir não sobrescreve',
              ),
          relogio: () => DateTime.utc(2026, 11, 29),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Repeat the previous event'));
    await tester.pumpAndSettle();

    expect(
      find.textContaining('Could not repeat the previous event'),
      findsOneWidget,
    );
    expect(
      find.textContaining('já existe um evento com o id'),
      findsOneWidget,
      reason: 'a mensagem do núcleo vem inteira',
    );
    // Falha de ação não é agenda vazia: a lista continua na tela.
    expect(find.text('Culto da manhã'), findsOneWidget);
    expect(find.text('No events in the agenda yet.'), findsNothing);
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

    await tester.tap(find.byIcon(Icons.calendar_month_outlined));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('agenda-exportar-dialog')), findsOneWidget);
    await tester.tap(find.byKey(const Key('agenda-exportar-confirmar')));
    await tester.pumpAndSettle();

    expect(diretorioPedido, '/tmp/biblioteca');
    expect(conteudoSalvo, contains('BEGIN:VCALENDAR'));
    expect(
      find.textContaining('Schedule exported: /tmp/agenda.ics'),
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

    await tester.tap(find.byIcon(Icons.calendar_month_outlined));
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

    await tester.tap(find.byKey(const Key('agenda-importar')));
    await tester.pumpAndSettle();
    expect(find.byType(ImportarAgendaPage), findsOneWidget);
    expect(find.text('Culto da manhã'), findsOneWidget);
    expect(find.textContaining('1 new work(s)'), findsOneWidget);

    await tester.tap(find.byKey(const Key('agenda-importar-aplicar')));
    await tester.pumpAndSettle();

    expect(substituirPedido, isEmpty);
    expect(carregamentos, 2, reason: 'a agenda recarrega depois de importar');
    expect(find.text('Culto da manhã'), findsOneWidget);
    expect(find.text('Event imported. 1 work(s) imported.'), findsOneWidget);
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

    await tester.tap(find.byKey(const Key('agenda-importar')));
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

    expect(find.text('17:00–18:00'), findsOneWidget);
    expect(find.text('Ends at 18:00 — start of Culto'), findsOneWidget);
    expect(find.text('18:00–22:00'), findsOneWidget);
    expect(find.text('Ends at 22:00 (4 h after start)'), findsOneWidget);
  });}
