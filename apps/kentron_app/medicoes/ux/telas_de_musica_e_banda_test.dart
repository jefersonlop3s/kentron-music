//! Estudo, importar áudio, editor e versões da cifra, partitura, baixo,
//! dicionário, ouvir e banda. Como rodar: `medidor.dart`.
import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/rust/banda.dart';
import 'package:kentron_app/src/rust/bridge.dart'; import 'package:kentron_app/src/rust/revisoes.dart';
import 'package:kentron_app/src/stage/audio_import_page.dart';
import 'package:kentron_app/src/stage/banda_no_app.dart';
import 'package:kentron_app/src/stage/banda_no_palco.dart';
import 'package:kentron_app/src/stage/banda_page.dart';
import 'package:kentron_app/src/stage/chord_dictionary_page.dart';
import 'package:kentron_app/src/stage/clique_player.dart';
import 'package:kentron_app/src/stage/editor_de_cifra.dart';
import 'package:kentron_app/src/stage/gate_vocal.dart';
import 'package:kentron_app/src/stage/linha_do_baixo_page.dart';
import 'package:kentron_app/src/stage/links_de_audio.dart';
import 'package:kentron_app/src/stage/player_engine.dart';
import 'package:kentron_app/src/stage/revisoes_da_cifra_page.dart';
import 'package:kentron_app/src/stage/score_page.dart';
import 'package:kentron_app/src/stage/sessao_mesh.dart';
import 'package:kentron_app/src/stage/study_page.dart';
import 'package:material_ui/material_ui.dart';

import '../../test/suporte/banda_falsa.dart';
import 'exemplos.dart';
import 'medidor.dart';

/// O player sem som: a cena diz em que segundo a música está.
class _Player implements PlayerEngine {
  final _posicao = StreamController<Duration>.broadcast();
  final _duracao = StreamController<Duration?>.broadcast();
  final _estado = StreamController<EstadoPlayer>.broadcast();
  @override
  Stream<Duration> get posicao => _posicao.stream;
  @override
  Stream<Duration?> get duracao => _duracao.stream;
  @override
  Stream<EstadoPlayer> get estado => _estado.stream;
  @override
  Future<void> abrir(String caminho) async {}
  @override
  Future<void> tocar() async => _estado.add(EstadoPlayer.tocando);
  @override
  Future<void> pausar() async => _estado.add(EstadoPlayer.pausado);
  @override
  Future<void> buscar(Duration posicao) async {}
  @override
  Future<void> definirLoop(Duration? inicio, Duration? fim) async {}
  @override
  Future<void> definirVelocidade(double fator) async {}
  @override
  Future<void> definirVolume(double volume) async {}
  @override
  Future<bool> definirPresenca({
    required bool ativa,
    required double db,
  }) async => false;
  @override
  Future<void> liberar() async {
    await _posicao.close();
    await _duracao.close();
    await _estado.close();
  }

  void irPara(int segundo, {required int de}) {
    _duracao.add(Duration(seconds: de));
    _posicao.add(Duration(seconds: segundo));
  }
}

class _SemClique implements CliquePlayer {
  @override
  Future<void> preparar() async {}
  @override
  void tocar() {}
  @override
  Future<void> liberar() async {}
}

// ── A análise de exemplo ───────────────────────────────────────────────────
const _volta = <String>['G', 'D/F#', 'Em', 'C', 'G', 'D/F#', 'Em', 'C', 'D'];
final _acordes = <TrechoAcorde>[
  for (var i = 0; i < 72; i++)
    TrechoAcorde(
      inicioS: i * 2.5,
      fimS: (i + 1) * 2.5,
      acorde: _volta[i % _volta.length],
      acordeAvancado: _volta[i % _volta.length],
      extensoes: const <ExtensaoResumo>[],
      micro: false,
      confianca: 0.8,
      origemTerca: 'croma',
      grau: 0,
      diatonico: true,
    ),
];

const _graves = <String>['G2', 'G2', 'F#2', 'D2', 'E2', 'E2', 'C2', 'D2'];
final _linhaDoBaixo = <NotaLinhaBaixo>[
  for (var i = 0; i < 64; i++)
    NotaLinhaBaixo(
      inicioS: i * 1.25,
      fimS: i * 1.25 + 1.1,
      midi: 40 + (i % 5),
      nota: _graves[i % _graves.length],
      confianca: i % 7 == 3 ? 0.3 : 0.9,
      sustentacao: 0.6,
    ),
];

