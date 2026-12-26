//! A tela da decisão sobre uma cifra (ou evento) **retida** (ADR-0039 §5): o
//! cartão "Cifras da banda" ganha o botão "Decidir" em cada item retido, e o
//! diálogo mostra a versão do músico e a da banda **antes** de qualquer troca.
//! Aqui se prova o que a **tela** mostra e pede; a troca de verdade é provada em
//! `decisao_da_cifra_retida_test.dart`. Em inglês, o idioma-modelo.
import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/main.dart';
import 'package:kentron_app/src/rust/banda.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/rust/revisoes.dart' show ClasseDaRecebida;
import 'package:kentron_app/src/stage/banda_no_app.dart';
import 'package:kentron_app/src/stage/banda_page.dart';
import 'package:kentron_app/src/stage/cifras_da_banda.dart';
import 'package:kentron_app/src/stage/cifras_recebidas.dart';
import 'package:material_ui/material_ui.dart';

import 'suporte/banda_falsa.dart';
import 'suporte/cifras_falsas.dart';

const _minha = '{title: Quão Grande}\n{key: D}\n\n[D]a cifra do músico\n';

BandaFalsa _numaBanda(CifrasFalsas cifras) => BandaFalsa()
  ..papel = PapelNaBanda.membro
  ..nomeDaBanda = 'Louvor'
  ..minhaChave = 'aa11'
  ..membros = <MembroVisto>[
    membroDe('bb22', 'iPhone do líder', ehHost: true),
    membroDe('cc33', 'Teclado'),
  ]
  ..cifras = cifras;

Recebido _retida(String id) =>
    recebidoDe(id, DestinoDoRecebido.retida, autor: 'bb22');

SongSummary _musica(String id, String titulo) => SongSummary(
  id: id,
  title: titulo,
  titulo: titulo,
  artist: '',
  sections: 1,
  chords: const <String>[],
  core: 'falso 0.0.0',
  temGravacao: false,
);

