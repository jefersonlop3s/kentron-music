//! A tela do histórico do evento (ADR-0043): mostra as versões, a em uso, a
//! pendente e a fixa; o músico pode usar uma, comparar com a em uso, fixar,
//! soltar e apagar — sem cópia.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/main.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/biblioteca_dir.dart';
import 'package:kentron_app/src/stage/evento_da_agenda.dart';
import 'package:kentron_app/src/stage/revisoes_do_evento.dart';
import 'package:kentron_app/src/stage/revisoes_do_evento_page.dart';
import 'package:material_ui/material_ui.dart';

const _domingo = EventoAgenda(
  id: 'domingo',
  nome: 'Culto de domingo',
  data: '2026-12-20',
  tipo: 'culto',
  execucoes: <ExecucaoAgenda>[
    ExecucaoAgenda(songId: 'santo', titulo: 'Santo', atribuicoes: []),
  ],
  participantes: <ParticipanteAgenda>[],
  core: 'falso 0.0.0',
);

const _daBanda = EventoAgenda(
  id: 'domingo',
  nome: 'Culto de domingo',
  data: '2026-12-20',
  tipo: 'culto',
  execucoes: <ExecucaoAgenda>[
    ExecucaoAgenda(songId: 'santo', titulo: 'Santo', atribuicoes: []),
    ExecucaoAgenda(songId: 'quao-grande', titulo: 'Quão', atribuicoes: []),
  ],
  participantes: <ParticipanteAgenda>[],
  core: 'falso 0.0.0',
);

const _daNoite = EventoAgenda(
  id: 'domingo',
  nome: 'Culto da noite',
  data: '2026-12-20',
  tipo: 'culto',
  execucoes: <ExecucaoAgenda>[
    ExecucaoAgenda(songId: 'santo', titulo: 'Santo', atribuicoes: []),
  ],
  participantes: <ParticipanteAgenda>[],
  core: 'falso 0.0.0',
);

