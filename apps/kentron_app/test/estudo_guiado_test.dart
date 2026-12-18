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
      expect(alinharAcordesComCifra(trechos, _cifra), <int?>[
        0,
        null,
        null,
        1,
        2,
      ]);
    },
  );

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
