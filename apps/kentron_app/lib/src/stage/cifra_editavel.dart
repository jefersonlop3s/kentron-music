import 'dart:convert';

/// O acorde na cifra editável: coluna (em caracteres) e nome.
class AcordeEditavel {
  AcordeEditavel({
    required this.position,
    required this.chord,
    this.articulacao,
  });

  int position;
  String chord;

  /// `push` · `acento` · `let_ring` — preservada ao editar por toque/JSON.
  String? articulacao;

  Map<String, Object?> paraJson() => <String, Object?>{
    'position': position,
    'chord': chord,
    if (articulacao != null) 'articulacao': articulacao,
  };
}

/// Uma linha da cifra: a letra e os acordes presos às colunas dela.
class LinhaEditavel {
  LinhaEditavel({required this.text, List<AcordeEditavel>? chords})
    : chords = chords ?? <AcordeEditavel>[];

  String text;
  final List<AcordeEditavel> chords;

  Map<String, Object?> paraJson() => <String, Object?>{
    'text': text,
    'chords': <Map<String, Object?>>[
      for (final acorde in chords) acorde.paraJson(),
    ],
  };
}

/// Uma seção `[Nome]` (ou a seção sem nome, inicial) com as linhas.
class SecaoEditavel {
  SecaoEditavel({required this.name, List<LinhaEditavel>? lines})
    : lines = lines ?? <LinhaEditavel>[];

  String? name;
  final List<LinhaEditavel> lines;

  /// A letra da parte, uma linha por linha da cifra.
  String get letra => lines.map((l) => l.text).join('\n');

  /// A mesma parte com outra letra. **O acorde acompanha a palavra em que
  /// está**, mesmo que ela mude de linha ou de grafia. O da palavra apagada vai
  /// para a vizinha da mesma linha; o da linha apagada sai com ela.
  SecaoEditavel comLetra(String nova) => SecaoEditavel(
    name: name,
    lines: _acompanharPalavras(lines, nova.split('\n')),
  );

  Map<String, Object?> paraJson() => <String, Object?>{
    'name': name,
    'lines': <Map<String, Object?>>[
      for (final linha in lines) linha.paraJson(),
    ],
  };
}

/// Uma palavra da linha: onde começa e onde termina, em caracteres.
typedef PalavraDaLinha = ({int inicio, int fim, String texto});

/// As palavras de [linha], na mesma conta de colunas dos acordes.
List<PalavraDaLinha> palavrasDaLinha(String linha) {
  final palavras = <PalavraDaLinha>[];
  final letras = linha.runes.toList(growable: false);
  int? inicio;
  for (var i = 0; i <= letras.length; i++) {
    final vazio =
        i == letras.length || String.fromCharCode(letras[i]).trim().isEmpty;
    if (!vazio) {
      inicio ??= i;
    } else if (inicio != null) {
      palavras.add((
        inicio: inicio,
        fim: i,
        texto: String.fromCharCodes(letras, inicio, i),
      ));
      inicio = null;
    }
  }
  return palavras;
}

/// Uma palavra com a linha dela e os acordes que carrega. Linha sem letra vira
/// uma palavra vazia, para os acordes dela terem onde ficar.
class PalavraComAcordes {
  PalavraComAcordes(this.linha, this.inicio, this.texto, this.acordes);

  final int linha;
  final int inicio;
  final String texto;
  final List<AcordeEditavel> acordes;
}

List<PalavraComAcordes> palavrasComAcordes(List<LinhaEditavel> linhas) {
  final todas = <PalavraComAcordes>[];
  for (var l = 0; l < linhas.length; l++) {
    final palavras = palavrasDaLinha(linhas[l].text);
    if (palavras.isEmpty) {
      todas.add(PalavraComAcordes(l, 0, '', linhas[l].chords));
      continue;
    }
    for (var p = 0; p < palavras.length; p++) {
      final de = p == 0 ? 0 : palavras[p].inicio;
      final ate = p + 1 < palavras.length ? palavras[p + 1].inicio : null;
      todas.add(
        PalavraComAcordes(
          l,
          palavras[p].inicio,
          palavras[p].texto,
          <AcordeEditavel>[
            for (final a in linhas[l].chords)
              if (a.position >= de && (ate == null || a.position < ate)) a,
          ],
        ),
      );
    }
  }
  return todas;
}

