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
import 'package:kentron_app/src/stage/integracao_do_aparelho.dart';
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

/// O botão cheio da etapa, pelo verbo que ele mostra.
Finder _cheio([String verbo = 'Continuar']) => find.descendant(
  of: find.byType(BotoesDoFluxo),
  matching: find.widgetWithText(FilledButton, verbo),
);

Finder _passo(String rotulo) => find.bySemanticsLabel(rotulo);

Future<void> _toca(WidgetTester tester, Finder alvo) async {
  await tester.tap(alvo);
  await tester.pumpAndSettle();
}

Future<String> _cifraFalsa(
  String caminho,
  String letra,
  String titulo, {
  String? compasso,
  List<PalavraTempo> palavras = const <PalavraTempo>[],
}) async => '{title: C}\n{key: C}\n[C]$letra';

ResultadoDaCifra _salva() => ResultadoDaCifra(
  resumo: _obra('C'),
  efeito: EfeitoDaGravacao.criada,
  rev: 'a' * 64,
  emUso: true,
  tinhaCifra: true,
);

void _janela(WidgetTester tester, Size tamanho) {
  tester.view.physicalSize = tamanho;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

/// Do Início ao Resultado: escolher já analisa, e o Continuar abre a etapa 2.
Future<void> _ateOResultado(WidgetTester tester, Widget app) async {
  await tester.pumpWidget(app);
  await tester.pumpAndSettle();
  await _toca(tester, _cheio('Escolher arquivo de áudio'));
  await _toca(tester, _cheio());
}

/// Do Início à cifra na tela, com a letra colada ou deixada para depois.
Future<void> _ateACifra(
  WidgetTester tester,
  Widget app, {
  String? letra,
}) async {
  await _ateOResultado(tester, app);
  await _toca(tester, _cheio());
  if (letra != null) {
    await _toca(tester, find.byKey(const Key('import-colar-letra')));
    await tester.enterText(find.byKey(const Key('import-letra')), letra);
    await tester.pump();
  }
  await _toca(tester, _cheio());
}

void main() {
  for (final tamanho in const <Size>[
    Size(375, 667),
    Size(393, 851),
    Size(1440, 900),
  ]) {
    testWidgets(
      'do arquivo à cifra salva em ${tamanho.width.toInt()} px, com um botão '
      'cheio por etapa e a cifra antes de salvar',
      (tester) async {
        final semantica = tester.ensureSemantics();
        _janela(tester, tamanho);
        final salvas = <String>[];
        void umBotaoCheio(String verbo) {
          expect(find.byType(FilledButton), findsOneWidget, reason: verbo);
          expect(_cheio(verbo).hitTestable(), findsOneWidget, reason: verbo);
        }

        await tester.pumpWidget(
          _app(
            cifraComGrade: _cifraFalsa,
            salvarCifraTexto: (id, texto) async {
              salvas.add(texto);
              return _salva();
            },
          ),
        );
        await tester.pumpAndSettle();

        expect(_passo('1/5 · Arquivo'), findsOneWidget);
        umBotaoCheio('Escolher arquivo de áudio');
        await _toca(tester, _cheio('Escolher arquivo de áudio'));
        expect(find.text('musica.wav'), findsOneWidget);
        expect(find.textContaining('/tmp'), findsNothing);
        umBotaoCheio('Continuar');
        await _toca(tester, _cheio());

        expect(_passo('2/5 · Resultado'), findsOneWidget);
        expect(find.text('120,0 BPM'), findsOneWidget);
        expect(find.text('Separar stems').hitTestable(), findsNothing);
        umBotaoCheio('Continuar');
        await _toca(tester, _cheio());

        expect(_passo('3/5 · Letra'), findsOneWidget);
        umBotaoCheio('Continuar');
        await _toca(tester, _cheio());

        expect(_passo('4/5 · Cifra'), findsOneWidget);
        expect(
          find.byKey(const Key('import-cifra')).hitTestable(),
          findsOneWidget,
          reason: 'a cifra aparece antes do botão que salva',
        );
        expect(salvas, isEmpty);
        umBotaoCheio('Salvar cifra');
        await _toca(tester, _cheio('Salvar cifra'));

        expect(_passo('5/5 · Pronto'), findsOneWidget);
        expect(salvas, hasLength(1));
        expect(find.text('Parabéns! Importação concluída.'), findsOneWidget);
        expect(find.text('Cifra salva'), findsOneWidget);
        expect(find.text('Letra: ainda não'), findsOneWidget);
        umBotaoCheio('Abrir no palco');
        semantica.dispose();
      },
    );
  }

  testWidgets('voltar volta um passo, pela seta e pelo Voltar do Android', (
    tester,
  ) async {
    final semantica = tester.ensureSemantics();
    var geracoes = 0;
    await _ateACifra(
      tester,
      _app(
        cifraComGrade:
            (
              caminho,
              letra,
              titulo, {
              String? compasso,
              List<PalavraTempo> palavras = const <PalavraTempo>[],
            }) {
              geracoes++;
              return _cifraFalsa(caminho, letra, titulo);
            },
      ),
      letra: 'Rua da estação',
    );
    expect(_passo('4/5 · Cifra'), findsOneWidget);
    expect(geracoes, 1);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(_passo('3/5 · Letra'), findsOneWidget);
    expect(find.text('Rua da estação'), findsOneWidget);
    // Sem mudança, a cifra que estava pronta é a mesma.
    await _toca(tester, _cheio());
    expect(geracoes, 1);

    // Letra nova, cifra nova.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('import-letra')),
      'Rua da estação às seis',
    );
    await tester.pump();
    await _toca(tester, _cheio());
    expect(geracoes, 2);
    semantica.dispose();
  });

  testWidgets('sem cifra ninguém lê “Parabéns”, e um toque volta a ela', (
    tester,
  ) async {
    final semantica = tester.ensureSemantics();
    await _ateACifra(tester, _app());
    expect(find.text('Não foi possível gerar a cifra'), findsOneWidget);
    expect(_cheio('Extrair de novo'), findsOneWidget);

    await _toca(tester, find.text('Continuar sem cifra'));
    expect(_passo('5/5 · Pronto'), findsOneWidget);
    expect(find.textContaining('Parabéns'), findsNothing);
    expect(find.text('Falta conferir a cifra'), findsOneWidget);
    expect(find.text('Cifra: ainda não'), findsOneWidget);

    await _toca(tester, find.byKey(const Key('import-conferir-cifra')));
    expect(_passo('4/5 · Cifra'), findsOneWidget);
    await tester.binding.handlePopRoute();
    semantica.dispose();
  });

  testWidgets('“Adicionar” no Pronto leva à letra, já em “Colar a letra”', (
    tester,
  ) async {
    await _ateACifra(
      tester,
      _app(
        cifraComGrade: _cifraFalsa,
        salvarCifraTexto: (_, _) async => _salva(),
      ),
    );
    await _toca(tester, _cheio('Salvar cifra'));
    await _toca(tester, find.byKey(const Key('import-adicionar-letra')));
    expect(find.byKey(const Key('import-letra')), findsOneWidget);
  });

  testWidgets('Finalizar vai ao Início', (tester) async {
    await _ateACifra(
      tester,
      _app(
        cifraComGrade: _cifraFalsa,
        salvarCifraTexto: (_, _) async => _salva(),
      ),
    );
    await _toca(tester, _cheio('Salvar cifra'));
    await _toca(tester, find.text('Finalizar'));
    expect(find.text('Início falso'), findsOneWidget);
  });

  testWidgets('“Em revisão” salva com a marca e o Pronto a mostra', (
    tester,
  ) async {
    final salvas = <String>[];
    await _ateACifra(
      tester,
      _app(
        cifraComGrade: _cifraFalsa,
        salvarCifraTexto: (id, texto) async {
          salvas.add(texto);
          return _salva();
        },
      ),
    );
    await _toca(tester, find.byKey(const Key('import-revisao-cifra')));
    expect(
      salvas.single,
      contains('{cifra_estado: em_revisao}'),
      reason: 'a marca vive no ChordPro gravado',
    );
    expect(find.text('Cifra marcada como em revisão.'), findsOneWidget);
  });

  testWidgets('no celular, transcrever diz que é do computador', (
    tester,
  ) async {
    await _ateOResultado(tester, _app());
    await _toca(tester, _cheio());
    expect(find.text('disponível no computador'), findsOneWidget);
    await _toca(tester, find.byKey(const Key('import-transcrever-letra')));
    expect(find.byKey(const Key('import-letra')), findsNothing);
    expect(tester.widget<FilledButton>(_cheio()).onPressed, isNotNull);

    // Colar sem colar nada segura o passo.
    await _toca(tester, find.byKey(const Key('import-colar-letra')));
    expect(tester.widget<FilledButton>(_cheio()).onPressed, isNull);
  });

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
    expect(_cheio(), findsNothing);
    expect(_cheio('Escolher arquivo de áudio'), findsOneWidget);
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
    await _toca(tester, find.text('Escolher arquivo de áudio'));
    await _toca(tester, _cheio());
    // Stems são de poucos: ficam em “Mais ferramentas”, a um toque.
    await rolarNoFluxo(tester, find.text('Mais ferramentas'));
    await _toca(tester, find.text('Mais ferramentas'));
    await rolarNoFluxo(tester, find.text('Separar stems'));
    await _toca(tester, find.text('Separar stems'));
  }

  testWidgets('a tela não apaga enquanto separa os stems', (tester) async {
    final pedidos = <Object?>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      canalNativo,
      (chamada) async {
        if (chamada.method == 'manterTelaAcesa') pedidos.add(chamada.arguments);
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        canalNativo,
        null,
      ),
    );
    _janela(tester, const Size(900, 2000));
    final separacao = StreamController<ProgressoStems>();
    await tester.pumpWidget(_app(separarComProgresso: (_) => separacao.stream));
    await tester.pumpAndSettle();
    await _toca(tester, find.text('Escolher arquivo de áudio'));
    await _toca(tester, _cheio());
    await rolarNoFluxo(tester, find.text('Mais ferramentas'));
    await _toca(tester, find.text('Mais ferramentas'));
    await rolarNoFluxo(tester, find.text('Separar stems'));
    expect(pedidos, isEmpty);
    await tester.tap(find.text('Separar stems'));
    await tester.pump();
    expect(pedidos, <Object?>[true]);

    separacao.add(
      ProgressoStems(
        fracao: 1,
        etapa: EtapaSeparacao.concluida,
        stems: _stems(),
      ),
    );
    await separacao.close();
    await tester.pumpAndSettle();
    expect(pedidos, <Object?>[true, false]);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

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

  testWidgets('a separação que falhou aparece no Pronto e não barra a cifra', (
    tester,
  ) async {
    _janela(tester, const Size(900, 2000));
    await tester.pumpWidget(
      _app(
        separar: (_) async => throw StateError('sem memória'),
        cifraComGrade: _cifraFalsa,
        salvarCifraTexto: (_, _) async => _salva(),
      ),
    );
    await tester.pumpAndSettle();
    await ateSeparacao(tester);
    expect(find.text('Falha na separação de stems'), findsOneWidget);
    await _toca(tester, find.text('Entendi'));
    await _toca(tester, _cheio());
    await _toca(tester, _cheio());
    await _toca(tester, _cheio('Salvar cifra'));
    expect(find.text('Stems: a separação falhou'), findsOneWidget);
    expect(find.text('Cifra salva'), findsOneWidget);
  });
}
