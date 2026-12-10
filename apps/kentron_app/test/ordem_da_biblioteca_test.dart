//! Ordenação da biblioteca (pedido do dono, 2026-12-10): artista, música, tom,
//! andamento, compasso e a ordem de ensaio (artista → tom → andamento → compasso).
import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/ordem_da_biblioteca.dart';

SongSummary obra(
  String titulo, {
  String? artista,
  String? tom,
  double? bpm,
  String? compasso,
}) => SongSummary(
  id: titulo,
  title: titulo,
  titulo: titulo,
  artist: artista,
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
    obra('Zebra', artista: 'Caetano', tom: 'Em', bpm: 90, compasso: '4/4'),
    obra('Alfa', artista: 'Djavan', tom: 'C', bpm: 120, compasso: '3/4'),
    obra('Meio', artista: 'Caetano', tom: 'C', bpm: 80, compasso: '4/4'),
    obra('Sem tom', artista: 'Djavan', bpm: 100),
  ];

  List<String> nomes(List<SongSummary> l) => l.map((o) => o.titulo).toList();

  test('artista: agrupa e desempata por título', () {
    expect(
      nomes(ordenarObras(obras, OrdemDaBiblioteca.artista)),
      <String>['Meio', 'Zebra', 'Alfa', 'Sem tom'],
    );
  });

  test('música: alfabética', () {
    expect(
      nomes(ordenarObras(obras, OrdemDaBiblioteca.musica)),
      <String>['Alfa', 'Meio', 'Sem tom', 'Zebra'],
    );
  });

  test('tom: obra sem tom vai para o fim (não abre a lista)', () {
    final r = nomes(ordenarObras(obras, OrdemDaBiblioteca.tom));
    expect(r.last, 'Sem tom');
    expect(r.first, anyOf('Alfa', 'Meio')); // C vem antes de Em
  });

  test('andamento: numérico, não texto', () {
    expect(
      nomes(ordenarObras(obras, OrdemDaBiblioteca.andamento)),
      <String>['Meio', 'Zebra', 'Sem tom', 'Alfa'],
    );
  });

  test('compasso: 3/4 antes de 4/4, sem compasso no fim', () {
    expect(
      nomes(ordenarObras(obras, OrdemDaBiblioteca.compasso)),
      <String>['Alfa', 'Meio', 'Zebra', 'Sem tom'],
    );
  });

  test('ensaio: artista, depois tom, depois andamento', () {
    final r = nomes(ordenarObras(obras, OrdemDaBiblioteca.ensaio));
    // Caetano: C (80) antes de Em (90); Djavan: C, depois o sem tom.
    expect(r, <String>['Meio', 'Zebra', 'Alfa', 'Sem tom']);
  });

  test('não altera a lista original', () {
    final antes = nomes(obras);
    ordenarObras(obras, OrdemDaBiblioteca.musica);
    expect(nomes(obras), antes);
  });
}
