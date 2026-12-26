import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/busca_de_musicas.dart';

SongSummary _m(String titulo, {String? artista, String? composto}) =>
    SongSummary(
      id: titulo,
      title: composto ?? titulo,
      titulo: titulo,
      artist: artista,
      core: 'falso',
      sections: 1,
      chords: const <String>[],
      temGravacao: false,
    );

void main() {
  final musicas = <SongSummary>[
    _m('Noite da Estação', artista: 'Trio Maré'),
    _m('Estação', artista: 'Zé'),
    _m('Maré de Terra', artista: 'Ana Lume'),
    _m('Coração', artista: 'São Bento'),
  ];
  List<String> achar(String busca) =>
      buscarMusicas(musicas, busca).map(nomeDaMusica).toList();

  test('acha pelo nome e pelo artista, sem acento e sem caixa', () {
    expect(achar('coracao'), <String>['Coração']);
    expect(achar('SÃO'), <String>['Coração']);
    expect(achar('mare'), <String>['Maré de Terra', 'Noite da Estação']);
  });

  test('todas as palavras contam, em qualquer ordem', () {
    expect(achar('terra ana'), <String>['Maré de Terra']);
    expect(achar('terra trio'), isEmpty);
  });

  test('quem começa com o texto vem primeiro', () {
    expect(achar('estacao'), <String>['Estação', 'Noite da Estação']);
  });

  test('busca vazia não mexe na lista', () {
    expect(buscarMusicas(musicas, '  '), same(musicas));
  });
}
