/// O título **de exibição** de uma gravação.
///
/// O dono (2026-12-02): *"não importa como estava o título do arquivo original…
/// precisa mostrar 'Artista - Álbum - Música - Ano' ou só 'Artista, Música
/// (Álbum, Ano)'… e caixa alta só para a primeira letra de cada palavra"*.
///
/// A ordem de confiança é: **tags do arquivo** → **nome do arquivo**. Quando as
/// duas faltam, o nome cru fica como está (não inventamos).
library;

/// Monta o título de exibição a partir das tags e, se preciso, do nome do arquivo.
///
/// - Com tags: `Artista, Música (Álbum, Ano)` — o que faltar simplesmente não entra.
/// - Sem tags: o nome do arquivo ganha uma limpeza conservadora (`-(k)`, `(136k)`,
///   ` - ` como separador) e as mesmas regras de caixa.
String tituloDaGravacao({
  required Map<String, String> metadados,
  required String caminho,
}) {
  final artista = _tag(metadados, 'artist') ?? _tag(metadados, 'album_artist');
  final album = _tag(metadados, 'album');
  final tagTitulo = _tag(metadados, 'title');
  final ano = _ano(metadados['date']);

  if (tagTitulo != null) {
    return _compor(
      artista: artista,
      titulo: tagTitulo,
      album: album,
      ano: ano,
    );
  }

  final partes = _partesDoNome(caminho);
  return _compor(
    artista: partes.artista,
    titulo: partes.titulo,
    album: partes.album,
    ano: ano,
  );
}

String? _tag(Map<String, String> metadados, String chave) {
  final valor = metadados[chave]?.trim();
  return (valor == null || valor.isEmpty) ? null : valor;
}

/// O ano de uma data ISO (`2015`, `2015-04-01`, `2015/04/01`).
String? _ano(String? data) {
  final texto = data?.trim() ?? '';
  final casamento = RegExp(r'^(\d{4})').firstMatch(texto);
  return casamento?.group(1);
}

/// `Artista, Música (Álbum, Ano)` — cada parte só entra se existir.
String _compor({
  String? artista,
  required String titulo,
  String? album,
  String? ano,
}) {
  final tituloLimpo = _caixaDeTitulo(titulo);
  final artistaLimpo = artista == null ? null : _caixaDeTitulo(artista);
  final albumLimpo = album == null ? null : _caixaDeTitulo(album);
  final cauda = <String>[
    if (albumLimpo != null) albumLimpo,
    if (ano != null) ano,
  ].join(', ');
  final inicio = artistaLimpo == null ? tituloLimpo : '$artistaLimpo, $tituloLimpo';
  return cauda.isEmpty ? inicio : '$inicio ($cauda)';
}

/// `Nome do arquivo` → artista/título/álbum, com a limpeza conservadora.
({String? artista, String titulo, String? album}) _partesDoNome(String caminho) {
  var nome = caminho.split(RegExp(r'[/\\]')).last;
  final ponto = nome.lastIndexOf('.');
  if (ponto > 0) nome = nome.substring(0, ponto);

  // O sufixo de bitrate dos downloads ("-(k)", "-(136k)", "-(128kbps)").
  nome = nome.replaceAll(RegExp(r'-\s*\(\s*\d*\s*kbps?\s*\)\s*$', caseSensitive: false), '');
  nome = nome.replaceAll(RegExp(r'-\s*\(\s*k\s*\)\s*$', caseSensitive: false), '');
  nome = nome.trim();

  final partes = nome
      .split(RegExp(r'\s+[-–—]\s+'))
      .map((p) => p.trim())
      .where((p) => p.isNotEmpty)
      .toList();
  if (partes.length >= 3) {
    return (artista: partes.first, album: partes[1], titulo: partes.sublist(2).join(' - '));
  }
  if (partes.length == 2) {
    return (artista: partes.first, album: null, titulo: partes.last);
  }
  return (artista: null, album: null, titulo: nome);
}

/// Caixa de título: a primeira letra de cada palavra em maiúscula, o resto em
/// minúscula — a regra que o dono pediu.
String _caixaDeTitulo(String texto) {
  return texto
      .split(' ')
      .map((palavra) {
        if (palavra.isEmpty) return palavra;
        final minuscula = palavra.toLowerCase();
        // Preserva símbolos iniciais (ex.: "(CD" → "(Cd").
        final primeiraLetra = RegExp(r'[a-zA-ZÀ-ÿ]').firstMatch(minuscula);
        if (primeiraLetra == null) return minuscula;
        final i = primeiraLetra.start;
        return minuscula.substring(0, i) +
            minuscula[i].toUpperCase() +
            minuscula.substring(i + 1);
      })
      .join(' ');
}
