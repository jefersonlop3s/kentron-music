//! Planejamento e execução do importador do export `.xlsx` (sem tocar o disco
//! real: o salvamento é injetado).
import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/rust/revisoes.dart';
import 'package:kentron_app/src/stage/export_xlsx.dart';
import 'package:kentron_app/src/stage/importar_cifra.dart' show slugDeCifra;
import 'package:kentron_app/src/stage/importar_export.dart';

SongSummary _obra(String id, String titulo, {String? artist}) => SongSummary(
  id: id,
  title: titulo,
  titulo: titulo,
  artist: artist,
  core: 'falso',
  sections: 0,
  chords: const <String>[],
  temGravacao: false,
);

const _cabecalhos = <String>[
  'Song name',
  'Artist',
  'Song notes',
  'Album',
  'Version name',
  'Key',
  'BPM',
  'Duration',
  'Version notes',
  'Classifications',
  'Video',
  'Lyrics',
  'Chords',
  'Audio',
  'References',
];

List<String> _linha({
  String song = '',
  String artist = '',
  String songNotes = '',
  String album = '',
  String versionName = '',
  String key = '',
  String bpm = '',
  String duration = '',
  String versionNotes = '',
  String classifications = '',
  String video = '',
  String lyrics = '',
  String chords = '',
  String audio = '',
  String references = '',
}) => <String>[
  song,
  artist,
  songNotes,
  album,
  versionName,
  key,
  bpm,
  duration,
  versionNotes,
  classifications,
  video,
  lyrics,
  chords,
  audio,
  references,
];

