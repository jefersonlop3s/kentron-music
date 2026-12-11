//! Resolução dos links de áudio (2026-12-10): o link exato da obra ganha; a busca
//! por título+artista é o plano B e nunca falha.
import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/stage/links_de_audio.dart';

void main() {
  test('sem link: as três plataformas caem na busca', () {
    final l = resolverLinks(titulo: 'Eu Sou Livre', artista: 'David Quinlan');
    expect(l.exato, isFalse);
    expect(l.youtube, contains('youtube.com/results?search_query='));
    expect(l.deezer, contains('deezer.com/search/'));
    expect(l.spotify, contains('open.spotify.com/search/'));
    // `Uri.encodeQueryComponent` usa `+` para espaço (válido em query).
    expect(l.youtube, contains('Eu+Sou+Livre+David+Quinlan'));
  });

  test('com link exato: usa o link, não a busca', () {
    final l = resolverLinks(
      titulo: 'Santo',
      artista: 'X',
      metadados: const <String, String>{
        chaveSpotify: 'https://open.spotify.com/track/abc',
      },
    );
    expect(l.spotify, 'https://open.spotify.com/track/abc');
    expect(l.exato, isTrue);
    // As outras continuam na busca — cada plataforma decide sozinha.
    expect(l.youtube, contains('search_query='));
  });

  test('link vazio conta como ausência', () {
    final l = resolverLinks(
      titulo: 'Santo',
      metadados: const <String, String>{chaveYoutube: '   '},
    );
    expect(l.exato, isFalse);
    expect(l.youtube, contains('search_query='));
  });

  test('acento e espaço são codificados', () {
    final l = resolverLinks(titulo: 'Coração', artista: 'Oficina G3');
    expect(l.youtube, contains('Cora%C3%A7%C3%A3o'));
  });

  test('título vazio ainda gera busca válida', () {
    final l = resolverLinks(titulo: '');
    expect(l.youtube, 'https://www.youtube.com/results?search_query=');
  });
}