void main() {
  late Directory temp;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('kentron-evento-tela-');
    definirBibliotecaDirParaTeste(temp.path);
  });

  tearDown(() async {
    definirBibliotecaDirParaTeste(null);
    if (temp.existsSync()) await temp.delete(recursive: true);
  });

  Future<void> abrir(
    WidgetTester tester,
    HistoricoDoEvento Function() historico,
    void Function(EventoAgenda) aoUsar, {
    required void Function(String rev, {required bool fixa}) fixar,
    required void Function(String rev) apagar,
  }) async {
    await tester.pumpWidget(
      KentronApp(
        locale: const Locale('pt'),
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () async {
                  final salvo = await Navigator.of(context).push<EventoAgenda>(
                    MaterialPageRoute<EventoAgenda>(
                      builder: (_) => RevisoesDoEventoPage(
                        evento: _domingo,
                        listar: ({required baseDir, required evento}) async {
                          expect(baseDir, temp.path);
                          return historico();
                        },
                        usar:
                            ({
                              required baseDir,
                              required id,
                              required rev,
                            }) async {
                              final salvo =
                                  rev ==
                                      revDoConteudoDoEvento(
                                        eventoParaTexto(_daBanda),
                                      )
                                  ? _daBanda
                                  : _daNoite;
                              aoUsar(salvo);
                              return salvo;
                            },
                        fixar:
                            ({
                              required baseDir,
                              required id,
                              required rev,
                              required bool fixa,
                            }) async {
                              fixar(rev, fixa: fixa);
                              return historico();
                            },
                        apagar:
                            ({
                              required baseDir,
                              required id,
                              required rev,
                            }) async {
                              apagar(rev);
                              return historico();
                            },
                      ),
                    ),
                  );
                  if (salvo != null) aoUsar(salvo);
                },
                child: const Text('abrir'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();
  }

  Future<void> menu(WidgetTester tester, String rev, String item) async {
    await tester.tap(find.byKey(ValueKey<String>('evento-acoes-$rev')));
    await tester.pumpAndSettle();
    await tester.tap(find.text(item));
    await tester.pumpAndSettle();
  }

  testWidgets('lista as versões, mostra a pendente e volta a uma sem cópia', (
    tester,
  ) async {
    final textoMeu = eventoParaTexto(_domingo);
    final textoBanda = eventoParaTexto(_daBanda);
    final revMeu = revDoConteudoDoEvento(textoMeu);
    final revBanda = revDoConteudoDoEvento(textoBanda);
    var atual = revMeu;
    final chamadas = <String>[];
    HistoricoDoEvento historico() => HistoricoDoEvento(
      id: 'domingo',
      atual: atual,
      revisoes: <RevisaoDeEvento>[
        RevisaoDeEvento(
          rev: revMeu,
          texto: textoMeu,
          origem: OrigemDaRevisaoDeEvento.anterior,
        ),
        RevisaoDeEvento(
          rev: revBanda,
          texto: textoBanda,
          origem: OrigemDaRevisaoDeEvento.banda,
          autor: 'bb22',
          em: '2026-12-18T12:00:00Z',
          pendente: true,
        ),
      ],
    );
    EventoAgenda? resultado;
    await tester.pumpWidget(
      KentronApp(
        locale: const Locale('pt'),
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () async {
                  resultado = await Navigator.of(context).push<EventoAgenda>(
                    MaterialPageRoute<EventoAgenda>(
                      builder: (_) => RevisoesDoEventoPage(
                        evento: _domingo,
                        listar: ({required baseDir, required evento}) async {
                          expect(baseDir, temp.path);
                          return historico();
                        },
                        usar:
                            ({
                              required baseDir,
                              required id,
                              required rev,
                            }) async {
                              chamadas.add('usar:$id:$rev');
                              atual = rev;
                              return _daBanda;
                            },
                        fixar:
                            ({
                              required baseDir,
                              required id,
                              required rev,
                              required bool fixa,
                            }) async => historico(),
                        apagar:
                            ({
                              required baseDir,
                              required id,
                              required rev,
                            }) async => historico(),
                      ),
                    ),
                  );
                },
                child: const Text('abrir'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();

    expect(find.text('Culto de domingo'), findsOneWidget);
    expect(find.text('De antes do histórico'), findsOneWidget);
    expect(find.text('Recebida da banda'), findsOneWidget);
    expect(find.text('Da banda, esperando você'), findsOneWidget);
    expect(find.text('Em uso'), findsOneWidget);
    expect(find.textContaining('por bb22'), findsOneWidget);

    await menu(tester, revBanda, 'Usar esta');

    expect(chamadas, <String>['usar:domingo:$revBanda']);
    expect(resultado, _daBanda);
  });

  testWidgets('fixa, solta, apaga com confirmação e protege a em uso e a fixa', (
    tester,
  ) async {
    final textoMeu = eventoParaTexto(_domingo);
    final textoBanda = eventoParaTexto(_daBanda);
    final textoNoite = eventoParaTexto(_daNoite);
    final revMeu = revDoConteudoDoEvento(textoMeu);
    final revBanda = revDoConteudoDoEvento(textoBanda);
    final revNoite = revDoConteudoDoEvento(textoNoite);
    final revisoes = <RevisaoDeEvento>[
      RevisaoDeEvento(
        rev: revMeu,
        texto: textoMeu,
        origem: OrigemDaRevisaoDeEvento.anterior,
      ),
      RevisaoDeEvento(
        rev: revBanda,
        texto: textoBanda,
        origem: OrigemDaRevisaoDeEvento.banda,
        autor: 'bb22',
      ),
      RevisaoDeEvento(
        rev: revNoite,
        texto: textoNoite,
        origem: OrigemDaRevisaoDeEvento.local,
      ),
    ];
    final chamadas = <String>[];
    await abrir(
      tester,
      () => HistoricoDoEvento(id: 'domingo', atual: revMeu, revisoes: revisoes),
      (_) {},
      fixar: (rev, {required fixa}) {
        chamadas.add('fixar:$rev:$fixa');
        revisoes.firstWhere((r) => r.rev == rev).fixa = fixa;
      },
      apagar: (rev) {
        chamadas.add('apagar:$rev');
        revisoes.removeWhere((r) => r.rev == rev);
      },
    );

    await menu(tester, revBanda, 'Fixar');
    expect(chamadas, <String>['fixar:$revBanda:true']);
    expect(find.text('Revisão fixada.'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(ValueKey<String>('evento-revisao-$revBanda')),
        matching: find.text('Fixada'),
      ),
      findsOneWidget,
    );

    // A fixa oferece soltar; soltar devolve para a lista sem a etiqueta.
    await menu(tester, revBanda, 'Soltar');
    expect(chamadas.last, 'fixar:$revBanda:false');
    // A barra anterior ainda está na tela: avança o relógio dela e espera a nova.
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(find.text('Revisão solta.'), findsOneWidget);

    // A em uso não se apaga: o item fica desabilitado e diz por quê.
    await tester.tap(find.byKey(ValueKey<String>('evento-acoes-$revMeu')));
    await tester.pumpAndSettle();
    expect(find.text('Usar esta'), findsNothing);
    expect(find.text('Comparar com o em uso'), findsNothing);
    expect(
      find.text('O evento em uso não se apaga. Use outro antes.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Apagar'));
    await tester.pumpAndSettle();
    expect(find.text('Apagar esta versão do evento?'), findsNothing);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    // Apagar a versão local pede confirmação: cancelar não apaga.
    await menu(tester, revNoite, 'Apagar');
    expect(find.text('Apagar esta versão do evento?'), findsOneWidget);
    expect(
      find.text(
        'Ela sai do histórico e não dá para recuperar. O evento em uso não muda.',
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(
      find.byKey(ValueKey<String>('evento-revisao-$revNoite')),
      findsOneWidget,
    );

    await menu(tester, revNoite, 'Apagar');
    await tester.tap(find.widgetWithText(FilledButton, 'Apagar'));
    await tester.pumpAndSettle();
    expect(chamadas.last, 'apagar:$revNoite');
    expect(
      find.byKey(ValueKey<String>('evento-revisao-$revNoite')),
      findsNothing,
    );
  });

  testWidgets('a fixa não se apaga e diz por quê', (tester) async {
    final textoMeu = eventoParaTexto(_domingo);
    final textoBanda = eventoParaTexto(_daBanda);
    final revMeu = revDoConteudoDoEvento(textoMeu);
    final revBanda = revDoConteudoDoEvento(textoBanda);
    await abrir(
      tester,
      () => HistoricoDoEvento(
        id: 'domingo',
        atual: revMeu,
        revisoes: <RevisaoDeEvento>[
          RevisaoDeEvento(
            rev: revMeu,
            texto: textoMeu,
            origem: OrigemDaRevisaoDeEvento.anterior,
          ),
          RevisaoDeEvento(
            rev: revBanda,
            texto: textoBanda,
            origem: OrigemDaRevisaoDeEvento.banda,
            fixa: true,
          ),
        ],
      ),
      (_) {},
      fixar: (_, {required fixa}) {},
      apagar: (_) {},
    );
    await tester.tap(find.byKey(ValueKey<String>('evento-acoes-$revBanda')));
    await tester.pumpAndSettle();
    expect(find.text('Solte a revisão antes de apagá-la.'), findsOneWidget);
  });

  testWidgets('compara com a em uso e "Usar esta" na comparação usa a versão', (
    tester,
  ) async {
    final textoMeu = eventoParaTexto(_domingo);
    final textoBanda = eventoParaTexto(_daBanda);
    final revMeu = revDoConteudoDoEvento(textoMeu);
    final revBanda = revDoConteudoDoEvento(textoBanda);
    var atual = revMeu;
    var usado = false;
    await abrir(
      tester,
      () => HistoricoDoEvento(
        id: 'domingo',
        atual: atual,
        revisoes: <RevisaoDeEvento>[
          RevisaoDeEvento(
            rev: revMeu,
            texto: textoMeu,
            origem: OrigemDaRevisaoDeEvento.anterior,
          ),
          RevisaoDeEvento(
            rev: revBanda,
            texto: textoBanda,
            origem: OrigemDaRevisaoDeEvento.banda,
            autor: 'bb22',
          ),
        ],
      ),
      (salvo) {
        if (salvo == _daBanda) usado = true;
      },
      fixar: (_, {required fixa}) {},
      apagar: (_) {},
    );
    await menu(tester, revBanda, 'Comparar com o em uso');
    expect(find.text('O que muda'), findsOneWidget);
    expect(find.text('+ Música: quao-grande'), findsOneWidget);
    expect(find.text('− nome: Culto de domingo'), findsNothing);
    await tester.tap(find.widgetWithText(FilledButton, 'Usar esta'));
    await tester.pumpAndSettle();
    expect(usado, isTrue, reason: 'a comparação devolveu "usar" para a lista');
  });
}
