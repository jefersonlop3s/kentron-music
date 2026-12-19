//! Filtros avançados da biblioteca: tom, compasso e faixa de BPM (E-004 F8.2).
import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/filtro_da_biblioteca.dart';

SongSummary obra(String titulo, {String? tom, double? bpm, String? compasso}) =>
    SongSummary(
      id: titulo,
      title: titulo,
      titulo: titulo,
      key: tom,
      bpm: bpm,
      time: compasso,
      core: 'kentron_ffi',
      sections: 0,
      chords: const <String>[],
      temGravacao: false,
    );

void main() {
  final obras = <SongSummary>[
    obra('A', tom: 'G', bpm: 72, compasso: '4/4'),
    obra('B', tom: 'g', bpm: 120, compasso: '3/4'),
    obra('C', tom: 'Em', bpm: 90, compasso: '6/8'),
    obra('D', tom: 'C', compasso: '4/4'),
    obra('E', bpm: 100),
  ];
  List<String> nomes(List<SongSummary> l) => l.map((o) => o.titulo).toList();

  test('sem filtro devolve tudo, na ordem, e uma cópia', () {
    final r = filtrarObras(obras, FiltroDaBiblioteca.nenhum);
    expect(nomes(r), <String>['A', 'B', 'C', 'D', 'E']);
    expect(identical(r, obras), isFalse);
    expect(FiltroDaBiblioteca.nenhum.ativo, isFalse);
  });

  test('tom ignora caixa e não deixa passar obra sem tom', () {
    final r = filtrarObras(obras, const FiltroDaBiblioteca(tom: 'G'));
    expect(nomes(r), <String>['A', 'B']);
  });

  test(
    'compasso filtra pelo compasso da obra, e obra sem compasso fica de fora',
    () {
      final r = filtrarObras(obras, const FiltroDaBiblioteca(compasso: '4/4'));
      expect(nomes(r), <String>['A', 'D']);
      expect(
        nomes(filtrarObras(obras, const FiltroDaBiblioteca(compasso: '6/8'))),
        <String>['C'],
      );
    },
  );

  test(
    'faixa de BPM é inclusiva nas duas pontas e exclui obra sem andamento',
    () {
      expect(
        nomes(
          filtrarObras(
            obras,
            const FiltroDaBiblioteca(bpmMinimo: 90, bpmMaximo: 100),
          ),
        ),
        <String>['C', 'E'],
      );
      expect(
        nomes(filtrarObras(obras, const FiltroDaBiblioteca(bpmMinimo: 100))),
        <String>['B', 'E'],
      );
      expect(
        nomes(filtrarObras(obras, const FiltroDaBiblioteca(bpmMaximo: 72))),
        <String>['A'],
      );
    },
  );

  test(
    'os filtros se combinam (e) e o contador de ativos conta o BPM uma vez',
    () {
      const f = FiltroDaBiblioteca(
        tom: 'G',
        compasso: '4/4',
        bpmMinimo: 60,
        bpmMaximo: 80,
      );
      expect(nomes(filtrarObras(obras, f)), <String>['A']);
      expect(f.ativos, 3);
      expect(const FiltroDaBiblioteca(bpmMaximo: 80).ativos, 1);
    },
  );

  test('copiarCom troca só o campo pedido e consegue limpar', () {
    const f = FiltroDaBiblioteca(tom: 'G', compasso: '4/4');
    expect(f.copiarCom(tom: () => 'C').tom, 'C');
    expect(f.copiarCom(tom: () => 'C').compasso, '4/4');
    expect(f.copiarCom(tom: () => null).tom, isNull);
  });

  test(
    'os valores a escolher vêm da biblioteca, sem vazios nem repetir por caixa',
    () {
      expect(valoresDistintos(obras, (o) => o.key), <String>['G', 'Em', 'C']);
      expect(valoresDistintos(obras, (o) => o.time), <String>[
        '4/4',
        '3/4',
        '6/8',
      ]);
    },
  );

  test('filtrar não altera a lista original', () {
    final antes = nomes(obras);
    filtrarObras(obras, const FiltroDaBiblioteca(tom: 'G'));
    expect(nomes(obras), antes);
  });
}
