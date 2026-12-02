import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/stage/titulo_da_gravacao.dart';

/// As **partes** da gravação: tags primeiro, nome do arquivo como último recurso.
/// A composição (`Artista, Música (Álbum, Ano)`) e a caixa de título vivem no
/// núcleo — testadas em `kentron_ffi`.
void main() {
  test('usa as tags como partes', () {
    final partes = partesDaGravacao(
      metadados: const <String, String>{
        'artist': 'Fernandinho',
        'title': 'FAZ CHOVER',
        'album': 'Uma Nova História',
        'date': '2015-04-01',
      },
      caminho: '/qualquer/FAZ CHOVER-(136k).mp3',
    );
    expect(partes.titulo, 'FAZ CHOVER', reason: 'a caixa é do núcleo');
    expect(partes.artista, 'Fernandinho');
    expect(partes.album, 'Uma Nova História');
    expect(partes.ano, 2015);
  });

  test('sem tag de título, limpa o nome do arquivo e separa artista', () {
    final partes = partesDaGravacao(
      metadados: const <String, String>{},
      caminho: '/Users/x/Fernandinho - FAZ CHOVER (CD Uma Nova História)-(k).mp3',
    );
    expect(partes.titulo, 'FAZ CHOVER (CD Uma Nova História)');
    expect(partes.artista, 'Fernandinho');
    expect(partes.album, isNull);
  });

  test('nome com três partes vira artista, álbum e música', () {
    final partes = partesDaGravacao(
      metadados: const <String, String>{},
      caminho: '/x/Fernandinho - Uma Nova História - Faz Chover.mp3',
    );
    expect(partes.artista, 'Fernandinho');
    expect(partes.album, 'Uma Nova História');
    expect(partes.titulo, 'Faz Chover');
  });

  test('album_artist quando não há artist', () {
    final partes = partesDaGravacao(
      metadados: const <String, String>{
        'album_artist': 'OFICINA G3',
        'title': 'ESPELHOS MÁGICOS',
      },
      caminho: '/x/y.mp3',
    );
    expect(partes.artista, 'Oficina G3'.toUpperCase());
    expect(partes.titulo, 'ESPELHOS MÁGICOS');
  });
}
