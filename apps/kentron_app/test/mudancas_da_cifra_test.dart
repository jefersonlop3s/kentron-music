//! O que mudou entre duas versões da cifra, em palavras (E-016, F4.4).
import 'package:core_l10n/core_l10n.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/stage/mudancas_da_cifra.dart';
import 'package:material_ui/material_ui.dart';

const String _base =
    '{key: G}\n{tempo: 96}\n{title: Rua}\n\n'
    '[Verso 1]\n[G]Eu guardo a ja[D/F#]nela [Em]aberta\n'
    '[C]Pra ver o trem pas[D]sar\n\n'
    '[Refrão]\n[C]Fica mais um [D]pouco\n[G]Fica mais um [Em]dia\n';

void main() {
  final l10n = lookupCoreL10n(const Locale('pt'));
  List<String> dizer(String antes, String depois) =>
      frasesDasMudancas(l10n, mudancasDaCifra(antes, depois));
  String com(Map<String, String> trocas) => trocas.entries.fold(_base, (t, e) {
    expect(t, contains(e.key));
    return t.replaceFirst(e.key, e.value);
  });

  test('iguais não dizem nada, nem com os campos em outra ordem', () {
    expect(dizer(_base, _base), isEmpty);
    expect(
      dizer(_base, com(<String, String>{'{key: G}\n{tempo: 96}': '{tempo: 96}\n{key: G}'})),
      isEmpty,
    );
  });

  test('acordes: trocados, novos, tirados e de sílaba, cada um na sua parte', () {
    expect(
      dizer(
        _base,
        com(<String, String>{
          '[C]Fica': '[Am7]Fica',
          '[D]pouco': '[D4]pouco',
          '[Em]dia': '[Bm7]dia',
        }),
      ),
      <String>['Refrão: 3 acordes trocados'],
    );
    expect(
      dizer(
        _base,
        com(<String, String>{
          'Pra ver': 'Pra [G]ver',
          '[Em]aberta': 'aberta',
          'ja[D/F#]nela': 'jane[D/F#]la',
        }),
      ),
      <String>[
        'Verso 1: 1 acorde novo, 1 acorde tirado, 1 acorde mudou de sílaba',
      ],
    );
  });

  test('o tom que levou os acordes conta uma vez só', () {
    const emA =
        '{key: A}\n{tempo: 96}\n{title: Rua}\n\n'
        '[Verso 1]\n[A]Eu guardo a ja[E/G#]nela [F#m]aberta\n'
        '[D]Pra ver o trem pas[E]sar\n\n'
        '[Refrão]\n[D]Fica mais um [E]pouco\n[A]Fica mais um [F#m]dia\n';
    final m = mudancasDaCifra(_base, emA);
    expect(m.noTomNovo, isTrue);
    expect(frasesDasMudancas(l10n, m), <String>['Tom de G para A']);
    // E um acorde trocado além do tom continua a aparecer.
    expect(
      dizer(_base, emA.replaceFirst('[F#m]dia', '[D]dia')),
      <String>['Tom de G para A', 'Refrão: 1 acorde trocado'],
    );
    // Só o nome do tom mudou: os acordes não saíram do lugar.
    final nome = mudancasDaCifra(_base, _base.replaceFirst('key: G', 'key: A'));
    expect(nome.noTomNovo, isFalse);
    expect(nome.partes, isEmpty);
  });

  test('letra e linhas', () {
    expect(
      dizer(
        _base,
        com(<String, String>{
          'guardo': 'guardei',
          '[G]Fica mais um [Em]dia\n': '[G]Fica mais um [Em]dia\n[C]Vem [D]ver\n',
        }),
      ),
      <String>['Verso 1: 1 palavra corrigida', 'Refrão: 1 linha nova'],
    );
    expect(
      dizer(_base, com(<String, String>{'[C]Pra ver o trem pas[D]sar\n': ''})),
      <String>['Verso 1: 1 linha tirada'],
    );
  });

  test('partes: nova, tirada, com outro nome e em outro lugar', () {
    expect(
      dizer(_base, '$_base\n[Ponte]\n[Em]Ô ô ô\n'),
      <String>['Parte nova: Ponte'],
    );
    expect(
      dizer('$_base\n[Ponte]\n[Em]Ô ô ô\n', _base),
      <String>['Parte tirada: Ponte'],
    );
    expect(
      dizer(_base, com(<String, String>{'[Verso 1]': '[Estrofe]'})),
      <String>['Verso 1 agora se chama Estrofe'],
    );
    final corte = _base.indexOf('[Verso 1]');
    final refrao = _base.indexOf('[Refrão]');
    expect(
      dizer(
        _base,
        '${_base.substring(0, corte)}${_base.substring(refrao)}\n'
        '${_base.substring(corte, refrao)}',
      ),
      <String>['Verso 1: mudou de lugar'],
    );
  });

  test('dados da música', () {
    expect(
      dizer(
        _base,
        com(<String, String>{
          '{tempo: 96}': '{tempo: 92}\n{time: 3/4}\n{copyright: x}',
          '{title: Rua}': '{title: Rua da Estação}',
        }),
      ),
      <String>[
        'Andamento de 96 para 92',
        'Compasso de — para 3/4',
        'Nome ou artista da música mudou',
        'Outros dados da música mudaram',
      ],
    );
  });

  test('só as linhas que mudaram vão para a tela, aos pares', () {
    final m = mudancasDaCifra(
      _base,
      com(<String, String>{'[D]pouco': '[A7]pouco'}),
    );
    final linha = m.partes.single.linhas.single;
    expect(linha.antes!.chords.last.chord, 'D');
    expect(linha.depois!.chords.last.chord, 'A7');
  });

  test('texto que não é cifra não derruba a comparação', () {
    expect(dizer('', ''), isEmpty);
    expect(dizer('', _base), isNotEmpty);
    expect(dizer('a\nb\n', 'a\nc\n'), <String>['Parte sem nome: 1 palavra corrigida']);
  });
}
