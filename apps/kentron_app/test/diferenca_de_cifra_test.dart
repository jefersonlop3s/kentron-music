//! A comparação linha a linha entre duas revisões da cifra (ADR-0040, fatia 3):
//! o que sai e o que entra se o músico trocar a cifra em uso por outra.
import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/stage/diferenca_de_cifra.dart';

const _igual = TipoDeLinha.igual;
const _saiu = TipoDeLinha.saiu;
const _entrou = TipoDeLinha.entrou;

LinhaComparada _l(TipoDeLinha tipo, String texto) =>
    LinhaComparada(tipo, texto);

void main() {
  group('compararLinhas', () {
    test(
      'textos iguais: tudo igual, e o `\\n` final não é uma linha a mais',
      () {
        final r = compararLinhas('a\nb\n', 'a\nb\n');
        expect(r, <LinhaComparada>[_l(_igual, 'a'), _l(_igual, 'b')]);
        expect(semDiferenca(r), isTrue);
      },
    );

    test('uma linha trocada: sai a velha e entra a nova, nessa ordem', () {
      final r = compararLinhas('a\nb\nc\n', 'a\nB\nc\n');
      expect(r, <LinhaComparada>[
        _l(_igual, 'a'),
        _l(_saiu, 'b'),
        _l(_entrou, 'B'),
        _l(_igual, 'c'),
      ]);
      expect(semDiferenca(r), isFalse);
    });

    test('linha acrescentada no meio entra, e as outras ficam', () {
      final r = compararLinhas('a\nc\n', 'a\nb\nc\n');
      expect(r, <LinhaComparada>[
        _l(_igual, 'a'),
        _l(_entrou, 'b'),
        _l(_igual, 'c'),
      ]);
      expect(
        semDiferenca(r),
        isFalse,
        reason: 'só entrar uma linha já é diferença',
      );
    });

    test('linha tirada do meio sai, e as outras ficam', () {
      final r = compararLinhas('a\nb\nc\n', 'a\nc\n');
      expect(r, <LinhaComparada>[
        _l(_igual, 'a'),
        _l(_saiu, 'b'),
        _l(_igual, 'c'),
      ]);
      expect(
        semDiferenca(r),
        isFalse,
        reason: 'só sair uma linha já é diferença',
      );
    });

    test('começo e fim diferentes, miolo igual', () {
      final r = compararLinhas('x\nm\ny\n', 'X\nm\nY\n');
      expect(r, <LinhaComparada>[
        _l(_saiu, 'x'),
        _l(_entrou, 'X'),
        _l(_igual, 'm'),
        _l(_saiu, 'y'),
        _l(_entrou, 'Y'),
      ]);
    });

    test('a linha repetida alinha pela maior subsequência comum', () {
      // A subsequência comum é a, a (as duas); o b do meio sai.
      final r = compararLinhas('a\nb\na\n', 'a\na\n');
      expect(r, <LinhaComparada>[
        _l(_igual, 'a'),
        _l(_saiu, 'b'),
        _l(_igual, 'a'),
      ]);
    });

    test(
      'de vazio para uma cifra: tudo entra; da cifra para vazio: tudo sai',
      () {
        expect(compararLinhas('', 'a\nb\n'), <LinhaComparada>[
          _l(_entrou, 'a'),
          _l(_entrou, 'b'),
        ]);
        expect(compararLinhas('a\nb\n', ''), <LinhaComparada>[
          _l(_saiu, 'a'),
          _l(_saiu, 'b'),
        ]);
        expect(compararLinhas('', ''), isEmpty);
      },
    );

    test(
      'o retorno de carro de um arquivo do Windows não faz linha diferente',
      () {
        final r = compararLinhas('a\r\nb\r\n', 'a\nb\n');
        expect(semDiferenca(r), isTrue);
        expect(r.map((l) => l.texto), <String>['a', 'b']);
      },
    );

    test('linha vazia no meio é uma linha, e conta', () {
      final r = compararLinhas('a\n\nb\n', 'a\nb\n');
      expect(r, <LinhaComparada>[
        _l(_igual, 'a'),
        _l(_saiu, ''),
        _l(_igual, 'b'),
      ]);
    });

    test('o que sai e o que entra, juntos, reconstroem as duas cifras', () {
      const antes = '{title: Santo}\n{key: C}\n\n[Verso]\n[C]Santo\n[G]Santo\n';
      const depois =
          '{title: Santo}\n{key: D}\n\n[Verso]\n[D]Santo\n[A]Santo\n[Coro]\n';
      final r = compararLinhas(antes, depois);
      expect(
        r.where((l) => l.tipo != _entrou).map((l) => l.texto).join('\n'),
        antes.trimRight(),
        reason: 'as linhas que não entraram são a cifra de antes',
      );
      expect(
        r.where((l) => l.tipo != _saiu).map((l) => l.texto).join('\n'),
        depois.trimRight(),
        reason: 'as linhas que não saíram são a cifra de depois',
      );
    });

    test('acima do teto o alinhamento não roda: tudo sai e tudo entra', () {
      // 2.100 linhas distintas de cada lado: (2.101 × 2.101) passa de 4 milhões.
      final antes = List<String>.generate(2100, (i) => 'a$i').join('\n');
      final depois = List<String>.generate(2100, (i) => 'b$i').join('\n');
      final r = compararLinhas(antes, depois);
      expect(r.length, 4200);
      expect(r.take(2100).every((l) => l.tipo == _saiu), isTrue);
      expect(r.skip(2100).every((l) => l.tipo == _entrou), isTrue);
    });

    test(
      'uma cifra grande ainda alinha: as mil linhas do miolo ficam iguais',
      () {
        final comuns = List<String>.generate(1000, (i) => 'c$i');
        final antes = <String>['x', ...comuns, 'y'].join('\n');
        final depois = <String>['X', ...comuns, 'Y'].join('\n');
        final r = compararLinhas(antes, depois);
        expect(r.where((l) => l.tipo == _igual).length, 1000);
      },
    );

    test(
      'o teto é exato: 2.000 células por lado não alinham, 1.999 alinham',
      () {
        // Uma única linha em comum, no meio. Com o alinhamento ela fica `igual`;
        // sem ele (acima do teto) não há como saber, e tudo sai e entra.
        List<String> lado(String marca, int n) => <String>[
          for (var i = 0; i < n; i++) i == n ~/ 2 ? 'm' : '$marca$i',
        ];
        final ate = compararLinhas(
          lado('a', 1999).join('\n'),
          lado('b', 1999).join('\n'),
        );
        expect(ate.where((l) => l.tipo == _igual).map((l) => l.texto), <String>[
          'm',
        ], reason: '(1.999 + 1) × (1.999 + 1) = 4.000.000 ainda cabe no teto');
        final acima = compararLinhas(
          lado('a', 2000).join('\n'),
          lado('b', 2000).join('\n'),
        );
        expect(
          acima.where((l) => l.tipo == _igual),
          isEmpty,
          reason: '(2.000 + 1) × (2.000 + 1) passa do teto',
        );
      },
    );
  });
}