/// Quanto duas palavras se parecem: 1 é igual, e a trocada por outra vale pouco,
/// mas vale: a linha só de acordes que ganhou letra fica com eles. A linha que
/// perdeu a letra toda não os guarda.
double _semelhanca(String a, String b) {
  if (a == b) return 1;
  if (b.isEmpty) return -1;
  final menor = a.length < b.length ? a.length : b.length;
  var comeco = 0;
  while (comeco < menor && a[comeco] == b[comeco]) {
    comeco++;
  }
  var fim = 0;
  while (fim < menor - comeco &&
      a[a.length - 1 - fim] == b[b.length - 1 - fim]) {
    fim++;
  }
  return 0.05 +
      0.8 * (comeco + fim) / (a.length > b.length ? a.length : b.length);
}

/// Para cada palavra antiga, o índice da nova que ficou no lugar dela (ou -1).
List<int> casarPalavras(
  List<PalavraComAcordes> antes,
  List<PalavraComAcordes> depois,
) {
  final par = List<int>.filled(antes.length, -1);
  var ini = 0;
  while (ini < antes.length &&
      ini < depois.length &&
      antes[ini].texto == depois[ini].texto) {
    par[ini] = ini;
    ini++;
  }
  var fa = antes.length;
  var fd = depois.length;
  while (fa > ini && fd > ini && antes[fa - 1].texto == depois[fd - 1].texto) {
    fa--;
    fd--;
    par[fa] = fd;
  }
  final n = fa - ini;
  final m = fd - ini;
  if (n == 0 || m == 0) return par;
  final nota = List<List<double>>.generate(
    n + 1,
    (_) => List<double>.filled(m + 1, 0),
  );
  double juntas(int i, int j) =>
      _semelhanca(antes[ini + i].texto, depois[ini + j].texto);
  for (var i = n - 1; i >= 0; i--) {
    for (var j = m - 1; j >= 0; j--) {
      final casa = juntas(i, j) + nota[i + 1][j + 1];
      final pula = nota[i + 1][j] > nota[i][j + 1]
          ? nota[i + 1][j]
          : nota[i][j + 1];
      nota[i][j] = casa > pula ? casa : pula;
    }
  }
  var i = 0;
  var j = 0;
  while (i < n && j < m) {
    if (nota[i][j] == juntas(i, j) + nota[i + 1][j + 1]) {
      par[ini + i++] = ini + j++;
    } else if (nota[i][j] == nota[i + 1][j]) {
      i++;
    } else {
      j++;
    }
  }
  return par;
}

List<LinhaEditavel> _acompanharPalavras(
  List<LinhaEditavel> linhas,
  List<String> letra,
) {
  final novas = <LinhaEditavel>[
    for (final texto in letra) LinhaEditavel(text: texto),
  ];
  final antes = palavrasComAcordes(linhas);
  final depois = palavrasComAcordes(novas);
  final par = casarPalavras(antes, depois);
  void por(AcordeEditavel acorde, PalavraComAcordes palavra, int distancia) {
    final posicao = palavra.inicio + distancia;
    novas[palavra.linha].chords.add(
      AcordeEditavel(
        position: posicao < 0 ? 0 : posicao,
        chord: acorde.chord,
        articulacao: acorde.articulacao,
      ),
    );
  }

  for (var i = 0; i < antes.length; i++) {
    final velha = antes[i];
    if (velha.acordes.isEmpty) continue;
    if (par[i] >= 0) {
      final nova = depois[par[i]];
      final tamanho = velha.texto.runes.length;
      final cabe = nova.texto.runes.length;
      for (final acorde in velha.acordes) {
        final dentro = acorde.position - velha.inicio;
        // Dentro da palavra que encolheu, o acorde não passa do fim dela.
        final novo = tamanho > 0 && dentro >= tamanho
            ? dentro - tamanho + cabe
            : (tamanho > 0 && dentro > 0 && dentro >= cabe ? cabe - 1 : dentro);
        por(acorde, nova, novo);
      }
      continue;
    }
    int? vizinha(int passo) {
      for (
        var k = i + passo;
        k >= 0 && k < antes.length && antes[k].linha == velha.linha;
        k += passo
      ) {
        if (par[k] >= 0) return par[k];
      }
      return null;
    }

    final seguinte = vizinha(1);
    final destino = seguinte ?? vizinha(-1);
    if (destino == null) continue;
    for (final acorde in velha.acordes) {
      por(
        acorde,
        depois[destino],
        seguinte != null ? 0 : depois[destino].texto.runes.length,
      );
    }
  }
  for (final linha in novas) {
    final ordem = List<AcordeEditavel>.of(linha.chords);
    final posicao = <AcordeEditavel, int>{
      for (var k = 0; k < ordem.length; k++) ordem[k]: k,
    };
    linha.chords.sort((a, b) {
      final porColuna = a.position.compareTo(b.position);
      return porColuna != 0 ? porColuna : posicao[a]!.compareTo(posicao[b]!);
    });
  }
  // Linha em branco que a pessoa abriu e não tem acorde não é linha da cifra.
  return novas
      .where((l) => l.text.trim().isNotEmpty || l.chords.isNotEmpty)
      .toList();
}

