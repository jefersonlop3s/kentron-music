//! O fluxo da importação em 5 etapas (Arquivo → Separação → Letra → Cifra →
//! Pronto) e as suas travas (insight de 2026-12-10).
import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/main.dart';
import 'package:kentron_app/src/design/kentron_widgets.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/rust/revisoes.dart';
import 'package:kentron_app/src/stage/audio_import_page.dart';
import 'package:kentron_app/src/stage/gate_vocal.dart';
import 'package:material_ui/material_ui.dart';

ResumoAnalise _resumo() => ResumoAnalise(
  duracaoS: 210,
  taxa: 44100,
  afinacaoCents: 0,
  bpm: 120,
  compasso: const CompassoResumo(
    alternativas: <String>[],
    margem: 0,
    confianca: 0,
    margemDobra: 0,
    inicioS: 0,
    batidas: 4,
    nomeSugerido: '4/4',
    compassoS: 2,
    confiavel: true,
    avisoDeNivel: null,
  ),
  tonalidade: const TonalidadeResumo(
    nome: 'C',
    segundaNome: null,
    correlacao: 0.9,
    margem: 0.4,
    fragil: false,
  ),
  consenso: true,
  abstencoes: const <AbstencaoResumo>[],
  tercaCobertura: 0.7,
  acordes: const <TrechoAcorde>[
    TrechoAcorde(
      inicioS: 0,
      fimS: 2,
      acorde: 'C',
      acordeAvancado: 'C',
      extensoes: <ExtensaoResumo>[],
      micro: false,
      confianca: 0.8,
      origemTerca: 'croma',
      grau: 0,
      diatonico: true,
    ),
  ],
  secoes: const <SecaoAnalise>[],
  dynamics: const DynamicsResumo(lufs: -14, lraLu: 6, picoDbfs: -1),
  baixo: const <BaixoTrecho>[],
  linhaBaixo: const <NotaLinhaBaixo>[],
  textura: const <TexturaTrechoResumo>[],
  motor: 'mir_engine teste',
  hashEntrada: 'a' * 64,
  metadados: const <String, String>{},
);

Stems _stems() => Stems(
  diretorio: '/tmp/stems',
  voz: '/tmp/stems/vocals.wav',
  bateria: '/tmp/stems/drums.wav',
  baixo: '/tmp/stems/bass.wav',
  outros: '/tmp/stems/other.wav',
  guitarra: '/tmp/stems/guitar.wav',
  piano: '/tmp/stems/piano.wav',
  hashEntrada: 'a' * 64,
  hashModelo: 'b' * 64,
  separador: 'htdemucs_6s',
  cacheado: true,
);

Grupos _grupos() => const Grupos(
  drums: 'drums',
  baixo: 'bass',
  voz: 'vocals',
  teclado: 'piano+other',
  cordas: 'guitar',
  presencaTecladoDb: 0,
  ganhos: Ganhos(drums: 0, baixo: 0, voz: 0, teclado: 0, cordas: 0),
);

SongSummary _obra(String titulo) => SongSummary(
  id: 'obra',
  title: titulo,
  titulo: titulo,
  key: 'C',
  artist: null,
  sections: 0,
  chords: const <String>['C'],
  core: 'falso',
  temGravacao: true,
);

