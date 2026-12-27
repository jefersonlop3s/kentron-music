// Retratos das telas reais — o instrumento do polimento visual (2026-12-10).
//
// Roda **só** quando pedido, porque golden depende da fonte/renderizador da
// máquina e não pode ser portão do `ci-local`:
//
//   flutter test test/telas_retrato_test.dart \
//     --dart-define=RETRATO=true --update-goldens
//
// Os PNG saem em `test/goldens/`. Nenhum áudio toca: são testes de widget.
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/main.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/agenda_page.dart';
import 'package:kentron_app/src/stage/ajustes_page.dart';
import 'package:kentron_app/src/stage/audio_import_page.dart';
import 'package:kentron_app/src/stage/idioma.dart';
import 'package:kentron_app/src/stage/home_page.dart';
import 'package:kentron_app/src/stage/library_page.dart';
import 'package:material_ui/material_ui.dart';

const bool _rodar = bool.fromEnvironment('RETRATO');

/// Um resumo de análise **realista** (o que a tela desenha depois do motor).
ResumoAnalise _resumo() => ResumoAnalise(
  duracaoS: 210,
  taxa: 44100,
  afinacaoCents: -3,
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
    segundaNome: 'Em',
    correlacao: 0.9,
    margem: 0.4,
    fragil: false,
  ),
  consenso: true,
  tercaCobertura: 0.7,
  abstencoes: const <AbstencaoResumo>[],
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
    ),
    TrechoAcorde(
      inicioS: 2,
      fimS: 4,
      acorde: 'D/F#',
      acordeAvancado: 'D/F#',
      extensoes: <ExtensaoResumo>[],
      micro: false,
      confianca: 0.7,
      origemTerca: 'croma',
      grau: 5,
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
  linhaBaixo: const <NotaLinhaBaixo>[],
  textura: const <TexturaTrechoResumo>[],
  motor: 'mir_engine 0.1.0-alpha.1',
  hashEntrada: 'a' * 64,
  metadados: const <String, String>{},
);

/// Carrega as fontes do app: sem isto o retrato sai com a fonte de teste (todo
/// texto vira bloco) e a revisão deixa de ser sobre tipografia.
Future<void> _fontes() async {
  final carregador = FontLoader('IBMPlexSans')
    ..addFont(rootBundle.load('assets/fonts/IBMPlexSans-Regular.ttf'))
    ..addFont(rootBundle.load('assets/fonts/IBMPlexSans-Medium.ttf'))
    ..addFont(rootBundle.load('assets/fonts/IBMPlexSans-SemiBold.ttf'))
    ..addFont(rootBundle.load('assets/fonts/IBMPlexSans-Bold.ttf'));
  await carregador.load();
  final serifa = FontLoader('IBMPlexSerif')
    ..addFont(rootBundle.load('assets/fonts/IBMPlexSerif-SemiBold.ttf'))
    ..addFont(rootBundle.load('assets/fonts/IBMPlexSerif-Bold.ttf'));
  await serifa.load();
  // A fonte de **ícones** também tem de ser carregada: sem ela todo
  // `Icons.*` vira quadrado vazado e a revisão deixa de ver a tela (foi o
  // primeiro retrato, 2026-12-10).
  final icones = FontLoader('MaterialIcons')
    ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
  await icones.load();
  final mono = FontLoader('JetBrainsMono')
    ..addFont(rootBundle.load('assets/fonts/JetBrainsMono-Regular.ttf'))
    ..addFont(rootBundle.load('assets/fonts/JetBrainsMono-Medium.ttf'))
    ..addFont(rootBundle.load('assets/fonts/JetBrainsMono-SemiBold.ttf'))
    ..addFont(rootBundle.load('assets/fonts/JetBrainsMono-Bold.ttf'));
  await mono.load();
}

Widget _app(Widget tela) => KentronApp(locale: const Locale('pt'), home: tela);

