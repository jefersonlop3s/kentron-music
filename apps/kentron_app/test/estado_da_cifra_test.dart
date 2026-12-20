import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/stage/estado_da_cifra.dart';

void main() {
  const base = '{title: C}\n{key: C}\n[C]Santo, santo';

  test('marca e desmarca a cifra em revisão no próprio ChordPro', () {
    final marcada = definirEstadoDaCifra(base, emRevisao: true);
    expect(marcada, startsWith('{cifra_estado: em_revisao}\n'));
    expect(textoDaCifraEmRevisao(marcada), isTrue);
    expect(textoDaCifraEmRevisao(base), isFalse);

    // Marcar de novo não duplica a diretiva.
    final denovo = definirEstadoDaCifra(marcada, emRevisao: true);
    expect(RegExp('cifra_estado').allMatches(denovo).length, 1);

    final limpa = definirEstadoDaCifra(marcada, emRevisao: false);
    expect(limpa, base);
    expect(textoDaCifraEmRevisao(limpa), isFalse);
  });
}
