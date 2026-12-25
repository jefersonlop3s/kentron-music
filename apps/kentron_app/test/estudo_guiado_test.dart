import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/estudo_guiado.dart';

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

const SongDetail _cifra = SongDetail(
  title: 'Teste',
  key: 'C',
  sections: <SongSection>[
    SongSection(
      name: 'Verso',
      lines: <SongLine>[
        SongLine(
          text: 'primeira',
          chords: <ChordMark>[
            ChordMark(position: 0, chord: 'C'),
            ChordMark(position: 3, chord: 'G'),
          ],
        ),
        SongLine(text: 'sem acorde', chords: <ChordMark>[]),
      ],
    ),
    SongSection(
      name: 'Refrão',
      lines: <SongLine>[
        SongLine(
          text: 'outra',
          chords: <ChordMark>[
            ChordMark(position: 0, chord: 'Am'),
            ChordMark(position: 3, chord: 'F'),
          ],
        ),
      ],
    ),
  ],
  core: 'teste',
);

void main() {
  test('achata as marcas na ordem de leitura e conta as linhas', () {
    final marcas = achatarMarcasDaCifra(_cifra);
    expect(marcas.length, 4);
    expect(marcas.map((m) => m.acorde).toList(), <String>['C', 'G', 'Am', 'F']);
    expect(marcas.map((m) => m.linha).toList(), <int>[0, 0, 2, 2]);
    expect(totalDeLinhasDaCifra(_cifra), 3);
  });

  test(
    'alinha os trechos às marcas em marcha monotônica; na passagem vale o escrito',
    () {
      final trechos = <TrechoAcorde>[
        _trecho(0, 1, 'C'),
        _trecho(1, 2, 'C'),
        _trecho(2, 3, 'B7'),
        _trecho(3, 4, 'G'),
        _trecho(4, 5, 'Am'),
      ];
      // O C repetido em segmentos consecutivos é o MESMO acorde na cifra:
      // fica na mesma marca 0 (não consome a próxima marca C, que só existe
      // na seção seguinte).
      expect(alinharAcordesComCifra(trechos, _cifra), <int?>[0, 0, 0, 1, 2]);
    },
  );

  test('repetição consecutiva do relatório usa a mesma marca da cifra', () {
    final trechos = <TrechoAcorde>[
      _trecho(0, 1, 'C'),
      _trecho(1, 2, 'C'),
      _trecho(2, 3, 'C'),
      _trecho(3, 4, 'G'),
    ];
    expect(alinharAcordesComCifra(trechos, _cifra), <int?>[0, 0, 0, 1]);
  });

  test(
    'relatório longo com repetições percorre a cifra até o fim, sem pular seções',
    () {
      // Cifra: C G Am F | C G Am F (duas passagens).
      const cifra = SongDetail(
        title: 'Repetida',
        key: 'C',
        sections: <SongSection>[
          SongSection(
            name: 'Verso',
            lines: <SongLine>[
              SongLine(text: 'a', chords: <ChordMark>[ChordMark(position: 0, chord: 'C')]),
              SongLine(text: 'b', chords: <ChordMark>[ChordMark(position: 0, chord: 'G')]),
              SongLine(text: 'c', chords: <ChordMark>[ChordMark(position: 0, chord: 'Am')]),
              SongLine(text: 'd', chords: <ChordMark>[ChordMark(position: 0, chord: 'F')]),
              SongLine(text: 'e', chords: <ChordMark>[ChordMark(position: 0, chord: 'C')]),
              SongLine(text: 'f', chords: <ChordMark>[ChordMark(position: 0, chord: 'G')]),
              SongLine(text: 'g', chords: <ChordMark>[ChordMark(position: 0, chord: 'Am')]),
              SongLine(text: 'h', chords: <ChordMark>[ChordMark(position: 0, chord: 'F')]),
            ],
          ),
        ],
        core: 'teste',
      );
      // Relatório com o mesmo acorde em segmentos consecutivos e um acorde
      // de passagem que a cifra não tem (B7).
      final nomes = <String>[
        'C', 'C', 'C', 'G', 'G', 'Am', 'Am', 'F', 'F', 'B7',
        'C', 'C', 'G', 'G', 'Am', 'Am', 'F', 'F',
      ];
      final trechos = <TrechoAcorde>[
        for (var i = 0; i < nomes.length; i++)
          _trecho(i.toDouble(), i + 1.0, nomes[i]),
      ];
      final alinhado = alinharAcordesComCifra(trechos, cifra);
      expect(alinhado.length, nomes.length);
      expect(alinhado.sublist(0, 9), <int?>[0, 0, 0, 1, 1, 2, 2, 3, 3]);
      expect(alinhado[9], 3, reason: 'B7 não está na cifra: vale o F escrito');
      expect(alinhado.sublist(10), <int?>[4, 4, 5, 5, 6, 6, 7, 7]);
      // A primeira passagem não pode pular para as marcas do fim: em 50% do
      // tempo o cursor está na metade da cifra, não no fim.
      final noMeio = alinhado[8]!;
      expect(noMeio, lessThan(4));
      expect(alinhado.last, 7);
    },
  );

  test('cifra editada/transposta acompanha o relatório pelo tempo', () {
    const cifra = SongDetail(
      title: 'Trocada',
      key: 'D',
      sections: <SongSection>[
        SongSection(
          name: 'Verso',
          lines: <SongLine>[
            SongLine(text: 'a', chords: <ChordMark>[ChordMark(position: 0, chord: 'D')]),
            SongLine(text: 'b', chords: <ChordMark>[ChordMark(position: 0, chord: 'A')]),
            SongLine(text: 'c', chords: <ChordMark>[ChordMark(position: 0, chord: 'Bm')]),
            SongLine(text: 'd', chords: <ChordMark>[ChordMark(position: 0, chord: 'G')]),
          ],
        ),
      ],
      core: 'teste',
    );
    final trechos = <TrechoAcorde>[
      _trecho(0, 2, 'C'),
      _trecho(2, 4, 'G'),
      _trecho(4, 6, 'Am'),
      _trecho(6, 8, 'F'),
    ];
    final alinhado = alinharAcordesComCifra(trechos, cifra);
    expect(alinhado, <int?>[0, 1, 2, 3]);
  });

  // A cifra em uso manda no Estudo (ADR-0044, emenda 1b): o nome é o que está
  // escrito, a análise só diz quando.
  group('os acordes que passam são os da cifra', () {
    SongDetail cifra(List<String> acordes) => SongDetail(
      title: 'x',
      sections: <SongSection>[
        SongSection(
          lines: <SongLine>[
            for (final a in acordes)
              SongLine(
                text: 'la',
                chords: <ChordMark>[ChordMark(position: 0, chord: a)],
              ),
          ],
        ),
      ],
      core: 'teste',
    );
    List<TrechoAcorde> analise(List<(String, double)> acordes) {
      var t = 0.0;
      return <TrechoAcorde>[
        for (final (nome, dura) in acordes) _trecho(t, t += dura, nome),
      ];
    }

    /// O que a faixa mostra e desde quando. Entre parênteses, o que a cifra não
    /// escreve.
    List<(String, double)> passam(SongDetail c, List<TrechoAcorde> a) {
      final alinhamento = alinharAcordesComCifra(a, c);
      final vistos = <(String, double)>[];
      final trechos = acordesQuePassam(a, achatarMarcasDaCifra(c), alinhamento);
      for (final (i, t) in trechos.indexed) {
        final nome = alinhamento[i] == null ? '(${t.acorde})' : t.acorde;
        if (vistos.isEmpty || vistos.last.$1 != nome) {
          vistos.add((nome, t.inicioS));
        }
      }
      return vistos;
    }

    test('acorde trocado na cifra entra no lugar do que a análise achou', () {
      expect(
        passam(
          cifra(<String>['C', 'Em7', 'Am', 'F']),
          analise(<(String, double)>[('C', 2), ('G', 2), ('Am', 2), ('F', 2)]),
        ),
        <(String, double)>[('C', 0), ('Em7', 2), ('Am', 4), ('F', 6)],
      );
    });

    test('trocado no começo e no fim: introdução e final ficam de fora', () {
      expect(
        passam(
          cifra(<String>['Em7', 'D', 'C', 'B7']),
          analise(<(String, double)>[
            ('A', 4), ('E', 4), ('G', 2), ('D', 2), ('C', 2), ('G', 2), ('A', 6), //
          ]),
        ),
        <(String, double)>[
          ('(A)', 0), ('(E)', 4), //
          ('Em7', 8), ('D', 10), ('C', 12), ('B7', 14), //
          ('(A)', 16),
        ],
      );
    });

    test('passagem que a cifra não escreve, ou acorde apagado dela', () {
      expect(
        passam(
          cifra(<String>['C', 'G', 'F']),
          analise(<(String, double)>[('C', 3), ('B7', 1), ('G', 2), ('Am', 2), ('F', 2)]),
        ),
        <(String, double)>[('C', 0), ('G', 4), ('F', 8)],
        reason: 'o escrito vale até o próximo',
      );
    });

    test('solo que a cifra não tem fica entre parênteses', () {
      expect(
        passam(
          cifra(<String>['C', 'G', 'Am', 'F']),
          analise(<(String, double)>[
            ('C', 2), ('G', 2), ('E', 3), ('A', 3), ('E', 3), ('Am', 2), ('F', 2), //
          ]),
        ),
        <(String, double)>[
          ('C', 0), ('G', 2), //
          ('(E)', 4), ('(A)', 7), ('(E)', 10), //
          ('Am', 13), ('F', 15),
        ],
      );
    });

    test('nome completo casa com o simplificado da análise', () {
      expect(
        passam(
          cifra(<String>['C7M', 'G/B', 'Am7', 'F9']),
          analise(<(String, double)>[('C', 8), ('G', 1), ('Am', 1), ('F', 1)]),
        ),
        <(String, double)>[('C7M', 0), ('G/B', 8), ('Am7', 9), ('F9', 10)],
      );
    });

    test('cifra em outro tom acompanha troca a troca', () {
      // Em Dó e em Sol: os dois tons dividem acordes, e casar C com C e G com G
      // seria o engano fácil.
      expect(
        alinharAcordesComCifra(
          analise(<(String, double)>[
            for (var i = 0; i < 3; i++) ...<(String, double)>[
              ('C', 4), ('G', 1), ('Am', 1), ('F', 2), //
            ],
          ]),
          cifra(<String>[
            for (var i = 0; i < 3; i++) ...<String>['G', 'D', 'Em', 'C'],
          ]),
        ),
        <int?>[for (var i = 0; i < 12; i++) i],
      );
    });

    test('F# e Gb são o mesmo acorde', () {
      expect(
        alinharAcordesComCifra(
          analise(<(String, double)>[('D', 2), ('Gbm', 2), ('G', 2)]),
          cifra(<String>['D', 'F#m', 'G']),
        ),
        <int?>[0, 1, 2],
      );
    });

    test('sem acorde escrito, vale a análise', () {
      final a = analise(<(String, double)>[('C', 2), ('G', 2)]);
      expect(acordesQuePassam(a, const <MarcaDaCifra>[], const <int?>[]), a);
    });
  });

  test('acordes distintos preservam a primeira aparição', () {
    expect(acordesDistintos(<String>['C', 'G', 'C', 'Am']), <String>[
      'C',
      'G',
      'Am',
    ]);
  });

  test('transpõe o acorde e o baixo para a forma do capotraste', () {
    expect(transporAcorde('C', -2), 'Bb');
    expect(transporAcorde('C/E', -2), 'Bb/D');
    expect(transporAcorde('F#m', -2), 'Em');
    expect(transporAcorde('Bb', -2), 'Ab');
    expect(transporAcorde('C', 0), 'C');
    expect(transporAcorde('texto solto', -2), 'texto solto');
  });

  test(
    'a contagem usa o numerador do compasso e cai em 4 pulsos sem compasso',
    () {
      expect(batidasDaContagem('4/4'), 4);
      expect(batidasDaContagem('3/4'), 3);
      expect(batidasDaContagem('6/8'), 6);
      expect(batidasDaContagem(null), 4);
      expect(batidasDaContagem('compasso?'), 4);
    },
  );
}
