import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/main.dart';
import 'package:kentron_app/src/rust/acervo.dart';
import 'package:kentron_app/src/stage/casar_lote_page.dart';
import 'package:material_ui/material_ui.dart';

/// A tela do lote (E-007 B2) só **propõe**: marca o que casa por título (e
/// duração), mostra o resto como aviso e anexa só o que o usuário confirmou.
CasamentoDeAudio _linha(
  String arquivo,
  String situacao, {
  String? obraId,
  String? titulo,
  String motivo = '',
}) => CasamentoDeAudio(
  arquivo: arquivo,
  obraId: obraId,
  obraTitulo: titulo,
  situacao: situacao,
  motivo: motivo,
);

void main() {
  late List<ParDeAnexo> anexados;

  Future<void> montar(
    WidgetTester tester,
    List<CasamentoDeAudio> propostas,
  ) async {
    anexados = <ParDeAnexo>[];
    tester.view.physicalSize = const Size(600, 2400);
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
          anexar: ({required String baseDir, required List<ParDeAnexo> pares}) async {
            anexados = pares;
            return ResumoDoAnexo(
              anexadas: pares.length,
              falhas: 0,
              erros: const <String>[],
            );
          },
        ),
      ),
    );
    await tester.tap(find.byKey(const Key('casar-lote-escolher')));
    await tester.pumpAndSettle();
  }

  testWidgets('marca só o que casa e anexa apenas o confirmado', (
    tester,
  ) async {
    await montar(tester, <CasamentoDeAudio>[
      _linha('/tmp/lote/Santo.wav', 'nome_e_duracao', obraId: 'santo', titulo: 'Santo'),
      _linha('/tmp/lote/Bondade.wav', 'so_nome', obraId: 'bondade', titulo: 'Bondade'),
      _linha('/tmp/lote/Grande.wav', 'duracao_diverge', obraId: 'grande', titulo: 'Grande', motivo: 'duração'),
      _linha('/tmp/lote/X.opus', 'recusado', motivo: 'Opus não é suportado'),
    ]);

    expect(find.text('Anexar 2 marcados'), findsOneWidget);
    expect(find.byKey(const Key('casar-lote-item-santo')), findsOneWidget);
    expect(find.byKey(const Key('casar-lote-item-grande')), findsNothing,
        reason: 'duração divergente é só aviso');
    expect(find.textContaining('Opus não é suportado'), findsOneWidget);

    // Desmarca Bondade: só Santo é anexado.
    await tester.tap(find.byKey(const Key('casar-lote-item-bondade')));
    await tester.pump();
    expect(find.text('Anexar 1 marcados'), findsOneWidget);
    await tester.tap(find.byKey(const Key('casar-lote-anexar')));
    await tester.pumpAndSettle();

    expect(anexados.map((p) => p.obraId), <String>['santo']);
    expect(find.byKey(const Key('casar-lote-resultado')), findsOneWidget);
    expect(find.text('1 anexados, 0 com falha.'), findsOneWidget);
  });

  testWidgets('sem nada para anexar o botão fica desligado', (tester) async {
    await montar(tester, <CasamentoDeAudio>[
      _linha('/tmp/lote/Z.wav', 'sem_obra', motivo: 'nenhuma'),
    ]);
    final botao = tester.widget<FilledButton>(
      find.byKey(const Key('casar-lote-anexar')),
    );
    expect(botao.onPressed, isNull);
    expect(anexados, isEmpty);
  });

  testWidgets('pasta vazia diz que não achou áudio', (tester) async {
    await montar(tester, <CasamentoDeAudio>[]);
    expect(find.text('Nenhum áudio encontrado nesta pasta.'), findsOneWidget);
  });
}
