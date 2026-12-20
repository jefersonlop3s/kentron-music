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

  Map<String, Object?> paraJson() => <String, Object?>{
    'name': name,
    'lines': <Map<String, Object?>>[
      for (final linha in lines) linha.paraJson(),
    ],
  };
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

  static bool _ehAcorde(String s) {
    if (s.length > 12) return false;
    final conteudo = s.substring(1, s.length - 1);
    if (conteudo.isEmpty || conteudo.contains(' ')) return false;
    final primeiro = String.fromCharCode(conteudo.runes.first);
    if (!'AGCEGBDFagcegbdf'.contains(primeiro) && primeiro != '/') {
      return false;
    }
    const permitidos = 'AGCEGBDFagcegbdf#b♭♯majdiminugsu/0123456789+-';
    return conteudo.runes
        .map(String.fromCharCode)
        .every((c) => permitidos.contains(c));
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

  String jsonBonito() =>
      const JsonEncoder.withIndent('  ').convert(paraJson());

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
          throw FormatException(
            'sections[$s].lines[$l] precisa ser um objeto',
          );
        }
        final textoLinha = linhaCru['text'];
        if (textoLinha is! String) {
          throw FormatException('sections[$s].lines[$l].text precisa ser texto');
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
