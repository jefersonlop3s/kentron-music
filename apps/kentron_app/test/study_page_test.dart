//! Teste hermético do **Estudo** (2026-12-02): só a gravação, num player.
//!
//! O mixer de stems e o mixdown saíram (GAP da separação automática). O que se
//! prova é o que fica: transporte, velocidade com trava de tom, loop A-B e
//! metrônomo — pelo mesmo código que o app usa.

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/main.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/chord_dictionary_page.dart'
    show DiagramaDoBraco;
import 'package:kentron_app/src/stage/cifra_renderizada.dart';
import 'package:kentron_app/src/stage/clique_player.dart';
import 'package:kentron_app/src/stage/integracao_do_aparelho.dart';
import 'package:kentron_app/src/stage/player_do_estudo.dart';
import 'package:kentron_app/src/stage/player_engine.dart';
import 'package:kentron_app/src/stage/foco_de_escuta.dart';
import 'package:kentron_app/src/stage/preferencias_do_estudo.dart';
import 'package:kentron_app/src/stage/study_page.dart';
import 'package:kentron_app/src/stage/teclado_do_acorde.dart';
import 'package:material_ui/material_ui.dart';

import 'suporte/cifra_na_tela.dart';

late Directory _raizTemp;

class MotorDuble implements PlayerEngine {
  final StreamController<Duration> _posicao =
      StreamController<Duration>.broadcast();
  final StreamController<Duration?> _duracao =
      StreamController<Duration?>.broadcast();
  final StreamController<EstadoPlayer> _estado =
      StreamController<EstadoPlayer>.broadcast();

  final List<String> chamadas = <String>[];
  double ultimaVelocidade = 1.0;
  bool tocando = false;

  @override
  Future<void> abrir(String caminho) async => chamadas.add('abrir:$caminho');

  @override
  Future<void> tocar() async {
    tocando = true;
    chamadas.add('tocar');
  }

  @override
  Future<void> pausar() async {
    tocando = false;
    chamadas.add('pausar');
  }

  @override
  Future<void> buscar(Duration posicao) async =>
      chamadas.add('buscar:${posicao.inMilliseconds}');

  @override
  Future<void> definirVelocidade(double fator) async {
    ultimaVelocidade = fator;
    chamadas.add('vel:$fator');
  }

  @override
  Future<void> definirVolume(double volume) async =>
      chamadas.add('vol:$volume');

  @override
  Future<void> definirLoop(Duration? inicio, Duration? fim) async =>
      chamadas.add('loop:$inicio-$fim');

  @override
  Future<bool> definirPresenca({
    required bool ativa,
    required double db,
  }) async {
    chamadas.add('presenca:$ativa');
    return false;
  }

  void publicarPosicao(Duration quando) => _posicao.add(quando);

  void publicarDuracao(Duration quando) => _duracao.add(quando);

  @override
  Stream<Duration> get posicao => _posicao.stream;

  @override
  Stream<Duration?> get duracao => _duracao.stream;

  @override
  Stream<EstadoPlayer> get estado => _estado.stream;

  @override
  Future<void> liberar() async {
    await _posicao.close();
    await _duracao.close();
    await _estado.close();
  }
}

class CliqueDuble implements CliquePlayer {
  bool preparado = false;
  int toques = 0;

  @override
  Future<void> preparar() async => preparado = true;

  @override
  void tocar() => toques++;

  @override
  Future<void> liberar() async {}
}

Widget _app(
  List<MotorDuble> motores, {
  double? bpm = 96,
  CliquePlayer? clique,
  Stems? stems,
  MixarFoco? mixarFoco,
  Future<Stems> Function(String)? separarStems,
  Stream<ProgressoStems> Function(String)? separarStemsComProgresso,
  Future<bool> Function(String)? excluirStems,
  Future<bool> Function()? consumirSeparacaoInterrompida,
}) => KentronApp(
  locale: const Locale('pt'),
  home: StudyPage(
    raiz: _raizTemp.path,
    titulo: 'Espelhos Mágicos',
    mix: '/tmp/mix.wav',
    bpm: bpm,
    cliquePlayer: clique,
    stems: stems,
    mixarFoco: mixarFoco ?? _mixarFocoFalso,
    separarStems: separarStems ?? (_) async => _stemsFalsos(),
    separarStemsComProgresso:
        separarStemsComProgresso ??
        (caminho) async* {
          final stems = await (separarStems ?? (_) async => _stemsFalsos())(caminho);
          yield ProgressoStems(
            fracao: 1,
            etapa: EtapaSeparacao.concluida,
            stems: stems,
          );
        },
    consumirSeparacaoInterrompida:
        consumirSeparacaoInterrompida ?? () async => false,
    excluirStems: excluirStems ?? (_) async => false,
    criarEngine: (_) {
      final motor = MotorDuble();
      motores.add(motor);
      return motor;
    },
  ),
);

Stems _stemsFalsos() => const Stems(
  diretorio: '/tmp/stems/abc',
  voz: '/tmp/stems/abc/vocals.wav',
  bateria: '/tmp/stems/abc/drums.wav',
  baixo: '/tmp/stems/abc/bass.wav',
  outros: '/tmp/stems/abc/other.wav',
  guitarra: '/tmp/stems/abc/guitar.wav',
  piano: '/tmp/stems/abc/piano.wav',
  hashEntrada: 'a',
  hashModelo: 'b',
  separador: 'htdemucs_6s',
  cacheado: true,
);

Future<String> _mixarFocoFalso({
  required String mix,
  required Stems stems,
  required FocoDeEscuta foco,
}) async => '/tmp/foco-${idDoFocoDeEscuta(foco)}.wav';

TrechoAcorde _trecho(double inicio, double fim, String acorde) => TrechoAcorde(
  inicioS: inicio,
  fimS: fim,
  acorde: acorde,
  confianca: 1,
  origemTerca: 'template',
  diatonico: true,
  acordeAvancado: acorde,
  extensoes: const <ExtensaoResumo>[],
  micro: false,
);

List<NotaDoAcorde> _notasDe(String acorde) {
  final base = acorde.split('/').first;
  return switch (base) {
    'C' => const <NotaDoAcorde>[
      NotaDoAcorde(nota: 'C', grau: '1'),
      NotaDoAcorde(nota: 'E', grau: '3'),
      NotaDoAcorde(nota: 'G', grau: '5'),
    ],
    'G' => const <NotaDoAcorde>[
      NotaDoAcorde(nota: 'G', grau: '1'),
      NotaDoAcorde(nota: 'B', grau: '3'),
      NotaDoAcorde(nota: 'D', grau: '5'),
    ],
    'Bb' => const <NotaDoAcorde>[
      NotaDoAcorde(nota: 'Bb', grau: '1'),
      NotaDoAcorde(nota: 'D', grau: '3'),
      NotaDoAcorde(nota: 'F', grau: '5'),
    ],
    'F' => const <NotaDoAcorde>[
      NotaDoAcorde(nota: 'F', grau: '1'),
      NotaDoAcorde(nota: 'A', grau: '3'),
      NotaDoAcorde(nota: 'C', grau: '5'),
    ],
    _ => <NotaDoAcorde>[NotaDoAcorde(nota: base, grau: '1')],
  };
}

