import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/stage/cifra_editavel.dart';

void main() {
  const original =
      '{title: Santo}\n{key: C}\n\n[Verso]\n[C]Santo, [G]santo\n';

  test('lê o ChordPro, preserva metadata/articulação e volta ao canônico', () {
    final modelo = CifraEditavel.parse(original);
    expect(modelo.metadata['title'], 'Santo');
    expect(modelo.metadata['key'], 'C');
    expect(modelo.sections.single.name, 'Verso');
    final linha = modelo.sections.single.lines.single;
    expect(linha.text, 'Santo, santo');
    expect(linha.chords.map((a) => a.chord).toList(), <String>['C', 'G']);
    expect(linha.chords.last.position, 7);
    expect(modelo.paraChordPro(), '{key: C}\n{title: Santo}\n\n[Verso]\n[C]Santo, [G]santo\n');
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
}