final _analise = ResumoAnalise(
  duracaoS: 214,
  taxa: 44100,
  afinacaoCents: -6,
  bpm: 96,
  compasso: const CompassoResumo(
    alternativas: <String>[],
    margem: 0.18,
    confianca: 0.61,
    margemDobra: 0.2,
    inicioS: 0.4,
    batidas: 4,
    nomeSugerido: '4/4',
    compassoS: 2.5,
    confiavel: true,
    avisoDeNivel: null,
  ),
  tonalidade: const TonalidadeResumo(
    nome: 'G',
    segundaNome: 'Em',
    correlacao: 0.9,
    margem: 0.2,
    fragil: false,
  ),
  consenso: true,
  abstencoes: const <AbstencaoResumo>[],
  tercaCobertura: 0.7,
  acordes: _acordes,
  secoes: const <SecaoAnalise>[
    SecaoAnalise(
      inicioS: 0,
      fimS: 40,
      rotulo: 'A',
      papel: 'verso',
      energiaRelativa: 0.6,
    ),
    SecaoAnalise(
      inicioS: 40,
      fimS: 80,
      rotulo: 'B',
      papel: 'refrao',
      energiaRelativa: 1,
    ),
  ],
  dynamics: const DynamicsResumo(lufs: -14, lraLu: 6, picoDbfs: -1),
  baixo: const <BaixoTrecho>[],
  linhaBaixo: _linhaDoBaixo,
  textura: const <TexturaTrechoResumo>[],
  motor: 'mir_engine 0.1.0',
  hashEntrada: 'a' * 64,
  metadados: const <String, String>{},
);