Widget _app({
  Future<Stems> Function(String)? separar,
  Stream<ProgressoStems> Function(String)? separarComProgresso,
  Future<String> Function(
    String,
    String,
    String, {
    String? compasso,
    List<PalavraTempo> palavras,
  })?
  cifraComGrade,
  Future<ResultadoDaCifra> Function(String, String)? salvarCifraTexto,
  Future<Grupos> Function(Stems)? agrupar,
  Widget Function()? abrirInicio,
}) => KentronApp(
  locale: const Locale('pt'),
  home: AudioImportPage(
    escolher: () async => '/tmp/musica.wav',
    analisar: (_) => Stream<ProgressoAnalise>.fromIterable(<ProgressoAnalise>[
      ProgressoAnalise(
        etapa: EtapaAnalise.concluida,
        fracao: 1,
        resumo: _resumo(),
      ),
    ]),
    salvar: (_, _) async {},
    anexar: (_, _) async {},
    salvarGravacao: (caminho, {titulo = '', tom, rotulo}) async =>
        _obra(titulo.isEmpty ? 'Gravação' : titulo),
    editarDados:
        (
          id, {
          required String titulo,
          String? artista,
          String? album,
          int? ano,
          int? faixa,
          String? tomPreferido,
        }) async => _obra(titulo),
    salvarCifra: (id, resumo) async => _obra('C'),
    lerCifra: (_) async => const SongDetail(
      title: 'C',
      key: 'C',
      time: '4/4',
      sections: <SongSection>[],
      core: 'falso',
    ),
    salvarCifraTexto:
        salvarCifraTexto ??
        (_, _) async => throw StateError('não usado'),
    cifraComGrade:
        cifraComGrade ??
        (
          _,
          _,
          _, {
          String? compasso,
          List<PalavraTempo> palavras = const <PalavraTempo>[],
        }) async => throw StateError('grade não usada'),
    separar: separar ?? (_) async => _stems(),
    separarComProgresso:
        separarComProgresso ??
        (caminho) async* {
          final stems = await (separar ?? (_) async => _stems())(caminho);
          yield ProgressoStems(
            fracao: 1,
            etapa: EtapaSeparacao.concluida,
            stems: stems,
          );
        },
    consumirSeparacaoInterrompida: () async => false,
    agrupar: agrupar ?? (_) async => _grupos(),
    abrirInicio: abrirInicio ?? () => const Text('Início falso'),
    informacoesPesos: () async => PesosInfo(
      url: 'https://exemplo/peso.onnx',
      sha256: 'h' * 64,
      bytes: BigInt.from(136428532),
      instalado: true,
      caminho: '/tmp/modelos/htdemucs_6s.onnx',
    ),
    diagnosticoMemoria: () async => MemoriaParaSeparar(
      disponivelBytes: null,
      requisitoBytes: BigInt.from(4294967296),
      pode: true,
      motivo: null,
    ),
    ehDesktop: () => false,
    verWhisper: () => false,
    modelosWhisper: () async => const <ModeloWhisper>[],
    avaliarVoz: (_, _) async => const ResultadoGate(presente: true, fracao: 1),
  ),
);

/// O botão de avançar, pelo verbo que ele mostra. Era só “›” (E-016, IMP-2).
Finder _continuar([String verbo = 'Continuar']) => find.descendant(
  of: find.byType(PassosDeFluxo),
  matching: find.widgetWithText(FilledButton, verbo),
);

