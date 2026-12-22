import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/stage/circulo_de_quintas.dart';

void main() {
  test('o círculo tem os doze tons e valida tom simples', () {
    expect(circuloDeQuintas, hasLength(12));
    expect(circuloDeQuintas.toSet(), hasLength(12));
    for (final tom in circuloDeQuintas) {
      expect(tomNoCirculo(tom), isTrue, reason: tom);
      expect(classeDoTom(tom), isNotNull, reason: tom);
    }
    expect(tomNoCirculo('H'), isFalse);
    expect(tomNoCirculo(''), isFalse);
    expect(tomNoCirculo('C#'), isFalse, reason: 'fora da grafia do círculo');
    expect(tomNoCirculo('C#', aceitos: const <String>['C#', 'D']), isTrue);
  });

  test('transpor dentro do círculo dá a volta nos doze tons', () {
    final vistos = <String>{};
    for (final tom in circuloDeQuintas) {
      final maisUm = transporTomNoCirculo(tom, 1);
      expect(maisUm, isNotNull, reason: tom);
      expect(circuloDeQuintas.contains(maisUm), isTrue, reason: '$tom→$maisUm');
      vistos.add(maisUm!);
    }
    expect(vistos, hasLength(12));
    expect(transporTomNoCirculo('C', 1), 'Db');
    expect(transporTomNoCirculo('C', 7), 'G');
    expect(transporTomNoCirculo('Bb', -1), 'A');
    expect(transporTomNoCirculo('D', 2), 'E');
  });

  test('a enarmonia é resolvida pelos tons aceitos', () {
    expect(
      transporTomNoCirculo('C', 1, aceitos: const <String>['C', 'C#', 'D']),
      'C#',
    );
    expect(
      transporTomNoCirculo('Db', 0, aceitos: const <String>['C#', 'D']),
      'C#',
    );
    // Conjunto restrito sem o resultado nem enarmônico: não transpoe.
    expect(
      transporTomNoCirculo('C', 1, aceitos: const <String>['C', 'D', 'E']),
      isNull,
    );
    expect(transporTomNoCirculo('H', 1), isNull);
    expect(transporTomNoCirculo('C', 1, aceitos: const <String>[]), 'Db');
  });
}
