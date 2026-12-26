import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/main.dart';
import 'package:kentron_app/src/rust/acervo.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/casar_lote_page.dart';
import 'package:kentron_app/src/stage/player_engine.dart';
import 'package:material_ui/material_ui.dart';

/// A tela do lote (E-007 B2; E-016 F4.5, CAS-1 a 3) só **propõe**: só vem marcado
/// o par com nome e duração, o duvidoso se ouve antes e o sem par se escolhe.
CasamentoDeAudio _linha(
  String nome,
  String situacao, {
  String? obra,
  double? audio,
  double? duracao,
}) => CasamentoDeAudio(
  arquivo: '/tmp/lote/$nome',
  obraId: obra?.toLowerCase(),
  obraTitulo: obra,
  situacao: situacao,
  duracaoArquivoS: audio,
  duracaoObraS: duracao,
  motivo: 'texto do núcleo',
);

SongSummary _musica(String id, String titulo, {bool gravada = false}) =>
    SongSummary(
      id: id,
      title: titulo,
      titulo: titulo,
      core: 'falso',
      sections: 0,
      chords: const <String>[],
      temGravacao: gravada,
    );

class _Player extends Fake implements PlayerEngine {
  final List<String> passos = <String>[];
  @override
  Stream<EstadoPlayer> get estado => const Stream<EstadoPlayer>.empty();
  @override
  Future<void> abrir(String caminho) async => passos.add('abrir $caminho');
  @override
  Future<void> tocar() async => passos.add('tocar');
  @override
  Future<void> pausar() async => passos.add('pausar');
  @override
  Future<void> liberar() async => passos.add('liberar');
}

