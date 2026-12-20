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
    'alinha os trechos às marcas em marcha monotônica e abstém o que não casa',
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
      expect(alinharAcordesComCifra(trechos, _cifra), <int?>[
        0,
        0,
        null,
        1,
        2,
      ]);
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
      expect(alinhado[9], isNull, reason: 'B7 não está na cifra');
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

  test('acordes distintos preservam a primeira aparição', () {
    final trechos = <TrechoAcorde>[
      _trecho(0, 1, 'C'),
      _trecho(1, 2, 'G'),
      _trecho(2, 3, 'C'),
      _trecho(3, 4, 'Am'),
    ];
    expect(acordesDistintos(trechos), <String>['C', 'G', 'Am']);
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
