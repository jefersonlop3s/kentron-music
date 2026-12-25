// O que a linha da cifra desenha, além do lugar do acorde (que está em
// `acorde_na_silaba_test.dart`): marcas, destaque, trecho só tocado e leitura em voz.
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/linha_da_cifra.dart';
import 'package:kentron_app/src/stage/sistemas_de_notacao.dart';
import 'package:material_ui/material_ui.dart';

import 'suporte/cifra_na_tela.dart';

const _estilo = EstiloDaCifra(
  tamanho: 16,
  corDaLetra: Color(0xFFF0F3F6),
  corDoAcorde: Color(0xFFFABC4C),
  corDoAtivo: Color(0xFF96E5C3),
  fundoDoAtivo: Color(0xFF10694E),
);

Future<void> _montar(
  WidgetTester tester,
  SongLine linha, {
  int? acordeAtivo,
  SistemaDeNotacao sistema = SistemaDeNotacao.common,
  String? tom,
  double largura = 400,
}) => tester.pumpWidget(
  MaterialApp(
    home: Scaffold(
      body: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(
          width: largura,
          child: LinhaDaCifra(
            linha: linha,
            estilo: _estilo,
            acordeAtivo: acordeAtivo,
            sistema: sistema,
            tom: tom,
          ),
        ),
      ),
    ),
  ),
);