Future<List<AcordeComPosicoes>> _desenharFalso(
  List<String> acordes,
  List<double> aberturaHz,
) async => <AcordeComPosicoes>[
  for (final acorde in acordes)
    AcordeComPosicoes(
      acorde: acorde,
      raiz: acorde.split('/').first,
      sufixo: '',
      notas: _notasDe(acorde),
      posicoes: <PosicaoAcorde>[
        PosicaoAcorde(
          casas: Int32List.fromList(<int>[0, 0, 0, 2, 3, 2]),
          notas: const <String>['', '', '', '', '', ''],
          casaMin: 0,
          dedos: 3,
        ),
      ],
    ),
];

SongDetail _cifra() => const SongDetail(
  title: 'Agnus Dei',
  key: 'C',
  artist: 'David Quinlan',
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
);

Future<void> _tocarEm(WidgetTester tester, String chave) async {
  await tester.ensureVisible(find.byKey(Key(chave)));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(Key(chave)));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {
    _raizTemp = Directory.systemTemp.createTempSync('kentron-estudo-');
  });

  tearDown(() {
    if (_raizTemp.existsSync()) _raizTemp.deleteSync(recursive: true);
  });

  testWidgets('mostra a cifra da obra abaixo do transporte', (tester) async {
    // O dono: "quando eu vou para o modo estudo, o esperado era ter a cifra ali".
    final motores = <MotorDuble>[];
    await tester.pumpWidget(
      KentronApp(
        locale: const Locale('pt'),
        home: StudyPage(
          raiz: _raizTemp.path,
          titulo: 'Agnus Dei',
          mix: '/tmp/mix.wav',
          bpm: 144,
          cifra: _cifra(),
          criarEngine: (_) {
            final motor = MotorDuble();
            motores.add(motor);
            return motor;
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Verso'), findsOneWidget);
    expect(find.text('Santo, santo'), findsOneWidget);
    expect(
      acordesSobre(tester, 'Santo, santo'),
      <String>['C', 'G'],
      reason: 'o acorde sobre a sílaba',
    );
    expect(
      find.textContaining('{title:'),
      findsNothing,
      reason: 'nada de ChordPro cru',
    );
  });

  testWidgets('começa de onde parou e, ao sair, diz onde estava', (
    tester,
  ) async {
    Future<Duration?> sair(Duration parouEm) async {
      Duration? saida;
      final motor = MotorDuble();
      await tester.pumpWidget(
        KentronApp(
          locale: const Locale('pt'),
          home: StudyPage(
            raiz: _raizTemp.path,
            titulo: 'Rua da Estação',
            mix: '/tmp/mix.wav',
            criarEngine: (_) => motor,
            comecarEm: const Duration(seconds: 72),
            aoFechar: (onde) => saida = onde,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(motor.chamadas, contains('buscar:72000'));
      motor._duracao.add(const Duration(minutes: 3));
      await tester.pumpAndSettle();
      expect(
        tester.widget<Slider>(find.byType(Slider).first).value,
        closeTo(72 * 1000, 1),
        reason: 'a barra já mostra de onde vai tocar',
      );
      motor._posicao.add(parouEm);
      await tester.pumpAndSettle();
      await tester.pumpWidget(const SizedBox.shrink());
      return saida;
    }

    expect(
      await sair(const Duration(seconds: 95)),
      const Duration(seconds: 95),
    );
    // Quem ouviu até o fim volta ao começo.
    expect(await sair(const Duration(minutes: 3)), Duration.zero);
  });

  testWidgets('abre a gravação num player só', (tester) async {
    final motores = <MotorDuble>[];
    await tester.pumpWidget(_app(motores));
    await tester.pumpAndSettle();

    expect(motores.length, 1, reason: 'um player para o estudo');
    expect(motores.single.chamadas, contains('abrir:/tmp/mix.wav'));

    await tester.tap(find.byTooltip('Tocar'));
    await tester.pumpAndSettle();
    expect(motores.single.tocando, isTrue);
  });

  testWidgets('pausar e tocar de novo usam o mesmo player', (tester) async {
    final motores = <MotorDuble>[];
    await tester.pumpWidget(_app(motores));
    await tester.pumpAndSettle();
    final motor = motores.single;

    await tester.tap(find.byTooltip('Tocar'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Pausar'));
    await tester.pumpAndSettle();

    expect(motor.tocando, isFalse);
    expect(motor.chamadas.where((c) => c == 'tocar').length, 1);
  });

  testWidgets('o BPM manda na velocidade: o dobro vira 2,0×', (tester) async {
    final motores = <MotorDuble>[];
    await tester.pumpWidget(_app(motores, bpm: 96));
    await tester.pumpAndSettle();

    await _tocarEm(tester, 'estudo-andamento');
    await _tocarEm(tester, 'estudo-dobro');

    // 192 / 96 = 2,0 — o time-stretch preserva o tom
    expect(motores.single.ultimaVelocidade, 2.0);
    expect(find.text('192 BPM'), findsNWidgets(2), reason: 'player e painel');
    expect(find.text('200%'), findsOneWidget);

    await _tocarEm(tester, 'estudo-original');
    expect(motores.single.ultimaVelocidade, 1.0);
    expect(find.byKey(const Key('estudo-original')), findsNothing);
  });

  testWidgets('metade divide o andamento e a velocidade', (tester) async {
    final motores = <MotorDuble>[];
    await tester.pumpWidget(_app(motores, bpm: 96));
    await tester.pumpAndSettle();

    await _tocarEm(tester, 'estudo-andamento');
    await _tocarEm(tester, 'estudo-metade');

    expect(motores.single.ultimaVelocidade, 0.5);
    expect(find.text('48 BPM'), findsNWidgets(2));
  });

  testWidgets('o trecho é um botão: começo, fim, e a música inteira de novo', (tester) async {
    final motores = <MotorDuble>[];
    await tester.pumpWidget(_app(motores));
    await tester.pumpAndSettle();
    final motor = motores.single;
    motor.publicarPosicao(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Trecho'));
    await tester.pumpAndSettle();
    expect(find.text('Marcar fim'), findsOneWidget);
    // Voltou para antes do começo: o começo passa a ser ali.
    motor.publicarPosicao(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Marcar fim'));
    await tester.pumpAndSettle();
    motor.publicarPosicao(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Marcar fim'));
    await tester.pumpAndSettle();

    expect(find.text('0:01–0:04'), findsOneWidget);
    expect(
      motor.chamadas.where((c) => c.startsWith('loop:')).last,
      'loop:0:00:01.000000-0:00:04.000000',
    );
    await tester.tap(find.byTooltip('Tocar a música inteira de novo'));
    await tester.pumpAndSettle();
    expect(motor.chamadas.last, 'loop:null-null');
    expect(find.text('Trecho'), findsOneWidget);
  });

  testWidgets('o pulso mostra o BPM — e não desenha as batidas do compasso', (
    tester,
  ) async {
    // Decisão de 2026-12-02: enquanto o compasso não é indicável, as bolinhas
    // afirmavam 3/4, 4/4 ou 6/8. Fica um pulso regular e o número.
    final motores = <MotorDuble>[];
    await tester.pumpWidget(_app(motores, bpm: 96));
    await tester.pumpAndSettle();

    expect(find.text('96 BPM'), findsOneWidget);
    expect(find.byType(CircleAvatar), findsNothing);
  });

  testWidgets('o clique liga e prepara o player do metrônomo', (tester) async {
    final motores = <MotorDuble>[];
    final clique = CliqueDuble();
    await tester.pumpWidget(_app(motores, clique: clique));
    await tester.pumpAndSettle();

    await _tocarEm(tester, 'estudo-andamento');
    await _tocarEm(tester, 'estudo-clique');

    expect(clique.preparado, isTrue);
  });

  testWidgets('sem BPM, a tela não inventa andamento', (tester) async {
    final motores = <MotorDuble>[];
    await tester.pumpWidget(_app(motores, bpm: null));
    await tester.pumpAndSettle();

    expect(find.textContaining('BPM'), findsNothing);
    expect(find.byKey(const Key('estudo-andamento')), findsNothing);
    expect(find.byKey(const Key('estudo-ajustes')), findsNothing);
  });

  testWidgets('sem stems, avisa que toca a mix completa', (tester) async {
    final motores = <MotorDuble>[];
    await tester.pumpWidget(_app(motores));
    await tester.pumpAndSettle();

    expect(find.text('Mix completa'), findsOneWidget);
    await _tocarEm(tester, 'estudo-foco');
    expect(find.textContaining('Toca a gravação inteira.'), findsOneWidget);
    expect(find.byKey(const Key('estudo-foco-baixo')), findsNothing);
  });

  testWidgets('sem stems, o Estudo oferece separar e o foco aparece depois', (
    tester,
  ) async {
    final motores = <MotorDuble>[];
    final pedidos = <String>[];
    await tester.pumpWidget(
      _app(
        motores,
        separarStems: (caminho) async {
          pedidos.add(caminho);
          return _stemsFalsos();
        },
      ),
    );
    await tester.pumpAndSettle();
    await _tocarEm(tester, 'estudo-foco');
    await _tocarEm(tester, 'estudo-separar-stems');
    expect(pedidos, <String>['/tmp/mix.wav']);
    expect(find.byKey(const Key('estudo-foco-baixo')), findsOneWidget);
    expect(find.byKey(const Key('estudo-separar-stems')), findsNothing);
  });

  testWidgets('a tela não apaga enquanto o Estudo separa os stems', (
    tester,
  ) async {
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
    final separacao = StreamController<ProgressoStems>();
    await tester.pumpWidget(
      _app(<MotorDuble>[], separarStemsComProgresso: (_) => separacao.stream),
    );
    await tester.pumpAndSettle();
    await _tocarEm(tester, 'estudo-foco');
    await tester.ensureVisible(find.byKey(const Key('estudo-separar-stems')));
    await tester.pumpAndSettle();
    expect(pedidos, isEmpty);
    await tester.tap(find.byKey(const Key('estudo-separar-stems')));
    await tester.pump();
    expect(pedidos, <Object?>[true]);

    separacao.add(
      ProgressoStems(
        fracao: 1,
        etapa: EtapaSeparacao.concluida,
        stems: _stemsFalsos(),
      ),
    );
    await separacao.close();
    await tester.pumpAndSettle();
    expect(pedidos, <Object?>[true, false]);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets('separação interrompida avisa ao abrir o Estudo', (tester) async {
    var pendente = true;
    await tester.pumpWidget(
      _app(
        <MotorDuble>[],
        consumirSeparacaoInterrompida: () async {
          final valor = pendente;
          pendente = false;
          return valor;
        },
      ),
    );
    await tester.pumpAndSettle();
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

  testWidgets('exclui stems e separa novamente pelo Estudo, voltando à mix', (
    tester,
  ) async {
    File('${_raizTemp.path}/ajustes.json').writeAsStringSync(
      jsonEncode(<String, Object?>{chaveFocoDeEscuta: 'voz'}),
    );
    final motores = <MotorDuble>[];
    final ordem = <String>[];
    await tester.pumpWidget(
      _app(
        motores,
        stems: _stemsFalsos(),
        excluirStems: (caminho) async {
          ordem.add('excluir:$caminho');
          return true;
        },
        separarStems: (caminho) async {
          ordem.add('separar:$caminho');
          return _stemsFalsos();
        },
      ),
    );
    await tester.pumpAndSettle();
    final motor = motores.single;
    expect(motor.chamadas, contains('abrir:/tmp/foco-voz.wav'));

    await tester.tap(find.byKey(const Key('estudo-mais')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('estudo-excluir-e-separar-stems')));
    await tester.pumpAndSettle();
    expect(find.text('Excluir stems?'), findsOneWidget);
    await tester.tap(find.byKey(const Key('confirmar-excluir-stems')));
    await tester.pumpAndSettle();

    expect(ordem, <String>['excluir:/tmp/mix.wav', 'separar:/tmp/mix.wav']);
    // Quem estava no foco volta à mix antes de os stems serem apagados.
    expect(motor.chamadas, contains('abrir:/tmp/mix.wav'));
    expect(find.text('Mix completa'), findsOneWidget);
  });

  testWidgets('o que apaga os stems fica no menu, longe da cifra', (
    tester,
  ) async {
    // 590 é celular (menos de 600) com folga para as letras largas do teste.
    for (final largura in <double>[590, 1440]) {
      tester.view.physicalSize = Size(largura, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(_app(<MotorDuble>[], stems: _stemsFalsos()));
      await tester.pumpAndSettle();
      expect(find.textContaining('Excluir stems'), findsNothing);
      expect(find.byTooltip('Excluir stems'), findsNothing);
      await tester.tap(find.byKey(const Key('estudo-mais')));
      await tester.pumpAndSettle();
      expect(find.textContaining('Excluir stems'), findsNWidgets(2));
      await tester.tapAt(const Offset(5, 890));
      await tester.pumpAndSettle();
    }
    // Sem stems não há o que apagar, nem menu.
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(_app(<MotorDuble>[]));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('estudo-mais')), findsNothing);
  });

  testWidgets('excluir stems sem separar remove o foco e mostra separar', (
    tester,
  ) async {
    final motores = <MotorDuble>[];
    await tester.pumpWidget(
      _app(
        motores,
        stems: _stemsFalsos(),
        excluirStems: (_) async => true,
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('estudo-mais')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('estudo-excluir-stems')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('confirmar-excluir-stems')));
    await tester.pumpAndSettle();
    await _tocarEm(tester, 'estudo-foco');
    expect(find.byKey(const Key('estudo-foco-baixo')), findsNothing);
    expect(find.byKey(const Key('estudo-separar-stems')), findsOneWidget);
  });

  testWidgets('com stems, o foco destaca o stem escolhido sem trocar de player', (
    tester,
  ) async {
    final motores = <MotorDuble>[];
    final chamadas = <FocoDeEscuta>[];
    await tester.pumpWidget(
      _app(
        motores,
        stems: _stemsFalsos(),
        mixarFoco: ({required mix, required stems, required foco}) async {
          chamadas.add(foco);
          return '/tmp/foco-${idDoFocoDeEscuta(foco)}.wav';
        },
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Mix completa'), findsOneWidget);
    await _tocarEm(tester, 'estudo-foco');
    for (final nome in <String>[
      'Bateria', 'Baixo', 'Voz', 'Violão / Guitarra', 'Teclado', 'Outros', //
    ]) {
      expect(find.text(nome), findsOneWidget, reason: 'as sete em 1 toque');
    }
    expect(find.text('Mix completa'), findsNWidgets(2));
    await _tocarEm(tester, 'estudo-foco-baixo');

    expect(chamadas, <FocoDeEscuta>[FocoDeEscuta.baixo]);
    expect(motores.length, 1, reason: 'um player só, mesmo trocando o foco');
    expect(motores.single.chamadas, contains('abrir:/tmp/foco-baixo.wav'));
    expect(find.text('Baixo'), findsNWidgets(2), reason: 'escrito e marcado');
    expect(find.textContaining('O escolhido fica na frente'), findsOneWidget);
    final json =
        jsonDecode(File('${_raizTemp.path}/ajustes.json').readAsStringSync())
            as Map<String, dynamic>;
    expect(json[chaveFocoDeEscuta], 'baixo');
  });

  testWidgets('o foco salvo abre o mixdown no arranque', (tester) async {
    File('${_raizTemp.path}/ajustes.json').writeAsStringSync(
      jsonEncode(<String, Object?>{chaveFocoDeEscuta: 'voz'}),
    );
    final motores = <MotorDuble>[];
    await tester.pumpWidget(_app(motores, stems: _stemsFalsos()));
    await tester.pumpAndSettle();

    expect(motores.single.chamadas, contains('abrir:/tmp/foco-voz.wav'));
    expect(find.text('Voz'), findsOneWidget, reason: 'sem abrir nada');
  });

  testWidgets('ao trocar o foco, mantém posição e velocidade do player', (
    tester,
  ) async {
    final motores = <MotorDuble>[];
    await tester.pumpWidget(_app(motores, stems: _stemsFalsos()));
    await tester.pumpAndSettle();
    final motor = motores.single;
    motor.publicarPosicao(const Duration(seconds: 2));
    await tester.pumpAndSettle();

    await _tocarEm(tester, 'estudo-foco');
    await _tocarEm(tester, 'estudo-foco-bateria');

    final chamadas = motor.chamadas;
    final abertura = chamadas.indexOf('abrir:/tmp/foco-bateria.wav');
    expect(abertura, greaterThan(-1));
    expect(
      chamadas.sublist(abertura),
      containsAll(<String>['buscar:2000', 'vel:1.0']),
    );
  });

  testWidgets('mostra o acorde de agora e o que vem pelo tempo do motor', (
    tester,
  ) async {
    final motores = <MotorDuble>[];
    await tester.pumpWidget(
      KentronApp(
        locale: const Locale('pt'),
        home: StudyPage(
          raiz: _raizTemp.path,
          titulo: 'Agnus Dei',
          mix: '/tmp/mix.wav',
          acordes: <TrechoAcorde>[_trecho(0, 4, 'Dm'), _trecho(4, 8, 'Bb')],
          desenhar: _desenharFalso,
          criarEngine: (_) {
            final motor = MotorDuble();
            motores.add(motor);
            return motor;
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Dm'), findsWidgets, reason: 'o acorde do segundo 0');
    expect(find.text('agora'), findsOneWidget);
    expect(find.text('em 4,0 s'), findsOneWidget);

    motores.first.publicarPosicao(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(find.text('Bb'), findsWidgets, reason: 'o acorde andou no tempo');
  });

  testWidgets('nome de acorde comprido cabe na faixa em 360 px', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    File('${_raizTemp.path}/ajustes.json').writeAsStringSync(
      '{"sistema":"latin"}',
    );
    addTearDown(File('${_raizTemp.path}/ajustes.json').deleteSync);
    await tester.pumpWidget(
      KentronApp(
        locale: const Locale('pt'),
        home: StudyPage(
          raiz: _raizTemp.path,
          titulo: 'Agnus Dei',
          mix: '/tmp/mix.wav',
          acordes: <TrechoAcorde>[
            _trecho(0, 12, 'F#m7(b5)/C#'),
            _trecho(12, 24, 'Gb7M(#11)/Bb'),
          ],
          desenhar: _desenharFalso,
          criarEngine: (_) => MotorDuble(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Solb7M(#11)/Sib'), findsOneWidget);
    expect(find.text('em 12,0 s'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('acorde que a cifra não escreve aparece entre parênteses', (
    tester,
  ) async {
    late MotorDuble motor;
    await tester.pumpWidget(
      KentronApp(
        locale: const Locale('pt'),
        home: StudyPage(
          raiz: _raizTemp.path,
          titulo: 'Agnus Dei',
          mix: '/tmp/mix.wav',
          cifra: _cifra(),
          acordes: <TrechoAcorde>[
            _trecho(0, 4, 'C'),
            _trecho(4, 8, 'G'),
            _trecho(8, 28, 'E'),
          ],
          desenhar: _desenharFalso,
          criarEngine: (_) => motor = MotorDuble(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    motor.publicarPosicao(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(find.text('(E)'), findsOneWidget);
    expect(find.text('em 3,0 s'), findsOneWidget);
    expect(find.byTooltip('Não está na cifra: vem da gravação'), findsOneWidget);

    motor.publicarPosicao(const Duration(seconds: 10));
    await tester.pumpAndSettle();
    expect(find.text('(E)'), findsOneWidget);
  });

  testWidgets(
    'estudo guiado mostra diagramas e recarrega por afinação e capotraste',
    (tester) async {
      tester.view.physicalSize = const Size(1000, 2000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final motores = <MotorDuble>[];
      final chamadas = <({List<String> acordes, List<double> aberturas})>[];
      Future<List<AcordeComPosicoes>> desenhar(
        List<String> acordes,
        List<double> aberturas,
      ) async {
        chamadas.add((
          acordes: <String>[...acordes],
          aberturas: <double>[...aberturas],
        ));
        return _desenharFalso(acordes, aberturas);
      }

      await tester.pumpWidget(
        KentronApp(
          locale: const Locale('pt'),
          home: StudyPage(
            raiz: _raizTemp.path,
            titulo: 'Agnus Dei',
            mix: '/tmp/mix.wav',
            bpm: 96,
            cifra: _cifra(),
            acordes: <TrechoAcorde>[_trecho(0, 4, 'C'), _trecho(4, 8, 'G')],
            desenhar: desenhar,
            criarEngine: (_) {
              final motor = MotorDuble();
              motores.add(motor);
              return motor;
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Diagramas dos acordes'), findsOneWidget);
      expect(find.byType(DiagramaDoBraco), findsNWidgets(2));
      expect(chamadas.single.acordes, <String>['C', 'G']);

      await tester.tap(find.byKey(const Key('estudo-afinacao')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Drop D').last);
      await tester.pumpAndSettle();
      expect(chamadas.last.aberturas.first, closeTo(73.416, 0.01));
      await tester.tap(find.byKey(const Key('estudo-afinacao')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('DADGAD / open').last);
      await tester.pumpAndSettle();
      expect(chamadas.last.aberturas.last, closeTo(293.665, 0.01));

      await tester.tap(find.byKey(const Key('estudo-capotraste')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('2').last);
      await tester.pumpAndSettle();
      expect(chamadas.last.acordes, <String>['Bb', 'F']);
      expect(find.text('forma Bb'), findsOneWidget);
      expect(
        find.textContaining('forma relativa ao capotraste'),
        findsOneWidget,
      );
    },
  );

  testWidgets('o acorde ativo destaca na cifra e o conteúdo rola até a linha', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1000, 600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final motores = <MotorDuble>[];
    final linhas = List<SongLine>.generate(
      25,
      (i) => SongLine(
        text: 'linha $i',
        chords: <ChordMark>[ChordMark(position: 0, chord: i == 20 ? 'G' : 'C')],
      ),
    );
    final cifra = SongDetail(
      title: 'Longa',
      sections: <SongSection>[SongSection(name: 'Verso', lines: linhas)],
      core: 'teste',
    );
    final acordes = <TrechoAcorde>[
      for (var i = 0; i < 25; i++)
        _trecho(i.toDouble(), i + 1.0, i == 20 ? 'G' : 'C'),
    ];
    await tester.pumpWidget(
      KentronApp(
        locale: const Locale('pt'),
        home: StudyPage(
          raiz: _raizTemp.path,
          titulo: 'Longa',
          mix: '/tmp/mix.wav',
          bpm: 96,
          cifra: cifra,
          acordes: acordes,
          desenhar: _desenharFalso,
          criarEngine: (_) {
            final motor = MotorDuble();
            motores.add(motor);
            return motor;
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    final rolagem = tester.widget<SingleChildScrollView>(
      find.byKey(const Key('estudo-conteudo')),
    );
    expect(rolagem.controller!.offset, 0);

    await tester.tap(find.byTooltip('Tocar'));
    await tester.pumpAndSettle();
    motores.single.publicarPosicao(
      const Duration(seconds: 20, milliseconds: 500),
    );
    await tester.pump();
    await tester.pumpAndSettle();

    expect(rolagem.controller!.offset, greaterThan(0));
    final naCifra = find.descendant(
      of: find.byType(CifraRenderizada),
      matching: find.text('G'),
    );
    expect(tester.widget<Text>(naCifra).style?.backgroundColor, isNotNull);
    expect(
      tester
          .getRect(find.byKey(const Key('estudo-conteudo')))
          .contains(tester.getCenter(naCifra)),
      isTrue,
      reason: 'a linha do acorde que soa está à vista',
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('estudo-diagrama-ativo')),
        matching: find.text('G'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('contagem de um compasso toca antes de retomar o loop', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1000, 1200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final motores = <MotorDuble>[];
    final clique = CliqueDuble();
    await tester.pumpWidget(_app(motores, bpm: 120, clique: clique));
    await tester.pumpAndSettle();
    final motor = motores.single;

    motor.publicarPosicao(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Trecho'));
    await tester.pumpAndSettle();
    motor.publicarPosicao(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Marcar fim'));
    await tester.pumpAndSettle();

    await _tocarEm(tester, 'estudo-andamento');
    await _tocarEm(tester, 'estudo-clique');
    expect(clique.preparado, isTrue);

    await tester.tap(find.byTooltip('Tocar'));
    await tester.pump();
    expect(find.byKey(const Key('estudo-contagem')), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(const Key('estudo-contagem'))).data,
      '4',
    );
    expect(motor.tocando, isFalse);
    expect(clique.toques, 1);

    await tester.pump(const Duration(milliseconds: 500));
    expect(
      tester.widget<Text>(find.byKey(const Key('estudo-contagem'))).data,
      '3',
    );
    expect(clique.toques, 2);
    expect(motor.tocando, isFalse);
    expect(motor.chamadas.contains('tocar'), isFalse);

    await tester.pump(const Duration(milliseconds: 1500));
    await tester.pump();
    expect(find.byKey(const Key('estudo-contagem')), findsNothing);
    expect(motor.tocando, isTrue);
    expect(clique.toques, 4);
  });

  testWidgets(
    'teclado mostra as notas escritas; ocultar esconde o desenho e o violão volta com o capotraste',
    (tester) async {
      tester.view.physicalSize = const Size(1000, 2000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final motores = <MotorDuble>[];
      final chamadas = <({List<String> acordes, List<double> aberturas})>[];
      Future<List<AcordeComPosicoes>> desenhar(
        List<String> acordes,
        List<double> aberturas,
      ) async {
        chamadas.add((
          acordes: <String>[...acordes],
          aberturas: <double>[...aberturas],
        ));
        return _desenharFalso(acordes, aberturas);
      }

      await tester.pumpWidget(
        KentronApp(
          locale: const Locale('pt'),
          home: StudyPage(
            raiz: _raizTemp.path,
            titulo: 'Agnus Dei',
            mix: '/tmp/mix.wav',
            bpm: 96,
            cifra: _cifra(),
            acordes: <TrechoAcorde>[_trecho(0, 4, 'C'), _trecho(4, 8, 'G')],
            desenhar: desenhar,
            criarEngine: (_) {
              final motor = MotorDuble();
              motores.add(motor);
              return motor;
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(DiagramaDoBraco), findsNWidgets(2));
      expect(find.byKey(const Key('estudo-visao')), findsOneWidget);
      expect(find.byKey(const Key('estudo-afinacao')), findsOneWidget);
      expect(find.byKey(const Key('estudo-capotraste')), findsOneWidget);
      expect(find.text('Violão'), findsOneWidget);
      expect(find.text('Não'), findsOneWidget);

      // Capotraste em 2: o violão recebe as formas Bb/F.
      await tester.tap(find.byKey(const Key('estudo-capotraste')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('2').last);
      await tester.pumpAndSettle();
      expect(chamadas.last.acordes, <String>['Bb', 'F']);
      expect(find.text('forma Bb'), findsOneWidget);

      // Teclado: volta ao acorde escrito (concert), sem afinação/capotraste.
      await tester.tap(find.byKey(const Key('estudo-visao')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Teclado').last);
      await tester.pumpAndSettle();
      expect(find.byType(TecladoDoAcorde), findsNWidgets(2));
      expect(find.byType(DiagramaDoBraco), findsNothing);
      expect(chamadas.last.acordes, <String>['C', 'G']);
      expect(find.byKey(const Key('estudo-afinacao')), findsNothing);
      expect(find.byKey(const Key('estudo-capotraste')), findsNothing);
      expect(find.text('forma Bb'), findsNothing);
      expect(find.text('C · E · G'), findsOneWidget);
      expect(find.text('G · B · D'), findsOneWidget);
      expect(
        find.textContaining('afinação e capotraste valem para o violão'),
        findsOneWidget,
      );

      // Ocultar: some o desenho (violão ou teclado), mas a escolha fica.
      await tester.tap(find.byKey(const Key('estudo-visao')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ocultar').last);
      await tester.pumpAndSettle();
      expect(find.text('Diagramas dos acordes'), findsOneWidget);
      expect(find.byType(TecladoDoAcorde), findsNothing);
      expect(find.byType(DiagramaDoBraco), findsNothing);
      expect(find.byKey(const Key('estudo-afinacao')), findsNothing);
      expect(find.text('C · E · G'), findsNothing);

      // Voltar ao violão restaura o capotraste e a forma anterior.
      await tester.tap(find.byKey(const Key('estudo-visao')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Violão').last);
      await tester.pumpAndSettle();
      expect(find.byType(DiagramaDoBraco), findsNWidgets(2));
      expect(chamadas.last.acordes, <String>['Bb', 'F']);
      expect(find.byKey(const Key('estudo-capotraste')), findsOneWidget);
      expect(find.byKey(const Key('estudo-afinacao')), findsOneWidget);
      expect(find.text('forma Bb'), findsOneWidget);
    },
  );

  testWidgets('palhetada acompanha o pulso do player e acende o golpe atual', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1000, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final motores = <MotorDuble>[];
    await tester.pumpWidget(
      KentronApp(
        locale: const Locale('pt'),
        home: StudyPage(
          raiz: _raizTemp.path,
          titulo: 'Agnus Dei',
          mix: '/tmp/mix.wav',
          bpm: 120,
          cifra: const SongDetail(
            title: 'Agnus Dei',
            time: '4/4',
            sections: <SongSection>[],
            core: 'teste',
          ),
          criarEngine: (_) {
            final motor = MotorDuble();
            motores.add(motor);
            return motor;
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    // Só para quem liga, nos ajustes.
    expect(find.byKey(const ValueKey<String>('palhetada-slot-0')), findsNothing);
    await _tocarEm(tester, 'estudo-ajustes');
    await _tocarEm(tester, 'estudo-palhetada-mostrar');
    expect(find.byKey(const ValueKey<String>('palhetada-slot-0')), findsOneWidget);
    expect(find.byKey(const Key('palhetada-ativa')), findsNothing);

    await tester.tap(find.byTooltip('Tocar'));
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byKey(const ValueKey<String>('palhetada-slot-0')),
        matching: find.byKey(const Key('palhetada-ativa')),
      ),
      findsOneWidget,
    );

    motores.single.publicarPosicao(const Duration(milliseconds: 250));
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byKey(const ValueKey<String>('palhetada-slot-1')),
        matching: find.byKey(const Key('palhetada-ativa')),
      ),
      findsOneWidget,
    );
  });

  testWidgets(
    'os três seletores ficam numa linha só e o capotraste usa Não e o traste',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final motores = <MotorDuble>[];
      await tester.pumpWidget(
        KentronApp(
          locale: const Locale('pt'),
          home: StudyPage(
            raiz: _raizTemp.path,
            titulo: 'Compacto',
            mix: '/tmp/mix.wav',
            bpm: 96,
            cifra: _cifra(),
            acordes: <TrechoAcorde>[_trecho(0, 4, 'C'), _trecho(4, 8, 'G')],
            desenhar: _desenharFalso,
            criarEngine: (_) {
              final motor = MotorDuble();
              motores.add(motor);
              return motor;
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      await _tocarEm(tester, 'estudo-ajustes');

      final visao = tester.getTopLeft(find.byKey(const Key('estudo-visao')));
      final afinacao = tester.getTopLeft(
        find.byKey(const Key('estudo-afinacao')),
      );
      final capo = tester.getTopLeft(
        find.byKey(const Key('estudo-capotraste')),
      );
      expect(afinacao.dy, closeTo(visao.dy, 0.1));
      expect(capo.dy, closeTo(visao.dy, 0.1));
      expect(afinacao.dx, greaterThan(visao.dx));
      expect(capo.dx, greaterThan(afinacao.dx));

      await tester.tap(find.byKey(const Key('estudo-capotraste')));
      await tester.pumpAndSettle();
      expect(find.text('Não'), findsWidgets);
      expect(find.text('1'), findsOneWidget);
      expect(find.text('7'), findsOneWidget);
      await tester.tap(find.text('2').last);
      await tester.pumpAndSettle();
      expect(find.text('2'), findsOneWidget);
    },
  );

  testWidgets(
    'carrega visão, afinação, capotraste e palhetada do ajustes.json',
    (tester) async {
      tester.view.physicalSize = const Size(1000, 1800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      File('${_raizTemp.path}/ajustes.json').writeAsStringSync(
        jsonEncode(<String, Object?>{
          'idioma': 'pt',
          chaveVisaoDoEstudo: 'violao',
          chaveAfinacaoDoEstudo: 'dadgad',
          chaveCapotrasteDoEstudo: 3,
          chavePalhetadaDoEstudo: 'alternate',
          chaveMostrarPalhetada: true,
        }),
      );
      final motores = <MotorDuble>[];
      final chamadas = <({List<String> acordes, List<double> aberturas})>[];
      Future<List<AcordeComPosicoes>> desenhar(
        List<String> acordes,
        List<double> aberturas,
      ) async {
        chamadas.add((
          acordes: <String>[...acordes],
          aberturas: <double>[...aberturas],
        ));
        return _desenharFalso(acordes, aberturas);
      }

      await tester.pumpWidget(
        KentronApp(
          locale: const Locale('pt'),
          home: StudyPage(
            raiz: _raizTemp.path,
            titulo: 'Agnus Dei',
            mix: '/tmp/mix.wav',
            bpm: 96,
            cifra: _cifra(),
            acordes: <TrechoAcorde>[_trecho(0, 4, 'C'), _trecho(4, 8, 'G')],
            desenhar: desenhar,
            criarEngine: (_) {
              final motor = MotorDuble();
              motores.add(motor);
              return motor;
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(chamadas.last.acordes, <String>[
        'A',
        'E',
      ], reason: 'capo 3 nas formas');
      expect(
        chamadas.last.aberturas.first,
        closeTo(73.416, 0.01),
        reason: 'DADGAD',
      );
      expect(find.text('DADGAD / open'), findsOneWidget);
      expect(find.text('3'), findsOneWidget);
      expect(find.text('Alternado'), findsOneWidget);
    },
  );

  testWidgets(
    'mudar preferências grava preservando o resto e reabre com elas',
    (tester) async {
      tester.view.physicalSize = const Size(1000, 1800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      File(
        '${_raizTemp.path}/ajustes.json',
      ).writeAsStringSync('{"idioma":"pt"}');

      StudyPage pagina(List<MotorDuble> motores) => StudyPage(
        raiz: _raizTemp.path,
        titulo: 'Agnus Dei',
        mix: '/tmp/mix.wav',
        bpm: 96,
        cifra: _cifra(),
        acordes: <TrechoAcorde>[_trecho(0, 4, 'C'), _trecho(4, 8, 'G')],
        desenhar: _desenharFalso,
        criarEngine: (_) {
          final motor = MotorDuble();
          motores.add(motor);
          return motor;
        },
      );

      await tester.pumpWidget(
        KentronApp(locale: const Locale('pt'), home: pagina(<MotorDuble>[])),
      );
      await tester.pumpAndSettle();

      await _tocarEm(tester, 'estudo-palhetada-mostrar');
      await _tocarEm(tester, 'estudo-palhetada-alternate');
      await tester.ensureVisible(find.byKey(const Key('estudo-visao')));

      await tester.tap(find.byKey(const Key('estudo-afinacao')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Drop D').last);
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('estudo-capotraste')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('2').last);
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('estudo-visao')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ocultar').last);
      await tester.pumpAndSettle();

      final gravado =
          jsonDecode(File('${_raizTemp.path}/ajustes.json').readAsStringSync())
              as Map<String, dynamic>;
      expect(gravado['idioma'], 'pt', reason: 'outras chaves preservadas');
      expect(gravado[chaveVisaoDoEstudo], 'oculto');
      expect(gravado[chaveAfinacaoDoEstudo], 'drop_d');
      expect(gravado[chaveCapotrasteDoEstudo], 2);
      expect(gravado[chavePalhetadaDoEstudo], 'alternate');
      expect(gravado[chaveMostrarPalhetada], isTrue);

      // Reabre o Estudo sobre o mesmo arquivo: as escolhas voltam.
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        KentronApp(locale: const Locale('pt'), home: pagina(<MotorDuble>[])),
      );
      await tester.pumpAndSettle();
      expect(find.text('Ocultar'), findsNothing, reason: 'nem o painel abre');
      await _tocarEm(tester, 'estudo-ajustes');
      expect(find.text('Ocultar'), findsOneWidget);
      expect(find.byType(DiagramaDoBraco), findsNothing);

      await tester.tap(find.byKey(const Key('estudo-visao')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Violão').last);
      await tester.pumpAndSettle();
      expect(find.text('Drop D'), findsOneWidget);
      expect(find.text('2'), findsOneWidget);
      expect(find.text('Alternado'), findsOneWidget);
      expect(find.byType(DiagramaDoBraco), findsNWidgets(2));
    },
  );

  testWidgets(
    'falha ao gravar preferência avisa na tela e não desfaz a escolha',
    (tester) async {
      tester.view.physicalSize = const Size(1000, 1800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final bloqueio = File('${_raizTemp.path}/bloqueio')
        ..writeAsStringSync('não é diretório');
      final motores = <MotorDuble>[];
      await tester.pumpWidget(
        KentronApp(
          locale: const Locale('pt'),
          home: StudyPage(
            raiz: bloqueio.path,
            titulo: 'Agnus Dei',
            mix: '/tmp/mix.wav',
            bpm: 96,
            cifra: _cifra(),
            acordes: <TrechoAcorde>[_trecho(0, 4, 'C'), _trecho(4, 8, 'G')],
            desenhar: _desenharFalso,
            criarEngine: (_) {
              final motor = MotorDuble();
              motores.add(motor);
              return motor;
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('estudo-visao')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ocultar').last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(
        find.textContaining(
          'Não foi possível salvar as preferências do estudo',
        ),
        findsOneWidget,
      );
      expect(
        find.byType(DiagramaDoBraco),
        findsNothing,
        reason: 'vale nesta sessão',
      );
      await tester.pumpWidget(const SizedBox());
    },
  );
  testWidgets(
    'relatório com repetições não joga a cifra para o fim no começo da música',
    (tester) async {
      tester.view.physicalSize = const Size(1000, 600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final motores = <MotorDuble>[];
      const padrao = <String>['C', 'G', 'Am', 'F'];
      final linhas = List<SongLine>.generate(
        36,
        (i) => SongLine(
          text: 'linha $i',
          chords: <ChordMark>[
            ChordMark(position: 0, chord: padrao[i % padrao.length]),
          ],
        ),
      );
      final cifra = SongDetail(
        title: 'Repetitiva',
        sections: <SongSection>[SongSection(name: 'Verso', lines: linhas)],
        core: 'teste',
      );
      // Cada acorde aparece em DOIS trechos consecutivos no relatório (como o
      // motor devolve), e a cifra tem uma marca por acorde. O cursor antigo
      // consumia duas marcas por acorde e chegava ao fim na metade da música.
      final acordes = <TrechoAcorde>[
        for (var i = 0; i < 72; i++)
          _trecho(i.toDouble(), i + 1.0, padrao[(i ~/ 2) % padrao.length]),
      ];
      await tester.pumpWidget(
        KentronApp(
          locale: const Locale('pt'),
          home: StudyPage(
            raiz: _raizTemp.path,
            titulo: 'Repetitiva',
            mix: '/tmp/mix.wav',
            bpm: 96,
            cifra: cifra,
            acordes: acordes,
            desenhar: _desenharFalso,
            criarEngine: (_) {
              final motor = MotorDuble();
              motores.add(motor);
              return motor;
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      final rolagem = tester.widget<SingleChildScrollView>(
        find.byKey(const Key('estudo-conteudo')),
      );
      await tester.tap(find.byTooltip('Tocar'));
      await tester.pumpAndSettle();
      motores.single.publicarPosicao(const Duration(seconds: 36));
      await tester.pump();
      await tester.pumpAndSettle();
      final maximo = rolagem.controller!.position.maxScrollExtent;
      expect(maximo, greaterThan(0));
      expect(rolagem.controller!.offset, greaterThan(0));
      expect(
        rolagem.controller!.offset,
        lessThan(maximo * 0.85),
        reason: '36 s de 72 s não pode estar no fim da cifra',
      );
    },
  );

  Future<MotorDuble> abrir(
    WidgetTester tester,
    Size tamanho, {
    double texto = 1,
    Stems? stems,
  }) async {
    tester.view.physicalSize = tamanho;
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = texto;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final motor = MotorDuble();
    await tester.pumpWidget(
      KentronApp(
        locale: const Locale('pt'),
        home: StudyPage(
          raiz: _raizTemp.path,
          titulo: 'Rua da Estação',
          mix: '/tmp/mix.wav',
          bpm: 96,
          cifra: _cifra(),
          stems: stems,
          mixarFoco: _mixarFocoFalso,
          consumirSeparacaoInterrompida: () async => false,
          acordes: <TrechoAcorde>[_trecho(0, 40, 'C'), _trecho(40, 80, 'G')],
          desenhar: _desenharFalso,
          criarEngine: (_) => motor,
        ),
      ),
    );
    await tester.pumpAndSettle();
    motor.publicarDuracao(const Duration(minutes: 3));
    motor.publicarPosicao(const Duration(seconds: 47));
    await tester.pumpAndSettle();
    return motor;
  }

  double alturaDaCifra(WidgetTester tester) =>
      tester.getSize(find.byKey(const Key('estudo-conteudo'))).height;

  testWidgets('a cifra fica com a tela, e o player embaixo dela', (
    tester,
  ) async {
    for (final (tamanho, parte) in <(Size, double)>[
      (const Size(393, 851), .65),
      (const Size(375, 667), .55),
    ]) {
      await abrir(tester, tamanho, stems: _stemsFalsos());
      expect(
        alturaDaCifra(tester) / tamanho.height,
        greaterThanOrEqualTo(parte),
        reason: '$tamanho',
      );
      expect(
        tester.getTopLeft(find.byType(PlayerDoEstudo)).dy,
        greaterThan(tester.getCenter(find.text('Santo, santo')).dy),
      );
      expect(find.text('0:47'), findsOneWidget);
      expect(find.text('3:00'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    }
  });

  testWidgets('voltar e avançar 5 segundos, sem sair da música', (
    tester,
  ) async {
    final motor = await abrir(tester, const Size(375, 667));
    for (final chave in <String>['estudo-voltar-5', 'estudo-avancar-5']) {
      final alvo = tester.getSize(find.byKey(Key(chave)));
      expect(alvo.shortestSide, greaterThanOrEqualTo(48));
    }
    await tester.tap(find.byKey(const Key('estudo-voltar-5')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('estudo-voltar-5')));
    await tester.pumpAndSettle();
    expect(
      motor.chamadas.where((c) => c.startsWith('buscar:')),
      <String>['buscar:42000', 'buscar:37000'],
      reason: 'dois toques seguidos somam',
    );
    motor.publicarPosicao(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('estudo-voltar-5')));
    await tester.pumpAndSettle();
    expect(motor.chamadas.last, 'buscar:0');
    motor.publicarPosicao(const Duration(minutes: 2, seconds: 58));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('estudo-avancar-5')));
    await tester.pumpAndSettle();
    expect(motor.chamadas.last, 'buscar:180000');
  });

  testWidgets('o painel não cobre o player nem a cifra, e o Voltar o fecha', (
    tester,
  ) async {
    const tamanho = Size(375, 667);
    final motor = await abrir(tester, tamanho, stems: _stemsFalsos());
    for (final chave in <String>[
      'estudo-foco',
      'estudo-andamento',
      'estudo-ajustes',
    ]) {
      await tester.tap(find.byKey(Key(chave)));
      await tester.pumpAndSettle();
      final painel = find.byType(PainelDoEstudo);
      expect(
        tester.getSize(painel).height,
        lessThanOrEqualTo(tamanho.height * .4),
      );
      expect(alturaDaCifra(tester), greaterThan(120));
      expect(find.text('Santo, santo').hitTestable(), findsOneWidget);
      await tester.tap(find.byKey(const Key('estudo-tocar')));
      await tester.pumpAndSettle();
      expect(motor.tocando, isTrue, reason: 'o player segue à mão');
      await tester.tap(find.byKey(const Key('estudo-tocar')));
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(painel, findsNothing);
      expect(find.byType(StudyPage), findsOneWidget);
    }
  });

  testWidgets('na tela larga os diagramas ficam ao lado da cifra', (
    tester,
  ) async {
    await abrir(tester, const Size(1440, 900));
    final cifra = tester.getRect(find.byKey(const Key('estudo-conteudo')));
    final painel = tester.getRect(find.byType(PainelDoEstudo));
    expect(painel.left, greaterThanOrEqualTo(cifra.right));
    expect(find.byKey(const Key('estudo-diagrama-ativo')), findsOneWidget);
    expect(cifra.height / 900, greaterThan(.7));
    await _tocarEm(tester, 'estudo-painel-fechar');
    expect(tester.getSize(find.byKey(const Key('estudo-conteudo'))).width, 1440);
  });

  testWidgets('a 200% e em 360 px nada estoura, com ou sem painel', (
    tester,
  ) async {
    await abrir(tester, const Size(360, 740), texto: 2, stems: _stemsFalsos());
    for (final chave in <String>[
      'estudo-foco',
      'estudo-andamento',
      'estudo-ajustes',
    ]) {
      await tester.tap(find.byKey(Key(chave)));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: chave);
    }
  });
}
