import 'dart:typed_data';


import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/main.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/chord_dictionary_page.dart';
import 'package:kentron_app/src/stage/teclado_do_acorde.dart';
import 'package:material_ui/material_ui.dart';

/// Um acorde do dicionário com as posições dadas.
AcordeComPosicoes _comPosicoes(
  String acorde,
  List<PosicaoAcorde> posicoes, {
  List<NotaDoAcorde> notas = const <NotaDoAcorde>[],
  String? motivo,
}) => AcordeComPosicoes(
  acorde: acorde,
  raiz: acorde,
  sufixo: '',
  notas: notas,
  posicoes: posicoes,
  motivo: motivo,
);

PosicaoAcorde _posicao(
  List<int> casas, {
  int casaMin = 1,
  int dedos = 3,
  PestanaAcorde? pestana,
}) => PosicaoAcorde(
  casas: Int32List.fromList(casas),
  notas: const <String>['', 'C3', 'E3', 'G3', 'C4', 'E4'],
  pestana: pestana,
  casaMin: casaMin,
  dedos: dedos,
);

Widget _app(
  List<String> acordes, {
  required Future<List<AcordeComPosicoes>> Function(List<String>, List<double>)
  desenhar,
}) => KentronApp(
  locale: const Locale('pt'),
  home: ChordDictionaryPage(acordes: acordes, desenhar: desenhar),
);

void main() {
  testWidgets('mostra o acorde, as notas com grau e a posição no braço (F5.2)', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _app(
        <String>['C'],
        desenhar: (_, _) async => <AcordeComPosicoes>[
          _comPosicoes(
            'C',
            <PosicaoAcorde>[_posicao(<int>[-1, 3, 2, 0, 1, 0])],
            notas: const <NotaDoAcorde>[
              NotaDoAcorde(nota: 'C', grau: '1'),
              NotaDoAcorde(nota: 'E', grau: '3'),
              NotaDoAcorde(nota: 'G', grau: '5'),
            ],
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Dicionário de acordes'), findsOneWidget);
    expect(find.text('C'), findsOneWidget);
    expect(find.text('C · 1'), findsOneWidget);
    expect(find.text('E · 3'), findsOneWidget);
    expect(find.text('G · 5'), findsOneWidget);
    // A leitura linear — o que a cifra de violão usa.
    expect(find.text('x 3 2 0 1 0'), findsOneWidget);
    expect(find.text('3 dedos'), findsOneWidget);
    expect(find.byType(CustomPaint), findsWidgets);
  });

  testWidgets('desenha a pestana e diz em que casa ela está (F5.2)', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _app(
        <String>['F'],
        desenhar: (_, _) async => <AcordeComPosicoes>[
          _comPosicoes(
            'F',
            <PosicaoAcorde>[
              _posicao(
                <int>[1, 3, 3, 2, 1, 1],
                dedos: 4,
                pestana: const PestanaAcorde(casa: 1, daCorda: 0, ateCorda: 5),
              ),
            ],
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('1 3 3 2 1 1'), findsOneWidget);
    expect(find.text('4 dedos'), findsOneWidget);
    expect(find.text('pestana na 1ª casa'), findsOneWidget);
  });

  testWidgets('sem posição, mostra a abstenção com o motivo (F5.2)', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _app(
        <String>['C13#11'],
        desenhar: (_, _) async => <AcordeComPosicoes>[
          _comPosicoes(
            'C13#11',
            const <PosicaoAcorde>[],
            motivo: 'sufixo não reconhecido: "13#11"',
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.text('Sem posição: sufixo não reconhecido: "13#11"'),
      findsOneWidget,
    );
  });

  testWidgets('trocar a afinação refaz o desenho pelo motor (F5.2)', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final chamadas = <List<double>>[];
    await tester.pumpWidget(
      _app(
        <String>['D'],
        desenhar: (acordes, abertura) async {
          chamadas.add(abertura);
          // Em Drop D a sexta corda é Ré solta: o desenho muda com a afinação.
          final grave = abertura.first.round();
          return <AcordeComPosicoes>[
            _comPosicoes(
              'D',
              <PosicaoAcorde>[
                _posicao(
                  grave == 73 ? <int>[0, 0, 0, 2, 3, 2] : <int>[-1, -1, 0, 2, 3, 2],
                ),
              ],
            ),
          ];
        },
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('x x 0 2 3 2'), findsOneWidget);

    await tester.tap(find.byKey(const Key('dicionario-afinacao')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Drop D').last);
    await tester.pumpAndSettle();

    expect(chamadas.length, 2, reason: 'a troca refaz a conta');
    expect(chamadas.last.first, closeTo(73.416, 0.01));
    expect(find.text('0 0 0 2 3 2'), findsOneWidget);
  });

  testWidgets('análise sem acorde algum: diz que não há (F5.2)', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _app(<String>[], desenhar: (_, _) async => const <AcordeComPosicoes>[]),
    );
    await tester.pumpAndSettle();
    expect(find.text('Nenhum acorde na análise.'), findsOneWidget);
  });

  testWidgets('a visão Teclado desenha as teclas do motor e esconde a afinação', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    var chamadas = 0;
    await tester.pumpWidget(
      _app(
        <String>['C'],
        desenhar: (_, _) async {
          chamadas++;
          return <AcordeComPosicoes>[
            _comPosicoes(
              'C',
              <PosicaoAcorde>[_posicao(<int>[-1, 3, 2, 0, 1, 0])],
              notas: const <NotaDoAcorde>[
                NotaDoAcorde(nota: 'C', grau: '1'),
                NotaDoAcorde(nota: 'E', grau: '3'),
                NotaDoAcorde(nota: 'G', grau: '5'),
              ],
            ),
          ];
        },
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('x 3 2 0 1 0'), findsOneWidget);
    expect(find.byType(TecladoDoAcorde), findsNothing);

    await tester.tap(find.byKey(const Key('dicionario-visao')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Teclado').last);
    await tester.pumpAndSettle();

    expect(chamadas, 1, reason: 'o teclado usa as notas já desenhadas');
    expect(find.byType(TecladoDoAcorde), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('teclado-nota-C')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('teclado-nota-E')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('teclado-nota-G')), findsOneWidget);
    expect(find.text('x 3 2 0 1 0'), findsNothing);
    expect(find.byKey(const Key('dicionario-afinacao')), findsNothing);
    expect(find.textContaining('As teclas mostram'), findsOneWidget);

    await tester.tap(find.byKey(const Key('dicionario-visao')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Violão').last);
    await tester.pumpAndSettle();
    expect(find.byType(TecladoDoAcorde), findsNothing);
    expect(find.byKey(const Key('dicionario-afinacao')), findsOneWidget);
  });

  testWidgets('no teclado, acorde sem notas mostra a abstenção', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _app(
        <String>['C'],
        desenhar: (_, _) async => <AcordeComPosicoes>[
          _comPosicoes(
            'C',
            const <PosicaoAcorde>[],
            notas: const <NotaDoAcorde>[],
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('dicionario-visao')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Teclado').last);
    await tester.pumpAndSettle();

    expect(find.byType(TecladoDoAcorde), findsNothing);
    expect(
      find.text('Sem posição: abstenção (sem evidência)'),
      findsOneWidget,
    );
  });
}
