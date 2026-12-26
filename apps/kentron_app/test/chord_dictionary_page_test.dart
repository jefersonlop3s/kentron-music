//! O dicionário (E-005 F5.2, E-016 F5.3): um acorde por vez, com as notas na
//! grafia da cifra, o som, o desenho do motor e a afinação em linha própria.

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/main.dart';
import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/chord_dictionary_page.dart';
import 'package:kentron_app/src/stage/glossario_page.dart';
import 'package:kentron_app/src/stage/som_do_acorde.dart';
import 'package:kentron_app/src/stage/teclado_do_acorde.dart';
import 'package:material_ui/material_ui.dart';

import 'suporte/motor_duble.dart';
import 'suporte/palco_de_teste.dart';

const _notasDeRe = <NotaDoAcorde>[
  NotaDoAcorde(nota: 'D', grau: '1'),
  NotaDoAcorde(nota: 'F#', grau: '3'),
  NotaDoAcorde(nota: 'A', grau: '5'),
];

PosicaoAcorde _posicao(List<int> casas, {PestanaAcorde? pestana}) =>
    PosicaoAcorde(
      casas: Int32List.fromList(casas),
      notas: const <String>['F#2', 'A2', 'D3', 'A3', 'D4', 'F#4'],
      pestana: pestana,
      casaMin: 1,
      dedos: 3,
    );

final _acordes = <AcordeComPosicoes>[
  AcordeComPosicoes(
    acorde: 'D/F#',
    raiz: 'D',
    sufixo: '',
    baixo: 'F#',
    notas: _notasDeRe,
    posicoes: <PosicaoAcorde>[
      _posicao(<int>[2, 0, 0, 2, 3, 2]),
      _posicao(
        <int>[2, 2, 4, 2, 3, 2],
        pestana: const PestanaAcorde(casa: 2, daCorda: 0, ateCorda: 5),
      ),
    ],
  ),
  AcordeComPosicoes(
    acorde: 'G',
    raiz: 'G',
    sufixo: '',
    notas: const <NotaDoAcorde>[
      NotaDoAcorde(nota: 'G', grau: '1'),
      NotaDoAcorde(nota: 'B', grau: '3'),
      NotaDoAcorde(nota: 'D', grau: '5'),
    ],
    posicoes: <PosicaoAcorde>[
      _posicao(<int>[3, 2, 0, 0, 0, 3]),
    ],
  ),
  const AcordeComPosicoes(
    acorde: 'C13#11',
    raiz: 'C',
    sufixo: '13#11',
    notas: <NotaDoAcorde>[],
    posicoes: <PosicaoAcorde>[],
    motivo: 'sufixo não reconhecido: "13#11"',
  ),
];

class _MotorSemSom extends MotorDuble {
  @override
  Future<void> tocar() async => throw StateError('sem saída de áudio');
}

