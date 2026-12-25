//! Teste hermético da tela de importação de áudio (E-005 F1.2/F2.2b).
//!
//! A ponte é DUBLADA (nenhuma FFI, nenhum arquivo): o que se prova é a tela —
//! progresso, números do motor, abstenção, salvamento, vínculo à versão e stems —
//! pelo mesmo código que o app usa.

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/main.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/rust/revisoes.dart';
import 'package:kentron_app/src/stage/aviso_da_cifra.dart';
import 'package:kentron_app/src/stage/banda_no_app.dart';
import 'package:kentron_app/src/stage/bass_chart.dart';
import 'package:kentron_app/src/stage/linha_do_baixo_page.dart';
import 'package:kentron_app/src/stage/pesos_do_separador.dart';
import 'package:kentron_app/src/stage/score_page.dart';
import 'package:kentron_app/src/stage/transcricao_experimental.dart';
import 'package:kentron_app/src/stage/audio_import_page.dart';
import 'package:kentron_app/src/stage/previa_de_compasso.dart';
import 'package:kentron_app/src/stage/editor_de_cifra.dart';
import 'package:kentron_app/src/stage/gate_vocal.dart';
import 'package:kentron_app/src/stage/perfil_vocal.dart';
import 'package:material_ui/material_ui.dart';

import 'suporte/banda_falsa.dart';
import 'suporte/cifra_na_tela.dart';
import 'suporte/cifras_falsas.dart';
import 'suporte/resultado_da_cifra.dart';

