//! Teste hermético da tela de importação de áudio (E-005 F1.2).
//!
//! A ponte é DUBLADA (nenhuma FFI, nenhum arquivo): o que se prova é a tela —
//! progresso, números do motor, abstenção e falha — pelo mesmo código que o app
//! usa. O caminho real (cdylib) é provado em `bridge_test.dart`.

import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/main.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/audio_import_page.dart';
import 'package:material_ui/material_ui.dart';

ResumoAnalise _resumo({int batidas = 4, bool confiavel = true}) => ResumoAnalise(
  duracaoS: 210,
  taxa: 44100,
  afinacaoCents: 0,
  bpm: 128.5,
  compasso: CompassoResumo(
    batidas: batidas,
    nomeSugerido: batidas == 0 ? null : '4/4',
    compassoS: 1.9,
    confiavel: confiavel,
    avisoDeNivel: null,
  ),
  tonalidade: const TonalidadeResumo(
    nome: 'G',
    segundaNome: null,
    correlacao: 0.9,
    margem: 0.4,
    fragil: false,
  ),
  acordes: const <TrechoAcorde>[
    TrechoAcorde(
      inicioS: 0,
      fimS: 2,
      acorde: 'G',
      confianca: 0.8,
      origemTerca: 'croma',
    ),
  ],
  secoes: const <SecaoAnalise>[
    SecaoAnalise(
      inicioS: 0,
      fimS: 30,
      rotulo: 'A',
      papel: 'verso',
      energiaRelativa: 1.0,
    ),
  ],
  dynamics: const DynamicsResumo(lufs: -14, lraLu: 6, picoDbfs: -1),
  motor: 'mir_engine 0.1.0-alpha.1',
);

ProgressoAnalise _concluido({ResumoAnalise? resumo, String? erro}) =>
    ProgressoAnalise(
      etapa: EtapaAnalise.concluida,
      fracao: 1.0,
      resumo: resumo,
      erro: erro,
    );

Widget _app({
  required Future<String?> Function() escolher,
  required Stream<ProgressoAnalise> Function(String) analisar,
}) => KentronApp(
  locale: const Locale('pt'),
  home: AudioImportPage(escolher: escolher, analisar: analisar),
);

void main() {
  testWidgets('escolhe o áudio e mostra os números do motor', (tester) async {
    await tester.pumpWidget(
      _app(
        escolher: () async => '/tmp/musica.wav',
        analisar: (_) => Stream<ProgressoAnalise>.fromIterable(
          <ProgressoAnalise>[
            const ProgressoAnalise(
              etapa: EtapaAnalise.decodificar,
              fracao: 0.1,
              resumo: null,
              erro: null,
            ),
            _concluido(resumo: _resumo()),
          ],
        ),
      ),
    );

    await tester.tap(find.text('Escolher arquivo de áudio'));
    await tester.pumpAndSettle();

    expect(find.textContaining('128.5 BPM'), findsOneWidget);
    expect(find.text('4/4'), findsOneWidget);
    expect(find.text('G'), findsWidgets); // tom e o chip do acorde
    expect(find.textContaining('núcleo: mir_engine'), findsOneWidget);
  });

  testWidgets('cancelar a seleção não dispara análise', (tester) async {
    var chamou = false;
    await tester.pumpWidget(
      _app(
        escolher: () async => null,
        analisar: (_) {
          chamou = true;
          return const Stream<ProgressoAnalise>.empty();
        },
      ),
    );

    await tester.tap(find.text('Escolher arquivo de áudio'));
    await tester.pumpAndSettle();

    expect(chamou, isFalse);
  });

  testWidgets('a falha do motor aparece na tela com a mensagem', (tester) async {
    await tester.pumpWidget(
      _app(
        escolher: () async => '/tmp/musica.wav',
        analisar: (_) => Stream<ProgressoAnalise>.fromIterable(<ProgressoAnalise>[
          _concluido(erro: 'formato não reconhecido: arquivo.xyz'),
        ]),
      ),
    );

    await tester.tap(find.text('Escolher arquivo de áudio'));
    await tester.pumpAndSettle();

    expect(find.text('Não foi possível analisar o áudio'), findsOneWidget);
    expect(find.textContaining('formato não reconhecido'), findsOneWidget);
  });

  testWidgets('a abstenção do motor aparece como abstenção, não como palpite', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        escolher: () async => '/tmp/musica.wav',
        analisar: (_) => Stream<ProgressoAnalise>.fromIterable(<ProgressoAnalise>[
          _concluido(resumo: _resumo(batidas: 0, confiavel: false)),
        ]),
      ),
    );

    await tester.tap(find.text('Escolher arquivo de áudio'));
    await tester.pumpAndSettle();

    expect(find.textContaining('o motor não decidiu'), findsOneWidget);
  });
}