Future<void> _montar(
  WidgetTester tester,
  BandaFalsa banda, {
  Locale locale = const Locale('en'),
}) async {
  tester.view.physicalSize = const Size(600, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    KentronApp(
      locale: locale,
      home: BandaPage(
        banda: banda,
        lerQr: (_) async => null,
        cameraDisponivel: false,
        nomeDoAparelhoPadrao: 'iPhone',
        carregarBiblioteca: ({required String baseDir}) async => <SongSummary>[
          _musica('santo', 'Santo'),
        ],
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _abrir(WidgetTester tester, String id) async {
  await tester.tap(find.byKey(Key('banda-decidir-obra-$id')));
  await tester.pumpAndSettle();
}

Future<void> _tocar(WidgetTester tester, String chave) async {
  await tester.tap(find.byKey(Key(chave)));
  await tester.pumpAndSettle();
}

String _texto(WidgetTester tester, String chave) =>
    tester.widget<Text>(find.byKey(Key(chave))).data!;

void main() {
  group('o botão e o diálogo', () {
    testWidgets('cada cifra retida tem o seu botão Decidir', (tester) async {
      final cifras = CifrasFalsas()
        ..mostrar(
          retidas: <Recebido>[_retida('quao-grande'), _retida('santo')],
        );
      await _montar(tester, _numaBanda(cifras));
      expect(find.byKey(const Key('banda-decidir-obra-quao-grande')), findsOne);
      expect(find.byKey(const Key('banda-decidir-obra-santo')), findsOne);
      expect(find.text('Decide'), findsNWidgets(2));
    });

    testWidgets('sem nada retido não há botão', (tester) async {
      final cifras = CifrasFalsas()
        ..mostrar(
          novas: <Recebido>[recebidoDe('santo', DestinoDoRecebido.nova)],
        );
      await _montar(tester, _numaBanda(cifras));
      expect(find.text('Decide'), findsNothing);
    });

    testWidgets('mostra a versão do músico e a da banda, e avisa que a dele '
        'fica guardada; abrir não decide nada', (tester) async {
      // Duas retidas: o botão tem de abrir **a do item em que se toca**.
      final cifras = CifrasFalsas()
        ..minhasVersoes['quao-grande'] = _minha
        ..mostrar(
          retidas: <Recebido>[_retida('santo'), _retida('quao-grande')],
        );
      await _montar(tester, _numaBanda(cifras));

      await _abrir(tester, 'quao-grande');

      expect(find.text('The band sent another version'), findsOneWidget);
      expect(
        find.text(
          'quao-grande, from iPhone do líder. '
          'Yours stays as it is until you choose.',
        ),
        findsOneWidget,
      );
      expect(
        _texto(tester, 'banda-decidir-minha'),
        contains('a cifra do músico'),
      );
      expect(_texto(tester, 'banda-decidir-da-banda'), '{title: quao-grande}');
      expect(find.text('Yours'), findsOneWidget);
      expect(find.text("The band's"), findsOneWidget);
      expect(
        find.text(
          'If you use the band\'s, yours stays in the chart\'s history, '
          'and you can go back to it.',
        ),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('banda-decidir-parentesco')),
        findsNothing,
        reason: 'sem classe, não se afirma de onde a da banda partiu',
      );
      expect(cifras.chamadas, <String>[
        'minha:quao-grande',
      ], reason: 'só leu a dele; nada foi decidido');
    });

    for (final c in <({ClasseDaRecebida classe, String frase})>[
      (
        classe: ClasseDaRecebida.atualizacao,
        frase: 'It comes from the chart you use: it is an update of it.',
      ),
      (
        classe: ClasseDaRecebida.outroCaminho,
        frase: 'It does not come from the chart you use: it is another path.',
      ),
    ]) {
      testWidgets('diz de onde a da banda partiu: ${c.classe.name}', (
        tester,
      ) async {
        final cifras = CifrasFalsas()
          ..minhasVersoes['quao-grande'] = _minha
          ..mostrar(
            retidas: <Recebido>[
              recebidoDe(
                'quao-grande',
                DestinoDoRecebido.retida,
                autor: 'bb22',
                classe: c.classe,
              ),
            ],
          );
        await _montar(tester, _numaBanda(cifras));
        await _abrir(tester, 'quao-grande');

        expect(_texto(tester, 'banda-decidir-parentesco'), c.frase);
      });
    }

    testWidgets('quando o músico já não tem a dele, diz isso e não promete '
        'cópia', (tester) async {
      final cifras = CifrasFalsas()
        ..mostrar(retidas: <Recebido>[_retida('quao-grande')]);
      await _montar(tester, _numaBanda(cifras));
      await _abrir(tester, 'quao-grande');
      expect(find.text('You no longer have this one.'), findsOneWidget);
      expect(find.byKey(const Key('banda-decidir-aviso')), findsNothing);
    });

    testWidgets('"Decide later" fecha sem mudar nada e o item segue na '
        'lista', (tester) async {
      final cifras = CifrasFalsas()
        ..minhasVersoes['quao-grande'] = _minha
        ..mostrar(retidas: <Recebido>[_retida('quao-grande')]);
      await _montar(tester, _numaBanda(cifras));
      await _abrir(tester, 'quao-grande');

      await _tocar(tester, 'banda-decidir-depois');

      expect(find.byKey(const Key('banda-decidir')), findsNothing);
      expect(cifras.chamadas, <String>['minha:quao-grande']);
      expect(find.byKey(const Key('banda-decidir-obra-quao-grande')), findsOne);
    });

    testWidgets('tocar fora do diálogo também é decidir depois', (
      tester,
    ) async {
      final cifras = CifrasFalsas()
        ..minhasVersoes['quao-grande'] = _minha
        ..mostrar(retidas: <Recebido>[_retida('quao-grande')]);
      await _montar(tester, _numaBanda(cifras));
      await _abrir(tester, 'quao-grande');

      await tester.tapAt(const Offset(4, 4));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('banda-decidir')), findsNothing);
      expect(cifras.chamadas, <String>['minha:quao-grande']);
      expect(find.byKey(const Key('banda-decidir-obra-quao-grande')), findsOne);
    });
  });

  group('a escolha', () {
    testWidgets('"Use the band\'s" pede a troca, diz onde a dele ficou e tira '
        'o item da lista', (tester) async {
      final cifras = CifrasFalsas()
        ..minhasVersoes['quao-grande'] = _minha
        ..decisao = const DecisaoAplicada(
          ResultadoDaTroca.trocada,
          copia: 'quao-grande-minha',
        )
        ..mostrar(retidas: <Recebido>[_retida('quao-grande')]);
      await _montar(tester, _numaBanda(cifras));
      await _abrir(tester, 'quao-grande');

      await _tocar(tester, 'banda-decidir-usar');

      expect(cifras.chamadas, <String>[
        'minha:quao-grande',
        'usar:quao-grande:(mine)',
      ]);
      expect(
        find.text('Used the band\'s. Yours was kept as “quao-grande-minha”.'),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('banda-decidir-obra-quao-grande')),
        findsNothing,
      );
    });

    testWidgets('"Keep mine" não troca nada e tira o item da lista', (
      tester,
    ) async {
      final cifras = CifrasFalsas()
        ..minhasVersoes['quao-grande'] = _minha
        ..mostrar(retidas: <Recebido>[_retida('quao-grande')]);
      await _montar(tester, _numaBanda(cifras));
      await _abrir(tester, 'quao-grande');

      await _tocar(tester, 'banda-decidir-manter');

      expect(cifras.chamadas, <String>[
        'minha:quao-grande',
        'manter:quao-grande',
      ]);
      expect(find.text('Kept yours.'), findsOneWidget);
      expect(
        find.byKey(const Key('banda-decidir-obra-quao-grande')),
        findsNothing,
      );
    });

    for (final c
        in <
          ({
            String nome,
            DecisaoAplicada decisao,
            String frase,
            bool saiDaLista,
          })
        >[
          (
            nome: 'a banda já tinha o mesmo',
            decisao: const DecisaoAplicada(ResultadoDaTroca.jaIgual),
            frase: 'They already match; nothing to change.',
            saiDaLista: true,
          ),
          (
            nome: 'a dele continua no histórico (obra, sem cópia)',
            decisao: const DecisaoAplicada(ResultadoDaTroca.trocada),
            frase: 'Used the band\'s. Yours stays in the chart\'s history.',
            saiDaLista: true,
          ),
          (
            nome: 'faltam cifras do evento',
            decisao: const DecisaoAplicada(
              ResultadoDaTroca.faltamObras,
              faltam: <String>['a', 'b'],
            ),
            frase:
                '2 charts of this event are missing from your library. '
                'Receive them and try again.',
            saiDaLista: false,
          ),
          (
            nome: 'falhou antes de guardar a dele',
            decisao: const DecisaoAplicada.falhou('disco cheio'),
            frase: 'Could not switch. Yours stays as it was.',
            saiDaLista: false,
          ),
          (
            nome: 'falhou depois de guardar a dele',
            decisao: const DecisaoAplicada.falhou(
              'disco cheio',
              copia: 'quao-grande-minha',
            ),
            frase:
                'Could not switch. A copy of yours was kept as “quao-grande-minha”.',
            saiDaLista: false,
          ),
        ]) {
      testWidgets('diz a verdade quando ${c.nome}', (tester) async {
        final cifras = CifrasFalsas()
          ..minhasVersoes['quao-grande'] = _minha
          ..decisao = c.decisao
          ..mostrar(retidas: <Recebido>[_retida('quao-grande')]);
        await _montar(tester, _numaBanda(cifras));
        await _abrir(tester, 'quao-grande');

        await _tocar(tester, 'banda-decidir-usar');

        expect(find.text(c.frase), findsOneWidget);
        expect(
          find.byKey(const Key('banda-decidir-obra-quao-grande')),
          c.saiDaLista ? findsNothing : findsOneWidget,
        );
      });
    }

    testWidgets(
      '"Keep mine" que não se grava diz que falhou, e o item segue na '
      'lista',
      (tester) async {
        final cifras = CifrasFalsas()
          ..minhasVersoes['quao-grande'] = _minha
          ..falharCom = StateError('disco cheio')
          ..mostrar(retidas: <Recebido>[_retida('quao-grande')]);
        await _montar(tester, _numaBanda(cifras));
        await _abrir(tester, 'quao-grande');

        await _tocar(tester, 'banda-decidir-manter');

        expect(
          find.text('Could not switch. Yours stays as it was.'),
          findsOneWidget,
        );
        expect(find.text('Kept yours.'), findsNothing);
        expect(
          find.byKey(const Key('banda-decidir-obra-quao-grande')),
          findsOne,
        );
      },
    );

    testWidgets('uma exceção ao trocar vira aviso, e o item segue na lista', (
      tester,
    ) async {
      final cifras = CifrasFalsas()
        ..minhasVersoes['quao-grande'] = _minha
        ..falharCom = StateError('sem rede')
        ..mostrar(retidas: <Recebido>[_retida('quao-grande')]);
      await _montar(tester, _numaBanda(cifras));
      await _abrir(tester, 'quao-grande');

      await _tocar(tester, 'banda-decidir-usar');

      expect(
        find.text('Could not switch. Yours stays as it was.'),
        findsOneWidget,
      );
      expect(find.byKey(const Key('banda-decidir-obra-quao-grande')), findsOne);
    });
  });

  group('o evento', () {
    EnvioDeCifra evento(String texto) => EnvioDeCifra(
      n: 1,
      tipo: TipoDeEnvio.evento,
      id: 'domingo',
      conteudo: texto,
      autor: 'bb22',
      emMs: 0,
      bytes: texto.length,
    );

    testWidgets('aparece legível, não como o JSON que viaja', (tester) async {
      const daBanda = EventoAgenda(
        id: 'domingo',
        nome: 'Culto de domingo',
        data: '2026-12-20',
        execucoes: <ExecucaoAgenda>[
          ExecucaoAgenda(songId: 'santo', titulo: 'Santo', atribuicoes: []),
          ExecucaoAgenda(
            songId: 'quao-grande',
            titulo: 'Quão Grande',
            atribuicoes: [],
          ),
        ],
        participantes: <ParticipanteAgenda>[],
        core: 'falso 0.0.0',
      );
      const meu = EventoAgenda(
        id: 'domingo',
        nome: 'Culto de domingo',
        execucoes: <ExecucaoAgenda>[
          ExecucaoAgenda(songId: 'santo', titulo: 'Santo', atribuicoes: []),
        ],
        participantes: <ParticipanteAgenda>[],
        core: 'falso 0.0.0',
      );
      final cifras = CifrasFalsas()
        ..minhasVersoes['domingo'] = eventoParaTexto(meu)
        ..mostrar(
          retidas: <Recebido>[
            Recebido(
              envio: evento(eventoParaTexto(daBanda)),
              destino: DestinoDoRecebido.retida,
            ),
          ],
        );
      await _montar(tester, _numaBanda(cifras));

      await tester.tap(find.byKey(const Key('banda-decidir-evento-domingo')));
      await tester.pumpAndSettle();

      expect(
        _texto(tester, 'banda-decidir-da-banda'),
        'Culto de domingo · Sunday, December 20\n'
        'Charts: Santo, a song you do not have',
      );
      expect(
        _texto(tester, 'banda-decidir-minha'),
        'Culto de domingo\nCharts: Santo',
      );
      expect(find.textContaining('song_id'), findsNothing);
      expect(
        find.text(
          "If you use the band's, your event stays in the history, and you "
          'can go back to it.',
        ),
        findsOneWidget,
        reason: 'o evento também tem histórico desde a ADR-0043',
      );
      expect(
        find.textContaining('is kept as a copy in the library'),
        findsNothing,
        reason: 'não há mais cópia "-minha" do evento',
      );
    });

    testWidgets('o parentesco do evento e a troca sem cópia são ditos', (
      tester,
    ) async {
      const daBanda = EventoAgenda(
        id: 'domingo',
        nome: 'Culto de domingo',
        execucoes: <ExecucaoAgenda>[
          ExecucaoAgenda(songId: 'santo', titulo: 'Santo', atribuicoes: []),
        ],
        participantes: <ParticipanteAgenda>[],
        core: 'falso 0.0.0',
      );
      final cifras = CifrasFalsas()
        ..minhasVersoes['domingo'] = eventoParaTexto(daBanda)
        ..decisao = const DecisaoAplicada(ResultadoDaTroca.trocada)
        ..mostrar(
          retidas: <Recebido>[
            Recebido(
              envio: evento(eventoParaTexto(daBanda)),
              destino: DestinoDoRecebido.retida,
              classe: ClasseDaRecebida.atualizacao,
            ),
          ],
        );
      await _montar(tester, _numaBanda(cifras));
      await tester.tap(find.byKey(const Key('banda-decidir-evento-domingo')));
      await tester.pumpAndSettle();
      expect(
        find.text('It comes from the event you use: it is an update of it.'),
        findsOneWidget,
      );
      await _tocar(tester, 'banda-decidir-usar');
      expect(
        find.text("Used the band's. Your event stays in the history."),
        findsOneWidget,
      );
    });
  });

  testWidgets('em português: o botão, a frase e o sufixo da cópia saem no '
      'idioma do músico', (tester) async {
    final cifras = CifrasFalsas()
      ..minhasVersoes['quao-grande'] = _minha
      ..mostrar(retidas: <Recebido>[_retida('quao-grande')]);
    await _montar(tester, _numaBanda(cifras), locale: const Locale('pt'));
    expect(find.text('Decidir'), findsOneWidget);
    await _abrir(tester, 'quao-grande');
    expect(find.text('A banda mandou outra versão'), findsOneWidget);

    await _tocar(tester, 'banda-decidir-usar');

    expect(cifras.chamadas.last, 'usar:quao-grande:(a minha)');
    expect(
      find.text('Usei a da banda. A sua ficou guardada como «santo-minha».'),
      findsOneWidget,
    );
  });
}
