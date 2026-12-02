import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/stage/titulo_da_gravacao.dart';

/// A regra do dono (2026-12-02): o título de exibição segue
/// `Artista, Música (Álbum, Ano)` — e a caixa é normalizada. O nome do arquivo é
/// o último recurso, nunca o primeiro.
void main() {
  test('usa as tags e compõe Artista, Música (Álbum, Ano)', () {
    final titulo = tituloDaGravacao(
      metadados: const <String, String>{
        'artist': 'Fernandinho',
        'title': 'FAZ CHOVER',
        'album': 'Uma Nova História',
        'date': '2015-04-01',
      },
      caminho: '/qualquer/FAZ CHOVER-(136k).mp3',
    );
    expect(titulo, 'Fernandinho, Faz Chover (Uma Nova História, 2015)');
  });

  test('tag de título só: sem artista nem álbum, sem parênteses', () {
    expect(
      tituloDaGravacao(
        metadados: const <String, String>{'title': 'OUTRA VEZ'},
        caminho: '/x/y.mp3',
      ),
      'Outra Vez',
    );
  });

  test('sem tags: limpa o nome do arquivo e separa artista', () {
    expect(
      tituloDaGravacao(
        metadados: const <String, String>{},
        caminho: '/Users/x/Fernandinho - FAZ CHOVER (CD Uma Nova História)-(k).mp3',
      ),
      'Fernandinho, Faz Chover (Cd Uma Nova História)',
    );
  });

  test('nome com três partes vira artista, álbum e música', () {
    expect(
      tituloDaGravacao(
        metadados: const <String, String>{},
        caminho: '/x/Fernandinho - Uma Nova História - Faz Chover.mp3',
      ),
      'Fernandinho, Faz Chover (Uma Nova História)',
    );
  });

  test('caixa: primeira letra de cada palavra, o resto minúsculo', () {
    expect(
      tituloDaGravacao(
        metadados: const <String, String>{'title': 'uM LUGAR PARA 2'},
        caminho: '/x/y.mp3',
      ),
      'Um Lugar Para 2',
    );
  });

  test('artista vindo de album_artist quando não há artist', () {
    expect(
      tituloDaGravacao(
        metadados: const <String, String>{
          'album_artist': 'OFICINA G3',
          'title': 'ESPELHOS MÁGICOS',
        },
        caminho: '/x/y.mp3',
      ),
      'Oficina G3, Espelhos Mágicos',
    );
  });
}