void main() {
  setUpAll(carregarFontesDoPalco);

  Future<void> abrir(
    WidgetTester tester, {
    List<AcordeComPosicoes>? acordes,
    Future<List<AcordeComPosicoes>> Function(List<String>, List<double>)?
    desenhar,
    MotorDuble? motor,
    Size tamanho = const Size(393, 851),
  }) async {
    tester.view.physicalSize = tamanho;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final lista = acordes ?? _acordes;
    await tester.pumpWidget(
      KentronApp(
        locale: const Locale('pt'),
        home: ChordDictionaryPage(
          acordes: <String>[for (final acorde in lista) acorde.acorde],
          titulo: 'Noite Feliz',
          desenhar: desenhar ?? (_, _) async => lista,
          criarSom: () => SomDoAcorde(criarEngine: () => motor ?? MotorDuble()),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder k(String chave) => find.byKey(Key(chave));
  String nome(WidgetTester tester) =>
      tester.widget<Text>(k('dicionario-nome')).data!;

  testWidgets('um acorde por vez, com as notas como a cifra escreve', (
    tester,
  ) async {
    await abrir(tester);
    expect(find.text('Noite Feliz'), findsOneWidget);
    expect(nome(tester), 'D/F#');
    expect(
      tester.widget<Text>(k('dicionario-nome')).style!.color,
      KentronColors.secondary,
    );
    // O baixo primeiro, e depois as notas: F# é o baixo e também a terça.
    expect(find.text('F#'), findsNWidgets(2));
    expect(find.text('Gb'), findsNothing);
    for (final papel in <String>['baixo', 'fundamental', 'terça', 'quinta']) {
      expect(find.text(papel), findsOneWidget);
    }
    expect(find.text('2 0 0 2 3 2'), findsOneWidget);
    expect(find.text('pestana na 2ª casa'), findsOneWidget);
    final desenhos = find.byType(DiagramaDoBraco);
    expect(
      tester.getTopLeft(desenhos.first).dy,
      tester.getTopLeft(desenhos.last).dy,
      reason: 'dois desenhos por linha no celular',
    );

    await tester.tap(find.byKey(const ValueKey<String>('dicionario-acorde-G')));
    await tester.pumpAndSettle();
    expect(nome(tester), 'G');
    expect(find.text('baixo'), findsNothing);
    expect(find.text('3 2 0 0 0 3'), findsOneWidget);
  });

  testWidgets('os botões têm 48 px, e a afinação desce para a linha dela', (
    tester,
  ) async {
    final chamadas = <List<double>>[];
    await abrir(
      tester,
      desenhar: (_, abertura) async {
        chamadas.add(abertura);
        return _acordes;
      },
    );
    expect(
      tester.getSize(find.byType(SegmentedButton<VisaoDoDicionario>)).height,
      greaterThanOrEqualTo(48),
    );
    expect(tester.getSize(k('dicionario-ouvir')).height, 48);
    expect(find.text('Afinação: Padrão'), findsOneWidget);
    expect(find.text('E A D G B E'), findsOneWidget);
    expect(
      tester.getTopLeft(k('dicionario-afinacao')).dy,
      greaterThan(tester.getBottomLeft(k('dicionario-posicoes')).dy),
    );

    await tester.tap(k('dicionario-afinacao'));
    await tester.pumpAndSettle();
    await tester.tap(k('dicionario-afinacao-drop_d'));
    await tester.pumpAndSettle();
    expect(chamadas, hasLength(2), reason: 'a troca refaz o desenho no motor');
    expect(chamadas.last.first, closeTo(73.416, 0.01));
    expect(find.text('Afinação: Drop D'), findsOneWidget);

    // Escolher a mesma não refaz nada.
    await tester.tap(k('dicionario-afinacao'));
    await tester.pumpAndSettle();
    await tester.tap(k('dicionario-afinacao-drop_d'));
    await tester.pumpAndSettle();
    expect(chamadas, hasLength(2));
  });

  testWidgets('o teclado acende as mesmas notas e dispensa a afinação', (
    tester,
  ) async {
    await abrir(tester);
    await tester.tap(k('dicionario-teclado'));
    await tester.pumpAndSettle();
    expect(find.byType(TecladoDoAcorde), findsOneWidget);
    expect(k('dicionario-afinacao'), findsNothing);
    expect(k('dicionario-posicoes'), findsNothing);
    expect(find.textContaining('As teclas mostram'), findsOneWidget);
    expect(find.textContaining('motor'), findsNothing);
    await tester.tap(k('dicionario-violao'));
    await tester.pumpAndSettle();
    expect(k('dicionario-afinacao'), findsOneWidget);
  });

  testWidgets('acorde sem desenho diz isso, sem termo técnico nem som', (
    tester,
  ) async {
    await abrir(tester, acordes: <AcordeComPosicoes>[_acordes.last]);
    expect(
      find.text('Sem desenho para este acorde nesta afinação.'),
      findsOneWidget,
    );
    expect(find.textContaining('sufixo'), findsNothing);
    expect(k('dicionario-ouvir'), findsNothing);
  });

  testWidgets('música sem acorde diz que não há', (tester) async {
    await abrir(tester, acordes: const <AcordeComPosicoes>[]);
    expect(find.text('Esta música ainda não tem acordes.'), findsOneWidget);
  });

  testWidgets('Ouvir toca o acorde, e a falha aparece', (tester) async {
    final motor = MotorDuble();
    await abrir(tester, motor: motor);
    await tester.tap(k('dicionario-ouvir'));
    await tester.pumpAndSettle();
    expect(motor.tocando, isTrue);

    await tester.pumpWidget(const SizedBox());
    await abrir(tester, motor: _MotorSemSom());
    await tester.tap(k('dicionario-ouvir'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Não deu para tocar o acorde.'), findsOneWidget);
  });

  testWidgets('o glossário abre no termo do contexto', (tester) async {
    await abrir(tester);
    await tester.scrollUntilVisible(k('dicionario-glossario'), 200);
    await tester.tap(k('dicionario-glossario'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(
      tester.widget<GlossarioPage>(find.byType(GlossarioPage)).termoInicial,
      'Voicing',
    );
  });

  testWidgets('cabe no menor celular, com a letra em 200%', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await abrir(tester, tamanho: const Size(360, 640));
    expect(tester.takeException(), isNull);
    await tester.tap(k('dicionario-teclado'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  test('a altura de cada nota escrita com oitava', () {
    expect(midiDaNota('E2'), 40);
    expect(midiDaNota('F#4'), 66);
    expect(midiDaNota('Bb2'), 46);
    expect(midiDaNota('Cb4'), 59);
    expect(midiDaNota('B#3'), 60);
    expect(midiDaNota(''), isNull);
    expect(midiDaNota('H2'), isNull);
  });

  test('o som sai das notas do desenho; no teclado, do baixo para cima', () {
    final re = _acordes.first;
    expect(
      alturasDoAcorde(re, posicao: re.posicoes.first),
      <int>[42, 45, 50, 57, 62, 66],
    );
    expect(alturasDoAcorde(re), <int>[42, 50, 54, 57]);
  });

  test('o WAV tem o tamanho que o cabeçalho diz, com som e sem estouro', () {
    final wav = wavDoAcorde(<int>[45]);
    final dados = ByteData.sublistView(wav);
    expect(String.fromCharCodes(wav.sublist(0, 4)), 'RIFF');
    expect(dados.getUint32(4, Endian.little), wav.length - 8);
    expect(dados.getUint32(40, Endian.little), wav.length - 44);
    final som = Int16List.sublistView(wav, 44);
    final pico = som.fold(0, (int a, int b) => a > b.abs() ? a : b.abs());
    expect(pico, inInclusiveRange(20000, 32767));
    // A2 = 110 Hz: a onda se repete a cada 200 amostras de 22.050.
    double semelhanca(int atraso) {
      var soma = 0.0;
      for (var i = 4000; i < 12000; i++) {
        soma += som[i] * som[i + atraso];
      }
      return soma;
    }

    expect(semelhanca(200), greaterThan(semelhanca(150)));
    expect(semelhanca(200), greaterThan(semelhanca(100)));
    expect(som.last.abs(), lessThan(400), reason: 'termina em silêncio');
  });

  test('ao sair, os arquivos do som vão embora', () async {
    final motor = MotorDuble();
    final som = SomDoAcorde(criarEngine: () => motor);
    await som.tocar(<int>[40, 47]);
    final aberto = motor.chamadas.firstWhere((c) => c.startsWith('abrir:'));
    final arquivo = File(aberto.substring('abrir:'.length));
    expect(arquivo.existsSync(), isTrue);
    await som.liberar();
    expect(arquivo.parent.existsSync(), isFalse);
  });
}