void main() {
  test('grupo da planilha declara o UTI do .xlsx exigido pelo iOS', () {
    expect(tipoDePlanilhaXlsx.extensions, contains('xlsx'));
    expect(
      tipoDePlanilhaXlsx.uniformTypeIdentifiers,
      contains('org.openxmlformats.spreadsheetml.sheet'),
    );
  });

  test('slug do título translitera acentos como o núcleo', () {
    expect(slugDeCifra('Canção do Seletor'), 'cancao-do-seletor');
    expect(
      slugDeCifra('Coração, Ínfimo & Cia. Ltda'),
      'coracao-infimo-cia-ltda',
    );
    expect(slugDeCifra('  '), '');
  });

  test('classifica links pelo domínio, nunca pelo rótulo da coluna', () {
    expect(plataformaDoLink('https://youtu.be/abc'), 'youtube');
    expect(plataformaDoLink('https://www.youtube.com/watch?v=abc'), 'youtube');
    expect(
      plataformaDoLink('https://music.youtube.com/watch?v=abc'),
      'youtube',
    );
    expect(plataformaDoLink('https://www.deezer.com/track/1'), 'deezer');
    expect(plataformaDoLink('https://deezer.page.link/abc'), 'deezer');
    expect(plataformaDoLink('https://open.spotify.com/track/1'), 'spotify');
    expect(plataformaDoLink('https://spotify.link/abc'), 'spotify');
    expect(plataformaDoLink('https://www.letras.mus.br/x/'), isNull);
    expect(plataformaDoLink('https://www.cifraclub.com.br/x/'), isNull);
    expect(plataformaDoLink('https://docs.google.com/document/d/1'), isNull);
    expect(plataformaDoLink('não é url'), isNull);
  });

  test('versões da mesma obra (Ao Vivo, Live, Part.) contam como a mesma obra', () {
    final planilha = PlanilhaLida(
      cabecalhos: _cabecalhos,
      linhas: <List<String>>[
        _linha(song: 'Santo', artist: 'Banda'),
        _linha(song: 'Santo (Ao Vivo)', artist: 'Banda'),
        _linha(song: 'Santo - Part. Ana', artist: 'Banda'),
        _linha(song: 'Santo (Live)', artist: 'Outra Banda'),
        _linha(song: 'Bondade (Ao Vivo)', artist: 'Banda'),
        _linha(song: 'Já Existe - Ao Vivo', artist: 'Banda'),
      ],
    );
    final plano = planejarImportacaoDoExport(
      planilha: planilha,
      obrasExistentes: <SongSummary>[_obra('ja-existe', 'Já Existe (Live)', artist: 'Banda')],
    );
    expect(plano.duplicadas, 2, reason: 'as duas versões extras de Santo/Banda');
    expect(plano.existentes, 1, reason: 'Já Existe, cujo título na biblioteca tem outro sufixo');
    expect(plano.novas.map((o) => o.titulo), <String>[
      'Santo',
      'Santo (Live)',
      'Bondade (Ao Vivo)',
    ]);
  });

  test('planeja com mapeamento conservador, ids únicos e contadores', () {
    final planilha = PlanilhaLida(
      cabecalhos: _cabecalhos,
      linhas: <List<String>>[
        _linha(
          song: 'Santo Deus',
          artist: 'Heloísa Rosa',
          songNotes: 'nota da obra',
          album: 'Álbum',
          versionName: 'Original',
          key: 'c',
          bpm: '136',
          duration: '4:28',
          versionNotes: 'ao vivo',
          classifications: 'Louvor',
          video: 'https://youtu.be/abc',
          lyrics: 'https://www.letras.mus.br/x/',
          chords: 'https://www.cifraclub.com.br/x/',
          audio: 'https://open.spotify.com/track/123',
          references: 'https://www.deezer.com/track/9',
        ),
        _linha(
          song: 'Santo Deus',
          artist: 'Heloísa Rosa',
          video: 'https://youtu.be/outro',
        ),
        _linha(
          song: 'Bondade de Deus',
          artist: 'Isaías Saad',
          versionName: 'Original',
          key: 'Mudar para A',
          bpm: '0',
          duration: '0:00',
          video: 'https://www.letras.mus.br/isaias/bondade/',
          lyrics: 'https://youtu.be/lyric-video',
          audio: 'https://www.deezer.com/track/2',
        ),
        _linha(song: 'Já Existe', artist: 'BANDA'),
        _linha(song: '   ', artist: 'Sem Nome'),
        _linha(song: 'Santo Deus', artist: 'Outro Artista'),
      ],
    );
    final plano = planejarImportacaoDoExport(
      planilha: planilha,
      obrasExistentes: <SongSummary>[
        _obra('santo-deus', 'Outra', artist: 'Outro'),
        _obra('ja-existe', 'Já Existe', artist: 'Banda'),
      ],
    );

    expect(plano.linhasLidas, 6);
    expect(plano.paraImportar, 3);
    expect(plano.existentes, 1);
    expect(plano.duplicadas, 1);
    expect(plano.invalidas, 1);
    // O `0` e o `0:00` da planilha de origem são célula vazia, não erro.
    expect(
      plano.recusados.map((r) => (r.linha, r.campo, r.valor)),
      <(int, CampoDaPlanilha, String)>[
        (4, CampoDaPlanilha.tom, 'Mudar para A'),
        (6, CampoDaPlanilha.musica, ''),
      ],
    );
    expect(plano.linksYoutube, 2);
    expect(plano.linksDeezer, 2);
    expect(plano.linksSpotify, 1);
    expect(plano.linksIgnorados, 3);

    expect(plano.novas.map((o) => o.id), <String>[
      'santo-deus-2',
      'bondade-de-deus',
      'santo-deus-3',
    ]);

    final santo = plano.novas[0];
    expect(santo.titulo, 'Santo Deus');
    expect(santo.artista, 'Heloísa Rosa');
    expect(santo.tom, 'C');
    expect(santo.bpm, 136);
    expect(santo.youtube, 'https://youtu.be/abc');
    expect(santo.spotify, 'https://open.spotify.com/track/123');
    expect(santo.deezer, 'https://www.deezer.com/track/9');
    expect(santo.chordpro, contains('{title: Santo Deus}\n'));
    expect(santo.chordpro, contains('{artist: Heloísa Rosa}\n'));
    expect(santo.chordpro, contains('{album: Álbum}\n'));
    expect(santo.chordpro, contains('{version_name: Original}\n'));
    expect(santo.chordpro, contains('{version_notes: ao vivo}\n'));
    expect(santo.chordpro, contains('{song_notes: nota da obra}\n'));
    expect(santo.chordpro, contains('{key: C}\n'));
    expect(santo.chordpro, contains('{tempo: 136}\n'));
    expect(santo.chordpro, contains('{duration: 4:28}\n'));
    expect(santo.chordpro, contains('{audio_youtube: https://youtu.be/abc}\n'));
    expect(
      santo.chordpro,
      contains('{audio_deezer: https://www.deezer.com/track/9}\n'),
    );
    expect(
      santo.chordpro,
      contains('{audio_spotify: https://open.spotify.com/track/123}\n'),
    );
    expect(santo.chordpro, isNot(contains('classifications')));

    final bondade = plano.novas[1];
    expect(bondade.tom, isNull);
    expect(bondade.bpm, isNull);
    expect(bondade.youtube, 'https://youtu.be/lyric-video');
    expect(bondade.deezer, 'https://www.deezer.com/track/2');
    expect(bondade.spotify, isNull);
    expect(bondade.chordpro, isNot(contains('{key:')));
    expect(bondade.chordpro, isNot(contains('{tempo:')));
    expect(bondade.chordpro, isNot(contains('{duration:')));
    expect(bondade.chordpro, isNot(contains('{audio_spotify:')));
  });

  test('as colunas se reconhecem em pt, en e es, sem acento nem parênteses', () {
    Map<String, int> colunas(List<String> cabecalhos) => <String, int>{
      for (final e in reconhecerColunas(cabecalhos).entries) e.key.name: e.value,
    };
    expect(
      colunas(<String>['Cantor', 'MÚSICA', 'Tom (G, Am)', 'Andamento (BPM)', 'Cor']),
      <String, int>{'artista': 0, 'musica': 1, 'tom': 2, 'andamento': 3},
    );
    expect(
      colunas(<String>['Canción', 'Tono', 'Duración (4:28)', 'Canción']),
      <String, int>{'musica': 0, 'tom': 1, 'duracao': 2},
    );
    expect(
      colunas(_cabecalhos).keys,
      containsAll(<String>['musica', 'artista', 'versao', 'notasDaVersao']),
    );
  });

  test('a coluna escolhida pela pessoa vale mais que o nome dela', () {
    const planilha = PlanilhaLida(
      cabecalhos: <String>['Coluna 1', 'Coluna 2'],
      linhas: <List<String>>[
        <String>['Dm', 'Rua da Estação'],
        <String>['H7x', 'Maré de Terra'],
      ],
      numeros: <int>[13, 14],
    );
    final plano = planejarImportacaoDoExport(
      planilha: planilha,
      obrasExistentes: const <SongSummary>[],
      colunas: const <CampoDaPlanilha, int>{
        CampoDaPlanilha.musica: 1,
        CampoDaPlanilha.tom: 0,
      },
    );
    expect(plano.novas.map((o) => (o.titulo, o.tom)), <(String, String?)>[
      ('Rua da Estação', 'Dm'),
      ('Maré de Terra', null),
    ]);
    expect(plano.recusados.single.linha, 14);
    expect(plano.recusados.single.valor, 'H7x');
  });

  test('parar mantém o que já entrou', () async {
    final plano = planejarImportacaoDoExport(
      planilha: PlanilhaLida(
        cabecalhos: _cabecalhos,
        linhas: <List<String>>[
          for (final nome in <String>['A1', 'B1', 'C1']) _linha(song: nome),
        ],
      ),
      obrasExistentes: const <SongSummary>[],
    );
    final gravadas = <String>[];
    final resultado = await executarImportacaoDoExport(
      plano: plano,
      baseDir: '/tmp/biblioteca',
      parar: () => gravadas.length == 2,
      salvarCifra:
          ({
            required String baseDir,
            required String id,
            required String chordpro,
            OrigemDaCifra? origem,
          }) async {
            gravadas.add(id);
            return ResultadoDaCifra(
              resumo: _obra(id, id),
              efeito: EfeitoDaGravacao.semCifra,
              rev: null,
              emUso: false,
              tinhaCifra: false,
            );
          },
    );
    expect(gravadas, hasLength(2));
    expect(resultado.importadas, 2);
    expect(resultado.parada, isTrue);
  });

  test('planilha sem a coluna da música falha alto', () {
    const planilha = PlanilhaLida(
      cabecalhos: <String>['Coluna 1', 'Artist'],
      linhas: <List<String>>[
        <String>['Santo', 'Banda'],
      ],
    );
    expect(
      () => planejarImportacaoDoExport(
        planilha: planilha,
        obrasExistentes: const <SongSummary>[],
      ),
      throwsA(
        isA<PlanilhaInvalida>().having(
          (e) => '$e',
          'motivo',
          contains('nome da música'),
        ),
      ),
    );
  });

  test('executa só as obras novas, continua em falha e relata', () async {
    final plano = planejarImportacaoDoExport(
      planilha: PlanilhaLida(
        cabecalhos: _cabecalhos,
        linhas: <List<String>>[
          _linha(song: 'Primeira', artist: 'Banda', key: 'D', bpm: '90'),
          _linha(song: 'Segunda', artist: 'Banda'),
          _linha(song: 'Primeira', artist: 'Banda'),
        ],
      ),
      obrasExistentes: const <SongSummary>[],
    );
    expect(plano.paraImportar, 2);
    final chamadas = <({String id, String chordpro, OrigemDaCifra? origem})>[];
    final progresso = <(int, int)>[];
    final resultado = await executarImportacaoDoExport(
      plano: plano,
      baseDir: '/tmp/biblioteca',
      aoProgredir: (feitas, total) => progresso.add((feitas, total)),
      salvarCifra:
          ({
            required String baseDir,
            required String id,
            required String chordpro,
            OrigemDaCifra? origem,
          }) async {
            chamadas.add((id: id, chordpro: chordpro, origem: origem));
            if (id == 'segunda') throw StateError('disco cheio');
            return ResultadoDaCifra(
              resumo: _obra(id, id),
              efeito: EfeitoDaGravacao.semCifra,
              rev: null,
              emUso: false,
              tinhaCifra: false,
            );
          },
    );

    expect(chamadas.map((c) => c.id), <String>['primeira', 'segunda']);
    expect(chamadas.first.origem, OrigemDaCifra.arquivo);
    expect(chamadas.first.chordpro, contains('{tempo: 90}'));
    expect(resultado.importadas, 1);
    expect(resultado.falhas, hasLength(1));
    expect(resultado.falhas.single.titulo, 'Segunda');
    expect(resultado.falhas.single.erro, contains('disco cheio'));
    expect(progresso, <(int, int)>[(1, 2), (2, 2)]);
  });

  test('plano vazio não chama o salvamento', () async {
    final plano = planejarImportacaoDoExport(
      planilha: const PlanilhaLida(
        cabecalhos: _cabecalhos,
        linhas: <List<String>>[],
      ),
      obrasExistentes: const <SongSummary>[],
    );
    var chamadas = 0;
    final resultado = await executarImportacaoDoExport(
      plano: plano,
      baseDir: '/tmp/biblioteca',
      salvarCifra:
          ({
            required String baseDir,
            required String id,
            required String chordpro,
            OrigemDaCifra? origem,
          }) async {
            chamadas++;
            throw StateError('não deveria gravar');
          },
    );
    expect(chamadas, 0);
    expect(resultado.importadas, 0);
    expect(resultado.falhas, isEmpty);
  });
}