void main() {
  testWidgets(
    'as cinco etapas abrem em ordem e cada trava segura o Continuar',
    (tester) async {
      tester.view.physicalSize = const Size(900, 2000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(_app());
      await tester.pumpAndSettle();

      // 1/5 — Arquivo: sem análise o Continuar fica desligado.
      expect(find.textContaining('1/5 · Arquivo'), findsOneWidget);
      expect(tester.widget<FilledButton>(_continuar()).onPressed, isNull);
      await tester.tap(find.text('Escolher arquivo de áudio'));
      await tester.pumpAndSettle();
      expect(find.text('Concluído'), findsOneWidget);
      expect(tester.widget<FilledButton>(_continuar()).onPressed, isNotNull);
      await tester.tap(_continuar());
      await tester.pumpAndSettle();

      // 2/5 — Separação: a análise já basta para Continuar (stems opcionais).
      expect(find.textContaining('2/5 · Separação'), findsOneWidget);
      expect(find.textContaining('120.0 BPM'), findsOneWidget);
      expect(
        tester.widget<FilledButton>(_continuar()).onPressed,
        isNotNull,
        reason: 'não separar stems não pode travar a cifra',
      );
      await tester.ensureVisible(find.text('Separar stems'));
      await tester.tap(find.text('Separar stems'));
      await tester.pumpAndSettle();
      expect(tester.widget<FilledButton>(_continuar()).onPressed, isNotNull);
      await tester.ensureVisible(find.text('Ver os cinco stems'));
      await tester.tap(find.text('Ver os cinco stems'));
      await tester.pumpAndSettle();
      expect(tester.widget<FilledButton>(_continuar()).onPressed, isNotNull);
      await tester.tap(_continuar());
      await tester.pumpAndSettle();

      // 3/5 — Letra: sem letra digitada, "Sem letra" decide.
      expect(find.textContaining('3/5 · Letra'), findsOneWidget);
      expect(tester.widget<FilledButton>(_continuar()).onPressed, isNull);
      await tester.ensureVisible(find.byKey(const Key('import-sem-letra')));
      await tester.tap(find.byKey(const Key('import-sem-letra')));
      await tester.pumpAndSettle();
      expect(tester.widget<FilledButton>(_continuar()).onPressed, isNotNull);

      // Voltar preserva o estado (stems continuam válidos) e Continuar avança.
      await tester.tap(find.widgetWithText(TextButton, 'Voltar'));
      await tester.pumpAndSettle();
      expect(find.textContaining('2/5 · Separação'), findsOneWidget);
      expect(tester.widget<FilledButton>(_continuar()).onPressed, isNotNull);
      await tester.tap(_continuar());
      await tester.pumpAndSettle();
      await tester.tap(_continuar());
      await tester.pumpAndSettle();

      // 4/5 — Cifra: exige a confirmação explícita do dono.
      expect(find.textContaining('4/5 · Cifra'), findsOneWidget);
      expect(tester.widget<FilledButton>(_continuar()).onPressed, isNull);
      await tester.ensureVisible(
        find.byKey(const Key('import-confirmar-cifra')),
      );
      await tester.tap(find.byKey(const Key('import-confirmar-cifra')));
      await tester.pumpAndSettle();
      expect(tester.widget<FilledButton>(_continuar()).onPressed, isNotNull);
      await tester.tap(_continuar());
      await tester.pumpAndSettle();

      // 5/5 — Pronto: resumo, biblioteca, Estudo e Finalizar.
      expect(find.textContaining('5/5 · Pronto'), findsOneWidget);
      expect(find.byKey(const Key('import-ir-estudo')), findsOneWidget);
      expect(find.textContaining('Na biblioteca'), findsOneWidget);
      expect(find.text('Parabéns! Importação concluída.'), findsOneWidget);
      expect(find.text('Resumo das etapas'), findsOneWidget);
      expect(find.text('Arquivo: Concluída'), findsOneWidget);
      expect(find.text('Letra: Não realizada — Sem letra'), findsOneWidget);
      final finalizar = tester.widget<FilledButton>(_continuar('Finalizar'));
      expect(finalizar.onPressed, isNotNull);
      expect(find.text('Finalizar'), findsOneWidget);
    },
  );

  testWidgets(
    'sem separar stems, o fluxo avança até a cifra e chega ao Pronto',
    (tester) async {
      tester.view.physicalSize = const Size(900, 2000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        _app(separar: (_) async => throw StateError('não deveria separar')),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Escolher arquivo de áudio'));
      await tester.pumpAndSettle();
      await tester.tap(_continuar());
      await tester.pumpAndSettle();

      expect(find.textContaining('2/5 · Separação'), findsOneWidget);
      expect(tester.widget<FilledButton>(_continuar()).onPressed, isNotNull);
      await tester.tap(_continuar());
      await tester.pumpAndSettle();

      expect(find.textContaining('3/5 · Letra'), findsOneWidget);
      await tester.ensureVisible(find.byKey(const Key('import-sem-letra')));
      await tester.tap(find.byKey(const Key('import-sem-letra')));
      await tester.pumpAndSettle();
      await tester.tap(_continuar());
      await tester.pumpAndSettle();

      expect(find.textContaining('4/5 · Cifra'), findsOneWidget);
      await tester.ensureVisible(
        find.byKey(const Key('import-confirmar-cifra')),
      );
      await tester.tap(find.byKey(const Key('import-confirmar-cifra')));
      await tester.pumpAndSettle();
      await tester.tap(_continuar());
      await tester.pumpAndSettle();

      expect(find.textContaining('5/5 · Pronto'), findsOneWidget);
      expect(find.byKey(const Key('import-ir-estudo')), findsOneWidget);
      expect(find.text('Finalizar'), findsOneWidget);
      // Resumo direto: o que não foi feito aparece com o porquê.
      expect(find.text('Separação: Não realizada — opcional'), findsOneWidget);
      expect(
        find.text('Letra: Não realizada — Sem letra'),
        findsOneWidget,
      );
      expect(
        find.text('Cifra: Não realizada — cifra não extraída'),
        findsOneWidget,
      );
      expect(find.text('Pronto: Concluída'), findsOneWidget);
      await tester.tap(find.text('Finalizar'));
      await tester.pumpAndSettle();
      expect(find.text('Início falso'), findsOneWidget);
    },
  );

  testWidgets(
    'em revisão avança sem confirmar e grava a marca na cifra',
    (tester) async {
      tester.view.physicalSize = const Size(900, 2000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      String? salvo;
      await tester.pumpWidget(
        _app(
          cifraComGrade:
              (
                caminho,
                letra,
                titulo, {
                String? compasso,
                List<PalavraTempo> palavras = const <PalavraTempo>[],
              }) async => '{title: C}\n{key: C}\n[C]Santo',
          salvarCifraTexto: (id, texto) async {
            salvo = texto;
            return ResultadoDaCifra(
              resumo: _obra('C'),
              efeito: EfeitoDaGravacao.criada,
              rev: 'a' * 64,
              emUso: true,
              tinhaCifra: true,
            );
          },
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Escolher arquivo de áudio'));
      await tester.pumpAndSettle();
      await tester.tap(_continuar());
      await tester.pumpAndSettle();
      await tester.tap(_continuar());
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('import-sem-letra')));
      await tester.tap(find.byKey(const Key('import-sem-letra')));
      await tester.pumpAndSettle();
      await tester.tap(_continuar());
      await tester.pumpAndSettle();

      expect(find.textContaining('4/5 · Cifra'), findsOneWidget);
      await tester.ensureVisible(find.text('Salvar cifra'));
      await tester.tap(find.text('Salvar cifra'));
      await tester.pumpAndSettle();
      expect(salvo, isNotNull);
      expect(salvo, isNot(contains('cifra_estado')));

      await tester.ensureVisible(
        find.byKey(const Key('import-revisao-cifra')),
      );
      await tester.tap(find.byKey(const Key('import-revisao-cifra')));
      await tester.pumpAndSettle();
      expect(tester.widget<FilledButton>(_continuar()).onPressed, isNotNull);
      await tester.tap(_continuar());
      await tester.pumpAndSettle();

      expect(
        salvo,
        contains('{cifra_estado: em_revisao}'),
        reason: 'a marca vive no ChordPro gravado',
      );
      expect(find.textContaining('5/5 · Pronto'), findsOneWidget);
      expect(find.byKey(const Key('import-pronto-revisao')), findsOneWidget);
      expect(find.textContaining('Cifra marcada como em revisão'), findsOneWidget);
    },
  );

  testWidgets('falha na análise segura a etapa 1 com o erro na tela', (
    tester,
  ) async {
    await tester.pumpWidget(
      KentronApp(
        locale: const Locale('pt'),
        home: AudioImportPage(
          consumirSeparacaoInterrompida: () async => false,
          escolher: () async => '/tmp/musica.wav',
          analisar: (_) =>
              Stream<ProgressoAnalise>.fromIterable(<ProgressoAnalise>[
                const ProgressoAnalise(
                  etapa: EtapaAnalise.concluida,
                  fracao: 1,
                  erro: 'arquivo corrompido',
                ),
              ]),
          salvar: (_, _) async {},
          anexar: (_, _) async {},
          separar: (_) async => _stems(),
          ehDesktop: () => false,
          verWhisper: () => false,
          modelosWhisper: () async => const <ModeloWhisper>[],
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Escolher arquivo de áudio'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Não foi possível analisar'), findsOneWidget);
    expect(find.textContaining('1/5 · Arquivo'), findsOneWidget);
    expect(tester.widget<FilledButton>(_continuar()).onPressed, isNull);
  });

  Future<void> rolarNoFluxo(WidgetTester tester, Finder alvo) async {
    await tester.scrollUntilVisible(
      alvo,
      200,
      scrollable: find
          .descendant(
            of: find.byType(PassosDeFluxo),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.pumpAndSettle();
  }

  Future<void> ateSeparacao(WidgetTester tester) async {
    await tester.tap(find.text('Escolher arquivo de áudio'));
    await tester.pumpAndSettle();
    await tester.tap(_continuar());
    await tester.pumpAndSettle();
    await rolarNoFluxo(tester, find.text('Separar stems'));
    await tester.tap(find.text('Separar stems'));
    await tester.pumpAndSettle();
  }

  testWidgets('tela estreita: Ver os cinco stems mostra o cartão na tela', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();
    await ateSeparacao(tester);
    await rolarNoFluxo(tester, find.text('Ver os cinco stems'));
    await tester.tap(find.text('Ver os cinco stems'));
    await tester.pumpAndSettle();
    expect(find.text('Os cinco stems').hitTestable(), findsOneWidget);
    expect(find.text('Bateria').hitTestable(), findsOneWidget);
  });

  testWidgets('Ver os cinco stems dá retorno enquanto agrupa e mostra erro', (
    tester,
  ) async {
    final controlador = Completer<Grupos>();
    await tester.pumpWidget(_app(agrupar: (_) => controlador.future));
    await tester.pumpAndSettle();
    await ateSeparacao(tester);
    await rolarNoFluxo(tester, find.text('Ver os cinco stems'));
    await tester.tap(find.text('Ver os cinco stems'));
    await tester.pump();
    final botao = find.byKey(const Key('audio-import-ver-cinco'));
    expect(
      find.descendant(
        of: botao,
        matching: find.byType(CircularProgressIndicator),
      ),
      findsOneWidget,
    );
    expect(tester.widget<OutlinedButton>(botao).onPressed, isNull);
    controlador.completeError('sem espaço no cache');
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Não foi possível montar os cinco stems'),
      findsOneWidget,
    );
    expect(find.text('Os cinco stems'), findsNothing);
  });


  testWidgets('o resumo do Pronto mostra a etapa que falhou', (tester) async {
    tester.view.physicalSize = const Size(900, 2000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _app(separar: (_) async => throw StateError('sem memória')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Escolher arquivo de áudio'));
    await tester.pumpAndSettle();
    await tester.tap(_continuar());
    await tester.pumpAndSettle();
    await rolarNoFluxo(tester, find.text('Separar stems'));
    await tester.tap(find.text('Separar stems'));
    await tester.pumpAndSettle();
    expect(find.text('Falha na separação de stems'), findsOneWidget);
    await tester.tap(find.text('Entendi'));
    await tester.pumpAndSettle();
    await tester.tap(_continuar());
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('import-sem-letra')));
    await tester.tap(find.byKey(const Key('import-sem-letra')));
    await tester.pumpAndSettle();
    await tester.tap(_continuar());
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.byKey(const Key('import-confirmar-cifra')),
    );
    await tester.tap(find.byKey(const Key('import-confirmar-cifra')));
    await tester.pumpAndSettle();
    await tester.tap(_continuar());
    await tester.pumpAndSettle();
    expect(find.textContaining('5/5 · Pronto'), findsOneWidget);
    expect(find.text('Arquivo: Concluída'), findsOneWidget);
    expect(find.text('Separação: Falhou'), findsOneWidget);
    expect(find.text('Finalizar'), findsOneWidget);
  });

}