/// A cifra em forma editável (seções, linhas, texto e acordes com posição),
/// com round-trip para o ChordPro canônico e para JSON.
///
/// O modelo espelha o parser do núcleo (`notation_bundle::chordpro`): as
/// diretivas `{chave: valor}` viram `metadata`, seções são `[Nome]` em linha
/// própria, e cada acorde guarda a coluna de **caractere** na linha. O editor
/// usa esta estrutura para editar por toque e em JSON; ao salvar, o texto volta
/// ao ChordPro canônico e é validado pelo parser do núcleo.
class CifraEditavel {
  CifraEditavel({required this.metadata, required this.sections});

  final Map<String, String> metadata;
  final List<SecaoEditavel> sections;

  /// Os acordes que a música já usa, do primeiro ao último a aparecer.
  List<String> get acordesUsados => <String>{
    for (final secao in sections)
      for (final linha in secao.lines)
        for (final acorde in linha.chords) acorde.chord,
  }.toList();

  /// O nome de parte que, escrito entre colchetes, seria lido como acorde ou
  /// comentário (“A”, “Em”) não serve: a parte viraria uma linha de acorde.
  static bool nomeDeParteServe(String nome) =>
      !nome.contains(RegExp(r'[\[\]]')) &&
      !nome.startsWith('comment:') &&
      !_ehAcorde('[$nome]');

  /// Lê o ChordPro como o núcleo lê: diretivas, comentários ignorados, seção em
  /// bloco único que não é acorde, e acordes inline por coluna.
  factory CifraEditavel.parse(String input) {
    final metadata = <String, String>{};
    final sections = <SecaoEditavel>[];
    var atual = SecaoEditavel(name: null, lines: <LinhaEditavel>[]);
    void fechar() {
      if (atual.lines.isNotEmpty || atual.name != null) {
        sections.add(atual);
      }
    }

    for (final bruta in input.split('\n')) {
      final line = bruta.endsWith('\r')
          ? bruta.substring(0, bruta.length - 1)
          : bruta;
      final trimmed = line.trim();
      if (trimmed.isEmpty) continue;
      if (trimmed.length >= 2 &&
          trimmed.startsWith('{') &&
          trimmed.endsWith('}')) {
        final conteudo = trimmed.substring(1, trimmed.length - 1);
        final corte = conteudo.indexOf(':');
        if (corte >= 0) {
          metadata[conteudo.substring(0, corte).trim()] = conteudo
              .substring(corte + 1)
              .trim();
        }
        continue;
      }
      if (trimmed.startsWith('#') || trimmed.startsWith('[comment:')) {
        continue;
      }
      if (trimmed.startsWith('[') &&
          trimmed.endsWith(']') &&
          _ehBlocoUnico(trimmed) &&
          !_ehAcorde(trimmed)) {
        fechar();
        atual = SecaoEditavel(
          name: trimmed.substring(1, trimmed.length - 1),
          lines: <LinhaEditavel>[],
        );
        continue;
      }
      atual.lines.add(_lerLinha(line));
    }
    fechar();
    return CifraEditavel(metadata: metadata, sections: sections);
  }

  static bool _ehBlocoUnico(String s) {
    if (!s.startsWith('[') || !s.endsWith(']') || s.length < 2) return false;
    final interno = s.substring(1, s.length - 1);
    return !interno.contains('[') && !interno.contains(']');
  }

