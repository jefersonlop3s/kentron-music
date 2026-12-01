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
  hashEntrada: 'a' * 64,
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
  Future<void> Function(String, String, ResumoAnalise)? salvar,
  Future<Stems> Function(String)? separar,
}) => KentronApp(
  locale: const Locale('pt'),
  home: AudioImportPage(
    escolher: escolher,
    analisar: analisar,
    salvar: salvar ?? (_, _, _) async {},
    separar: separar ?? (_) async => throw StateError('separar não injetado'),
  ),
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

  // ── Persistência da análise (E-005 F1.3) ────────────────────────────────

  test('idDoArquivo vira o slug do nome, sem extensão', () {
    expect(idDoArquivo('/tmp/Minha Musica.wav'), 'minha-musica');
    expect(idDoArquivo('a/b/c.m4a'), 'c');
    expect(idDoArquivo('...'), 'audio'); // nada utilizável: fallback
  });

  testWidgets('a análise é salva sob o id derivado do arquivo', (tester) async {
    String? idSalvo;
    ResumoAnalise? resumoSalvo;
    await tester.pumpWidget(
      _app(
        escolher: () async => '/tmp/Minha Musica.wav',
        analisar: (_) => Stream<ProgressoAnalise>.fromIterable(<ProgressoAnalise>[
          _concluido(resumo: _resumo()),
        ]),
        salvar: (id, caminho, resumo) async {
          idSalvo = id;
          resumoSalvo = resumo;
        },
      ),
    );

    await tester.tap(find.text('Escolher arquivo de áudio'));
    await tester.pumpAndSettle();

    expect(idSalvo, 'minha-musica');
    expect(resumoSalvo?.hashEntrada, 'a' * 64);
    expect(find.textContaining('Análise salva: minha-musica'), findsOneWidget);
  });

  testWidgets('falha ao salvar a análise aparece na tela', (tester) async {
    await tester.pumpWidget(
      _app(
        escolher: () async => '/tmp/x.wav',
        analisar: (_) => Stream<ProgressoAnalise>.fromIterable(<ProgressoAnalise>[
          _concluido(resumo: _resumo()),
        ]),
        salvar: (_, _, _) async => throw Exception('disco cheio'),
      ),
    );

    await tester.tap(find.text('Escolher arquivo de áudio'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Não foi possível salvar a análise'), findsOneWidget);
    expect(find.textContaining('disco cheio'), findsOneWidget);
  });

  // ── Stems (E-005 F2.1/F2.2) ─────────────────────────────────────────────

  Stems stemsFalsos({bool cacheado = false}) => Stems(
    diretorio: '/tmp/stems/abc',
    voz: '/tmp/stems/abc/vocals.wav',
    bateria: '/tmp/stems/abc/drums.wav',
    baixo: '/tmp/stems/abc/bass.wav',
    outros: '/tmp/stems/abc/other.wav',
    guitarra: '/tmp/stems/abc/guitar.wav',
    piano: '/tmp/stems/abc/piano.wav',
    hashEntrada: 'a' * 64,
    hashModelo: 'b' * 64,
    separador: 'htdemucs_6s',
    cacheado: cacheado,
  );

  testWidgets('separa os stems e mostra separador, cache e hash do modelo', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        escolher: () async => '/tmp/x.wav',
        analisar: (_) => Stream<ProgressoAnalise>.fromIterable(
          <ProgressoAnalise>[_concluido(resumo: _resumo())],
        ),
        separar: (_) async => stemsFalsos(cacheado: true),
      ),
    );

    await tester.tap(find.text('Escolher arquivo de áudio'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Separar stems'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Stems prontas: htdemucs_6s'), findsOneWidget);
    expect(find.textContaining('do cache'), findsOneWidget);
    expect(find.textContaining('b' * 12), findsOneWidget);
  });

  testWidgets('falha na separação (sem pesos) aparece na tela', (tester) async {
    await tester.pumpWidget(
      _app(
        escolher: () async => '/tmp/x.wav',
        analisar: (_) => Stream<ProgressoAnalise>.fromIterable(
          <ProgressoAnalise>[_concluido(resumo: _resumo())],
        ),
        separar: (_) async => throw Exception('pesos ausentes'),
      ),
    );

    await tester.tap(find.text('Escolher arquivo de áudio'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Separar stems'));
    await tester.pumpAndSettle();

    expect(
      find.textContaining('Não foi possível separar os stems'),
      findsOneWidget,
    );
    expect(find.textContaining('pesos ausentes'), findsOneWidget);
  });
}
