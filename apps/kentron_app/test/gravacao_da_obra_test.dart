import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/main.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/gravacao_da_obra.dart';
import 'package:kentron_app/src/stage/study_page.dart';
import 'package:material_ui/material_ui.dart';

import 'apoio_de_erro.dart';

/// O caminho de volta: obra com gravação salva → **Estudo** depois de reabrir o
/// app. Desde 2026-12-02 o Estudo toca **só a gravação** (sem stems).
GravacaoDaVersao _gravacao({bool existe = true, String caminho = '/tmp/espelhos.wav'}) =>
    GravacaoDaVersao(caminho: caminho, hash: 'a' * 64, rotulo: null, existe: existe);

ResumoAnalise _resumo() => ResumoAnalise(
  duracaoS: 200,
  taxa: 44100,
  afinacaoCents: 0,
  bpm: 96,
  compasso: const CompassoResumo(
    alternativas: <String>[],
    margem: 0,
    confianca: 0,
    margemDobra: 0,
    inicioS: 0,
    batidas: 4,
    nomeSugerido: '4/4',
    compassoS: 2.5,
    confiavel: true,
    avisoDeNivel: null,
  ),
  tonalidade: const TonalidadeResumo(
    nome: 'D',
    segundaNome: null,
    correlacao: 0.9,
    margem: 0.4,
    fragil: false,
  ),
  consenso: true,
  tercaCobertura: 0.7,
  abstencoes: const <AbstencaoResumo>[],
        acordes: const <TrechoAcorde>[],
  secoes: const <SecaoAnalise>[],
  dynamics: const DynamicsResumo(lufs: -14, lraLu: 6, picoDbfs: -1),
  baixo: const <BaixoTrecho>[],
  linhaBaixo: const <NotaLinhaBaixo>[],
  textura: const <TexturaTrechoResumo>[],
  motor: 'mir_engine de mentira',
  hashEntrada: 'a' * 64,
  metadados: const <String, String>{},
);

Widget _app({required Future<void> Function(BuildContext) aoAbrir}) => KentronApp(
  locale: const Locale('pt'),
  home: Builder(
    builder: (context) => Scaffold(
      body: Center(
        child: FilledButton(
          onPressed: () => aoAbrir(context),
          child: const Text('abrir'),
        ),
      ),
    ),
  ),
);

void main() {
  testWidgets('abre o Estudo com a gravação e o andamento da análise', (tester) async {
    await tester.pumpWidget(
      _app(
        aoAbrir: (context) => abrirEstudoDaObra(
          context,
          id: 'espelhos-1996',
          titulo: 'Espelhos Mágicos',
          lerGravacao: (_) async => _gravacao(),
          lerAnalise: (_) async => _resumo(),
        ),
      ),
    );

    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();

    expect(find.byType(StudyPage), findsOneWidget);
    expect(find.textContaining('Espelhos Mágicos'), findsOneWidget);
    // O andamento lido veio da análise (o compasso saiu do Estudo: GAP).
    expect(find.text('96 BPM'), findsOneWidget);
  });

  testWidgets('gravação fora do lugar pede relocalização e segue', (tester) async {
    var relocalizou = '';

    await tester.pumpWidget(
      _app(
        aoAbrir: (context) => abrirEstudoDaObra(
          context,
          id: 'espelhos-1996',
          titulo: 'Espelhos Mágicos',
          lerGravacao: (_) async => _gravacao(existe: false),
          escolherArquivo: () async => '/novo/lugar/espelhos.wav',
          relocalizar: (id, caminho) async {
            relocalizou = caminho;
            return _gravacao(caminho: caminho);
          },
          lerAnalise: (_) async => null,
        ),
      ),
    );

    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();

    expect(relocalizou, '/novo/lugar/espelhos.wav');
    expect(find.byType(StudyPage), findsOneWidget);
  });

  testWidgets('obra sem gravação diz por quê e não abre o Estudo', (tester) async {
    await tester.pumpWidget(
      _app(
        aoAbrir: (context) => abrirEstudoDaObra(
          context,
          id: 'cifra-pura',
          titulo: 'Cifra pura',
          lerGravacao: (_) async => null,
        ),
      ),
    );

    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();

    expect(find.text('Esta obra não tem gravação vinculada.'), findsOneWidget);
    expect(find.byType(StudyPage), findsNothing);
  });

  testWidgets('relocalizar arquivo diferente é recusado com o motivo', (tester) async {
    await tester.pumpWidget(
      _app(
        aoAbrir: (context) => abrirEstudoDaObra(
          context,
          id: 'espelhos-1996',
          titulo: 'Espelhos Mágicos',
          lerGravacao: (_) async => _gravacao(existe: false),
          escolherArquivo: () async => '/outro/audio.wav',
          relocalizar: (_, __) async =>
              throw Exception(
                'o arquivo escolhido não é a mesma gravação: sha256 diverge',
              ),
        ),
      ),
    );

    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();

    expect(
      find.textContaining('Este arquivo é outra gravação.'),
      findsOneWidget,
    );
    await esperarDetalheDoErro(tester, 'sha256 diverge');
    expect(find.byType(StudyPage), findsNothing);
  });
}
