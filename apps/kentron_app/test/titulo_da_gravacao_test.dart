import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/stage/titulo_da_gravacao.dart';

/// As **partes** da gravação: tags primeiro, depois o **caminho** (pasta =
/// artista, `CD …` = álbum). A composição do título é do núcleo.
void main() {
  test('tags mandam quando existem', () {
    final partes = partesDaGravacao(
      metadados: const <String, String>{
        'artist': 'Fernandinho',
        'title': 'FAZ CHOVER',
        'album': 'Uma Nova História',
        'date': '2015-04-01',
        'track': '3/12',
      },
      caminho: '/qualquer/x.mp3',
    );
    expect(partes.titulo, 'FAZ CHOVER');
    expect(partes.artista, 'Fernandinho');
    expect(partes.album, 'Uma Nova História');
    expect(partes.ano, 2015);
    expect(partes.faixa, 3);
  });

  test('decompõe o caso invertido da Aline (pasta = artista, CD = álbum)', () {
    // O caso real que o dono apontou em 2026-12-02: o import antigo gravou o
    // artista no título. O caminho tem a resposta.
    final partes = partesDaGravacao(
      metadados: const <String, String>{},
      caminho:
          '/Users/x/Music/MP3/Aline Barros/Rendido Estou - CD Extraordinário Amor de Deus - Aline Barros-(133k).mp3',
    );
    expect(partes.titulo, 'Rendido Estou');
    expect(partes.artista, 'Aline Barros');
    expect(partes.album, 'Extraordinário Amor de Deus');
  });

  test('decompõe artista repetido no nome e CD entre parênteses', () {
    final partes = partesDaGravacao(
      metadados: const <String, String>{},
      caminho:
          '/Users/x/Music/MP3/Fernandinho/Fernandinho - FAZ CHOVER (CD Uma Nova História)-(k).mp3',
    );
    expect(partes.titulo, 'FAZ CHOVER');
    expect(partes.artista, 'Fernandinho');
    expect(partes.album, 'Uma Nova História');
  });

  test('decompõe o separador de barra cheia', () {
    final partes = partesDaGravacao(
      metadados: const <String, String>{},
      caminho:
          '/Users/x/Music/MP3/Aline Barros/Tudo é teu ｜ CD Caminho de Milagres ｜ Aline Barros-(125k).mp3',
    );
    expect(partes.titulo, 'Tudo é teu');
    expect(partes.artista, 'Aline Barros');
    expect(partes.album, 'Caminho de Milagres');
  });

  test('pasta genérica não vira artista (o caso do MP3)', () {
    // O dono viu "Artista: MP3" na tabela (2026-12-02): a pasta era `Music/MP3`.
    final partes = partesDaGravacao(
      metadados: const <String, String>{},
      caminho:
          '/Users/x/Music/MP3/Agnus Dei - David Quinlan ｜ DVD No Infinito Deste Amor-(134k).mp3',
    );
    expect(partes.titulo, 'Agnus Dei');
    expect(partes.artista, 'David Quinlan');
    expect(partes.album, 'No Infinito Deste Amor');
  });

  test('sem pasta, o nome com "Artista - Música" ainda separa', () {
    final partes = partesDaGravacao(
      metadados: const <String, String>{},
      caminho: '/tmp/Fernandinho - Faz Chover.mp3',
    );
    expect(partes.titulo, 'Faz Chover');
    expect(partes.artista, 'Fernandinho', reason: 'o nome traz o artista');
  });
}
