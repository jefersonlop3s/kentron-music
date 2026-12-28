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

  test('o selo de vídeo diz quem é o artista, e não entra no nome', () {
    // O caso real do aparelho: a música ficou como “Lyric Video Fernandinho
    // [Lançamento 2015]” e o dono não a achava na Biblioteca.
    final partes = partesDaGravacao(
      metadados: const <String, String>{},
      caminho:
          '/data/user/0/com.kentron.kentron_app/cache/018eb460-bd8c-3797-8030-080f2dcfca8c/Galileu - Lyric Video Fernandinho [Lançamento 2015]-(127k).mp3',
    );
    expect(partes.titulo, 'Galileu');
    expect(partes.artista, 'Fernandinho');
  });

  test('a pasta temporária do Android não vira artista', () {
    final partes = partesDaGravacao(
      metadados: const <String, String>{},
      caminho:
          '/data/user/0/com.kentron.kentron_app/cache/c6718be3-c8fc-3053-9efe-5bda4868d4d0/Ressuscita-(130k).mp3',
    );
    expect(partes.titulo, 'Ressuscita');
    expect(partes.artista, isNull);
  });

  test('a etiqueta de vídeo baixado perde o artista repetido e os selos', () {
    // Os seis casos do teste com o repertório do dono, em 2026-12-28.
    for (final (titulo, artista, esperado, album) in [
      (
        'Ministério Pedras Vivas - Pai nosso (Our father)',
        'Pedras Vivas',
        'Pai nosso (Our father)',
        null,
      ),
      (
        'Nivea Soares - Filho do Deus vivo OFICIAL',
        'Nívea Soares',
        'Filho do Deus vivo',
        null,
      ),
      (
        'Resgate - Infinitamente Mais',
        'Banda Resgate',
        'Infinitamente Mais',
        null,
      ),
      (
        'Em Teus Braços | ibab celebração | min. Amanda Rodrigues',
        'Ibab Celebração',
        'Em Teus Braços',
        null,
      ),
      (
        'GABRIELA ROCHA - EU NAVEGAREI (CLIPE OFICIAL) | EP CÉU',
        'Gabriela Rocha',
        'EU NAVEGAREI',
        'CÉU',
      ),
      // Nenhum pedaço é o artista da etiqueta: não se adivinha.
      (
        'Vineyard - Quebrantado (Sweetly Broken) - Juninho Afram',
        'Musile Records',
        'Vineyard - Quebrantado (Sweetly Broken) - Juninho Afram',
        null,
      ),
    ]) {
      final partes = partesDaGravacao(
        metadados: <String, String>{
          'title': titulo,
          'artist': artista,
          'album': 'Untitled List',
        },
        caminho: '/x/1.m4a',
      );
      expect(partes.titulo, esperado);
      expect(partes.artista, artista);
      expect(partes.album, album, reason: titulo);
    }
  });

  test('sem etiqueta, o número da faixa não vira título', () {
    final partes = partesDaGravacao(
      metadados: const <String, String>{},
      caminho:
          '/Users/x/Music/yt-audio/Untitled List/3 - Resgate - Infinitamente Mais.m4a',
    );
    expect(partes.titulo, 'Infinitamente Mais');
    expect(partes.artista, 'Resgate');
  });
}
