import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/stage/cifra_editavel.dart';

void main() {
  const original = '{title: Santo}\n{key: C}\n\n[Verso]\n[C]Santo, [G]santo\n';

  test('lê o ChordPro, preserva metadata/articulação e volta ao canônico', () {
    final modelo = CifraEditavel.parse(original);
    expect(modelo.metadata['title'], 'Santo');
    expect(modelo.metadata['key'], 'C');
    expect(modelo.sections.single.name, 'Verso');
    final linha = modelo.sections.single.lines.single;
    expect(linha.text, 'Santo, santo');
    expect(linha.chords.map((a) => a.chord).toList(), <String>['C', 'G']);
    expect(linha.chords.last.position, 7);
    expect(
      modelo.paraChordPro(),
      '{key: C}\n{title: Santo}\n\n[Verso]\n[C]Santo, [G]santo\n',
    );
  });

  test('round-trip pelo JSON mantém a cifra', () {
    final modelo = CifraEditavel.parse(original);
    final peloJson = CifraEditavel.deJson(modelo.jsonBonito());
    expect(peloJson.paraChordPro(), modelo.paraChordPro());
    expect(peloJson.paraJson(), modelo.paraJson());
  });

  test('articulação push/acento/let ring sobrevive à ida e volta', () {
    final modelo = CifraEditavel.parse(
      '{title: X}\n{key: C}\n\n[Verso]\n[^C]um [>G]dois [Am<>]três \n',
    );
    final linha = modelo.sections.single.lines.single;
    expect(linha.chords.map((a) => a.articulacao).toList(), <String?>[
      'push',
      'acento',
      'let_ring',
    ]);
    expect(
      modelo.paraChordPro(),
      '{key: C}\n{title: X}\n\n[Verso]\n[^C]um [>G]dois [Am<>]três \n',
    );
  });

  test('JSON inválido explica o campo e nunca devolve modelo parcial', () {
    expect(
      () => CifraEditavel.deJson('{"metadata": '),
      throwsA(isA<FormatException>()),
    );
    expect(
      () => CifraEditavel.deJson(
        '{"metadata":{"title":"X"},"sections":[{"lines":[{"text":"a",'
        '"chords":[{"position":"zero","chord":"C"}]}]}]}',
      ),
      throwsA(
        isA<FormatException>().having(
          (e) => e.message,
          'message',
          contains('position'),
        ),
      ),
    );
    expect(
      () => CifraEditavel.deJson('{"sections":"nao"}'),
      throwsA(isA<FormatException>()),
    );
  });

  group('a letra muda e o acorde acompanha a palavra', () {
    String depois(String linhas, String letra) {
      final parte = CifraEditavel.parse('[Verso 1]\n$linhas\n').sections.single;
      return CifraEditavel(
        metadata: <String, String>{},
        sections: <SecaoEditavel>[parte.comLetra(letra)],
      ).paraChordPro().trim().split('\n').skip(1).join('\n');
    }

    const linha = '[G]Eu guardo a ja[D/F#]nela [Em]aberta';

    test('sem mudança, sai igual', () {
      expect(depois(linha, 'Eu guardo a janela aberta'), linha);
      expect(
        depois('  recuo [G]aqui\n[^C]fim[D]', '  recuo aqui\nfim'),
        '  recuo [G]aqui\n[^C]fim[D]',
      );
    });

    test('palavra corrigida, trocada, inserida e apagada', () {
      expect(
        depois(linha, 'Eu guardei a janela aberta'),
        '[G]Eu guardei a ja[D/F#]nela [Em]aberta',
      );
      expect(
        depois(linha, 'Eu guardo a porta aberta'),
        '[G]Eu guardo a po[D/F#]rta [Em]aberta',
      );
      expect(
        depois(linha, 'Hoje eu guardo a minha janela bem aberta'),
        contains('minha ja[D/F#]nela bem [Em]aberta'),
      );
      expect(
        depois(linha, 'guardo a janela aberta'),
        '[G]guardo a ja[D/F#]nela [Em]aberta',
      );
      expect(
        depois(linha, 'Eu guardo a janela'),
        '[G]Eu guardo a ja[D/F#]nela[Em]',
      );
    });

    test('a linha quebrada, juntada ou apagada leva os acordes dela', () {
      expect(
        depois(linha, 'Eu guardo a\njanela aberta'),
        '[G]Eu guardo a\nja[D/F#]nela [Em]aberta',
      );
      expect(
        depois('[G]Um dia\n[C]outro dia', 'Um dia outro dia'),
        '[G]Um dia [C]outro dia',
      );
      expect(
        depois('[G]Um dia\n[C]outro mar\n[D]mais um', 'Um dia\nmais um'),
        '[G]Um dia\n[D]mais um',
      );
    });

    test('a linha só de acordes fica, e a em branco nova não vira linha', () {
      expect(
        depois('[G][D]\n[C]Um dia', '\nUm belo dia\n\n'),
        '[G][D]\n[C]Um belo dia',
      );
      expect(depois('[C]Um dia', '\n\nUm dia'), '[C]Um dia');
      expect(
        depois('[G][D]\n[C]Um dia', 'Hoje\nUm dia'),
        '[G][D]Hoje\n[C]Um dia',
        reason: 'a linha só de acordes ganhou letra',
      );
      expect(
        depois('[G]Um dia\n[C]outro\n[D]mais um', 'Um dia\n\nmais um'),
        '[G]Um dia\n[D]mais um',
        reason: 'a linha esvaziada sai com o acorde',
      );
    });

    test('letra acentuada e emoji contam uma coluna cada', () {
      expect(
        depois('coração 🎸 é [G]nosso', 'o coração 🎸 é nosso'),
        'o coração 🎸 é [G]nosso',
      );
    });
  });

  test('os acordes da música saem uma vez, na ordem em que aparecem', () {
    expect(
      CifraEditavel.parse(
        '[G]a [D]b\n[Refrão]\n[^D]c [Em]d [G]e',
      ).acordesUsados,
      <String>['G', 'D', 'Em'],
    );
  });

  test('palavra de seção com cara de acorde continua sendo seção', () {
    for (final nome in <String>['Ending', 'Fim', 'Bis', 'Banda', 'Fade']) {
      final parte = CifraEditavel.parse('[$nome]\n[C]la\n').sections.single;
      expect(parte.name, nome, reason: nome);
      expect(CifraEditavel.nomeDeParteServe(nome), isTrue, reason: nome);
    }
    for (final acorde in <String>[
      'am',
      '/F#',
      'C6/9',
      'G7M(9)',
      'Gj7',
      'E7♭9',
    ]) {
      final parte = CifraEditavel.parse('[$acorde]\n').sections.single;
      expect(parte.name, isNull, reason: acorde);
    }
  });

  test('nome de parte que seria lido como acorde não serve', () {
    for (final nome in <String>['A', 'Em', 'D/F#', 'x]y', '[z']) {
      expect(CifraEditavel.nomeDeParteServe(nome), isFalse, reason: nome);
    }
    for (final nome in <String>['', 'Parte A', 'Refrão', 'Ponte', 'Intro']) {
      expect(CifraEditavel.nomeDeParteServe(nome), isTrue, reason: nome);
    }
  });
}