final _stems = Stems(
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

NotacaoResumo _notacao() {
  const graves = <(int, String, int, int)>[
    (43, 'G2', 1, 0),
    (42, 'F#2', 2, 4),
    (40, 'E2', 2, 2),
    (36, 'C2', 3, 3),
  ];
  return NotacaoResumo(
    titulo: 'Rua da Estação',
    tom: 'G',
    compassoNum: 4,
    compassoDen: 4,
    bpm: 96,
    instrumento: 'Contrabaixo (4 cordas)',
    afinacao: Uint8List.fromList(<int>[28, 33, 38, 43]),
    compassos: <CompassoNotacao>[
      for (var i = 0; i < 16; i++)
        CompassoNotacao(
          inicioS: .4 + i * 2.5,
          eventos: <EventoNotacao>[
            for (var j = 0; j < 4; j++)
              EventoNotacao(
                inicioTicks: j * 4,
                duracaoTicks: 4,
                acorde: j == 0 ? _volta[i % 4] : null,
                notas: <NotaNotacao>[
                  NotaNotacao(
                    midi: graves[i % 4].$1,
                    nota: graves[i % 4].$2,
                    corda: graves[i % 4].$3,
                    traste: graves[i % 4].$4,
                    conferir: i % 6 == 3 && j == 2,
                  ),
                ],
              ),
          ],
        ),
    ],
    fimS: .4 + 16 * 2.5,
    notasForaDaAfinacao: 0,
    notasForaDaGrade: 2,
    notasCortadasNoCompasso: 1,
    notasBaixaConfianca: 3,
    polifonica: false,
  );
}

SongSummary _obra(String titulo) => SongSummary(
  id: rua,
  title: titulo,
  titulo: titulo,
  key: 'G',
  artist: 'Banda Quintal',
  sections: 5,
  chords: const <String>['G', 'D/F#', 'Em', 'C'],
  core: 'mir_engine',
  temGravacao: true,
);

/// O catálogo do Cohere Nano para a foto da importação no desktop: não
/// instalado, com o total real de 699 MB, para medir a seção nova dos modelos.
List<ArquivoCohere> _cohereFalso() => <ArquivoCohere>[
  ArquivoCohere(
    nome: 'encoder_model_int8.onnx_data',
    url: 'https://exemplo/encoder_model_int8.onnx_data',
    sha256: 'c' * 64,
    bytes: BigInt.from(698711101),
    instalado: false,
    caminho: '/tmp/cohere/nano/encoder_model_int8.onnx_data',
  ),
];

List<ArquivoCohere> _cohere2BFalso() => <ArquivoCohere>[
  ArquivoCohere(
    nome: 'encoder_model_int8.onnx_data',
    url: 'https://exemplo/2b/encoder_model_int8.onnx_data',
    sha256: 'd' * 64,
    bytes: BigInt.from(3000031330),
    instalado: false,
    caminho: '/tmp/cohere/2b/encoder_model_int8.onnx_data',
  ),
];

/// A importação com o motor de mentira: cada etapa responde na hora.
Widget importarDeMentira(SongDetail cifra, {required bool desktop}) => AudioImportPage(
  escolher: () async => '/Musicas/Rua da Estacao.m4a',
  analisar: (_) => Stream<ProgressoAnalise>.value(
    ProgressoAnalise(
      etapa: EtapaAnalise.concluida,
      fracao: 1,
      resumo: _analise,
    ),
  ),
  salvar: (_, _) async {},
  anexar: (_, _) async {},
  salvarGravacao: (caminho, {titulo = '', tom, rotulo}) async =>
      _obra(titulo.isEmpty ? 'Rua da Estação' : titulo),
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
  salvarCifra: (id, resumo) async => _obra('Rua da Estação'),
  lerCifra: (_) async => cifra,
  salvarCifraTexto: (_, _) async => ResultadoDaCifra(
    resumo: _obra('Rua da Estação'),
    efeito: EfeitoDaGravacao.criada,
    rev: 'a' * 64,
    emUso: true,
    tinhaCifra: true,
  ),
  cifraComGrade:
      (
        _,
        _,
        _, {
        String? compasso,
        List<PalavraTempo> palavras = const <PalavraTempo>[],
      }) async => '{title: Rua da Estação}\n[G]Rua',
  separar: (_) async => _stems,
  separarComProgresso: (_) => Stream<ProgressoStems>.value(
    ProgressoStems(fracao: 1, etapa: EtapaSeparacao.concluida, stems: _stems),
  ),
  consumirSeparacaoInterrompida: () async => false,
  agrupar: (_) async => const Grupos(
    drums: 'drums',
    baixo: 'bass',
    voz: 'vocals',
    teclado: 'piano+other',
    cordas: 'guitar',
    presencaTecladoDb: 0,
    ganhos: Ganhos(drums: 0, baixo: 0, voz: 0, teclado: 0, cordas: 0),
  ),
  abrirInicio: () => const Text('Início'),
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
  ehDesktop: () => desktop,
  verWhisper: () => desktop,
  modelosWhisper: () async => const <ModeloWhisper>[],
  arquivosCohere: () async =>
      desktop ? _cohereFalso() : const <ArquivoCohere>[],
  arquivosCohere2B: () async =>
      desktop ? _cohere2BFalso() : const <ArquivoCohere>[],
  avaliarVoz: (_, _) async => const ResultadoGate(presente: true, fracao: 1),
);

Future<SongDetail> _cifra(WidgetTester tester) async {
  late SongDetail d;
  await tester.runAsync(() async {
    d = await readSong(
      input: await carregarDaBiblioteca(baseDir: acervo, id: rua),
    );
  });
  return d;
}

Widget _banda(BandaDaTela banda) => BandaPage(
  banda: banda,
  lerQr: (_) async => 'kentron://banda/1/exemplo',
  cameraDisponivel: true,
  nomeDoAparelhoPadrao: 'Bruno',
  deQueBanda: (_) => 'Banda Quintal',
  lembrarNome: (_) {},
  palco: (banda, _) => BandaNoPalco(
    banda: banda,
    diretorio: '/tmp/biblioteca',
    relogio: () => DateTime(2026, 12, 26, 9),
    carregarAgenda: ({required baseDir}) async => const <EventoAgenda>[
      EventoAgenda(
        id: 'manha',
        nome: 'Culto da manhã',
        data: '2026-12-27',
        execucoes: <ExecucaoAgenda>[
          ExecucaoAgenda(songId: 'm1', titulo: 'Rio de Quinta', atribuicoes: []),
          ExecucaoAgenda(songId: 'm2', titulo: 'Rua da Estação', atribuicoes: []),
        ],
        participantes: <ParticipanteAgenda>[],
        core: 'teste',
      ),
    ],
    carregarBiblioteca: ({required baseDir}) async => const <SongSummary>[
      SongSummary(
        id: 'm2',
        title: 'Rua da Estação',
        titulo: 'Rua da Estação',
        artist: '',
        sections: 1,
        chords: <String>[],
        core: 'teste',
        temGravacao: false,
      ),
    ],
  ),
);

/// Três versões inventadas: a primeira, a da banda com o tom novo e a em uso.
const _textosDasVersoes = <String, String>{
  'r1':
      '{key: G}\n{tempo: 96}\n\n[Verso 1]\n[G]Eu deixei a janela aberta [D/F#]pra ouvir o trem passar\n\n'
      '[Refrão]\n[C]Fica mais um [D]pouco, a noite é [G]nossa\n[C]Deixa o relógio [D]errar de pro[G]pósito\n',
  'r2':
      '{key: A}\n{tempo: 96}\n\n[Verso 1]\n[A]Eu deixei a janela aberta [E/G#]pra ouvir o trem passar\n\n'
      '[Refrão]\n[D]Fica mais um [E]pouco, a noite é [A]nossa\n[D]Deixa o relógio [E]errar de pro[A]pósito\n\n'
      '[Verso 2]\n[A]O café ficou na mesa\n',
  'r3':
      '{key: G}\n{tempo: 96}\n\n[Verso 1]\n[G]Eu deixei a janela aberta [D/F#]pra ouvir o trem passar\n\n'
      '[Refrão]\n[Am7]Fica mais um [D4]pouco, a noite é [G]nossa\n[C]Deixa o relógio [D]errar de pro[Em]pósito\n',
};

final _versoes = HistoricoDaCifra(
  limite: 20,
  emUso: 'r3',
  revisoes: <RevisaoDaCifra>[
    for (final (rev, origem, autor, em) in <(String, OrigemDaCifra, String?, String)>[
      ('r1', OrigemDaCifra.colada, null, '2026-12-12T15:00:00Z'),
      ('r2', OrigemDaCifra.banda, 'Bruno', '2026-12-20T23:40:00Z'),
      ('r3', OrigemDaCifra.digitada, null, '2026-12-26T18:06:00Z'),
    ])
      RevisaoDaCifra(
        rev: rev,
        origem: origem,
        autor: autor,
        em: em,
        pai: rev == 'r1' ? null : 'r1',
        fixa: false,
        pendente: false,
        emUso: rev == 'r3',
      ),
  ],
);

void main() {
  preparar('telas_de_musica_e_banda');

  for (final (nome, tamanho, texto) in <(String, Size, double)>[
    ('cel', redmi, 1),
    ('i8', iphone8, 1),
    ('mac', macbook, 1),
    ('tab', tablet, 1),
    ('cel-t13', redmi, 1.3),
    ('longa-cel', const Size(393, 2600), 1),
  ]) {
    cena('estudo-$nome', (tester) async {
      final player = _Player();
      await montar(
        tester,
        StudyPage(
          raiz: raiz,
          titulo: 'Rua da Estação',
          mix: '/tmp/mix.wav',
          bpm: 96,
          cifra: await _cifra(tester),
          obraId: rua,
          acordes: _acordes,
          cliquePlayer: _SemClique(),
          criarEngine: (_) => player,
          stems: _stems,
          consumirSeparacaoInterrompida: () async => false,
        ),
        tamanho: tamanho,
        texto: texto,
      );
      player.irPara(47, de: 214);
      await assentar(tester);
      await foto(tester, 'estudo-$nome');
      if (nome == 'i8' || nome == 'cel-t13') {
        for (final (painel, chave) in const <(String, String)>[
          ('ouvir', 'estudo-foco'),
          ('andamento', 'estudo-andamento'),
          ('ajustes', 'estudo-ajustes'),
        ]) {
          await tocar(tester, find.byKey(Key(chave)));
          await foto(tester, 'estudo-$painel-$nome');
        }
      }
      if (nome != 'cel') return;
      await tester.drag(find.byType(Scrollable).last, const Offset(0, -900));
      await assentar(tester);
      await foto(tester, 'estudo-rolado-cel');
    });
  }

  for (final (nome, tamanho) in <(String, Size)>[
    ('cel', redmi),
    ('mac', macbook),
    ('i8', iphone8),
  ]) {
    cena('importar-audio-$nome', (tester) async {
      Future<void> etapa(String n) => foto(tester, 'importar-audio-$nome-$n');
      Future<void> continuar() =>
          tocar(tester, find.byKey(const Key('fluxo-avancar')));
      final cifra = await _cifra(tester);
      await montar(
        tester,
        importarDeMentira(cifra, desktop: nome == 'mac'),
        tamanho: tamanho,
      );
      await etapa('1a');
      await tocar(tester, find.text('Escolher arquivo de áudio'));
      await etapa('1b');
      await continuar();
      await etapa('2a');
      await tocar(tester, find.text('Mais ferramentas'));
      final separar = find.text('Separar stems').first;
      await tester.ensureVisible(separar);
      await assentar(tester);
      await etapa('2b');
      await continuar();
      await etapa('3a');
      if (nome == 'mac') {
        await tocar(
          tester,
          find.byKey(const Key('import-transcrever-letra')),
        );
        await etapa('3-modelo');
      }
      await tocar(tester, find.byKey(const Key('import-colar-letra')));
      await etapa('3b');
      await tocar(tester, find.byKey(const Key('import-sem-letra')));
      await continuar();
      await etapa('4a');
      await continuar();
      await etapa('5');
    });
  }

  for (final (nome, tamanho) in <(String, Size)>[
    ('cel', redmi),
    ('mac', macbook),
  ]) {
    cena('editor-cifra-$nome', (tester) async {
      await montar(
        tester,
        EditorDeCifraPage(id: rua, titulo: 'Rua da Estação', baseDir: acervo),
        tamanho: tamanho,
      );
      await foto(tester, 'editor-cifra-$nome');
      await tester.tap(find.text('Em').first, warnIfMissed: false);
      await assentar(tester);
      await foto(tester, 'editor-cifra-$nome-acorde');
      await tocar(tester, find.byKey(const Key('editor-outro-acorde')));
      await foto(tester, 'editor-cifra-$nome-outro-acorde');
      navegador(tester).pop();
      await assentar(tester);
      await tocar(tester, find.byKey(const Key('editor-editar-letra')));
      await foto(tester, 'editor-cifra-$nome-letra');
      await tocar(tester, find.byKey(const Key('editor-modo-toque')));
      await tocar(tester, find.byKey(const Key('editor-mais')));
      await tocar(tester, find.byKey(const Key('editor-texto-avancado')));
      await foto(tester, 'editor-cifra-$nome-chordpro');
      await tocar(tester, find.byKey(const Key('editor-modo-json')));
      await foto(tester, 'editor-cifra-$nome-json');
    });
    cena('historico-cifra-$nome', (tester) async {
      await montar(
        tester,
        RevisoesDaCifraPage(
          obraId: rua,
          titulo: 'Rua da Estação',
          listar: ({required baseDir, required id}) async => _versoes,
          ler: ({required baseDir, required id, required rev}) async =>
              _textosDasVersoes[rev]!,
          agora: () => DateTime(2026, 12, 26, 21),
        ),
        tamanho: tamanho,
      );
      await foto(tester, 'historico-cifra-$nome');
      await tocar(tester, find.byIcon(Icons.more_vert).first);
      await foto(tester, 'historico-cifra-$nome-menu');
      navegador(tester).pop();
      await assentar(tester);
      await tocar(tester, find.text('Comparar').first);
      await foto(tester, 'historico-cifra-$nome-comparar');
    });
    for (final (tela, abrir) in <(String, Widget Function())>[
      (
        'partitura',
        () => ScorePage(
          caminho: '/tmp/mix.wav',
          titulo: 'Rua da Estação',
          raiz: raiz,
          carregar: (_, _) async => _notacao(),
          criarEngine: (_) => _Player(),
        ),
      ),
      ('linha-baixo', () => LinhaDoBaixoPage(
          resumo: _analise,
          caminho: '/tmp/mix.wav',
          titulo: 'Rua da Estação',
          raiz: raiz,
          criarEngine: (_) => _Player(),
        )),
      (
        'dicionario',
        () => const ChordDictionaryPage(
          acordes: <String>['G', 'D/F#', 'Em', 'C', 'D', 'Am7', 'Bm7', 'D4'],
        ),
      ),
      ('banda-sem', () => _banda(BandasFalsa())),
      ('banda-lider', () => _banda(bandaDeExemplo())),
    ]) {
      cena('$tela-$nome', (tester) async {
        await montar(tester, abrir(), tamanho: tamanho);
        await foto(tester, '$tela-$nome');
        if (tela != 'banda-sem') return;
        await tocar(tester, find.byKey(const Key('banda-ler-qr')));
        await foto(tester, 'banda-entrar-$nome');
      });
    }
  }
  cena('banda-lider-i8', (tester) async {
    await montar(tester, _banda(bandaDeExemplo()), tamanho: iphone8);
    await foto(tester, 'banda-lider-i8');
  });
  for (final (nome, tamanho) in <(String, Size)>[
    ('cel', redmi),
    ('i8', iphone8),
  ]) {
    cena('banda-espera-$nome', (tester) async {
      await montar(tester, _banda(BandaQueEspera()), tamanho: tamanho);
      await tocar(tester, find.byKey(const Key('banda-ler-qr')));
      await tocar(tester, find.byKey(const Key('banda-entrar-confirmar')));
      await foto(tester, 'banda-espera-$nome');
    });
    cena('banda-convite-$nome', (tester) async {
      await montar(
        tester,
        _banda(bandaDeExemplo()..pedidos = const <PedidoVisto>[]),
        tamanho: tamanho,
      );
      await tocar(tester, find.byKey(const Key('banda-gerar-convite')));
      await foto(tester, 'banda-convite-$nome');
    });
  }
  cena('banda-lider-longa-cel', (tester) async {
    await montar(
      tester,
      _banda(bandaDeExemplo()),
      tamanho: const Size(393, 2200),
    );
    await foto(tester, 'banda-lider-longa-cel');
  });
  cena('banda-membro-cel', (tester) async {
    final (ana, rede) = TransporteEmMemoria.par();
    final banda = bandaDeExemplo()
      ..transporte = rede
      ..papel = PapelNaBanda.membro
      ..minhaChave = 'bb22'
      ..possoPublicar = false
      ..convite = null
      ..pedidos = const <PedidoVisto>[];
    await montar(tester, _banda(banda), tamanho: redmi);
    await foto(tester, 'banda-membro-cel');
    ana.enviar(
      MensagemDeSessao.estado(
        sessao: 's1',
        lider: 'aa11',
        seq: 1,
        musica: 'm2',
        indice: 1,
      ).codificar(),
    );
    await tester.pumpAndSettle();
    await foto(tester, 'banda-membro-no-palco-cel');
  });
  cena('banda-numero-cel', (tester) async {
    final banda = BandaQueEspera();
    await montar(tester, _banda(banda), tamanho: redmi);
    await tocar(tester, find.byKey(const Key('banda-ler-qr')));
    await tocar(tester, find.byKey(const Key('banda-entrar-confirmar')));
    await foto(tester, 'banda-numero-cel');
    banda.decisao.complete();
  });
  cena('banda-criar-cel', (tester) async {
    await montar(tester, _banda(BandasFalsa()), tamanho: redmi);
    await tocar(tester, find.byKey(const Key('banda-criar')));
    await foto(tester, 'banda-criar-cel');
  });
  cena('ouvir-cel', (tester) async {
    await montar(
      tester,
      Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: FilledButton(
              onPressed: () => escolherOndeOuvir(
                context,
                titulo: 'Rua da Estação',
                artista: 'Banda Quintal',
                aoEditar: () async {},
              ),
              child: const Text('abrir'),
            ),
          ),
        ),
      ),
      tamanho: redmi,
    );
    await tocar(tester, find.text('abrir'));
    await foto(tester, 'ouvir-cel');
  });
}
