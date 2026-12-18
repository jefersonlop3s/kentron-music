//! A tela do histórico do evento (ADR-0043): mostra as versões, a em uso e a
//! pendente, e o músico pode voltar a uma delas sem cópia.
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

  testWidgets('lista as revisões, mostra a pendente e volta a uma sem cópia', (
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

    await tester.tap(find.byKey(ValueKey<String>('evento-usar-$revBanda')));
    await tester.pumpAndSettle();

    expect(chamadas, <String>['usar:domingo:$revBanda']);
    expect(resultado, _daBanda);
    expect(
      find.text('Da banda, esperando você'),
      findsNothing,
      reason: 'a página foi fechada depois de usar',
    );
  });
}