ResumoAnalise _resumo({
  int batidas = 4,
  bool confiavel = true,
  int? nivelAmbiguoBatidas,
  List<String> alternativas = const <String>[],
  EstimativaResumo? ciclo,
  EstimativaResumo? cadencia,
  bool consenso = true,
  GradeRitmicaResumo? grade,
  List<AbstencaoResumo>? abstencoes,
  List<TrechoAcorde>? acordes,
  List<NotaLinhaBaixo>? linhaBaixo,
  List<TexturaTrechoResumo>? textura,
}) => ResumoAnalise(
  duracaoS: 210,
  taxa: 44100,
  afinacaoCents: 0,
  bpm: 128.5,
  compasso: CompassoResumo(
    alternativas: alternativas,
    margem: 0,
    confianca: 0,
    margemDobra: 0,
    inicioS: 2.4, // não zero: a prévia tem de levar o tempo 1 da análise
    batidas: batidas,
    nomeSugerido: batidas == 0 ? null : '4/4',
    compassoS: 1.9,
    confiavel: confiavel,
    avisoDeNivel: null,
    nivelAmbiguoBatidas: nivelAmbiguoBatidas,
  ),
  tonalidade: const TonalidadeResumo(
    nome: 'G',
    segundaNome: null,
    correlacao: 0.9,
    margem: 0.4,
    fragil: false,
  ),
  ciclo: ciclo,
  cadencia: cadencia,
  consenso: consenso,
  tercaCobertura: 0.7,
  gradeRitmica: grade,
  abstencoes: abstencoes ?? const <AbstencaoResumo>[],
  acordes:
      acordes ??
      const <TrechoAcorde>[
        TrechoAcorde(
          inicioS: 0,
          fimS: 2,
          acorde: 'G',
          acordeAvancado: 'G',
          extensoes: <ExtensaoResumo>[],
          micro: false,
          confianca: 0.8,
          origemTerca: 'croma',
          grau: 0,
          diatonico: true,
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
  baixo: const <BaixoTrecho>[],
  linhaBaixo: linhaBaixo ?? const <NotaLinhaBaixo>[],
  textura: textura ?? const <TexturaTrechoResumo>[],
  motor: 'mir_engine 0.1.0-alpha.1',
  hashEntrada: 'a' * 64,
  metadados: const <String, String>{},
);

ProgressoAnalise _concluido({ResumoAnalise? resumo, String? erro}) =>
    ProgressoAnalise(
      etapa: EtapaAnalise.concluida,
      fracao: 1.0,
      resumo: resumo,
      erro: erro,
    );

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

Widget _app({
  required Future<String?> Function() escolher,
  required Stream<ProgressoAnalise> Function(String) analisar,
  String? versaoId,
  Future<void> Function(String caminho, ResumoAnalise resumo)? salvar,
  Future<void> Function(String versaoId, String caminho)? anexar,
  Future<Stems> Function(String)? separar,
  Stream<ProgressoStems> Function(String)? separarComProgresso,
  Future<bool> Function()? consumirSeparacaoInterrompida,
  Future<bool> Function(String)? excluirStems,
  Future<String> Function(String, double, int, double)? gerarClick,
  OuvirPrevia? ouvirPrevia,
  Future<void> Function()? pararPrevia,
  Future<AderenciaResumo> Function(String, String, String)? medir,
  Future<String> Function(
    String,
    String,
    String, {
    String? compasso,
    List<PalavraTempo> palavras,
  })?
  cifraComGrade,
  Future<AfinacaoResumo> Function(String, List<double>)? medirAfinacao,
  bool Function()? ehDesktop,
  bool Function()? verWhisper,
  Future<ResultadoTranscricao> Function(String, {String? caminhoModelo, PerfilVocal? perfilVocal})?
  transcrever,
  Future<ResultadoGate> Function(Stems, String)? avaliarVoz,
  Future<PesosInfo> Function()? informacoesPesos,
  Future<PesosInfo> Function(void Function(ProgressoDoDownload))? baixarPesos,
  Future<String?> Function()? escolherPesos,
  Future<PesosInfo> Function(String)? instalarPesos,
  Future<MemoriaParaSeparar> Function()? diagnosticoMemoria,
  Future<void> Function(ResumoAnalise, String, {required bool viuOMotor})?
  registrarCompasso,
  Future<List<ModeloWhisper>> Function()? modelosWhisper,
  Future<String?> Function()? carregarModelo,
  Future<void> Function(String?)? salvarModelo,
  Future<void> Function(ModeloWhisper)? removerModelo,
  Future<List<String>?> Function()? escolherStems,
  Future<Stems> Function(String, List<String>)? importarStems,
  Future<SongSummary> Function(
    String, {
    String titulo,
    String? tom,
    String? rotulo,
  })?
  salvarGravacao,
  Future<SongSummary> Function(String, ResumoAnalise)? salvarCifra,
  Future<SongDetail> Function(String)? lerCifra,
  Future<ResultadoDaCifra> Function(String, String)? salvarCifraTexto,
  UsarRevisaoDaCifra? usarRevisao,
  Future<SongSummary> Function(
    String, {
    required String titulo,
    String? artista,
    String? album,
    int? ano,
    int? faixa,
    String? tomPreferido,
  })?
  editarDados,
  BandaDaTela? banda,
  AbrirEditorDeCifra? abrirEditor,
}) => KentronApp(
  locale: const Locale('pt'),
  banda: banda,
  home: AudioImportPage(
    abrirEditor: abrirEditor ?? abrirEditorDaCifra,
    emEtapas: false,
    versaoId: versaoId,
    escolher: escolher,
    analisar: analisar,
    salvar: salvar ?? (_, _) async {},
    anexar: anexar ?? (_, _) async {},
    salvarCifra:
        salvarCifra ?? (_, __) async => throw StateError('cifra não injetada'),
    lerCifra:
        lerCifra ??
        (_) async => throw StateError('leitura da cifra não injetada'),
    salvarCifraTexto:
        salvarCifraTexto ??
        (id, _) async => throw StateError('cifra de texto não injetada'),
    usarRevisao:
        usarRevisao ??
        ({required baseDir, required id, required rev}) async =>
            throw StateError('usar revisão não injetado'),
    editarDados:
        editarDados ??
        (
          id, {
          required titulo,
          artista,
          album,
          ano,
          faixa,
          tomPreferido,
        }) async => SongSummary(
          id: id,
          title: titulo,
          titulo: titulo,
          key: null,
          artist: artista,
          sections: 0,
          chords: const <String>[],
          core: 'falso',
          temGravacao: true,
        ),
    salvarGravacao:
        salvarGravacao ??
        (caminho, {titulo = '', tom, rotulo}) async => SongSummary(
          id: 'gravacao',
          title: titulo.isEmpty ? 'gravação' : titulo,
          titulo: titulo.isEmpty ? 'gravação' : titulo,
          key: tom,
          artist: null,
          sections: 0,
          chords: const <String>[],
          core: 'falso',
          temGravacao: true,
        ),
    // Hermético: o gravador real leria o `ajustes.json` da pasta do usuário.
    registrarCompasso:
        registrarCompasso ?? (_, _, {required bool viuOMotor}) async {},
    separar: separar ?? (_) async => throw StateError('separar não injetado'),
    separarComProgresso:
        separarComProgresso ??
        (caminho) async* {
          final stems = await (separar ??
              (_) async => throw StateError('separar não injetado'))(caminho);
          yield ProgressoStems(
            fracao: 1,
            etapa: EtapaSeparacao.concluida,
            stems: stems,
          );
        },
    consumirSeparacaoInterrompida:
        consumirSeparacaoInterrompida ?? () async => false,
    excluirStems: excluirStems ?? (_) async => false,
    avaliarVoz:
        avaliarVoz ??
        (_, __) async => const ResultadoGate(presente: true, fracao: 1),
    gerarClick: gerarClick ?? (_, _, _, _) async => '/tmp/click.wav',
    // Hermético: a prévia real mistura áudio e abre o just_audio.
    ouvirPrevia:
        ouvirPrevia ??
        ({
          required caminho,
          required compasso,
          required bpm,
          required inicioS,
        }) async {},
    pararPrevia: pararPrevia ?? () async {},
    medir: medir ?? (_, _, _) async => throw StateError('medir não injetado'),
    cifraComGrade:
        cifraComGrade ??
        (
          _,
          _,
          _, {
          String? compasso,
          List<PalavraTempo> palavras = const <PalavraTempo>[],
        }) async => throw StateError('grade não injetada'),
    medirAfinacao:
        medirAfinacao ??
        (_, _) async => throw StateError('afinação não injetada'),
    // F4.3: a transcrição é dublada; sem whisper, o botão fica desligado.
    ehDesktop: ehDesktop ?? () => true,
    verWhisper: verWhisper ?? () => false,
    transcrever:
        transcrever ??
        (_, {String? caminhoModelo, PerfilVocal? perfilVocal}) async =>
            (texto: 'letra transcrita', palavras: const <PalavraTempo>[]),
    // ADR-0027: por padrão o peso está instalado — as suítes antigas existem
    // para a separação, não para o download.
    informacoesPesos:
        informacoesPesos ??
        () async => PesosInfo(
          url: 'https://exemplo/peso.onnx',
          sha256: 'h' * 64,
          bytes: BigInt.from(136428532),
          instalado: true,
          caminho: '/tmp/modelos/htdemucs_6s.onnx',
        ),
    baixarPesos:
        baixarPesos ?? (_) async => throw StateError('download não injetado'),
    escolherPesos: escolherPesos ?? () async => null,
    instalarPesos:
        instalarPesos ??
        (_) async => throw StateError('instalação não injetada'),
    diagnosticoMemoria:
        diagnosticoMemoria ??
        () async => MemoriaParaSeparar(
          disponivelBytes: null,
          requisitoBytes: BigInt.from(4294967296),
          pode: true,
          motivo: null,
        ),
    modelosWhisper:
        modelosWhisper ??
        () async => <ModeloWhisper>[
          ModeloWhisper(
            id: 'small-q5_1',
            rotulo: 'Small (q5_1)',
            nota: 'padrão',
            url: 'https://exemplo/ggml-small-q5_1.bin',
            sha256: 'a' * 64,
            bytes: BigInt.from(190085487),
            arquivo: 'ggml-small-q5_1.bin',
            instalado: true,
            padrao: true,
            caminho: '/tmp/whisper/ggml-small-q5_1.bin',
          ),
        ],
    carregarModelo: carregarModelo ?? () async => null,
    salvarModelo: salvarModelo ?? (_) async {},
    removerModelo: removerModelo ?? (_) async {},
    escolherStems: escolherStems ?? () async => null,
    importarStems:
        importarStems ??
        (_, _) async => throw StateError('importação não injetada'),
  ),
);

void main() {
  testWidgets('escolhe o áudio e mostra os números do motor', (tester) async {
    await tester.pumpWidget(
      _app(
        escolher: () async => '/tmp/musica.wav',
        analisar: (_) =>
            Stream<ProgressoAnalise>.fromIterable(<ProgressoAnalise>[
              const ProgressoAnalise(
                etapa: EtapaAnalise.decodificar,
                fracao: 0.1,
                resumo: null,
                erro: null,
              ),
              _concluido(resumo: _resumo()),
            ]),
      ),
    );

    await tester.tap(find.text('Escolher arquivo de áudio'));
    await tester.pumpAndSettle();

    expect(find.textContaining('128.5 BPM'), findsOneWidget);
    expect(find.text('4/4'), findsOneWidget);
    expect(find.textContaining('núcleo: mir_engine'), findsOneWidget);
  });

  testWidgets('com linha do baixo, oferece Obter partitura sem mostrar o texto ou o desenho completo', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        escolher: () async => '/tmp/musica.wav',
        analisar: (_) =>
            Stream<ProgressoAnalise>.fromIterable(<ProgressoAnalise>[
              _concluido(
                resumo: _resumo(
                  linhaBaixo: const <NotaLinhaBaixo>[
                    NotaLinhaBaixo(
                      inicioS: 1,
                      fimS: 1.4,
                      midi: 40,
                      nota: 'E2',
                      confianca: 0.6,
                      sustentacao: 0.7,
                    ),
                    NotaLinhaBaixo(
                      inicioS: 1.4,
                      fimS: 1.9,
                      midi: 43,
                      nota: 'G2',
                      confianca: 0.5,
                      sustentacao: 0.6,
                    ),
                  ],
                ),
              ),
            ]),
      ),
    );

    await tester.tap(find.text('Escolher arquivo de áudio'));
    await tester.pumpAndSettle();

    expect(find.text('Obter partitura'), findsOneWidget);
    expect(find.text('Linha do baixo'), findsOneWidget);
    expect(find.text('E2 · G2'), findsNothing);
    expect(find.byType(BassChart), findsNothing);
  });

  testWidgets('a tela diária não mostra textura por trecho (fica no relatório)', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        escolher: () async => '/tmp/musica.wav',
        analisar: (_) =>
            Stream<ProgressoAnalise>.fromIterable(<ProgressoAnalise>[
              _concluido(
                resumo: _resumo(
                  textura: const <TexturaTrechoResumo>[
                    TexturaTrechoResumo(
                      inicioS: 0,
                      fimS: 20,
                      percussiva: 0.07,
                      rotulo: 'S',
                    ),
                    TexturaTrechoResumo(
                      inicioS: 20,
                      fimS: 40,
                      percussiva: 0.3,
                      rotulo: 'G',
                    ),
                  ],
                ),
              ),
            ]),
      ),
    );

    await tester.tap(find.text('Escolher arquivo de áudio'));
    await tester.pumpAndSettle();

    expect(find.text('textura por trecho'), findsNothing);
    expect(find.text('0:00 S 7%'), findsNothing);
    expect(find.text('0:20 G 30%'), findsNothing);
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

  testWidgets('a falha do motor aparece na tela com a mensagem', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        escolher: () async => '/tmp/musica.wav',
        analisar: (_) => Stream<ProgressoAnalise>.fromIterable(
          <ProgressoAnalise>[_concluido(erro: 'formato não reconhecido: x')],
        ),
      ),
    );

    await tester.tap(find.text('Escolher arquivo de áudio'));
    await tester.pumpAndSettle();

    expect(find.text('Não foi possível analisar o áudio'), findsOneWidget);
    // O texto do núcleo é para suporte: **recolhido** (2026-12-10). Ele continua
    // na tela, atrás de "Detalhes técnicos" — e o teste abre para provar.
    await tester.tap(find.byType(ExpansionTile).first);
    await tester.pumpAndSettle();
    expect(find.textContaining('formato não reconhecido'), findsOneWidget);
  });

  testWidgets('a abstenção do motor aparece como abstenção, não como palpite', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        escolher: () async => '/tmp/musica.wav',
        analisar: (_) =>
            Stream<ProgressoAnalise>.fromIterable(<ProgressoAnalise>[
              _concluido(resumo: _resumo(batidas: 0, confiavel: false)),
            ]),
      ),
    );

    await tester.tap(find.text('Escolher arquivo de áudio'));
    await tester.pumpAndSettle();

    // Aparece no cartão da análise e no seletor de compasso (topo).
    expect(find.textContaining('o motor não decidiu'), findsWidgets);
  });

  testWidgets('sem consenso, a tela mostra as duas leituras, não uma', (
    tester,
  ) async {
    const ciclo = EstimativaResumo(
      tonica: 2,
      menor: true,
      nome: 'Dm',
      forca: 0.9,
      margem: 0.1,
    );
    const cadencia = EstimativaResumo(
      tonica: 2,
      menor: false,
      nome: 'D',
      forca: 0.4,
      margem: 0.05,
    );
    await tester.pumpWidget(
      _app(
        escolher: () async => '/tmp/musica.wav',
        analisar: (_) =>
            Stream<ProgressoAnalise>.fromIterable(<ProgressoAnalise>[
              _concluido(
                resumo: _resumo(
                  ciclo: ciclo,
                  cadencia: cadencia,
                  consenso: false,
                ),
              ),
            ]),
      ),
    );

    await tester.tap(find.text('Escolher arquivo de áudio'));
    await tester.pumpAndSettle();

    expect(
      find.textContaining('Dm (ciclo) × D (cadência)'),
      findsOneWidget,
      reason: 'sem consenso, afirmar um tom só é escolher em silêncio',
    );
  });

  testWidgets('conta os acordes fora do tom (empréstimo marcado)', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        escolher: () async => '/tmp/musica.wav',
        analisar: (_) =>
            Stream<ProgressoAnalise>.fromIterable(<ProgressoAnalise>[
              _concluido(
                resumo: _resumo(
                  acordes: const <TrechoAcorde>[
                    TrechoAcorde(
                      inicioS: 0,
                      fimS: 2,
                      acorde: 'Dm',
                      acordeAvancado: 'Dm',
                      extensoes: <ExtensaoResumo>[],
                      micro: false,
                      confianca: 0.9,
                      origemTerca: 'croma',
                      grau: 0,
                      diatonico: true,
                    ),
                    TrechoAcorde(
                      inicioS: 2,
                      fimS: 4,
                      acorde: 'B',
                      acordeAvancado: 'B7',
                      extensoes: <ExtensaoResumo>[
                        ExtensaoResumo(
                          classe: 5,
                          grau: 7,
                          sustentacao: 0.2,
                          noBaixo: false,
                          sobrevive: false,
                        ),
                      ],
                      micro: true,
                      confianca: 0.8,
                      origemTerca: 'croma',
                      grau: 9,
                      diatonico: false,
                    ),
                  ],
                ),
              ),
            ]),
      ),
    );

    await tester.tap(find.text('Escolher arquivo de áudio'));
    await tester.pumpAndSettle();

    expect(find.text('fora da tonalidade'), findsOneWidget);
  });

  testWidgets('o modo avançado mostra o grau e marca o empréstimo', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        escolher: () async => '/tmp/musica.wav',
        analisar: (_) =>
            Stream<ProgressoAnalise>.fromIterable(<ProgressoAnalise>[
              _concluido(
                resumo: _resumo(
                  acordes: const <TrechoAcorde>[
                    TrechoAcorde(
                      inicioS: 0,
                      fimS: 2,
                      acorde: 'Dm',
                      acordeAvancado: 'Dm',
                      extensoes: <ExtensaoResumo>[],
                      micro: false,
                      confianca: 0.9,
                      origemTerca: 'croma',
                      grau: 0,
                      diatonico: true,
                    ),
                    TrechoAcorde(
                      inicioS: 2,
                      fimS: 4,
                      acorde: 'B',
                      acordeAvancado: 'B7',
                      extensoes: <ExtensaoResumo>[
                        ExtensaoResumo(
                          classe: 5,
                          grau: 7,
                          sustentacao: 0.2,
                          noBaixo: false,
                          sobrevive: false,
                        ),
                      ],
                      micro: true,
                      confianca: 0.8,
                      origemTerca: 'croma',
                      grau: 9,
                      diatonico: false,
                    ),
                  ],
                ),
              ),
            ]),
      ),
    );

    await tester.tap(find.text('Escolher arquivo de áudio'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('modo avançado'));
    await tester.pumpAndSettle();

    expect(find.text('I'), findsOneWidget, reason: 'o Dm é o i');
    expect(find.text('VI'), findsOneWidget, reason: 'o B é o grau 9');
    expect(find.text('•'), findsOneWidget, reason: 'o B é empréstimo');
    // O modo avançado (ADR-0030): o nome completo ao lado do simplificado,
    // a extensão com a evidência e a legenda das cores.
    expect(find.text('B7'), findsOneWidget, reason: 'o nome avançado');
    expect(find.text('+7'), findsOneWidget, reason: 'a extensão com evidência');
    expect(find.text('extensão sustentada'), findsOneWidget);
    expect(find.text('ornamento (cai)'), findsOneWidget);
    expect(find.text('microacorde'), findsOneWidget);
  });

  testWidgets(
    'mostra a grade expressiva e o offset de tatum no modo avançado',
    (tester) async {
      await tester.pumpWidget(
        _app(
          escolher: () async => '/tmp/musica.wav',
          analisar: (_) =>
              Stream<ProgressoAnalise>.fromIterable(<ProgressoAnalise>[
                _concluido(
                  resumo: _resumo(
                    grade: GradeRitmicaResumo(
                      fonte: 'mix+percussao',
                      bpmMediano: 76.0,
                      periodoMinS: 0.55,
                      periodoMaxS: 0.98,
                      batidasPorCompasso: 4,
                      faseCompasso: 2,
                      tatumDivisor: 2,
                      confianca: 0.03,
                      confiavel: false,
                      batidas: 324,
                      compassos: BigInt.from(81),
                    ),
                    acordes: const <TrechoAcorde>[
                      TrechoAcorde(
                        inicioS: 0,
                        fimS: 2,
                        acorde: 'G',
                        acordeAvancado: 'G',
                        extensoes: <ExtensaoResumo>[],
                        micro: false,
                        confianca: 0.8,
                        origemTerca: 'croma',
                        grau: 0,
                        diatonico: true,
                        posicaoCompasso: 2.5,
                        deslocamentoTatum: -0.40,
                      ),
                    ],
                    abstencoes: const <AbstencaoResumo>[
                      AbstencaoResumo(
                        inicioS: 4,
                        fimS: 8,
                        motivo: 'sem suporte harmônico no grave',
                      ),
                    ],
                  ),
                ),
              ]),
        ),
      );

      await tester.tap(find.text('Escolher arquivo de áudio'));
      await tester.pumpAndSettle();

      expect(find.text('grade expressiva'), findsOneWidget);
      expect(find.textContaining('76.0 BPM'), findsOneWidget);
      expect(find.textContaining('grade fraca'), findsOneWidget);

      await tester.tap(find.text('modo avançado'));
      await tester.pumpAndSettle();
      expect(find.text('@3&'), findsOneWidget);
      expect(find.textContaining('antecipado 0.40 tatum'), findsOneWidget);
      expect(find.text('sem acorde (instrumental/solo)'), findsOneWidget);
      expect(find.textContaining('0:04'), findsOneWidget);
    },
  );

  testWidgets('grade com margem suficiente não recebe o aviso de fraca', (
    tester,
  ) async {
    // A decisão vem de `confiavel` (margem de compasso >= MARGEM_MINIMA), não
    // do escore cru `confianca`: uma grade decidida com confiança baixa (o
    // produto 0,02 é normal no motor) não pode ser anunciada como fraca.
    await tester.pumpWidget(
      _app(
        escolher: () async => '/tmp/musica.wav',
        analisar: (_) =>
            Stream<ProgressoAnalise>.fromIterable(<ProgressoAnalise>[
              _concluido(
                resumo: _resumo(
                  grade: GradeRitmicaResumo(
                    fonte: 'mix+percussao',
                    bpmMediano: 76.0,
                    periodoMinS: 0.55,
                    periodoMaxS: 0.98,
                    batidasPorCompasso: 4,
                    faseCompasso: 2,
                    tatumDivisor: 2,
                    confianca: 0.02,
                    confiavel: true,
                    batidas: 324,
                    compassos: BigInt.from(81),
                  ),
                ),
              ),
            ]),
      ),
    );

    await tester.tap(find.text('Escolher arquivo de áudio'));
    await tester.pumpAndSettle();

    expect(find.text('grade expressiva'), findsOneWidget);
    expect(find.textContaining('76.0 BPM'), findsOneWidget);
    expect(find.textContaining('grade fraca'), findsNothing);
  });

  // ── Aviso de discordância cartão × grade (só informa) ───────────────────

  GradeRitmicaResumo gradeDe(int batidas) => GradeRitmicaResumo(
    fonte: 'mix+percussao',
    bpmMediano: 76.0,
    periodoMinS: 0.55,
    periodoMaxS: 0.98,
    batidasPorCompasso: batidas,
    faseCompasso: 0,
    tatumDivisor: 2,
    confianca: 0.1,
    confiavel: true,
    batidas: 324,
    compassos: BigInt.from(81),
  );

  Future<void> analisarComGrade(WidgetTester tester, int? batidas) async {
    await tester.pumpWidget(
      _app(
        escolher: () async => '/tmp/musica.wav',
        analisar: (_) =>
            Stream<ProgressoAnalise>.fromIterable(<ProgressoAnalise>[
              _concluido(
                resumo: _resumo(grade: batidas == null ? null : gradeDe(batidas)),
              ),
            ]),
      ),
    );
    await tester.tap(find.text('Escolher arquivo de áudio'));
    await tester.pumpAndSettle();
  }

  testWidgets('avisa quando o cartão lê binário e a grade lê ternário, sem mudar a leitura', (
    tester,
  ) async {
    await analisarComGrade(tester, 3);

    expect(find.byKey(const Key('compasso-discorda')), findsOneWidget);
    expect(find.textContaining('discordam'), findsOneWidget);
    // O aviso é só informação: o cartão continua dizendo 4/4 e a grade 3/4.
    expect(find.text('4/4'), findsOneWidget, reason: 'a leitura do cartão não muda');
    expect(find.textContaining('3/4'), findsOneWidget, reason: 'a grade segue como o motor leu');
  });

  testWidgets('não avisa quando o cartão e a grade concordam', (tester) async {
    await analisarComGrade(tester, 4);
    expect(find.byKey(const Key('compasso-discorda')), findsNothing);
  });

  testWidgets('não avisa quando não há grade para comparar', (tester) async {
    await analisarComGrade(tester, null);
    expect(find.byKey(const Key('compasso-discorda')), findsNothing);
  });

  // ── Persistência e vínculo (F1.3 / ADR-0025) ────────────────────────────

  testWidgets('salva a análise por conteúdo e anexa à versão quando há uma', (
    tester,
  ) async {
    ResumoAnalise? salvoResumo;
    String? anexadaVersao;
    String? anexadoCaminho;
    await tester.pumpWidget(
      _app(
        versaoId: 'espelhos-1996',
        escolher: () async => '/tmp/espelhos.wav',
        analisar: (_) => Stream<ProgressoAnalise>.fromIterable(
          <ProgressoAnalise>[_concluido(resumo: _resumo())],
        ),
        salvar: (caminho, resumo) async => salvoResumo = resumo,
        anexar: (versaoId, caminho) async {
          anexadaVersao = versaoId;
          anexadoCaminho = caminho;
        },
      ),
    );

    await tester.tap(find.text('Escolher arquivo de áudio'));
    await tester.pumpAndSettle();

    expect(salvoResumo?.hashEntrada, 'a' * 64);
    expect(find.text('Análise salva'), findsOneWidget);
    expect(anexadaVersao, 'espelhos-1996');
    expect(anexadoCaminho, '/tmp/espelhos.wav');
    expect(
      find.textContaining('Gravação anexada à versão: espelhos-1996'),
      findsOneWidget,
    );
  });

  testWidgets(
    'sem versão, a gravação é salva na biblioteca (não se perde ao fechar)',
    (tester) async {
      // O defeito do uso real (2026-12-01): só a análise ia para o cache; a
      // biblioteca continuava vazia e o import morria ao fechar o app.
      String? tituloSalvo;
      String? tomSalvo;
      await tester.pumpWidget(
        _app(
          escolher: () async => '/tmp/Espelhos Mágicos.wav',
          analisar: (_) => Stream<ProgressoAnalise>.fromIterable(
            <ProgressoAnalise>[_concluido(resumo: _resumo())],
          ),
          salvarGravacao: (caminho, {titulo = '', tom, rotulo}) async {
            tituloSalvo = titulo;
            tomSalvo = tom;
            return SongSummary(
              id: 'espelhos-magicos-1234abcd',
              title: titulo,
              titulo: titulo,
              key: tom,
              artist: null,
              sections: 0,
              chords: const <String>[],
              core: 'falso',
              temGravacao: true,
            );
          },
        ),
      );

      await tester.tap(find.text('Escolher arquivo de áudio'));
      await tester.pumpAndSettle();

      expect(
        tituloSalvo,
        'Espelhos Mágicos',
        reason: 'o título vem do arquivo',
      );
      expect(tomSalvo, 'G', reason: 'o tom vem do motor, não da tela');
      expect(find.text('Na biblioteca: Espelhos Mágicos'), findsOneWidget);
    },
  );

  testWidgets('sem decisão de tom, a gravação é salva sem tom inventado', (
    tester,
  ) async {
    Object? tomSalvo = 'ainda não chamado';
    await tester.pumpWidget(
      _app(
        escolher: () async => '/tmp/avulso.wav',
        analisar: (_) =>
            Stream<ProgressoAnalise>.fromIterable(<ProgressoAnalise>[
              _concluido(
                resumo: ResumoAnalise(
                  duracaoS: 90,
                  taxa: 44100,
                  afinacaoCents: 0,
                  bpm: 90,
                  compasso: const CompassoResumo(
                    alternativas: <String>[],
                    margem: 0,
                    confianca: 0,
                    margemDobra: 0,
                    inicioS: 0,
                    batidas: 4,
                    nomeSugerido: '4/4',
                    compassoS: 2.6,
                    confiavel: true,
                    avisoDeNivel: null,
                  ),
                  tonalidade: const TonalidadeResumo(
                    nome: '—',
                    segundaNome: null,
                    correlacao: 0,
                    margem: 0,
                    fragil: true,
                  ),
                  consenso: true,
                  tercaCobertura: 0.7,
                  abstencoes: const <AbstencaoResumo>[],
                  acordes: const <TrechoAcorde>[],
                  secoes: const <SecaoAnalise>[],
                  dynamics: const DynamicsResumo(
                    lufs: -12,
                    lraLu: 4,
                    picoDbfs: -1,
                  ),
                  baixo: const <BaixoTrecho>[],
                  linhaBaixo: const <NotaLinhaBaixo>[],
                  textura: const <TexturaTrechoResumo>[],
                  motor: 'mir_engine 0.1.0-alpha.1',
                  hashEntrada: 'b' * 64,
                  metadados: const <String, String>{},
                ),
              ),
            ]),
        salvarGravacao: (caminho, {titulo = '', tom, rotulo}) async {
          tomSalvo = tom;
          return SongSummary(
            id: 'avulso-1234abcd',
            title: titulo,
            titulo: titulo,
            key: tom,
            artist: null,
            sections: 0,
            chords: const <String>[],
            core: 'falso',
            temGravacao: true,
          );
        },
      ),
    );

    await tester.tap(find.text('Escolher arquivo de áudio'));
    await tester.pumpAndSettle();

    expect(tomSalvo, isNull, reason: 'o motor absteve: a tela não inventa tom');
  });

  testWidgets('falha ao gravar na biblioteca aparece na tela', (tester) async {
    await tester.pumpWidget(
      _app(
        escolher: () async => '/tmp/erro.wav',
        analisar: (_) => Stream<ProgressoAnalise>.fromIterable(
          <ProgressoAnalise>[_concluido(resumo: _resumo())],
        ),
        salvarGravacao: (caminho, {titulo = '', tom, rotulo}) async =>
            throw Exception('biblioteca somente leitura'),
      ),
    );

    await tester.tap(find.text('Escolher arquivo de áudio'));
    await tester.pumpAndSettle();

    expect(
      find.textContaining('Não foi possível salvar a gravação na biblioteca'),
      findsOneWidget,
    );
    expect(find.textContaining('somente leitura'), findsOneWidget);
  });

  testWidgets('o import salva a cifra de acordes junto com a gravação', (
    tester,
  ) async {
    // O dono: "cadê a cifra? não renderiza, não mostra, não tenho acesso".
    // A obra do import tem de nascer com notação, não só com a gravação.
    String? idDaCifra;
    ResumoAnalise? resumoDaCifra;
    await tester.pumpWidget(
      _app(
        escolher: () async => '/tmp/lugar.wav',
        analisar: (_) => Stream<ProgressoAnalise>.fromIterable(
          <ProgressoAnalise>[_concluido(resumo: _resumo())],
        ),
        salvarGravacao: (caminho, {titulo = '', tom, rotulo}) async =>
            SongSummary(
              id: 'lugar-1234abcd',
              title: titulo,
              titulo: titulo,
              key: tom,
              artist: null,
              sections: 0,
              chords: const <String>[],
              core: 'falso',
              temGravacao: true,
            ),
        salvarCifra: (id, resumo) async {
          idDaCifra = id;
          resumoDaCifra = resumo;
          return SongSummary(
            id: id,
            title: 'lugar',
            titulo: 'lugar',
            key: resumo.tonalidade.nome,
            artist: null,
            sections: 2,
            chords: const <String>['G', 'D'],
            core: 'falso',
            temGravacao: true,
          );
        },
      ),
    );

    await tester.tap(find.text('Escolher arquivo de áudio'));
    await tester.pumpAndSettle();

    expect(
      idDaCifra,
      'lugar-1234abcd',
      reason: 'a cifra vai para a obra salva',
    );
    expect(resumoDaCifra?.bpm, 128.5, reason: 'usa a análise que já rodou');
    expect(find.text('Na biblioteca: lugar'), findsOneWidget);
  });

  testWidgets('o import grava os dados da obra: artista, álbum e ano (tags)', (
    tester,
  ) async {
    String? artistaSalvo;
    String? albumSalvo;
    int? anoSalvo;
    String? tituloSalvo;
    final resumo = ResumoAnalise(
      duracaoS: 210,
      taxa: 44100,
      afinacaoCents: 0,
      bpm: 128.5,
      compasso: const CompassoResumo(
        alternativas: <String>[],
        margem: 0,
        confianca: 0,
        margemDobra: 0,
        inicioS: 0,
        batidas: 4,
        nomeSugerido: '4/4',
        compassoS: 1.9,
        confiavel: true,
        avisoDeNivel: null,
      ),
      tonalidade: const TonalidadeResumo(
        nome: 'G',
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
      metadados: const <String, String>{
        'title': 'FAZ CHOVER',
        'artist': 'Fernandinho',
        'album': 'Uma Nova História',
        'date': '2015-04-01',
      },
    );
    await tester.pumpWidget(
      _app(
        escolher: () async => '/tmp/faz-chover.mp3',
        analisar: (_) => Stream<ProgressoAnalise>.fromIterable(
          <ProgressoAnalise>[_concluido(resumo: resumo)],
        ),
        salvarGravacao: (caminho, {titulo = '', tom, rotulo}) async {
          tituloSalvo = titulo;
          return SongSummary(
            id: 'faz-chover-1234abcd',
            title: titulo,
            titulo: titulo,
            key: tom,
            artist: null,
            sections: 0,
            chords: const <String>[],
            core: 'falso',
            temGravacao: true,
          );
        },
        editarDados:
            (
              id, {
              required titulo,
              artista,
              album,
              ano,
              faixa,
              tomPreferido,
            }) async {
              artistaSalvo = artista;
              albumSalvo = album;
              anoSalvo = ano;
              return SongSummary(
                id: id,
                title: 'Fernandinho, Faz Chover (Uma Nova História, 2015)',
                titulo: 'FAZ CHOVER',
                key: 'G',
                artist: artista,
                sections: 0,
                chords: const <String>[],
                core: 'falso',
                temGravacao: true,
              );
            },
      ),
    );

    await tester.tap(find.text('Escolher arquivo de áudio'));
    await tester.pumpAndSettle();

    expect(tituloSalvo, 'FAZ CHOVER', reason: 'a gravação guarda o título cru');
    expect(artistaSalvo, 'Fernandinho');
    expect(albumSalvo, 'Uma Nova História');
    expect(anoSalvo, 2015);
    expect(
      find.text(
        'Na biblioteca: Fernandinho, Faz Chover (Uma Nova História, 2015)',
      ),
      findsOneWidget,
    );
  });

  testWidgets('falha ao gerar a cifra não desfaz a gravação salva', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        escolher: () async => '/tmp/lugar.wav',
        analisar: (_) => Stream<ProgressoAnalise>.fromIterable(
          <ProgressoAnalise>[_concluido(resumo: _resumo())],
        ),
        salvarGravacao: (caminho, {titulo = '', tom, rotulo}) async =>
            SongSummary(
              id: 'lugar-1234abcd',
              title: titulo,
              titulo: titulo,
              key: tom,
              artist: null,
              sections: 0,
              chords: const <String>[],
              core: 'falso',
              temGravacao: true,
            ),
        salvarCifra: (_, __) async => throw Exception('cifra falhou'),
      ),
    );

    await tester.tap(find.text('Escolher arquivo de áudio'));
    await tester.pumpAndSettle();

    expect(
      find.text('Na biblioteca: lugar'),
      findsOneWidget,
      reason: 'sem editar os dados, o título fica o cru da gravação',
    );
    expect(
      find.textContaining('cifra falhou'),
      findsNothing,
      reason: 'a cifra pode ser gerada depois; a gravação já está salva',
    );
  });

  testWidgets('falha ao salvar a análise aparece na tela', (tester) async {
    await tester.pumpWidget(
      _app(
        escolher: () async => '/tmp/x.wav',
        analisar: (_) => Stream<ProgressoAnalise>.fromIterable(
          <ProgressoAnalise>[_concluido(resumo: _resumo())],
        ),
        salvar: (_, _) async => throw Exception('disco cheio'),
      ),
    );

    await tester.tap(find.text('Escolher arquivo de áudio'));
    await tester.pumpAndSettle();

    expect(
      find.textContaining('Não foi possível salvar a análise'),
      findsOneWidget,
    );
    expect(find.textContaining('disco cheio'), findsOneWidget);
  });

  // ── Stems (F2.1/F2.2a) ──────────────────────────────────────────────────

  testWidgets('sem o peso: avisa o tamanho, desliga Separar e baixa', (
    tester,
  ) async {
    // ADR-0027: sem o peso, a separação não roda — a tela diz QUANTO vai baixar
    // e só baixa sob comando. Estado falso até o primeiro clique.
    // A tela ganhou os cartões de leitura (2026-12-10) e a seção do separador
    // saiu da dobra em 800×600 — o `ListView` não a constrói fora da viewport.
    tester.view.physicalSize = const Size(1200, 4000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    var instalado = false;
    ButtonStyleButton botaoSeparar() => tester.widget<ButtonStyleButton>(
      find.ancestor(
        of: find.text('Separar stems'),
        matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
      ),
    );
    PesosInfo info({required bool pronto}) => PesosInfo(
      url: 'https://exemplo/peso.onnx',
      sha256: 'h' * 64,
      bytes: BigInt.from(136428532),
      instalado: pronto,
      caminho: '/tmp/modelos/htdemucs_6s.onnx',
    );

    await tester.pumpWidget(
      _app(
        escolher: () async => '/tmp/x.wav',
        analisar: (_) => Stream<ProgressoAnalise>.fromIterable(
          <ProgressoAnalise>[_concluido(resumo: _resumo())],
        ),
        informacoesPesos: () async => info(pronto: instalado),
        baixarPesos: (aoProgredir) async {
          aoProgredir(
            const ProgressoDoDownload(
              recebidos: 68000000,
              total: 136428532,
              retomado: true,
            ),
          );
          instalado = true;
          return info(pronto: true);
        },
        separar: (_) async => stemsFalsos(),
      ),
    );

    await tester.tap(find.text('Escolher arquivo de áudio'));
    await tester.pumpAndSettle();

    expect(find.text('Separador de stems'), findsOneWidget);
    expect(find.textContaining('download de 136 MB'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Baixar separador (136 MB)'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Baixar separador (136 MB)'));
    await tester.pumpAndSettle();

    expect(instalado, isTrue);
    await tester.scrollUntilVisible(
      find.text('Separador instalado'),
      -200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.text('Separador instalado'), findsOneWidget);

    // A lista é longa: o botão de separar fica abaixo da dobra.
    await tester.scrollUntilVisible(
      find.text('Separar stems'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(botaoSeparar().onPressed, isNotNull);
  });

  testWidgets('sem memória: avisa, mas não bloqueia a separação', (
    tester,
  ) async {
    // ADR-0062: abaixo dos ~4 GB livres o app apenas avisa; o botão de separar
    // continua acionável e a tentativa chega ao motor. A leitura seguinte
    // (após liberar memória) some com o aviso.
    var leituras = 0;
    var separacoes = 0;
    await tester.pumpWidget(
      _app(
        escolher: () async => '/tmp/x.wav',
        analisar: (_) => Stream<ProgressoAnalise>.fromIterable(
          <ProgressoAnalise>[_concluido(resumo: _resumo())],
        ),
        separar: (_) async {
          separacoes++;
          return stemsFalsos();
        },
        informacoesPesos: () async => PesosInfo(
          url: 'https://exemplo/peso.onnx',
          sha256: 'h' * 64,
          bytes: BigInt.from(136428532),
          instalado: true,
          caminho: '/tmp/modelos/htdemucs_6s.onnx',
        ),
        diagnosticoMemoria: () async {
          leituras++;
          return MemoriaParaSeparar(
            disponivelBytes: BigInt.from(2500000000),
            requisitoBytes: BigInt.from(4294967296),
            pode: leituras > 1,
            motivo: leituras > 1
                ? null
                : 'memória insuficiente agora: precisa de ~4 GB livres e há 2.3 GB',
          );
        },
      ),
    );

    await tester.tap(find.text('Escolher arquivo de áudio'));
    await tester.pumpAndSettle();

    const aviso =
        'Memória insuficiente agora para separar localmente — você ainda pode tentar.';
    await tester.scrollUntilVisible(
      find.text(aviso),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.text(aviso), findsOneWidget);
    expect(find.textContaining('memória insuficiente agora'), findsOneWidget);
    // O aviso está **depois** do botão; para lê-lo, volta-se a subir.
    await tester.scrollUntilVisible(
      find.text('Separar stems'),
      -200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    final botao = tester.widget<ButtonStyleButton>(
      find.ancestor(
        of: find.text('Separar stems'),
        matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
      ),
    );
    expect(botao.onPressed, isNotNull, reason: 'memória baixa só avisa');
    await tester.tap(find.text('Separar stems'));
    await tester.pumpAndSettle();
    expect(find.text('Tentar separar com pouca memória?'), findsOneWidget);
    expect(find.byKey(const Key('audio-import-separacao-confirmar-dialogo')), findsOneWidget);
    expect(separacoes, 0, reason: 'ainda não separou antes de confirmar');
    await tester.tap(find.text('Tentar mesmo assim'));
    await tester.pumpAndSettle();
    expect(separacoes, 1);
    expect(find.textContaining('Stems prontos'), findsOneWidget);

    // Liberou memória: a tela relê e o aviso some sem reimportar.
    await tester.scrollUntilVisible(
      find.text('Verificar de novo'),
      -200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Verificar de novo'));
    await tester.pumpAndSettle();
    expect(find.text(aviso), findsNothing);
  });

  testWidgets('sem memória, o download do peso continua liberado', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        escolher: () async => '/tmp/x.wav',
        analisar: (_) => Stream<ProgressoAnalise>.fromIterable(
          <ProgressoAnalise>[_concluido(resumo: _resumo())],
        ),
        informacoesPesos: () async => PesosInfo(
          url: 'https://exemplo/peso.onnx',
          sha256: 'h' * 64,
          bytes: BigInt.from(136428532),
          instalado: false,
          caminho: '/tmp/modelos/htdemucs_6s.onnx',
        ),
        diagnosticoMemoria: () async => MemoriaParaSeparar(
          disponivelBytes: BigInt.from(2500000000),
          requisitoBytes: BigInt.from(4294967296),
          pode: false,
          motivo:
              'memória insuficiente agora: precisa de ~4 GB livres e há 2.3 GB',
        ),
      ),
    );

    await tester.tap(find.text('Escolher arquivo de áudio'));
    await tester.pumpAndSettle();

    // O download do peso não é bloqueado por memória (136 MB em disco, não
    // RAM). O aviso é da separação local e vive perto do botão dela.
    await tester.scrollUntilVisible(
      find.textContaining('Baixar separador'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    final baixar = tester.widget<ButtonStyleButton>(
      find.ancestor(
        of: find.textContaining('Baixar separador'),
        matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
      ),
    );
    expect(
      baixar.onPressed,
      isNotNull,
      reason: 'baixar 136 MB não precisa de RAM',
    );

    await tester.scrollUntilVisible(
      find.text(
        'Memória insuficiente agora para separar localmente — você ainda pode tentar.',
      ),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(
      find.text(
        'Memória insuficiente agora para separar localmente — você ainda pode tentar.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('importa stems feitos no computador e libera o Estudo', (
    tester,
  ) async {
    // O caminho para quem a guarda recusa: o pacote vem do host, a ponte confere
    // os hashes e o Estudo abre como se tivesse separado no aparelho.
    List<String>? pedido;
    await tester.pumpWidget(
      _app(
        escolher: () async => '/tmp/x.wav',
        analisar: (_) => Stream<ProgressoAnalise>.fromIterable(
          <ProgressoAnalise>[_concluido(resumo: _resumo())],
        ),
        informacoesPesos: () async => PesosInfo(
          url: 'https://exemplo/peso.onnx',
          sha256: 'h' * 64,
          bytes: BigInt.from(136428532),
          instalado: false,
          caminho: '/tmp/modelos/htdemucs_6s.onnx',
        ),
        escolherStems: () async => <String>['/tmp/pacote/drums.wav'],
        importarStems: (audio, arquivos) async {
          pedido = arquivos;
          return stemsFalsos();
        },
      ),
    );

    await tester.tap(find.text('Escolher arquivo de áudio'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Importar stems feitos no computador…'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Importar stems feitos no computador…'));
    await tester.pumpAndSettle();

    expect(pedido, <String>['/tmp/pacote/drums.wav']);
    expect(find.text('Stems importados do computador'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Ir para o Estudo'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Ir para o Estudo'), findsOneWidget);
  });

  testWidgets('falha no download do peso aparece com o motivo', (tester) async {
    await tester.pumpWidget(
      _app(
        escolher: () async => '/tmp/x.wav',
        analisar: (_) => Stream<ProgressoAnalise>.fromIterable(
          <ProgressoAnalise>[_concluido(resumo: _resumo())],
        ),
        informacoesPesos: () async => PesosInfo(
          url: 'https://exemplo/peso.onnx',
          sha256: 'h' * 64,
          bytes: BigInt.from(136428532),
          instalado: false,
          caminho: '/tmp/modelos/htdemucs_6s.onnx',
        ),
        baixarPesos: (_) async =>
            throw const PesosDoSeparadorErro('a origem respondeu 404'),
      ),
    );

    await tester.tap(find.text('Escolher arquivo de áudio'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Baixar separador (136 MB)'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Baixar separador (136 MB)'));
    await tester.pumpAndSettle();

    // O motivo do núcleo é para suporte: **recolhido** (2026-12-10).
    await tester.scrollUntilVisible(
      find.byType(ExpansionTile).last,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byType(ExpansionTile).last);
    await tester.pumpAndSettle();
    expect(find.textContaining('a origem respondeu 404'), findsOneWidget);
  });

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
    await tester.scrollUntilVisible(
      find.text('Separar stems'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Separar stems'));
    await tester.pumpAndSettle();
    // A tela ganhou o bloco de importação do host: o resultado fica abaixo da dobra.
    await tester.scrollUntilVisible(
      find.textContaining('Stems prontos: htdemucs_6s'),
      200,
      scrollable: find.byType(Scrollable).first,
    );

    expect(find.textContaining('Stems prontos: htdemucs_6s'), findsOneWidget);
    expect(find.textContaining('do cache'), findsOneWidget);
    // Com os stems prontos, o caminho para o Estudo aparece (F3).
    expect(find.text('Ir para o Estudo'), findsOneWidget);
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
    await tester.scrollUntilVisible(
      find.text('Separar stems'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Separar stems'));
    await tester.pumpAndSettle();
    expect(find.text('Falha na separação de stems'), findsOneWidget);
    expect(find.textContaining('pesos ausentes'), findsWidgets);
    await tester.tap(find.text('Entendi'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.textContaining('Não foi possível separar os stems'),
      200,
      scrollable: find.byType(Scrollable).first,
    );

    expect(
      find.textContaining('Não foi possível separar os stems'),
      findsOneWidget,
    );
    expect(find.textContaining('pesos ausentes'), findsOneWidget);
  });

  testWidgets('separação mostra a porcentagem real dos chunks', (tester) async {
    final controlador = StreamController<ProgressoStems>();
    addTearDown(controlador.close);
    await tester.pumpWidget(
      _app(
        escolher: () async => '/tmp/x.wav',
        analisar: (_) => Stream<ProgressoAnalise>.fromIterable(
          <ProgressoAnalise>[_concluido(resumo: _resumo())],
        ),
        separarComProgresso: (_) => controlador.stream,
      ),
    );
    await tester.tap(find.text('Escolher arquivo de áudio'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Separar stems'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Separar stems'));
    await tester.pump();
    expect(find.text('Preparando a separação…'), findsOneWidget);
    final barraInicial = tester.widget<LinearProgressIndicator>(
      find.byKey(const Key('audio-import-separacao-progresso')),
    );
    expect(barraInicial.value, isNull);

    controlador.add(const ProgressoStems(
      fracao: 0,
      etapa: EtapaSeparacao.decodificando,
    ));
    await tester.pump();
    expect(find.text('Lendo o áudio…'), findsOneWidget);

    controlador.add(const ProgressoStems(
      fracao: 0,
      etapa: EtapaSeparacao.reamostrando,
    ));
    await tester.pump();
    expect(
      find.text('Reamostrando o áudio para 44,1 kHz…'),
      findsOneWidget,
    );

    controlador.add(const ProgressoStems(
      fracao: 0,
      etapa: EtapaSeparacao.carregandoModelo,
    ));
    await tester.pump();
    expect(find.text('Carregando o modelo…'), findsOneWidget);

    controlador.add(const ProgressoStems(
      fracao: 0.42,
      etapa: EtapaSeparacao.separando,
    ));
    await tester.pump();
    expect(find.text('Separando stems… 42%'), findsOneWidget);
    final barra = tester.widget<LinearProgressIndicator>(
      find.byKey(const Key('audio-import-separacao-progresso')),
    );
    expect(barra.value, closeTo(0.42, 0.001));

    controlador.add(const ProgressoStems(
      fracao: 0.84,
      etapa: EtapaSeparacao.separando,
    ));
    await tester.pump();
    expect(find.text('Separando stems… 84%'), findsOneWidget);

    controlador.add(ProgressoStems(
      fracao: 1,
      etapa: EtapaSeparacao.concluida,
      stems: stemsFalsos(),
    ));
    await tester.pumpAndSettle();
    expect(find.textContaining('Stems prontos'), findsOneWidget);
  });

  testWidgets('separação interrompida avisa ao abrir a tela', (tester) async {
    var pendente = true;
    var consultas = 0;
    await tester.pumpWidget(
      _app(
        escolher: () async => null,
        analisar: (_) => const Stream<ProgressoAnalise>.empty(),
        consumirSeparacaoInterrompida: () async {
          consultas += 1;
          final valor = pendente;
          pendente = false;
          return valor;
        },
      ),
    );
    await tester.pumpAndSettle();
    expect(consultas, 1);
    expect(
      find.byKey(const Key('separacao-interrompida-dialogo')),
      findsOneWidget,
    );
    expect(find.text('A separação anterior foi interrompida'), findsOneWidget);
    await tester.tap(find.text('Entendi'));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('separacao-interrompida-dialogo')),
      findsNothing,
    );
    expect(pendente, isFalse);
  });

  testWidgets('falha relatada pelo stream abre o alerta e o erro inline', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        escolher: () async => '/tmp/x.wav',
        analisar: (_) => Stream<ProgressoAnalise>.fromIterable(
          <ProgressoAnalise>[_concluido(resumo: _resumo())],
        ),
        separarComProgresso: (_) => Stream<ProgressoStems>.fromIterable(
          const <ProgressoStems>[
            ProgressoStems(fracao: 0.5, etapa: EtapaSeparacao.separando),
            ProgressoStems(
              fracao: 1,
              etapa: EtapaSeparacao.concluida,
              erro: 'sem memória para alocar o modelo',
            ),
          ],
        ),
      ),
    );
    await tester.tap(find.text('Escolher arquivo de áudio'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Separar stems'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Separar stems'));
    await tester.pumpAndSettle();
    expect(find.text('Falha na separação de stems'), findsOneWidget);
    expect(find.textContaining('sem memória para alocar o modelo'), findsWidgets);
    await tester.tap(find.text('Entendi'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.textContaining('Não foi possível separar os stems'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.textContaining('sem memória para alocar o modelo'), findsOneWidget);
  });

  testWidgets('ícone (i) explica o processo e o risco de RAM', (tester) async {
    await tester.pumpWidget(
      _app(
        escolher: () async => '/tmp/x.wav',
        analisar: (_) => Stream<ProgressoAnalise>.fromIterable(
          <ProgressoAnalise>[_concluido(resumo: _resumo())],
        ),
        separar: (_) async => stemsFalsos(),
      ),
    );
    await tester.tap(find.text('Escolher arquivo de áudio'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const Key('audio-import-separacao-info')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('audio-import-separacao-info')));
    await tester.pumpAndSettle();
    expect(find.text('Sobre a separação de stems'), findsOneWidget);
    expect(find.textContaining('porcentagem mostra o avanço real'), findsOneWidget);
    expect(find.textContaining('pressão'), findsOneWidget);
    await tester.tap(find.text('Entendi'));
    await tester.pumpAndSettle();
    expect(find.text('Sobre a separação de stems'), findsNothing);
  });

  testWidgets('memória baixa: cancelar a confirmação não separa', (tester) async {
    var separacoes = 0;
    await tester.pumpWidget(
      _app(
        escolher: () async => '/tmp/x.wav',
        analisar: (_) => Stream<ProgressoAnalise>.fromIterable(
          <ProgressoAnalise>[_concluido(resumo: _resumo())],
        ),
        separar: (_) async {
          separacoes++;
          return stemsFalsos();
        },
        diagnosticoMemoria: () async => MemoriaParaSeparar(
          disponivelBytes: BigInt.from(2500000000),
          requisitoBytes: BigInt.from(4294967296),
          pode: false,
          motivo: 'memória insuficiente agora: precisa de ~4 GB livres e há 2.3 GB',
        ),
      ),
    );
    await tester.tap(find.text('Escolher arquivo de áudio'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Separar stems'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Separar stems'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('audio-import-separacao-confirmar-dialogo')), findsOneWidget);
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(separacoes, 0);
    expect(find.byKey(const Key('audio-import-separacao-confirmar-dialogo')), findsNothing);
  });

  // ── Aderência da letra (F4.2) ───────────────────────────────────────────

  testWidgets('mede a aderência da letra do usuário à transcrição', (
    tester,
  ) async {
    // Viewport alta: a ListView é lazy e os campos da letra ficam abaixo da dobra.
    tester.view.physicalSize = const Size(1200, 4000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _app(
        escolher: () async => '/tmp/x.wav',
        analisar: (_) => Stream<ProgressoAnalise>.fromIterable(
          <ProgressoAnalise>[_concluido(resumo: _resumo())],
        ),
        medir: (letra, transcricao, fonte) async {
          expect(letra, contains('Santo'));
          expect(transcricao, contains('santo'));
          expect(fonte, 'voz');
          return const AderenciaResumo(
            palavrasLetra: 4,
            casadas: 4,
            cobertura: 1.0,
            foraDaLetra: 0,
            foraDaLetraEmBloco: 0,
            repeticoes: 0,
            linhasDerrubadas: 0,
            diagnostico: 'fecha',
            avisoLetraIncompleta: false,
            fonte: 'voz',
          );
        },
      ),
    );

    await tester.tap(find.text('Escolher arquivo de áudio'));
    await tester.pumpAndSettle();

    final campos = find.byType(TextField);
    await tester.enterText(campos.at(0), 'Santo, santo'); // letra
    await tester.enterText(campos.at(1), 'santo santo'); // transcrição
    await tester.scrollUntilVisible(
      find.text('Medir aderência'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Medir aderência'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Cobertura: 100%'), findsOneWidget);
    expect(find.textContaining('Linhas descartadas: 0'), findsOneWidget);
  });

  testWidgets(
    'o aviso da letra diz a causa: conteúdo fora da letra (E-001 F2)',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 4000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        _app(
          escolher: () async => '/tmp/x.wav',
          analisar: (_) => Stream<ProgressoAnalise>.fromIterable(
            <ProgressoAnalise>[_concluido(resumo: _resumo())],
          ),
          medir: (_, __, ___) async => const AderenciaResumo(
            palavrasLetra: 8,
            casadas: 8,
            cobertura: 1.0,
            foraDaLetra: 12,
            foraDaLetraEmBloco: 12,
            repeticoes: 0,
            linhasDerrubadas: 0,
            diagnostico: 'conteudo_fora',
            avisoLetraIncompleta: true,
            fonte: 'voz',
          ),
        ),
      );

      await tester.tap(find.text('Escolher arquivo de áudio'));
      await tester.pumpAndSettle();
      final campos = find.byType(TextField);
      await tester.enterText(campos.at(0), 'Santo, santo');
      await tester.enterText(campos.at(1), 'santo santo');
      await tester.scrollUntilVisible(
        find.text('Medir aderência'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Medir aderência'));
      await tester.pumpAndSettle();

      expect(
        find.textContaining('A gravação canta trechos que a letra não lista'),
        findsOneWidget,
      );
      expect(find.textContaining('Fora da letra: 12'), findsOneWidget);
    },
  );

  testWidgets('o aviso separa "outra versão" de "conteúdo fora" (E-001 F2)', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 4000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _app(
        escolher: () async => '/tmp/x.wav',
        analisar: (_) => Stream<ProgressoAnalise>.fromIterable(
          <ProgressoAnalise>[_concluido(resumo: _resumo())],
        ),
        medir: (_, __, ___) async => const AderenciaResumo(
          palavrasLetra: 16,
          casadas: 5,
          cobertura: 0.31,
          foraDaLetra: 0,
          foraDaLetraEmBloco: 0,
          repeticoes: 0,
          linhasDerrubadas: 3,
          diagnostico: 'cobertura_baixa',
          avisoLetraIncompleta: false,
          fonte: 'voz',
        ),
      ),
    );

    await tester.tap(find.text('Escolher arquivo de áudio'));
    await tester.pumpAndSettle();
    final campos = find.byType(TextField);
    await tester.enterText(campos.at(0), 'Santo, santo');
    await tester.enterText(campos.at(1), 'santo santo');
    await tester.scrollUntilVisible(
      find.text('Medir aderência'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Medir aderência'));
    await tester.pumpAndSettle();

    expect(
      find.textContaining('Parte da letra não foi encontrada nesta gravação'),
      findsOneWidget,
    );
    expect(find.textContaining('cobertura de 31%'), findsOneWidget);
  });

  testWidgets('letra que fecha não vira alarme (E-001 F2)', (tester) async {
    tester.view.physicalSize = const Size(1200, 4000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _app(
        escolher: () async => '/tmp/x.wav',
        analisar: (_) => Stream<ProgressoAnalise>.fromIterable(
          <ProgressoAnalise>[_concluido(resumo: _resumo())],
        ),
        medir: (_, __, ___) async => const AderenciaResumo(
          palavrasLetra: 4,
          casadas: 4,
          cobertura: 1.0,
          foraDaLetra: 0,
          foraDaLetraEmBloco: 0,
          repeticoes: 0,
          linhasDerrubadas: 0,
          diagnostico: 'fecha',
          avisoLetraIncompleta: false,
          fonte: 'voz',
        ),
      ),
    );

    await tester.tap(find.text('Escolher arquivo de áudio'));
    await tester.pumpAndSettle();
    final campos = find.byType(TextField);
    await tester.enterText(campos.at(0), 'Santo, santo');
    await tester.enterText(campos.at(1), 'santo santo');
    await tester.scrollUntilVisible(
      find.text('Medir aderência'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Medir aderência'));
    await tester.pumpAndSettle();

    expect(find.text('A letra corresponde a esta gravação.'), findsOneWidget);
    expect(find.textContaining('não fecha'), findsNothing);
  });

  // ── Cifra com grade (F4.1) ──────────────────────────────────────────────

  testWidgets('gera a cifra com as barras a partir da letra (F4.1)', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 4000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _app(
        escolher: () async => '/tmp/x.wav',
        analisar: (_) => Stream<ProgressoAnalise>.fromIterable(
          <ProgressoAnalise>[_concluido(resumo: _resumo())],
        ),
        cifraComGrade:
            (
              caminho,
              letra,
              titulo, {
              compasso,
              List<PalavraTempo> palavras = const <PalavraTempo>[],
            }) async {
              expect(letra, contains('Santo'));
              return '{title: Teste}\n[C]Santo, [G]santo';
            },
        lerCifra: (_) async => const SongDetail(
          title: 'Teste',
          key: 'C',
          artist: null,
          sections: <SongSection>[
            SongSection(
              name: 'Verso',
              lines: <SongLine>[
                SongLine(
                  text: 'Santo, santo',
                  chords: <ChordMark>[
                    ChordMark(position: 0, chord: 'C'),
                    ChordMark(position: 7, chord: 'G'),
                  ],
                ),
              ],
            ),
          ],
          core: 'falso',
        ),
      ),
    );

    await tester.tap(find.text('Escolher arquivo de áudio'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), 'Santo santo');
    await tester.tap(find.text('Salvar cifra'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('ver-cifra-com-grade')), findsOneWidget);
    expect(find.byKey(const Key('extrair-novamente-cifra')), findsOneWidget);
    await tester.tap(find.byKey(const Key('ver-cifra-com-grade')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('cifra-com-grade-dialog')), findsOneWidget);

    // A cifra é **desenhada** (acorde sobre a sílaba), não o ChordPro cru.
    expect(find.text('Verso'), findsOneWidget);
    expect(find.text('Santo, santo'), findsOneWidget);
    expect(acordesSobre(tester, 'Santo, santo'), <String>['C', 'G']);
    expect(find.textContaining('{title:'), findsNothing);
  });

  testWidgets('Salvar cifra deixa Ver ou Extrair novamente e salvar', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 4000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    var extracoes = 0;
    var salvamentos = 0;
    await tester.pumpWidget(
      _app(
        escolher: () async => '/tmp/x.wav',
        analisar: (_) => Stream<ProgressoAnalise>.fromIterable(
          <ProgressoAnalise>[_concluido(resumo: _resumo())],
        ),
        cifraComGrade:
            (
              caminho,
              letra,
              titulo, {
              compasso,
              List<PalavraTempo> palavras = const <PalavraTempo>[],
            }) async {
              extracoes++;
              return '{title: Teste}\n[C]Santo';
            },
        lerCifra: (_) async => const SongDetail(
          title: 'Teste',
          key: 'C',
          sections: <SongSection>[],
          core: 'falso',
        ),
        salvarCifraTexto: (id, texto) async {
          salvamentos++;
          return resultadoDaPrimeira(id);
        },
      ),
    );
    await tester.tap(find.text('Escolher arquivo de áudio'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), 'Santo');
    await tester.tap(find.text('Salvar cifra'));
    await tester.pumpAndSettle();
    expect(extracoes, 1);
    expect(salvamentos, 1);
    expect(find.text('Salvar cifra'), findsNothing);
    expect(find.text('Ver cifra com grade'), findsOneWidget);
    expect(find.text('Extrair novamente e salvar'), findsOneWidget);

    await tester.tap(find.text('Extrair novamente e salvar'));
    await tester.pumpAndSettle();
    expect(extracoes, 2);
    expect(salvamentos, 2);
    await tester.tap(find.text('Ver cifra com grade'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('cifra-com-grade-dialog')), findsOneWidget);
    expect(find.text('Cifra com grade'), findsOneWidget);
    await tester.tap(find.byKey(const Key('fechar-cifra-com-grade')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('cifra-com-grade-dialog')), findsNothing);
  });

  // ── O compasso que o motor não decide: as alternativas e a escolha ────────

  group('as alternativas do compasso', () {
    // A página tem outros `ChoiceChip` (modelos, perfis): só os do compasso.
    Finder chipsDoCompasso() => find.byWidgetPredicate(
      (w) =>
          w is ChoiceChip &&
          (w.key.toString().contains('compasso-alternativa-')),
    );

    Future<List<String?>> abrir(
      WidgetTester tester, {
      required ResumoAnalise resumo,
    }) async {
      tester.view.physicalSize = const Size(1200, 4000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final pedidos = <String?>[];
      await tester.pumpWidget(
        _app(
          escolher: () async => '/tmp/x.wav',
          analisar: (_) => Stream<ProgressoAnalise>.fromIterable(
            <ProgressoAnalise>[_concluido(resumo: resumo)],
          ),
          cifraComGrade:
              (
                caminho,
                letra,
                titulo, {
                compasso,
                List<PalavraTempo> palavras = const <PalavraTempo>[],
              }) async {
                pedidos.add(compasso);
                return '{title: Teste}\n[C]Santo, [G]santo';
              },
          lerCifra: (_) async => const SongDetail(
            title: 'Teste',
            key: 'C',
            artist: null,
            sections: <SongSection>[],
            core: 'falso',
          ),
        ),
      );
      await tester.tap(find.text('Escolher arquivo de áudio'));
      await tester.pumpAndSettle();
      return pedidos;
    }

    ResumoAnalise empate() => _resumo(
      batidas: 0,
      confiavel: false,
      alternativas: const <String>['3/4', '6/8'],
    );

    testWidgets('o empate entre 3/4 e 6/8 aparece, em vez de "o motor não '
        'decidiu"', (tester) async {
      await abrir(tester, resumo: empate());

      expect(find.text('3/4 · 6/8?'), findsOneWidget);
      expect(find.text('o motor não decidiu'), findsNothing);
      expect(find.byKey(const Key('compasso-alternativa-3/4')), findsOneWidget);
      expect(find.byKey(const Key('compasso-alternativa-6/8')), findsOneWidget);
    });

    testWidgets('sem alternativa, "sem leitura" continua e não há o que '
        'escolher', (tester) async {
      await abrir(
        tester,
        resumo: _resumo(batidas: 0, confiavel: false),
      );

      expect(find.text('o motor não decidiu'), findsOneWidget);
      expect(chipsDoCompasso(), findsNothing);
    });

    testWidgets('uma alternativa só não é escolha: nada de chips', (
      tester,
    ) async {
      await abrir(
        tester,
        resumo: _resumo(
          batidas: 0,
          confiavel: false,
          alternativas: const <String>['4/4'],
        ),
      );

      expect(chipsDoCompasso(), findsNothing);
      expect(find.text('o motor não decidiu'), findsOneWidget);
    });

    testWidgets('a escolha vai para a geração da cifra (e é a do músico, não '
        'a do motor)', (tester) async {
      final pedidos = await abrir(tester, resumo: empate());

      await tester.tap(find.byKey(const Key('compasso-alternativa-6/8')));
      await tester.pumpAndSettle();
      expect(
        find.text('Compasso 6/8: a cifra será gerada com ele.'),
        findsOneWidget,
      );
      expect(
        tester
            .widget<ChoiceChip>(find.byKey(const Key('compasso-alternativa-6/8')))
            .selected,
        isTrue,
      );
      expect(
        tester
            .widget<ChoiceChip>(find.byKey(const Key('compasso-alternativa-3/4')))
            .selected,
        isFalse,
      );

      await tester.enterText(find.byType(TextField).at(0), 'Santo santo');
      await tester.tap(find.text('Salvar cifra'));
      await tester.pumpAndSettle();

      expect(pedidos, <String?>['6/8']);
    });

    group('o registro do par motor × escolha', () {
      Future<
        ({
          List<({ResumoAnalise resumo, String escolha, bool viu})> registros,
          List<String?> pedidos,
        })
      >
      abrirComRegistro(
        WidgetTester tester, {
        required ResumoAnalise resumo,
        Future<void> Function(ResumoAnalise, String, {required bool viuOMotor})?
        falhar,
        OuvirPrevia? ouvirPrevia,
        Future<void> Function()? pararPrevia,
      }) async {
        tester.view.physicalSize = const Size(1200, 4000);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);
        final registros = <({ResumoAnalise resumo, String escolha, bool viu})>[];
        final pedidos = <String?>[];
        await tester.pumpWidget(
          _app(
            escolher: () async => '/tmp/x.wav',
            analisar: (_) => Stream<ProgressoAnalise>.fromIterable(
              <ProgressoAnalise>[_concluido(resumo: resumo)],
            ),
            ouvirPrevia: ouvirPrevia,
            pararPrevia: pararPrevia,
            registrarCompasso:
                falhar ??
                (r, escolha, {required bool viuOMotor}) async {
                  registros.add((resumo: r, escolha: escolha, viu: viuOMotor));
                },
            cifraComGrade:
                (
                  caminho,
                  letra,
                  titulo, {
                  compasso,
                  List<PalavraTempo> palavras = const <PalavraTempo>[],
                }) async {
                  pedidos.add(compasso);
                  return '{title: Teste}\n[C]Santo, [G]santo';
                },
            lerCifra: (_) async => const SongDetail(
              title: 'Teste',
              key: 'C',
              artist: null,
              sections: <SongSection>[],
              core: 'falso',
            ),
          ),
        );
        await tester.tap(find.text('Escolher arquivo de áudio'));
        await tester.pumpAndSettle();
        return (registros: registros, pedidos: pedidos);
      }

      Future<void> gerar(WidgetTester tester) async {
        await tester.enterText(find.byType(TextField).at(0), 'Santo santo');
        await tester.tap(find.text('Salvar cifra'));
        await tester.pumpAndSettle();
      }

      testWidgets('escolher num chip registra o que o motor MOSTROU, e que o '
          'músico viu o motor', (tester) async {
        final r = await abrirComRegistro(tester, resumo: empate());
        await tester.tap(find.byKey(const Key('compasso-alternativa-6/8')));
        await tester.pumpAndSettle();
        await gerar(tester);

        expect(r.registros, hasLength(1));
        expect(r.registros.single.escolha, '6/8');
        expect(r.registros.single.viu, isTrue);
        // O resumo é o da análise (o que a tela mostrou), não o forçado: o
        // motor não decidiu e a escolha dele não o reescreve.
        expect(r.registros.single.resumo.compasso.batidas, 0);
        expect(r.registros.single.resumo.compasso.nomeSugerido, isNull);
        expect(r.registros.single.resumo.compasso.alternativas, <String>[
          '3/4',
          '6/8',
        ]);
      });

      testWidgets('escolher no seletor da etapa do arquivo registra que o '
          'músico NÃO tinha visto o motor', (tester) async {
        final r = await abrirComRegistro(tester, resumo: empate());
        await tester.tap(find.text('automático'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('4/4').last);
        await tester.pumpAndSettle();
        await gerar(tester);

        expect(r.registros.single.escolha, '4/4');
        expect(r.registros.single.viu, isFalse);
      });

      testWidgets('trocar do chip para o seletor deixa de contar como '
          '"viu o motor"', (tester) async {
        final r = await abrirComRegistro(tester, resumo: empate());
        await tester.tap(find.byKey(const Key('compasso-alternativa-6/8')));
        await tester.pumpAndSettle();
        await tester.tap(find.byType(DropdownButton<String?>));
        await tester.pumpAndSettle();
        await tester.tap(find.text('3/4').last);
        await tester.pumpAndSettle();
        await gerar(tester);

        expect(r.registros.single.escolha, '3/4');
        expect(r.registros.single.viu, isFalse);
      });

      testWidgets('o seletor oferece os seis compassos e cada um chega à grade', (
        tester,
      ) async {
        final r = await abrirComRegistro(tester, resumo: empate());
        await tester.tap(find.text('automático'));
        await tester.pumpAndSettle();
        for (final nome in compassosDoSeletor) {
          expect(find.text(nome), findsWidgets, reason: nome);
        }
        expect(compassosDoSeletor, <String>[
          '2/4',
          '3/4',
          '4/4',
          '5/4',
          '6/8',
          '12/8',
        ]);
        await tester.tap(find.text('12/8').last);
        await tester.pumpAndSettle();
        await gerar(tester);

        expect(r.pedidos, <String?>['12/8']);
        expect(r.registros.single.escolha, '12/8');
      });

      testWidgets('ouvir a prévia de uma alternativa toca com o andamento e o '
          'tempo 1 da análise, sem escolher nem registrar', (tester) async {
        final tocadas = <(String, String, double, double)>[];
        var paradas = 0;
        final r = await abrirComRegistro(
          tester,
          resumo: empate(),
          ouvirPrevia:
              ({
                required caminho,
                required compasso,
                required bpm,
                required inicioS,
              }) async => tocadas.add((caminho, compasso, bpm, inicioS)),
          pararPrevia: () async => paradas++,
        );

        await tester.tap(find.byKey(const Key('compasso-ouvir-6/8')));
        await tester.pumpAndSettle();

        expect(tocadas, hasLength(1));
        expect(tocadas.single.$1, '/tmp/x.wav');
        expect(tocadas.single.$2, '6/8');
        expect(tocadas.single.$3, empate().bpm);
        expect(tocadas.single.$4, empate().compasso.inicioS);
        expect(find.byIcon(Icons.stop), findsOneWidget);
        // Ouvir não é escolher: nada selecionado, nada registrado, nada gerado.
        expect(
          tester
              .widget<ChoiceChip>(
                find.byKey(const Key('compasso-alternativa-6/8')),
              )
              .selected,
          isFalse,
        );
        expect(r.registros, isEmpty);
        expect(r.pedidos, isEmpty);

        // Tocar de novo no mesmo botão para a prévia.
        await tester.tap(find.byKey(const Key('compasso-ouvir-6/8')));
        await tester.pumpAndSettle();
        expect(paradas, 1);
        expect(find.byIcon(Icons.stop), findsNothing);
        expect(tocadas, hasLength(1));
      });

      testWidgets('se a prévia não sai, a tela diz e o botão volta', (
        tester,
      ) async {
        await abrirComRegistro(
          tester,
          resumo: empate(),
          ouvirPrevia:
              ({
                required caminho,
                required compasso,
                required bpm,
                required inicioS,
              }) async => throw StateError('sem áudio'),
        );

        await tester.tap(find.byKey(const Key('compasso-ouvir-3/4')));
        await tester.pumpAndSettle();

        expect(find.text('Não deu para gerar a prévia'), findsOneWidget);
        expect(find.byIcon(Icons.stop), findsNothing);
        expect(tester.takeException(), isNull);
      });

      testWidgets('sem escolha (automático) não há o que registrar', (
        tester,
      ) async {
        final r = await abrirComRegistro(tester, resumo: empate());
        await gerar(tester);

        expect(r.pedidos, <String?>[null]);
        expect(r.registros, isEmpty);
      });

      testWidgets('se registrar falha, a cifra sai do mesmo jeito', (
        tester,
      ) async {
        final r = await abrirComRegistro(
          tester,
          resumo: empate(),
          falhar: (_, _, {required bool viuOMotor}) async =>
              throw StateError('disco cheio'),
        );
        await tester.tap(find.byKey(const Key('compasso-alternativa-6/8')));
        await tester.pumpAndSettle();
        await gerar(tester);

        expect(r.pedidos, <String?>['6/8']);
        expect(tester.takeException(), isNull);
      });
    });

    testWidgets('um compasso do seletor que não é alternativa do motor não '
        'ganha a frase da escolha', (tester) async {
      final pedidos = await abrir(tester, resumo: empate());

      await tester.tap(find.text('automático'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('4/4').last);
      await tester.pumpAndSettle();

      expect(find.textContaining('a cifra será gerada com ele'), findsNothing);
      await tester.enterText(find.byType(TextField).at(0), 'Santo santo');
      await tester.tap(find.text('Salvar cifra'));
      await tester.pumpAndSettle();
      expect(pedidos, <String?>['4/4'], reason: 'a escolha do seletor vale');
    });

    testWidgets('sem escolher, a cifra segue com o compasso automático', (
      tester,
    ) async {
      final pedidos = await abrir(tester, resumo: empate());

      await tester.enterText(find.byType(TextField).at(0), 'Santo santo');
      await tester.tap(find.text('Salvar cifra'));
      await tester.pumpAndSettle();

      expect(pedidos, <String?>[null]);
    });

    testWidgets('tocar na escolhida de novo a tira: volta ao automático', (
      tester,
    ) async {
      final pedidos = await abrir(tester, resumo: empate());

      await tester.tap(find.byKey(const Key('compasso-alternativa-3/4')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('compasso-alternativa-3/4')));
      await tester.pumpAndSettle();
      expect(find.textContaining('a cifra será gerada com ele'), findsNothing);

      await tester.enterText(find.byType(TextField).at(0), 'Santo santo');
      await tester.tap(find.text('Salvar cifra'));
      await tester.pumpAndSettle();

      expect(pedidos, <String?>[null]);
    });

    testWidgets('escolher com a cifra já gerada a refaz com o compasso novo', (
      tester,
    ) async {
      final pedidos = await abrir(tester, resumo: empate());
      await tester.enterText(find.byType(TextField).at(0), 'Santo santo');
      await tester.tap(find.text('Salvar cifra'));
      await tester.pumpAndSettle();
      expect(pedidos, <String?>[null]);

      await tester.tap(find.byKey(const Key('compasso-alternativa-6/8')));
      await tester.pumpAndSettle();

      expect(pedidos, <String?>[null, '6/8']);

      await tester.tap(find.byKey(const Key('compasso-alternativa-3/4')));
      await tester.pumpAndSettle();
      expect(pedidos, <String?>[null, '6/8', '3/4']);
    });
  });

  // ── A cifra gerada e o histórico da obra (ADR-0040, fatia 3) ─────────────

  group('a cifra gerada da letra, e o que ela fez com a cifra da obra', () {
    Future<void> gerar(
      WidgetTester tester, {
      required Future<ResultadoDaCifra> Function(String, String) salvarTexto,
      UsarRevisaoDaCifra? usarRevisao,
      BandaDaTela? banda,
    }) async {
      tester.view.physicalSize = const Size(1200, 4000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        _app(
          escolher: () async => '/tmp/x.wav',
          analisar: (_) => Stream<ProgressoAnalise>.fromIterable(
            <ProgressoAnalise>[_concluido(resumo: _resumo())],
          ),
          cifraComGrade:
              (
                caminho,
                letra,
                titulo, {
                compasso,
                List<PalavraTempo> palavras = const <PalavraTempo>[],
              }) async => '{title: Teste}\n[C]Santo, [G]santo',
          lerCifra: (_) async => const SongDetail(
            title: 'Teste',
            key: 'C',
            artist: null,
            sections: <SongSection>[],
            core: 'falso',
          ),
          salvarCifraTexto: salvarTexto,
          usarRevisao: usarRevisao,
          banda: banda,
        ),
      );
      await tester.tap(find.text('Escolher arquivo de áudio'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).at(0), 'Santo santo');
      await tester.tap(find.text('Salvar cifra'));
      await tester.pumpAndSettle();
    }

    testWidgets('a gerada passa a ser a em uso: a obra a tem, e a tela diz', (
      tester,
    ) async {
      String? idSalvo;
      await gerar(
        tester,
        salvarTexto: (id, texto) async {
          idSalvo = id;
          return resultadoDaPrimeira(id);
        },
      );
      expect(idSalvo, 'gravacao', reason: 'grava na obra da gravação salva');
      expect(find.text('Cifra salva na obra'), findsOneWidget);
      expect(find.text('Usar a gerada'), findsNothing);
    });

    testWidgets(
      'a gerada que ficou ao lado não diz que a obra a tem, e o toque a usa',
      (tester) async {
        final usos = <String>[];
        await gerar(
          tester,
          salvarTexto: (id, texto) async => resultadoAoLado(id, rev: 'rev-g'),
          usarRevisao:
              ({
                required String baseDir,
                required String id,
                required String rev,
              }) async {
                usos.add('$id:$rev');
                return const HistoricoDaCifra(
                  revisoes: <RevisaoDaCifra>[],
                  limite: 20,
                );
              },
        );

        expect(
          find.text(
            'Cifra gerada guardada ao lado da sua, que continua em uso.',
          ),
          findsOneWidget,
        );
        expect(
          find.text('Cifra salva na obra'),
          findsNothing,
          reason: 'a cifra da obra não é esta: dizer "salva" seria mentira',
        );
        expect(usos, isEmpty, reason: 'gerar não troca o trabalho do músico');

        await tester.tap(find.byKey(const Key('usar-a-gerada')));
        await tester.pumpAndSettle();

        expect(usos, <String>['gravacao:rev-g']);
        expect(find.byKey(const Key('usar-a-gerada')), findsNothing);
        expect(find.text('Cifra salva na obra'), findsOneWidget);
        expect(
          find.text(
            'A cifra gerada passou a ser a em uso. A sua ficou no histórico.',
          ),
          findsOneWidget,
        );
      },
    );

    BandaFalsa numaBanda(CifrasFalsas cifras) => BandaFalsa()
      ..papel = PapelNaBanda.membro
      ..nomeDaBanda = 'Louvor'
      ..minhaChave = 'aa11'
      ..cifras = cifras;

    const botaoDaOferta = Key('oferta-enviar-a-banda');

    testWidgets('numa banda, a gerada que passou a ser a em uso se oferece; '
        'nada é enviado sozinho', (tester) async {
      final cifras = CifrasFalsas();
      await gerar(
        tester,
        salvarTexto: (id, texto) async => resultadoDaPrimeira(id),
        banda: numaBanda(cifras),
      );
      expect(find.byKey(botaoDaOferta), findsOneWidget);
      expect(cifras.chamadas, isEmpty);
      await tester.tap(find.byKey(botaoDaOferta));
      await tester.pumpAndSettle();
      expect(cifras.chamadas, <String>['obra:gravacao']);
    });

    testWidgets('fora de uma banda, a tela não ganha barra nem botão', (
      tester,
    ) async {
      await gerar(
        tester,
        salvarTexto: (id, texto) async => resultadoDaPrimeira(id),
      );
      expect(find.byKey(botaoDaOferta), findsNothing);
      expect(find.byType(SnackBar), findsNothing);
    });
    testWidgets(
      'Corrigir cifra abre o editor com a gerada, salva como digitada '
      'e atualiza a prévia',
      (tester) async {
        tester.view.physicalSize = const Size(1200, 4000);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);
        final salvamentos = <String>[];
        final lidos = <String>[];
        var aberturas = 0;
        String? textoInicialRecebido;
        const gerada = '{title: Teste}\n[C]Santo, [G]santo';
        const corrigida = '{title: Teste}\n[C]Santo, [G]santo [D]aleluia';
        SongDetail detalheDe(String texto) => SongDetail(
          title: 'Teste',
          key: 'C',
          artist: null,
          sections: <SongSection>[
            SongSection(
              name: 'Verso',
              lines: <SongLine>[
                SongLine(
                  text: texto.contains('aleluia')
                      ? 'Santo, santo aleluia'
                      : 'Santo, santo',
                  chords: const <ChordMark>[
                    ChordMark(position: 0, chord: 'C'),
                    ChordMark(position: 7, chord: 'G'),
                  ],
                ),
              ],
            ),
          ],
          core: 'falso',
        );
        await tester.pumpWidget(
          _app(
            escolher: () async => '/tmp/x.wav',
            analisar: (_) => Stream<ProgressoAnalise>.fromIterable(
              <ProgressoAnalise>[_concluido(resumo: _resumo())],
            ),
            cifraComGrade:
                (
                  caminho,
                  letra,
                  titulo, {
                  compasso,
                  List<PalavraTempo> palavras = const <PalavraTempo>[],
                }) async => gerada,
            lerCifra: (texto) async {
              lidos.add(texto);
              return detalheDe(texto);
            },
            salvarCifraTexto: (id, texto) async {
              salvamentos.add(texto);
              return salvamentos.length == 1
                  ? resultadoDaPrimeira(id)
                  : resultadoDaTroca(id, anterior: 'rev-gerada');
            },
            abrirEditor:
                (
                  context, {
                  required String id,
                  required String titulo,
                  String? textoInicial,
                  Future<ResultadoDaCifra> Function(String chordpro)? salvar,
                }) async {
                  aberturas++;
                  expect(id, 'gravacao');
                  textoInicialRecebido = textoInicial;
                  final resultado = await salvar!(corrigida);
                  return CifraEditada(resultado: resultado, texto: corrigida);
                },
          ),
        );
        await tester.tap(find.text('Escolher arquivo de áudio'));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField).at(0), 'Santo santo');
        await tester.tap(find.text('Salvar cifra'));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('ver-cifra-com-grade')));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('corrigir-cifra')), findsOneWidget);
        expect(find.text('Santo, santo'), findsOneWidget);

        await tester.tap(find.byKey(const Key('corrigir-cifra')));
        await tester.pumpAndSettle();

        expect(aberturas, 1);
        expect(textoInicialRecebido, gerada);
        expect(salvamentos, <String>[gerada, corrigida]);
        expect(find.textContaining('foi trocada'), findsOneWidget);
        expect(lidos, contains(corrigida));
        await tester.tap(find.byKey(const Key('ver-cifra-com-grade')));
        await tester.pumpAndSettle();
        expect(find.text('Santo, santo aleluia'), findsOneWidget);
        await tester.tap(find.byKey(const Key('fechar-cifra-com-grade')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('cifra-com-grade-dialog')), findsNothing);
      },
    );

    testWidgets('sem obra salva, a geração não oferece Corrigir cifra', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1200, 4000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        _app(
          escolher: () async => '/tmp/x.wav',
          analisar: (_) => Stream<ProgressoAnalise>.fromIterable(
            <ProgressoAnalise>[_concluido(resumo: _resumo())],
          ),
          salvarGravacao: (caminho, {titulo = '', tom, rotulo}) async =>
              throw StateError('sem obra'),
          cifraComGrade:
              (
                caminho,
                letra,
                titulo, {
                compasso,
                List<PalavraTempo> palavras = const <PalavraTempo>[],
              }) async => '{title: Teste}\n[C]Santo',
          lerCifra: (_) async => const SongDetail(
            title: 'Teste',
            key: 'C',
            sections: <SongSection>[],
            core: 'falso',
          ),
        ),
      );
      await tester.tap(find.text('Escolher arquivo de áudio'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).at(0), 'Santo');
      await tester.tap(find.text('Salvar cifra'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('corrigir-cifra')), findsNothing);
      await tester.tap(find.byKey(const Key('ver-cifra-com-grade')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('cifra-com-grade-dialog')), findsOneWidget);
      expect(find.byKey(const Key('corrigir-cifra')), findsNothing);
    });

    testWidgets('numa banda, a gerada ao lado não se oferece; ao passar a '
        'usá-la, sim', (tester) async {
      final cifras = CifrasFalsas();
      await gerar(
        tester,
        salvarTexto: (id, texto) async => resultadoAoLado(id, rev: 'rev-g'),
        usarRevisao:
            ({
              required String baseDir,
              required String id,
              required String rev,
            }) async => const HistoricoDaCifra(
              revisoes: <RevisaoDaCifra>[],
              limite: 20,
            ),
        banda: numaBanda(cifras),
      );
      expect(find.byKey(botaoDaOferta), findsNothing);

      await tester.tap(find.byKey(const Key('usar-a-gerada')));
      await tester.pumpAndSettle();

      expect(find.byKey(botaoDaOferta), findsOneWidget);
      await tester.tap(find.byKey(botaoDaOferta));
      await tester.pumpAndSettle();
      expect(cifras.chamadas, <String>['obra:gravacao']);
    });

    testWidgets('a gerada que não ficou em uso por falha ao salvar não se '
        'oferece', (tester) async {
      final cifras = CifrasFalsas();
      await gerar(
        tester,
        salvarTexto: (id, texto) async => throw StateError('disco cheio'),
        banda: numaBanda(cifras),
      );
      expect(find.byKey(botaoDaOferta), findsNothing);
    });

    testWidgets('se usar a gerada falha, o erro aparece e o botão continua', (
      tester,
    ) async {
      await gerar(
        tester,
        salvarTexto: (id, texto) async => resultadoAoLado(id, rev: 'rev-g'),
        usarRevisao:
            ({
              required String baseDir,
              required String id,
              required String rev,
            }) async => throw StateError('revisão sumiu'),
      );
      await tester.tap(find.byKey(const Key('usar-a-gerada')));
      await tester.pumpAndSettle();

      expect(find.textContaining('revisão sumiu'), findsOneWidget);
      expect(find.byKey(const Key('usar-a-gerada')), findsOneWidget);
      expect(find.text('Cifra salva na obra'), findsNothing);
    });

    testWidgets('se salvar falha, a tela não diz nem "salva" nem "ao lado"', (
      tester,
    ) async {
      await gerar(
        tester,
        salvarTexto: (id, texto) async => throw StateError('disco cheio'),
      );
      expect(find.text('Cifra salva na obra'), findsNothing);
      expect(find.byKey(const Key('usar-a-gerada')), findsNothing);
      // A cifra gerada continua disponível para ver: o músico não perde o que viu.
      await tester.tap(find.byKey(const Key('ver-cifra-com-grade')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('cifra-com-grade-dialog')), findsOneWidget);
      expect(find.textContaining('{title: Teste}'), findsOneWidget);
    });
  });

  // ── Afinador (F5.1, ADR-0026) ────────────────────────────────────────────

  testWidgets('mede a afinação: global + por corda, com abstenção (F5.1)', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 4000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _app(
        escolher: () async => '/tmp/x.wav',
        analisar: (_) => Stream<ProgressoAnalise>.fromIterable(
          <ProgressoAnalise>[_concluido(resumo: _resumo())],
        ),
        medirAfinacao: (caminho, alvos) async {
          expect(alvos.length, 6, reason: 'E standard tem 6 cordas');
          return const AfinacaoResumo(
            globalCents: -1,
            cordas: <CordaAfinada>[
              CordaAfinada(
                alvoHz: 82.4,
                medidoHz: 82.4,
                cents: -0.5,
                confianca: 0.8,
                dispersaoCents: 2,
              ),
              CordaAfinada(
                alvoHz: 110,
                medidoHz: null,
                cents: null,
                confianca: 0,
                dispersaoCents: 0,
              ),
            ],
          );
        },
      ),
    );

    await tester.tap(find.text('Escolher arquivo de áudio'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Medir afinação'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Desvio global: -1.0'), findsOneWidget);
    expect(find.textContaining('82.4 Hz'), findsOneWidget);
    expect(find.textContaining('abstenção'), findsOneWidget);
  });

  testWidgets('transcreve com aviso, preenche o campo e confere à mão (F4.3)', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final chamadas = <String>[];
    await tester.pumpWidget(
      _app(
        escolher: () async => '/tmp/musica.wav',
        analisar: (_) =>
            Stream<ProgressoAnalise>.value(_concluido(resumo: _resumo())),
        verWhisper: () => true,
        transcrever: (caminho, {String? caminhoModelo, PerfilVocal? perfilVocal}) async {
          chamadas.add(caminho);
          return (
            texto: 'Santo, santo, santo',
            palavras: const <PalavraTempo>[],
          );
        },
      ),
    );

    await tester.tap(find.text('Escolher arquivo de áudio'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Transcrever (experimental)'));
    await tester.pumpAndSettle();

    // O aviso do termo §7.6 aparece antes de qualquer execução.
    expect(find.text('Transcrição experimental'), findsOneWidget);
    expect(
      find.textContaining('conferência humana é obrigatória'),
      findsOneWidget,
    );

    await tester.tap(find.text('Transcrever'));
    await tester.pumpAndSettle();

    expect(chamadas, <String>['/tmp/musica.wav']);
    expect(find.text('Santo, santo, santo'), findsOneWidget);
  });

  testWidgets('instrumental não transcreve e avisa (gate vocal)', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final chamadas = <String>[];
    await tester.pumpWidget(
      _app(
        escolher: () async => '/tmp/musica.wav',
        analisar: (_) =>
            Stream<ProgressoAnalise>.value(_concluido(resumo: _resumo())),
        verWhisper: () => true,
        separar: (_) async => stemsFalsos(),
        avaliarVoz: (_, __) async =>
            const ResultadoGate(presente: false, fracao: 0.002),
        transcrever: (caminho, {String? caminhoModelo, PerfilVocal? perfilVocal}) async {
          chamadas.add(caminho);
          return (
            texto: 'não devia transcrever',
            palavras: const <PalavraTempo>[],
          );
        },
      ),
    );

    await tester.tap(find.text('Escolher arquivo de áudio'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Separar stems'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Transcrever (experimental)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Transcrever'));
    await tester.pumpAndSettle();

    // O gate desliga a transcrição e a tela diz por quê.
    expect(chamadas, isEmpty);
    expect(find.textContaining('Instrumental'), findsOneWidget);
  });

  testWidgets('voz sem texto: a tela aponta o minuto e o segundo (F5)', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    // 60 s de voz no perfil; palavras só nos primeiros 20 s.
    final perfil = PerfilVocal(passoMs: 500, fracoes: List<double>.filled(120, 1));
    await tester.pumpWidget(
      _app(
        escolher: () async => '/tmp/musica.wav',
        analisar: (_) =>
            Stream<ProgressoAnalise>.value(_concluido(resumo: _resumo())),
        verWhisper: () => true,
        separar: (_) async => stemsFalsos(),
        avaliarVoz: (_, __) async =>
            ResultadoGate(presente: true, fracao: 0.6, perfil: perfil),
        transcrever: (caminho, {String? caminhoModelo, PerfilVocal? perfilVocal}) async {
          return (
            texto: 'letra do começo',
            palavras: <PalavraTempo>[
              for (var s = 0; s < 20; s++)
                PalavraTempo(texto: 'x', inicioS: s.toDouble(), fimS: s + 0.8),
            ],
          );
        },
      ),
    );

    await tester.tap(find.text('Escolher arquivo de áudio'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Separar stems'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Transcrever (experimental)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Transcrever'));
    await tester.pumpAndSettle();

    final aviso = find.byKey(const Key('aviso-voz-sem-texto'));
    expect(aviso, findsOneWidget);
    expect(tester.widget<Text>(aviso).data, contains('0:2'));
    expect(tester.widget<Text>(aviso).data, contains('1:00'));
  });

  testWidgets('cancelar o aviso não roda a transcrição (F4.3)', (tester) async {
    tester.view.physicalSize = const Size(1200, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    var rodou = false;
    await tester.pumpWidget(
      _app(
        escolher: () async => '/tmp/musica.wav',
        analisar: (_) =>
            Stream<ProgressoAnalise>.value(_concluido(resumo: _resumo())),
        verWhisper: () => true,
        transcrever: (_, {String? caminhoModelo, PerfilVocal? perfilVocal}) async {
          rodou = true;
          return (texto: 'não devia rodar', palavras: const <PalavraTempo>[]);
        },
      ),
    );

    await tester.tap(find.text('Escolher arquivo de áudio'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Transcrever (experimental)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();

    expect(rodou, isFalse);
    expect(find.text('Transcrição experimental'), findsNothing);
  });

  testWidgets('sem whisper, o botão diz por quê e fica desligado (F4.3)', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _app(
        escolher: () async => '/tmp/musica.wav',
        analisar: (_) =>
            Stream<ProgressoAnalise>.value(_concluido(resumo: _resumo())),
        ehDesktop: () => true,
        verWhisper: () => false,
      ),
    );

    await tester.tap(find.text('Escolher arquivo de áudio'));
    await tester.pumpAndSettle();

    expect(
      find.text('whisper-cli não encontrado neste computador.'),
      findsOneWidget,
    );
    final botao = tester.widget<OutlinedButton>(
      find.widgetWithText(OutlinedButton, 'Transcrever (experimental)'),
    );
    expect(botao.onPressed, isNull, reason: 'sem whisper não há o que rodar');
  });

  testWidgets('no mobile, a transcrição explica que é de desktop (F4.3)', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _app(
        escolher: () async => '/tmp/musica.wav',
        analisar: (_) =>
            Stream<ProgressoAnalise>.value(_concluido(resumo: _resumo())),
        ehDesktop: () => false,
      ),
    );

    await tester.tap(find.text('Escolher arquivo de áudio'));
    await tester.pumpAndSettle();

    expect(find.text('Disponível só no computador (desktop).'), findsOneWidget);
    final botao = tester.widget<OutlinedButton>(
      find.widgetWithText(OutlinedButton, 'Transcrever (experimental)'),
    );
    expect(botao.onPressed, isNull, reason: 'no mobile a transcrição não roda');
  });

  /// Dois modelos instalados: é o cenário do GAP (small + medium).
  List<ModeloWhisper> doisModelos() => <ModeloWhisper>[
    ModeloWhisper(
      id: 'small-q5_1',
      rotulo: 'Small (q5_1)',
      nota: 'padrão',
      url: '',
      sha256: 'a' * 64,
      bytes: BigInt.from(190085487),
      arquivo: 'ggml-small-q5_1.bin',
      instalado: true,
      padrao: true,
      caminho: '/tmp/whisper/ggml-small-q5_1.bin',
    ),
    ModeloWhisper(
      id: 'medium-q5_0',
      rotulo: 'Medium (q5_0)',
      nota: 'mais preciso',
      url: 'https://exemplo/ggml-medium-q5_0.bin',
      sha256: 'b' * 64,
      bytes: BigInt.from(539000000),
      arquivo: 'ggml-medium-q5_0.bin',
      instalado: true,
      padrao: false,
      caminho: '/tmp/whisper/ggml-medium-q5_0.bin',
    ),
  ];

  Future<void> abrirComModelos(
    WidgetTester tester, {
    Future<String?> Function()? carregarModelo,
    Future<void> Function(String?)? salvarModelo,
    Future<void> Function(ModeloWhisper)? removerModelo,
    Future<ResultadoTranscricao> Function(String, {String? caminhoModelo, PerfilVocal? perfilVocal})?
    transcrever,
    Future<ResultadoGate> Function(Stems, String)? avaliarVoz,
  }) async {
    tester.view.physicalSize = const Size(1200, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _app(
        escolher: () async => '/tmp/musica.wav',
        analisar: (_) =>
            Stream<ProgressoAnalise>.value(_concluido(resumo: _resumo())),
        verWhisper: () => true,
        modelosWhisper: () async => doisModelos(),
        carregarModelo: carregarModelo ?? () async => 'small-q5_1',
        salvarModelo: salvarModelo ?? (_) async {},
        removerModelo: removerModelo ?? (_) async {},
        transcrever:
            transcrever ??
            (_, {String? caminhoModelo, PerfilVocal? perfilVocal}) async =>
                (texto: 'letra transcrita', palavras: const <PalavraTempo>[]),
      ),
    );
    await tester.tap(find.text('Escolher arquivo de áudio'));
    await tester.pumpAndSettle();
  }

  testWidgets('o seletor de modelo aparece sempre e marca o em uso', (
    tester,
  ) async {
    await abrirComModelos(tester);

    // O GAP: antes o seletor sumia depois de instalar o primeiro modelo.
    expect(find.byType(DropdownButtonFormField<String>), findsOneWidget);
    expect(find.textContaining('em uso'), findsWidgets);
    expect(find.textContaining('Small (q5_1)'), findsWidgets);
  });

  testWidgets('escolher outro modelo persiste a escolha', (tester) async {
    final salvos = <String?>[];
    await abrirComModelos(
      tester,
      carregarModelo: () async => 'small-q5_1',
      salvarModelo: (id) async => salvos.add(id),
    );

    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Medium (q5_0)').last);
    await tester.pumpAndSettle();

    expect(salvos, <String?>['medium-q5_0']);
  });

  testWidgets('a transcrição usa o modelo em uso e diz qual foi', (
    tester,
  ) async {
    String? usado;
    await abrirComModelos(
      tester,
      carregarModelo: () async => 'medium-q5_0',
      transcrever: (caminho, {String? caminhoModelo, PerfilVocal? perfilVocal}) async {
        usado = caminhoModelo;
        return (texto: 'Santo, santo', palavras: const <PalavraTempo>[]);
      },
    );

    await tester.tap(find.text('Transcrever (experimental)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Transcrever'));
    await tester.pumpAndSettle();

    expect(usado, '/tmp/whisper/ggml-medium-q5_0.bin');
    expect(find.textContaining('Transcrito com Medium'), findsOneWidget);
  });

  testWidgets('remover o modelo em uso pede confirmação e chama o removedor', (
    tester,
  ) async {
    final removidos = <String>[];
    await abrirComModelos(
      tester,
      carregarModelo: () async => 'medium-q5_0',
      removerModelo: (m) async => removidos.add(m.id),
    );

    await tester.tap(find.text('Remover modelo'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Remover Medium (q5_0)?'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'Remover modelo'));
    await tester.pumpAndSettle();

    expect(removidos, <String>['medium-q5_0']);
  });

  testWidgets('copiar a letra preenche a transcrição em um clique', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        escolher: () async => '/tmp/musica.wav',
        analisar: (_) =>
            Stream<ProgressoAnalise>.value(_concluido(resumo: _resumo())),
      ),
    );
    await tester.tap(find.text('Escolher arquivo de áudio'));
    await tester.pumpAndSettle();

    // A seção "Letra e aderência" fica abaixo; rola até o campo da letra.
    await tester.scrollUntilVisible(
      find.text('Letra (do usuário)'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    final campoLetra = find.ancestor(
      of: find.text('Letra (do usuário)'),
      matching: find.byType(TextField),
    );
    await tester.enterText(campoLetra.first, 'Santo, santo, santo');
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Copiar letra para transcrição'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Copiar letra para transcrição'));
    await tester.pumpAndSettle();

    final campoTranscricao = find.ancestor(
      of: find.text('Transcrição (do ASR ou colada)'),
      matching: find.byType(TextField),
    );
    final transcricao = tester.widget<TextField>(campoTranscricao.first);
    expect(transcricao.controller!.text, 'Santo, santo, santo');
  });

  testWidgets('Obter partitura abre a partitura limpa', (tester) async {
    await tester.pumpWidget(
      _app(
        escolher: () async => '/tmp/musica.wav',
        analisar: (_) => Stream<ProgressoAnalise>.value(
          _concluido(
            resumo: _resumo(
              linhaBaixo: <NotaLinhaBaixo>[
                const NotaLinhaBaixo(
                  inicioS: 0,
                  fimS: 1,
                  midi: 31,
                  nota: 'G1',
                  confianca: 0.9,
                  sustentacao: 0.8,
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Escolher arquivo de áudio'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Obter partitura'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Obter partitura'));
    await tester.pumpAndSettle();

    expect(find.byType(ScorePage), findsOneWidget);
  });

  testWidgets('Linha do baixo abre a lista limpa com 4 notas por linha', (
    tester,
  ) async {
    final notas = <NotaLinhaBaixo>[
      for (var i = 0; i < 5; i++)
        NotaLinhaBaixo(
          inicioS: i.toDouble(),
          fimS: i + 0.8,
          midi: 40 + i,
          nota: <String>['E2', 'F2', 'G2', 'A2', 'B2'][i],
          confianca: 0.8,
          sustentacao: 0.7,
        ),
    ];
    await tester.pumpWidget(
      _app(
        escolher: () async => '/tmp/musica.wav',
        analisar: (_) => Stream<ProgressoAnalise>.value(
          _concluido(resumo: _resumo(linhaBaixo: notas)),
        ),
      ),
    );
    await tester.tap(find.text('Escolher arquivo de áudio'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Linha do baixo'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Linha do baixo'));
    await tester.pumpAndSettle();

    expect(find.byType(LinhaDoBaixoPage), findsOneWidget);
    expect(find.text('4 notas por linha'), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('linha-do-baixo-linha-0')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('linha-do-baixo-linha-1')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('linha-do-baixo-linha-2')),
      findsNothing,
    );
    for (final nome in <String>['E2', 'F2', 'G2', 'A2', 'B2']) {
      expect(find.text(nome), findsOneWidget);
    }
  });

  testWidgets('as palavras com tempo da transcrição vão para a cifra', (
    tester,
  ) async {
    var recebidas = const <PalavraTempo>[];
    await tester.pumpWidget(
      _app(
        escolher: () async => '/tmp/musica.wav',
        analisar: (_) =>
            Stream<ProgressoAnalise>.value(_concluido(resumo: _resumo())),
        verWhisper: () => true,
        transcrever: (_, {String? caminhoModelo, PerfilVocal? perfilVocal}) async => (
          texto: 'Santo santo',
          palavras: const <PalavraTempo>[
            PalavraTempo(texto: 'Santo', inicioS: 12.0, fimS: 12.4),
            PalavraTempo(texto: 'santo', inicioS: 12.5, fimS: 12.9),
          ],
        ),
        cifraComGrade:
            (
              caminho,
              letra,
              titulo, {
              String? compasso,
              List<PalavraTempo> palavras = const <PalavraTempo>[],
            }) async {
              recebidas = palavras;
              return '{title: Teste}';
            },
        lerCifra: (_) async => throw StateError('sem leitura no teste'),
      ),
    );
    await tester.tap(find.text('Escolher arquivo de áudio'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Transcrever (experimental)'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Transcrever (experimental)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Transcrever'));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Salvar cifra'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Salvar cifra'));
    await tester.pumpAndSettle();

    expect(recebidas.map((p) => p.texto), <String>['Santo', 'santo']);
    expect(recebidas.first.inicioS, 12.0);
  });

  testWidgets(
    'sem modelo instalado a mensagem fala do modelo, não do binário',
    (tester) async {
      await tester.pumpWidget(
        _app(
          escolher: () async => '/tmp/musica.wav',
          analisar: (_) =>
              Stream<ProgressoAnalise>.value(_concluido(resumo: _resumo())),
          verWhisper: () => true,
          modelosWhisper: () async => <ModeloWhisper>[
            ModeloWhisper(
              id: 'large-v3-turbo',
              rotulo: 'Large v3 turbo (fp16)',
              nota: 'artefato',
              url: 'https://exemplo/modelo.bin',
              sha256: 'c' * 64,
              bytes: BigInt.from(1625000000),
              arquivo: 'ggml-large-v3-turbo.bin',
              instalado: false,
              padrao: false,
              caminho: '/tmp/whisper/ggml-large-v3-turbo.bin',
            ),
          ],
        ),
      );
      await tester.tap(find.text('Escolher arquivo de áudio'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Transcrever (experimental)'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();

      expect(
        find.text('Baixe um modelo para transcrever (o download está acima).'),
        findsOneWidget,
      );
      expect(
        find.text('whisper-cli não encontrado neste computador.'),
        findsNothing,
      );
    },
  );

  testWidgets('nível métrico ambíguo aparece como "2/4 ou 4/4"', (
    tester,
  ) async {
    // Medido no Harmonix (2026-12-09): o motor sabe que 4 batidas empatam com 2,
    // mas a leitura é frágil e a tela mostrava "sem leitura" — escondia o que ele
    // sabia. A ambiguidade é a informação.
    await tester.pumpWidget(
      _app(
        escolher: () async => '/tmp/musica.wav',
        analisar: (_) =>
            Stream<ProgressoAnalise>.fromIterable(<ProgressoAnalise>[
              _concluido(
                resumo: _resumo(
                  batidas: 2,
                  confiavel: false,
                  nivelAmbiguoBatidas: 4,
                ),
              ),
            ]),
      ),
    );
    await tester.tap(find.text('Escolher arquivo de áudio'));
    await tester.pumpAndSettle();
    await tester.pumpAndSettle();
    expect(find.textContaining('ou'), findsWidgets);
    expect(find.textContaining('4/4'), findsWidgets);
  });

  testWidgets('exclui os stems guardados e separa novamente com confirmação', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 4000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    final ordem = <String>[];
    var separacoes = 0;
    await tester.pumpWidget(
      _app(
        escolher: () async => '/tmp/x.wav',
        analisar: (_) => Stream<ProgressoAnalise>.fromIterable(
          <ProgressoAnalise>[_concluido(resumo: _resumo())],
        ),
        separar: (_) async {
          separacoes++;
          ordem.add('separar');
          return stemsFalsos(cacheado: separacoes == 1);
        },
        excluirStems: (_) async {
          ordem.add('excluir');
          return true;
        },
      ),
    );
    await tester.tap(find.text('Escolher arquivo de áudio'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Separar stems'));
    await tester.pumpAndSettle();
    expect(ordem, <String>['separar']);

    await tester.tap(find.byKey(const Key('audio-import-separar-novamente')));
    await tester.pumpAndSettle();
    expect(find.text('Excluir stems?'), findsOneWidget);
    // Cancelar não apaga nem separa.
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(ordem, <String>['separar']);

    await tester.tap(find.byKey(const Key('audio-import-separar-novamente')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('confirmar-excluir-stems')));
    await tester.pumpAndSettle();
    expect(ordem, <String>['separar', 'excluir', 'separar']);
    expect(find.textContaining('Stems prontos: htdemucs_6s'), findsOneWidget);
    expect(find.textContaining('separado agora'), findsOneWidget);
  });

  testWidgets('excluir stems apaga o cache e deixa a tela sem stems', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 4000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    var excluiu = 0;
    await tester.pumpWidget(
      _app(
        escolher: () async => '/tmp/x.wav',
        analisar: (_) => Stream<ProgressoAnalise>.fromIterable(
          <ProgressoAnalise>[_concluido(resumo: _resumo())],
        ),
        separar: (_) async => stemsFalsos(cacheado: true),
        excluirStems: (_) async {
          excluiu++;
          return true;
        },
      ),
    );
    await tester.tap(find.text('Escolher arquivo de áudio'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Separar stems'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('audio-import-excluir-stems')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('confirmar-excluir-stems')));
    await tester.pumpAndSettle();
    expect(excluiu, 1);
    expect(find.textContaining('Stems prontos'), findsNothing);
    expect(find.text('Separar stems'), findsOneWidget);
  });
}
