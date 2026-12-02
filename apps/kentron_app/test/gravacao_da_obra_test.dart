import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/main.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/gravacao_da_obra.dart';
import 'package:kentron_app/src/stage/study_page.dart';
import 'package:material_ui/material_ui.dart';

/// O caminho de volta: obra com gravação salva → **Estudo** depois de reabrir o
/// app. Os dublês cortam a FFI e o áudio real; o que se prova é a decisão da tela
/// (relocalizar quando sumiu, separar do cache, abrir com mix + stems).
Stems _stems() => const Stems(
  diretorio: '/tmp/stems',
  voz: '/tmp/voz.wav',
  bateria: '/tmp/bateria.wav',
  baixo: '/tmp/baixo.wav',
  outros: '/tmp/outros.wav',
  guitarra: '/tmp/guitarra.wav',
  piano: '/tmp/piano.wav',
  hashEntrada: 'hash-da-entrada',
  hashModelo: 'hash-do-modelo',
  separador: 'htdemucs',
  cacheado: true,
);

GravacaoDaVersao _gravacao({bool existe = true}) => GravacaoDaVersao(
  caminho: '/tmp/espelhos.wav',
  hash: 'a' * 64,
  rotulo: null,
  existe: existe,
);

ResumoAnalise _resumo() => ResumoAnalise(
  duracaoS: 200,
  taxa: 44100,
  afinacaoCents: 0,
  bpm: 96,
  compasso: const CompassoResumo(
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
  acordes: <TrechoAcorde>[],
  secoes: <SecaoAnalise>[],
  dynamics: const DynamicsResumo(lufs: -14, lraLu: 6, picoDbfs: -1),
  baixo: <BaixoTrecho>[],
  motor: 'mir_engine de mentira',
  hashEntrada: 'a' * 64,
  metadados: const <String, String>{},
);

/// Monta a tela com um botão que dispara a abertura do Estudo.
Widget _app({
  required Future<void> Function(BuildContext) aoAbrir,
}) => KentronApp(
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
  testWidgets('abre o Estudo com o mix e os stems guardados', (tester) async {
    var separou = '';

    await tester.pumpWidget(
      _app(
        aoAbrir: (context) => abrirEstudoDaObra(
          context,
          id: 'espelhos-1996',
          titulo: 'Espelhos Mágicos',
          lerGravacao: (_) async => _gravacao(),
          lerAnalise: (_) async => _resumo(),
          separar: (caminho) async {
            separou = caminho;
            return _stems();
          },
          gerarClick: (_, __, ___, ____) async => '/tmp/click.wav',
        ),
      ),
    );

    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();

    expect(separou, '/tmp/espelhos.wav', reason: 'separa pelo caminho vinculado');
    expect(find.byType(StudyPage), findsOneWidget);
    expect(find.textContaining('Espelhos Mágicos'), findsOneWidget);
  });

  testWidgets('gravação fora do lugar pede relocalização e segue', (tester) async {
    var relocalizou = '';
    var separou = '';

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
            return GravacaoDaVersao(
              caminho: caminho,
              hash: 'a' * 64,
              rotulo: null,
              existe: true,
            );
          },
          lerAnalise: (_) async => null,
          separar: (caminho) async {
            separou = caminho;
            return _stems();
          },
        ),
      ),
    );

    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();

    expect(relocalizou, '/novo/lugar/espelhos.wav');
    expect(separou, '/novo/lugar/espelhos.wav', reason: 'usa o caminho novo');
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

  testWidgets('falha ao separar aparece e não abre o Estudo', (tester) async {
    await tester.pumpWidget(
      _app(
        aoAbrir: (context) => abrirEstudoDaObra(
          context,
          id: 'espelhos-1996',
          titulo: 'Espelhos Mágicos',
          lerGravacao: (_) async => _gravacao(),
          lerAnalise: (_) async => null,
          separar: (_) async => throw Exception('peso do separador ausente'),
        ),
      ),
    );

    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();

    expect(
      find.textContaining('Não foi possível abrir os stems'),
      findsOneWidget,
    );
    expect(find.textContaining('peso do separador ausente'), findsOneWidget);
    expect(find.byType(StudyPage), findsNothing);
  });

  testWidgets('relocalizar arquivo diferente é recusado com o motivo', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        aoAbrir: (context) => abrirEstudoDaObra(
          context,
          id: 'espelhos-1996',
          titulo: 'Espelhos Mágicos',
          lerGravacao: (_) async => _gravacao(existe: false),
          escolherArquivo: () async => '/outro/audio.wav',
          relocalizar: (_, __) async =>
              throw Exception('não é a mesma gravação: sha256 diverge'),
          separar: (_) async => _stems(),
        ),
      ),
    );

    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();

    expect(
      find.textContaining('Não foi possível relocalizar a gravação'),
      findsOneWidget,
    );
    expect(find.textContaining('sha256 diverge'), findsOneWidget);
    expect(find.byType(StudyPage), findsNothing);
  });
}