  /// O mesmo que o núcleo aceita como acorde sozinho na linha (`chordpro.rs`):
  /// a grafia tolerante, com até 10 caracteres, ou a de cifra (`e_acorde`).
  static final RegExp _grafiaTolerante = RegExp(
    r'^(?:[A-Ga-g]|(?=/))'
    r'(?:maj|min|dim|aug|sus|add|m|j|[0-9#b♭♯+\-]|/[A-Ga-g0-9])*$',
  );
  static final RegExp _grafiaDeCifra = RegExp(
    r'^[A-G][#b♯♭]?'
    r'(?:maj|min|dim|aug|sus|add|alt|omit|no|m|M|/[0-9]|[0-9#b+\-°ºøØΔ(),])*'
    r'(?:/[A-G][#b♯♭]?)?$',
  );

  static bool _ehAcorde(String s) {
    final conteudo = s.substring(1, s.length - 1);
    if (conteudo.isEmpty) return false;
    return (s.length <= 12 && _grafiaTolerante.hasMatch(conteudo)) ||
        _grafiaDeCifra.hasMatch(conteudo);
  }

  static LinhaEditavel _lerLinha(String input) {
    final chords = <AcordeEditavel>[];
    final texto = StringBuffer();
    var posicao = 0;
    final runes = input.runes.toList(growable: false);
    var i = 0;
    while (i < runes.length) {
      final c = runes[i];
      if (c == 0x5B) {
        // '['
        final valor = StringBuffer();
        i++;
        while (i < runes.length && runes[i] != 0x5D) {
          valor.writeCharCode(runes[i]);
          i++;
        }
        if (i < runes.length) i++;
        final (limpo, articulacao) = _separarArticulacao(valor.toString());
        if (limpo.isEmpty) continue;
        chords.add(
          AcordeEditavel(
            position: posicao,
            chord: limpo,
            articulacao: articulacao,
          ),
        );
      } else {
        texto.writeCharCode(c);
        posicao++;
        i++;
      }
    }
    return LinhaEditavel(text: texto.toString(), chords: chords);
  }

  static (String, String?) _separarArticulacao(String texto) {
    var t = texto.trim();
    String? articulacao;
    if (t.startsWith('^')) {
      t = t.substring(1).trim();
      articulacao = 'push';
    } else if (t.startsWith('>')) {
      t = t.substring(1).trim();
      articulacao = 'acento';
    } else if (t.endsWith('<>')) {
      t = t.substring(0, t.length - 2).trim();
      articulacao = 'let_ring';
    }
    if (t.startsWith('X')) {
      t = t.substring(1).trim();
      articulacao = null;
    }
    return (t, articulacao);
  }

  /// Serializa de volta ao ChordPro canônico (metadados em ordem de chave,
  /// seções separadas por linha em branco, acordes antes do caractere).
  String paraChordPro() {
    final out = StringBuffer();
    final chaves = metadata.keys.toList()..sort();
    for (final chave in chaves) {
      out.writeln('{$chave: ${metadata[chave]}}');
    }
    for (final secao in sections) {
      out.writeln();
      if (secao.name != null) {
        out.writeln('[${secao.name}]');
      }
      for (final linha in secao.lines) {
        out.writeln(_escreverLinha(linha));
      }
    }
    return out.toString();
  }

  static String _escreverLinha(LinhaEditavel linha) {
    final out = StringBuffer();
    final chords = List<AcordeEditavel>.of(linha.chords)
      ..sort((a, b) => a.position.compareTo(b.position));
    final runes = linha.text.runes.toList(growable: false);
    var next = 0;
    void escreverAcorde(AcordeEditavel acorde) {
      out.write('[');
      if (acorde.articulacao == 'push') out.write('^');
      if (acorde.articulacao == 'acento') out.write('>');
      out.write(acorde.chord);
      if (acorde.articulacao == 'let_ring') out.write('<>');
      out.write(']');
    }

    for (var pos = 0; pos < runes.length; pos++) {
      while (next < chords.length && chords[next].position <= pos) {
        escreverAcorde(chords[next]);
        next++;
      }
      out.writeCharCode(runes[pos]);
    }
    while (next < chords.length) {
      escreverAcorde(chords[next]);
      next++;
    }
    return out.toString();
  }

