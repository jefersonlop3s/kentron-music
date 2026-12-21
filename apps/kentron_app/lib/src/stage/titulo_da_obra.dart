/// Normalização de título de obra (E-007 A2) — a mesma regra de
/// `crates/kentron_ffi/src/titulo.rs`, para o planejador da planilha, que é
/// síncrono e hermético. `(Ao Vivo)`, `(Live)` e `- Part. X` são sufixo de
/// **versão**, não de obra; o título exibido continua o original e a forma
/// normalizada serve só para **comparar**. Os testes das duas pontas leem a
/// mesma tabela de casos.
library;

const Map<String, String> _dobra = <String, String>{
  'á': 'a', 'à': 'a', 'â': 'a', 'ã': 'a', 'ä': 'a',
  'é': 'e', 'è': 'e', 'ê': 'e', 'ë': 'e',
  'í': 'i', 'ì': 'i', 'î': 'i', 'ï': 'i',
  'ó': 'o', 'ò': 'o', 'ô': 'o', 'õ': 'o', 'ö': 'o',
  'ú': 'u', 'ù': 'u', 'û': 'u', 'ü': 'u',
  'ç': 'c', 'ñ': 'n', //
};

String _dobrado(String texto) {
  final b = StringBuffer();
  for (final c in texto.toLowerCase().runes.map(String.fromCharCode)) {
    b.write(_dobra[c] ?? c);
  }
  return b.toString();
}

final RegExp _letra = RegExp(r'\p{L}', unicode: true);
final RegExp _alfanumerico = RegExp(r'[\p{L}\p{N}]', unicode: true);

bool _marcaDeVersao(String conteudo) {
  final c = _dobrado(conteudo.trim());
  bool comeca(String prefixo) {
    if (!c.startsWith(prefixo)) return false;
    final resto = c.substring(prefixo.length);
    return resto.isEmpty || !_letra.hasMatch(resto[0]);
  }

  return comeca('ao vivo') ||
      comeca('live') ||
      comeca('part') ||
      c.startsWith('participacao') ||
      c.startsWith('part.');
}

/// Tira do fim do título os grupos `(...)`/`[...]` e os trechos ` - Marca` que
/// são marca de versão, repetidamente. Nunca devolve vazio: um título que é só
/// a marca fica como está.
String tituloSemVersao(String titulo) {
  final original = titulo.trim();
  var atual = original;
  while (true) {
    final aparado = atual.trimRight();
    var mudou = false;
    for (final par in const <(String, String)>[('(', ')'), ('[', ']')]) {
      if (aparado.endsWith(par.$2)) {
        final pos = aparado.lastIndexOf(par.$1);
        if (pos >= 0) {
          final dentro = aparado.substring(pos + 1, aparado.length - 1);
          if (_marcaDeVersao(dentro)) {
            atual = aparado.substring(0, pos).trimRight();
            mudou = true;
            break;
          }
        }
      }
    }
    if (!mudou) {
      for (final separador in const <String>[' - ', ' – ', ' — ']) {
        final pos = aparado.lastIndexOf(separador);
        if (pos >= 0 &&
            _marcaDeVersao(aparado.substring(pos + separador.length))) {
          atual = aparado.substring(0, pos).trimRight();
          mudou = true;
          break;
        }
      }
    }
    if (!mudou || atual.trim().isEmpty) break;
  }
  atual = atual.trim();
  return atual.isEmpty ? original : atual;
}

/// A chave de comparação de uma obra: sem marca de versão, sem acento, em
/// minúscula, só letras e números separados por um espaço.
String chaveDeTitulo(String titulo) {
  final sem = _dobrado(tituloSemVersao(titulo));
  final chave = StringBuffer();
  var separadorPendente = false;
  for (final c in sem.runes.map(String.fromCharCode)) {
    if (_alfanumerico.hasMatch(c)) {
      if (separadorPendente && chave.isNotEmpty) chave.write(' ');
      separadorPendente = false;
      chave.write(c);
    } else {
      separadorPendente = true;
    }
  }
  return chave.toString();
}
