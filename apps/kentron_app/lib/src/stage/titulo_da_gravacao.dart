/// As **partes** de uma gravação: o que o usuário edita e o que a obra guarda.
///
/// O dono (2026-12-02): *"não importa como estava o título do arquivo original…
/// precisa mostrar 'Artista, Música (Álbum, Ano)'"*. A **composição** e a caixa
/// de título vivem no núcleo (`compor_titulo`), num lugar só; aqui ficam só as
/// partes — tags do arquivo e, quando elas faltam, o nome do arquivo.
library;

/// Título, artista, álbum e ano de uma gravação.
class PartesDaGravacao {
  const PartesDaGravacao({
    required this.titulo,
    this.artista,
    this.album,
    this.ano,
    this.faixa,
  });

  /// O **título da música** (cru — sem "Artista," e sem caixa de título).
  final String titulo;
  final String? artista;
  final String? album;
  final int? ano;

  /// A faixa no álbum (tag `track`), quando o arquivo declara.
  final int? faixa;

  bool get vazia => titulo.trim().isEmpty;
}

/// Lê as partes: **tags primeiro**, nome do arquivo como último recurso.
///
/// Sem tag de título, o nome é limpo do sufixo de bitrate (`-(k)`, `-(136k)`) e
/// separado por ` - ` (`Artista - Música`, `Artista - Álbum - Música`).
PartesDaGravacao partesDaGravacao({
  required Map<String, String> metadados,
  required String caminho,
  String? nomeDeArquivo,
}) {
  final artista = _tag(metadados, 'artist') ?? _tag(metadados, 'album_artist');
  final album = _tag(metadados, 'album');
  final tagTitulo = _tag(metadados, 'title');
  final ano = _ano(metadados['date']);
  final faixa = _faixa(metadados['track']);

  if (tagTitulo != null) {
    return PartesDaGravacao(
      titulo: tagTitulo,
      artista: artista,
      album: album,
      ano: ano,
      faixa: faixa,
    );
  }

  final doNome = _partesDoNome(nomeDeArquivo ?? caminho);
  return PartesDaGravacao(
    titulo: doNome.titulo,
    artista: doNome.artista ?? artista,
    album: doNome.album ?? album,
    ano: ano,
    faixa: faixa,
  );
}

String? _tag(Map<String, String> metadados, String chave) {
  final valor = metadados[chave]?.trim();
  return (valor == null || valor.isEmpty) ? null : valor;
}

/// A faixa (`3`, `03`, `3/12`).
int? _faixa(String? track) {
  final casamento = RegExp(r'^(\d+)').firstMatch(track?.trim() ?? '');
  return casamento == null ? null : int.tryParse(casamento.group(1)!);
}

/// O ano de uma data ISO (`2015`, `2015-04-01`, `2015/04/01`).
int? _ano(String? data) {
  final texto = data?.trim() ?? '';
  final casamento = RegExp(r'^(\d{4})').firstMatch(texto);
  return casamento == null ? null : int.tryParse(casamento.group(1)!);
}

/// `Nome do arquivo` → artista/título/álbum, com a limpeza conservadora.
({String? artista, String titulo, String? album}) _partesDoNome(String caminho) {
  var nome = caminho.split(RegExp(r'[/\\]')).last;
  final ponto = nome.lastIndexOf('.');
  if (ponto > 0) nome = nome.substring(0, ponto);

  // O sufixo de bitrate dos downloads ("-(k)", "-(136k)", "-(128kbps)").
  nome = nome.replaceAll(
    RegExp(r'-\s*\(\s*\d*\s*kbps?\s*\)\s*$', caseSensitive: false),
    '',
  );
  nome = nome.replaceAll(RegExp(r'-\s*\(\s*k\s*\)\s*$', caseSensitive: false), '');
  nome = nome.trim();

  final partes = nome
      .split(RegExp(r'\s+[-–—]\s+'))
      .map((p) => p.trim())
      .where((p) => p.isNotEmpty)
      .toList();
  if (partes.length >= 3) {
    return (
      artista: partes.first,
      album: partes[1],
      titulo: partes.sublist(2).join(' - '),
    );
  }
  if (partes.length == 2) {
    return (artista: partes.first, album: null, titulo: partes.last);
  }
  return (artista: null, album: null, titulo: nome);
}
