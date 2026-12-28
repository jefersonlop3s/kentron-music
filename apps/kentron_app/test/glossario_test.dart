import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/stage/glossario.dart';

void main() {
  test('o asset do glossário é cópia fiel do documento do dono', () {
    final asset = File('assets/glossario-musical.md').readAsStringSync();
    final doc = File('../../docs/glossario-musical.md').readAsStringSync();
    expect(
      asset,
      doc,
      reason: 'recopie docs/glossario-musical.md para o asset',
    );
  });

  test('o parser lê todas as entradas e as 10 seções do documento', () {
    final texto = File('assets/glossario-musical.md').readAsStringSync();
    final termos = analisarGlossario(texto);
    expect(termos.length, 307);
    expect(termos.map((t) => t.secao).toSet().length, 10);
    final pizzicato = termos.firstWhere((t) => t.termo == 'Pizzicato');
    expect(pizzicato.definicao, contains('beliscadas'));
    expect(pizzicato.secao, startsWith('Dinâmica'));
    // Itálico dentro do negrito do termo não quebra o parser.
    expect(
      termos.any(
        (t) => t.termo.contains('Rubato') && t.termo.contains('Tempo Rubato'),
      ),
      isTrue,
    );
    // Subseção fica registrada.
    final tecnicaVocal = termos.firstWhere(
      (t) => t.secao.startsWith('Dialeto'),
    );
    expect(tecnicaVocal.subsecao, isNotEmpty);
    final semibreve = termos.firstWhere((t) => t.termo.startsWith('Semibreve'));
    expect(semibreve.subsecao, startsWith('Figuras Rítmicas'));
  });

  test('figuras rítmicas e teoria musical fundamental estão no glossário', () {
    final termos = analisarGlossario(
      File('assets/glossario-musical.md').readAsStringSync(),
    );
    for (final figura in <String>[
      'Breve',
      'Semibreve',
      'Mínima',
      'Semínima',
      'Colcheia',
      'Semicolcheia',
      'Fusa',
      'Semifusa',
    ]) {
      expect(
        termos.any((t) => t.termo.startsWith('$figura ')),
        isTrue,
        reason: figura,
      );
    }
    expect(
      buscarNoGlossario(termos, 'semicolcheia').map((t) => t.termo),
      contains('Semicolcheia (*Sixteenth Note*)'),
    );
    expect(
      buscarNoGlossario(termos, 'semicolcheia').map((t) => t.termo),
      contains('Pausa (Silêncio)'),
    );
    for (final termo in <String>[
      'Clave',
      'Fórmula de Compasso',
      'Quiáltera',
      'Intervalo',
      'Escala',
      'Campo Harmônico',
    ]) {
      expect(
        termos.any((t) => t.termo.startsWith(termo)),
        isTrue,
        reason: termo,
      );
    }
  });

  test('busca ignora caixa e acento e casa termo, definição e seção', () {
    final termos = analisarGlossario(
      File('assets/glossario-musical.md').readAsStringSync(),
    );
    expect(buscarNoGlossario(termos, '').length, termos.length);
    expect(
      buscarNoGlossario(termos, 'pizzicato').map((t) => t.termo),
      containsAll(<String>['Pizzicato', 'Slap / Pizzicato (Baixo)']),
    );
    expect(
      buscarNoGlossario(termos, 'SINCOPE').map((t) => t.termo),
      contains('Síncope (ou Sincopa)'),
    );
    expect(
      buscarNoGlossario(termos, 'beliscadas').map((t) => t.termo),
      contains('Pizzicato'),
    );
    expect(
      buscarNoGlossario(termos, 'termo que nao existe em lugar nenhum'),
      isEmpty,
    );
  });

  test('nenhum asterisco cru sobra em nenhum termo do documento', () {
    final termos = analisarGlossario(
      File('assets/glossario-musical.md').readAsStringSync(),
    );
    var italicos = 0;
    for (final termo in termos) {
      for (final texto in <String>[termo.termo, termo.definicao]) {
        final trechos = trechosDoGlossario(texto);
        final inteiro = trechos.map((t) => t.texto).join();
        expect(inteiro, isNot(matches(r'[*`]')), reason: termo.termo);
        expect(inteiro, texto.replaceAll('*', ''));
        expect('*'.allMatches(texto).length.isEven, isTrue, reason: texto);
        italicos += trechos.where((t) => t.italico).length;
      }
    }
    expect(italicos, greaterThan(100));
  });
}