void main() {
  const santo = SongLine(
    text: 'Santo, santo',
    chords: <ChordMark>[
      ChordMark(position: 0, chord: 'C'),
      ChordMark(position: 7, chord: 'G'),
    ],
  );

  testWidgets(
    'a articulação vai junto do nome (^ push, > acento, <> let ring)',
    (tester) async {
      await _montar(
        tester,
        const SongLine(
          text: 'quando nada tem',
          chords: <ChordMark>[
            ChordMark(position: 0, chord: 'C', articulacao: 'push'),
            ChordMark(position: 7, chord: 'G', articulacao: 'acento'),
            ChordMark(position: 12, chord: 'Am', articulacao: 'let_ring'),
          ],
        ),
      );
      expect(acordesSobre(tester, 'quando nada tem'), <String>[
        '^C',
        '>G',
        'Am<>',
      ]);
    },
  );

  testWidgets('só o acorde que soa fica aceso, sem sair do lugar', (
    tester,
  ) async {
    await _montar(tester, santo);
    final lugar = tester.getTopLeft(find.text('G'));

    await _montar(tester, santo, acordeAtivo: 1);
    TextStyle estilo(String nome) =>
        tester.widget<Text>(find.text(nome)).style!;
    expect(estilo('G').backgroundColor, _estilo.fundoDoAtivo);
    expect(estilo('G').fontWeight, FontWeight.w700);
    expect(estilo('C').backgroundColor, isNull);
    expect(tester.getTopLeft(find.text('G')), lugar);
  });

  testWidgets('acordes vizinhos não se encostam (Asus2 e Em, 2026-12-06)', (
    tester,
  ) async {
    await _montar(
      tester,
      const SongLine(
        text: 'chega',
        chords: <ChordMark>[
          ChordMark(position: 0, chord: 'Asus2'),
          ChordMark(position: 3, chord: 'Em'),
        ],
      ),
    );
    expect(
      tester.getTopLeft(find.text('Em')).dx,
      greaterThan(tester.getTopRight(find.text('Asus2')).dx + 4),
    );
  });

  testWidgets('o espaço para os acordes se abre entre palavras, não no meio', (
    tester,
  ) async {
    Future<double> larguraDe(SongLine linha, int inicio, int fim) async {
      await _montar(tester, linha);
      final p = tester.renderObject<RenderParagraph>(
        find.descendant(
          of: find.text(linha.text),
          matching: find.byType(RichText),
        ),
      );
      return p
          .getBoxesForSelection(
            TextSelection(baseOffset: inicio, extentOffset: fim),
          )
          .fold<double>(0, (soma, c) => soma + c.right - c.left);
    }

    const semAcorde = SongLine(text: 'é agora', chords: <ChordMark>[]);
    const comAcordes = SongLine(
      text: 'é agora',
      chords: <ChordMark>[
        ChordMark(position: 0, chord: 'Cmaj7'),
        ChordMark(position: 3, chord: 'G'),
      ],
    );
    final palavra = await larguraDe(semAcorde, 2, 7);
    final espaco = await larguraDe(semAcorde, 1, 2);
    expect(await larguraDe(comAcordes, 2, 7), closeTo(palavra, 0.5));
    expect(await larguraDe(comAcordes, 1, 2), greaterThan(espaco + 10));
  });

  testWidgets('tablatura e acorde digitado em cima da letra ficam em colunas', (
    tester,
  ) async {
    SongLine texto(String t) => SongLine(text: t, chords: const <ChordMark>[]);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 200,
              child: LinhasDaCifra(
                estilo: _estilo,
                linhas: <SongLine>[
                  santo,
                  texto('e|---3---5---7---5---3---|'),
                  texto('B|---3---5---8---5---3---|'),
                  santo,
                  texto('C            G'),
                  texto('Santo, santo, santo'),
                  santo,
                  texto('uma letra comum, sem acorde'),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    for (final trecho in <String>[
      'e|---3---5---7---5---3---|\nB|---3---5---8---5---3---|',
      'C            G\nSanto, santo, santo',
    ]) {
      final t = tester.widget<Text>(find.text(trecho));
      expect(t.style!.fontFamily, KentronType.mono, reason: trecho);
      expect(t.softWrap, isFalse, reason: trecho);
    }
    // O resto da seção continua na letra da cifra.
    final comum = tester.widget<Text>(find.text('uma letra comum, sem acorde'));
    expect(comum.style!.fontFamily, KentronType.sans);
    expect(find.byType(LinhaDaCifra), findsNWidgets(4));
    expect(tester.takeException(), isNull);
  });

  testWidgets('trecho só tocado mostra os acordes em fila, e quebra', (
    tester,
  ) async {
    await _montar(
      tester,
      const SongLine(
        text: '    ',
        chords: <ChordMark>[
          ChordMark(position: 0, chord: 'G'),
          ChordMark(position: 1, chord: 'D/F#'),
          ChordMark(position: 2, chord: 'Em7'),
          ChordMark(position: 3, chord: 'Cadd9'),
        ],
      ),
      largura: 150,
    );
    final lugares = <Offset>[
      for (final n in <String>['G', 'D/F#', 'Em7', 'Cadd9'])
        tester.getTopLeft(find.text(n)),
    ];
    expect(lugares.first, Offset.zero);
    expect(lugares.last.dy, greaterThan(lugares.first.dy));
    for (final n in <String>['G', 'D/F#', 'Em7', 'Cadd9']) {
      expect(tester.getTopRight(find.text(n)).dx, lessThanOrEqualTo(150));
    }
  });

  testWidgets('o sistema de notação troca o nome, não o lugar', (tester) async {
    await _montar(tester, santo);
    final antes = tester.getTopLeft(find.text('G'));
    await _montar(tester, santo, sistema: SistemaDeNotacao.nashville, tom: 'C');
    expect(acordesSobre(tester, 'Santo, santo'), <String>['1', '5']);
    expect(tester.getTopLeft(find.text('5')).dx, antes.dx);
  });

  testWidgets('o leitor de tela ouve o acorde antes da palavra dele', (
    tester,
  ) async {
    final leitor = tester.ensureSemantics();
    await _montar(
      tester,
      const SongLine(
        text: 'E eu guardei pra você ',
        chords: <ChordMark>[
          ChordMark(position: 9, chord: 'Am7'),
          ChordMark(position: 22, chord: 'D'),
        ],
      ),
    );
    expect(
      tester.getSemantics(find.byType(LinhaDaCifra)).label,
      'E eu Am7 guardei pra você D',
    );
    leitor.dispose();
  });
}