  /// A representação JSON da cifra (o que o modo JSON mostra e edita).
  Map<String, Object?> paraJson() {
    final metaOrdenada = <String, String>{};
    final chaves = metadata.keys.toList()..sort();
    for (final chave in chaves) {
      metaOrdenada[chave] = metadata[chave]!;
    }
    return <String, Object?>{
      'metadata': metaOrdenada,
      'sections': <Map<String, Object?>>[
        for (final secao in sections) secao.paraJson(),
      ],
    };
  }

  String jsonBonito() => const JsonEncoder.withIndent('  ').convert(paraJson());

  /// Lê o JSON editado pelo músico. Erro explica o campo que não serve; nunca
  /// devolve um modelo parcial.
  factory CifraEditavel.deJson(String texto) {
    final Object? cru;
    try {
      cru = jsonDecode(texto);
    } on FormatException catch (erro) {
      throw FormatException('JSON inválido: ${erro.message}');
    }
    if (cru is! Map) {
      throw const FormatException('a raiz do JSON precisa ser um objeto');
    }
    final metadata = <String, String>{};
    final metaCru = cru['metadata'];
    if (metaCru != null) {
      if (metaCru is! Map) {
        throw const FormatException('metadata precisa ser um objeto');
      }
      for (final entrada in metaCru.entries) {
        final valor = entrada.value;
        if (valor is! String) {
          throw FormatException(
            'metadata.${entrada.key} precisa ser texto (string)',
          );
        }
        metadata['${entrada.key}'] = valor;
      }
    }
    final secoesCru = cru['sections'];
    if (secoesCru is! List) {
      throw const FormatException('sections precisa ser uma lista');
    }
    final sections = <SecaoEditavel>[];
    for (var s = 0; s < secoesCru.length; s++) {
      final secaoCru = secoesCru[s];
      if (secaoCru is! Map) {
        throw FormatException('sections[$s] precisa ser um objeto');
      }
      final nome = secaoCru['name'];
      if (nome != null && nome is! String) {
        throw FormatException('sections[$s].name precisa ser texto ou null');
      }
      final linhasCru = secaoCru['lines'];
      if (linhasCru is! List) {
        throw FormatException('sections[$s].lines precisa ser uma lista');
      }
      final linhas = <LinhaEditavel>[];
      for (var l = 0; l < linhasCru.length; l++) {
        final linhaCru = linhasCru[l];
        if (linhaCru is! Map) {
          throw FormatException('sections[$s].lines[$l] precisa ser um objeto');
        }
        final textoLinha = linhaCru['text'];
        if (textoLinha is! String) {
          throw FormatException(
            'sections[$s].lines[$l].text precisa ser texto',
          );
        }
        final chordsCru = linhaCru['chords'] ?? const <Object?>[];
        if (chordsCru is! List) {
          throw FormatException(
            'sections[$s].lines[$l].chords precisa ser uma lista',
          );
        }
        final chords = <AcordeEditavel>[];
        for (var c = 0; c < chordsCru.length; c++) {
          final acordeCru = chordsCru[c];
          if (acordeCru is! Map) {
            throw FormatException(
              'sections[$s].lines[$l].chords[$c] precisa ser um objeto',
            );
          }
          final posicao = acordeCru['position'];
          if (posicao is! int || posicao < 0) {
            throw FormatException(
              'sections[$s].lines[$l].chords[$c].position precisa ser inteiro ≥ 0',
            );
          }
          final acorde = acordeCru['chord'];
          if (acorde is! String || acorde.trim().isEmpty) {
            throw FormatException(
              'sections[$s].lines[$l].chords[$c].chord precisa ser texto não vazio',
            );
          }
          final articulacao = acordeCru['articulacao'];
          if (articulacao != null &&
              articulacao != 'push' &&
              articulacao != 'acento' &&
              articulacao != 'let_ring') {
            throw FormatException(
              'sections[$s].lines[$l].chords[$c].articulacao inválida (use push, acento ou let_ring)',
            );
          }
          chords.add(
            AcordeEditavel(
              position: posicao,
              chord: acorde.trim(),
              articulacao: articulacao as String?,
            ),
          );
        }
        linhas.add(LinhaEditavel(text: textoLinha, chords: chords));
      }
      sections.add(SecaoEditavel(name: nome as String?, lines: linhas));
    }
    return CifraEditavel(metadata: metadata, sections: sections);
  }
}