void main() {
  late List<ParDeAnexo> anexados;
  late _Player player;

  Future<void> montar(
    WidgetTester tester,
    List<CasamentoDeAudio> propostas, {
    List<ArquivoComFalha> erros = const <ArquivoComFalha>[],
  }) async {
    anexados = <ParDeAnexo>[];
    player = _Player();
    tester.view.physicalSize = const Size(393, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      KentronApp(
        locale: const Locale('pt'),
        home: CasarLotePage(
          diretorioBase: '/tmp/biblioteca',
          escolherPasta: () async => '/tmp/lote',
          casar: ({required String baseDir, required String pasta}) async =>
              propostas,
          listar: ({required String baseDir}) async => <SongSummary>[
            _musica('faixa', 'Faixa Escolhida'),
            _musica('outra', 'Outra'),
            _musica('gravada', 'Já Gravada', gravada: true),
          ],
          criarPlayer: () => player,
          anexar:
              ({
                required String baseDir,
                required List<ParDeAnexo> pares,
              }) async {
                anexados = pares;
                return ResumoDoAnexo(
                  anexadas: pares.length - erros.length,
                  falhas: erros.length,
                  erros: erros,
                );
              },
        ),
      ),
    );
    await tester.tap(find.byKey(const Key('casar-lote-escolher')));
    await tester.pumpAndSettle();
  }

  Finder item(String nome) => find.byKey(Key('casar-lote-item-/tmp/lote/$nome'));
  bool marcado(WidgetTester tester, String nome) =>
      tester.widget<CheckboxListTile>(item(nome)).value!;
  Future<void> tocar(WidgetTester tester, String chave) async {
    await tester.tap(find.byKey(Key(chave)));
    await tester.pumpAndSettle();
  }

  testWidgets('só vem marcado o par com nome e duração', (tester) async {
    await montar(tester, <CasamentoDeAudio>[
      _linha('Santo.wav', 'nome_e_duracao', obra: 'Santo'),
      _linha('Bondade.wav', 'so_nome', obra: 'Bondade'),
      _linha(
        'Grande.wav',
        'duracao_diverge',
        obra: 'Grande',
        audio: 268,
        duracao: 230,
      ),
      _linha('Faixa 07.m4a', 'sem_obra'),
      _linha('X.opus', 'recusado'),
    ]);

    expect(find.text('Prontos · 1'), findsOneWidget);
    expect(find.text('Confira ouvindo · 2'), findsOneWidget);
    expect(find.text('Sem par · 2'), findsOneWidget);
    expect(marcado(tester, 'Santo.wav'), isTrue);
    expect(marcado(tester, 'Bondade.wav'), isFalse);
    expect(marcado(tester, 'Grande.wav'), isFalse);
    expect(find.textContaining('o áudio tem 4:28 e a música, 3:50'), findsOneWidget);
    // O nome do arquivo em cima, o motivo uma vez só embaixo.
    expect(find.text('Faixa 07.m4a'), findsOneWidget);
    expect(find.text('Nenhuma música sem gravação com este nome'), findsOneWidget);
    expect(find.textContaining('Converta para MP3'), findsOneWidget);
    expect(
      find.byKey(const Key('casar-lote-escolher-/tmp/lote/X.opus')),
      findsNothing,
      reason: 'formato recusado não se resolve escolhendo',
    );
    expect(find.textContaining('/tmp'), findsNothing);
    expect(find.textContaining('texto do núcleo'), findsNothing);

    expect(find.text('Juntar 1 áudio'), findsOneWidget);
    await tester.tap(item('Bondade.wav'));
    await tester.pump();
    await tocar(tester, 'casar-lote-anexar');
    expect(anexados.map((p) => p.obraId), <String>['santo', 'bondade']);
    expect(find.text('2 músicas ganharam gravação'), findsOneWidget);
  });

  testWidgets('sem par se escolhe na busca, só entre as sem gravação', (
    tester,
  ) async {
    await montar(tester, <CasamentoDeAudio>[_linha('Faixa 07.m4a', 'sem_obra')]);
    expect(find.text('Marque os áudios para juntar'), findsOneWidget);
    await tocar(tester, 'casar-lote-escolher-/tmp/lote/Faixa 07.m4a');
    expect(find.text('Já Gravada'), findsNothing);
    await tester.enterText(find.byType(TextField), 'escolhida');
    await tester.pumpAndSettle();
    expect(find.text('Outra'), findsNothing);
    await tocar(tester, 'marcar-faixa');
    expect(find.text('Vai para Faixa Escolhida · você escolheu'), findsOneWidget);
    expect(marcado(tester, 'Faixa 07.m4a'), isTrue);
    await tocar(tester, 'casar-lote-anexar');
    expect(anexados.single.obraId, 'faixa');
    expect(anexados.single.arquivo, '/tmp/lote/Faixa 07.m4a');
  });

  testWidgets('uma música recebe um áudio só: marcar outro troca', (
    tester,
  ) async {
    await montar(tester, <CasamentoDeAudio>[
      _linha('Santo.wav', 'nome_e_duracao', obra: 'Santo'),
      _linha('Santo ao vivo.wav', 'repetido_no_lote', obra: 'Santo'),
    ]);
    await tester.tap(item('Santo ao vivo.wav'));
    await tester.pump();
    expect(marcado(tester, 'Santo.wav'), isFalse);
    expect(marcado(tester, 'Santo ao vivo.wav'), isTrue);
    expect(find.text('Juntar 1 áudio'), findsOneWidget);
  });

  testWidgets('o duvidoso se ouve ali, um de cada vez', (tester) async {
    await montar(tester, <CasamentoDeAudio>[
      _linha('Bondade.wav', 'so_nome', obra: 'Bondade'),
      _linha('Grande.wav', 'so_nome', obra: 'Grande'),
    ]);
    await tocar(tester, 'casar-lote-ouvir-/tmp/lote/Bondade.wav');
    await tocar(tester, 'casar-lote-ouvir-/tmp/lote/Grande.wav');
    expect(find.byTooltip('Pausar o áudio'), findsOneWidget);
    await tocar(tester, 'casar-lote-ouvir-/tmp/lote/Grande.wav');
    expect(player.passos, <String>[
      'abrir /tmp/lote/Bondade.wav',
      'tocar',
      'abrir /tmp/lote/Grande.wav',
      'tocar',
      'pausar',
    ]);
    expect(find.byTooltip('Pausar o áudio'), findsNothing);
  });

  testWidgets('a falha ao juntar tem nome e “Ver”', (tester) async {
    await montar(
      tester,
      <CasamentoDeAudio>[_linha('Santo.wav', 'nome_e_duracao', obra: 'Santo')],
      erros: const <ArquivoComFalha>[
        ArquivoComFalha(
          nome: 'Santo.wav',
          formatoRecusado: false,
          motivo: 'arquivo inexistente',
        ),
      ],
    );
    await tocar(tester, 'casar-lote-anexar');
    expect(find.text('Nenhum áudio entrou'), findsOneWidget);
    expect(find.text('1 não entrou'), findsOneWidget);
    await tester.tap(find.text('Ver'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Não deu para ler este arquivo'), findsOneWidget);
  });

  testWidgets('pasta vazia diz que não achou áudio', (tester) async {
    await montar(tester, <CasamentoDeAudio>[]);
    expect(find.text('Nenhum áudio nesta pasta'), findsOneWidget);
  });
}