SongSummary _obra(
  String id,
  String titulo,
  String artista, {
  bool audio = false,
  List<String> acordes = const <String>[],
}) => SongSummary(
  id: id,
  title: titulo,
  titulo: titulo,
  artist: artista,
  core: 'kentron_ffi',
  sections: 0,
  chords: acordes,
  temGravacao: audio,
);

HomePage _home({
  List<SongSummary> obras = const <SongSummary>[],
  List<EventoAgenda> eventos = const <EventoAgenda>[],
}) => HomePage(
  diretorioBase: '/tmp',
  carregarBiblioteca: ({required String baseDir}) async => obras,
  carregarAgenda: ({required String baseDir}) async => eventos,
  relogio: () => DateTime(2026, 12, 10, 9),
);

void main() {
  setUpAll(_fontes);

  testWidgets('inicio', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(_app(_home()));
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(HomePage),
      matchesGoldenFile('goldens/tela_inicio.png'),
      skip: !_rodar,
    );
  });

  testWidgets('inicio com dados', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    final eventos = <EventoAgenda>[
      const EventoAgenda(
        id: 'culto-domingo',
        nome: 'Culto de domingo',
        data: '2026-12-20',
        tipo: 'culto',
        execucoes: <ExecucaoAgenda>[
          ExecucaoAgenda(
            songId: '1',
            titulo: 'Eu Sou Livre',
            tom: 'G',
            atribuicoes: <AtribuicaoAgenda>[],
          ),
          ExecucaoAgenda(
            songId: '2',
            titulo: 'Nada Mais',
            tom: 'C',
            atribuicoes: <AtribuicaoAgenda>[],
          ),
        ],
        participantes: <ParticipanteAgenda>[
          ParticipanteAgenda(nome: 'Ana', papeis: <String>['voz']),
          ParticipanteAgenda(nome: 'Bia', papeis: <String>['teclado']),
        ],
        core: 'kentron_ffi',
      ),
    ];
    await tester.pumpWidget(
      _app(
        _home(
          obras: <SongSummary>[
            _obra(
              '1',
              'Eu Sou Livre',
              'David Quinlan',
              audio: true,
              acordes: const <String>['G', 'D', 'Em', 'C'],
            ),
            _obra(
              '2',
              'Nada Mais',
              'David Quinlan',
              audio: true,
              acordes: const <String>['C', 'G', 'Am', 'F'],
            ),
            _obra(
              '3',
              'Incondicional',
              'Oficina G3',
              acordes: const <String>['D', 'A', 'Bm', 'G'],
            ),
          ],
          eventos: eventos,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(HomePage),
      matchesGoldenFile('goldens/tela_inicio_dados.png'),
      skip: !_rodar,
    );
  });

  testWidgets('biblioteca', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    final obras = <SongSummary>[
      _obra(
        '1',
        'Eu Sou Livre',
        'David Quinlan',
        audio: true,
        acordes: ['G', 'D', 'Em', 'C'],
      ),
      _obra(
        '2',
        'Nada Mais',
        'David Quinlan',
        audio: true,
        acordes: ['C', 'G', 'Am', 'F'],
      ),
      _obra('3', 'Incondicional', 'Oficina G3', acordes: ['D', 'A', 'Bm', 'G']),
      _obra(
        '4',
        'Ousado Amor',
        'David Quinlan',
        audio: true,
        acordes: ['E', 'B', 'C#m', 'A'],
      ),
      _obra('5', 'Meus Passos', 'Oficina G3', acordes: ['Am', 'F', 'C', 'G']),
      _obra('6', 'A Ele', 'Oficina G3', acordes: ['G', 'C', 'D']),
    ];
    await tester.pumpWidget(
      _app(LibraryPage(listar: ({required String baseDir}) async => obras)),
    );
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(LibraryPage),
      matchesGoldenFile('goldens/tela_biblioteca.png'),
      skip: !_rodar,
    );
  });

  testWidgets('ajustes', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    final controle = ControleDeIdioma(const Locale('pt'), salvar: (_) async {});
    final raiz = Directory.systemTemp.createTempSync('kentron-ajustes-');
    addTearDown(() => raiz.deleteSync(recursive: true));
    await tester.pumpWidget(
      KentronApp(
        idiomas: controle,
        home: AjustesPage(raiz: raiz.path),
      ),
    );
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(AjustesPage),
      matchesGoldenFile('goldens/tela_ajustes.png'),
      skip: !_rodar,
    );
  });

  testWidgets('agenda', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    final eventos = <EventoAgenda>[
      const EventoAgenda(
        id: 'culto-domingo',
        nome: 'Culto de domingo',
        data: '2026-12-13',
        tipo: 'culto',
        execucoes: <ExecucaoAgenda>[
          ExecucaoAgenda(
            songId: '1',
            titulo: 'Eu Sou Livre',
            tom: 'G',
            atribuicoes: <AtribuicaoAgenda>[],
          ),
          ExecucaoAgenda(
            songId: '4',
            titulo: 'Ousado Amor',
            tom: 'E',
            atribuicoes: <AtribuicaoAgenda>[],
          ),
          ExecucaoAgenda(
            songId: '2',
            titulo: 'Nada Mais',
            tom: 'C',
            atribuicoes: <AtribuicaoAgenda>[],
          ),
        ],
        core: 'kentron_ffi 0.0.0',

        participantes: <ParticipanteAgenda>[],
      ),
      const EventoAgenda(
        id: 'ensaio-quarta',
        nome: 'Ensaio de quarta',
        data: '2026-12-16',
        tipo: 'ensaio',
        execucoes: <ExecucaoAgenda>[
          ExecucaoAgenda(
            songId: '3',
            titulo: 'Incondicional',
            tom: 'D',
            atribuicoes: <AtribuicaoAgenda>[],
          ),
        ],
        core: 'kentron_ffi 0.0.0',

        participantes: <ParticipanteAgenda>[],
      ),
    ];
    await tester.pumpWidget(
      _app(
        AgendaPage(
          carregarAgenda: (_) async => eventos,
          diretorioBase: '/tmp',
          relogio: () => DateTime(2026, 12, 10, 9),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(AgendaPage),
      matchesGoldenFile('goldens/tela_agenda.png'),
      skip: !_rodar,
    );
  });

  testWidgets('importacao', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(
      _app(
        AudioImportPage(
          consumirSeparacaoInterrompida: () async => false,
          ehDesktop: () => true,
          arquivosCohere: () async => const <ArquivoCohere>[],
          arquivosCohere2B: () async => const <ArquivoCohere>[],
          // Sem a ponte não há salvamento; o retrato é da tela, não do erro.
          salvar: (_, _) async {},
          anexar: (_, _) async {},
          salvarGravacao: (_, {titulo = '', tom, rotulo}) async =>
              _obra('1', 'Eu Sou Livre', 'David Quinlan', audio: true),
          salvarCifra: (_, _) async =>
              _obra('1', 'Eu Sou Livre', 'David Quinlan', audio: true),
          escolher: () async => '/tmp/musica.mp3',
          analisar: (_) =>
              Stream<ProgressoAnalise>.fromIterable(<ProgressoAnalise>[
                ProgressoAnalise(
                  etapa: EtapaAnalise.concluida,
                  fracao: 1,
                  resumo: _resumo(),
                ),
              ]),
        ),
      ),
    );
    await tester.pumpAndSettle();
    // **Tem de tocar**: o estado vazio da página não é o que se revisa. O
    // primeiro retrato saiu em branco por isso (2026-12-10).
    await tester.tap(find.text('Escolher arquivo de áudio'));
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(AudioImportPage),
      matchesGoldenFile('goldens/tela_importacao.png'),
      skip: !_rodar,
    );
  });
}
