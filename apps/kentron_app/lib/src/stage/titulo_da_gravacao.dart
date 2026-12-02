/// As **partes** de uma gravação: o que o usuário edita e o que a obra guarda.
///
/// O dono (2026-12-02): *"não importa como estava o título do arquivo original…
/// precisa mostrar 'Artista, Música (Álbum, Ano)'"* e, no mesmo dia: *"o título
/// precisa ser decomposto… está invertido em uma da Aline Barros"*. A composição
/// e a caixa de título vivem no núcleo (`compor_titulo`); aqui ficam as **partes**
/// — tags primeiro; sem elas, o **caminho** (pasta = artista, sufixo `CD …` =
/// álbum) e, por último, o nome do arquivo.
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

/// Lê as partes: **tags** primeiro, depois o **caminho**, o nome do arquivo por
/// último.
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

  final doCaminho = _partesDoCaminho(nomeDeArquivo ?? caminho);
  return PartesDaGravacao(
    titulo: doCaminho.titulo,
    artista: artista ?? doCaminho.artista,
    album: album ?? doCaminho.album,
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

/// Decompõe o **caminho**: a pasta costuma ser o artista e o sufixo `CD …` é o
/// álbum.
///
/// Casos reais do acervo do dono (2026-12-02):
///
/// - `Aline Barros/Rendido Estou - CD Extraordinário Amor de Deus - Aline
///   Barros-(133k).mp3` → título *Rendido Estou*, artista *Aline Barros*,
///   álbum *Extraordinário Amor de Deus*.
/// - `Fernandinho/Fernandinho - FAZ CHOVER (CD Uma Nova História)-(k).mp3` →
///   título *FAZ CHOVER*, artista *Fernandinho*, álbum *Uma Nova História*.
/// - `Aline Barros/Tudo é teu ｜ CD Caminho de Milagres ｜ Aline Barros-(125k).mp3`
///   → título *Tudo é teu*, artista *Aline Barros*, álbum *Caminho de Milagres*.
/// Pastas que **não** são o artista (o acervo tem `Music/MP3/…`).
const _pastasGenericas = <String>{
  'mp3', 'mp4', 'm4a', 'flac', 'wav', 'music', 'musica', 'música', 'musics',
  'downloads', 'desktop', 'documents', 'documentos', 'users', 'usuarios',
  'home', 'tmp', 'temp', 'media', 'mídia', 'midia',
};

({String? artista, String? album, String titulo}) _partesDoCaminho(String caminho) {
  final normalizado = caminho.replaceAll('\\', '/');
  final pedacos = normalizado.split('/').where((p) => p.isNotEmpty).toList();
  final arquivo = pedacos.isEmpty ? caminho : pedacos.last;
  final candidata = pedacos.length >= 2 ? pedacos[pedacos.length - 2] : '';
  final pasta = _pastasGenericas.contains(candidata.trim().toLowerCase())
      ? ''
      : candidata;

  var nome = arquivo;
  final ponto = nome.lastIndexOf('.');
  if (ponto > 0) nome = nome.substring(0, ponto);
  // O sufixo de bitrate dos downloads ("-(k)", "-(133k)", "-(128kbps)").
  // `-(k)`, `-(133k)`, `-(128kbps)` — o sufixo de bitrate dos downloads.
  nome = nome.replaceAll(
    RegExp(r'-\s*\(\s*\d*\s*k(?:bps)?\s*\)\s*$', caseSensitive: false),
    '',
  );
  nome = nome.replaceAll(RegExp(r'-\s*\(\s*k\s*\)\s*$', caseSensitive: false), '');
  nome = nome.trim();

  final segmentos = nome
      .split(RegExp(r'\s+[-–—]\s+|\s*[|｜]\s*'))
      .map((s) => s.trim())
      .where((s) => s.isNotEmpty)
      .toList();

  String? artista;
  String? album;
  final restantes = <String>[];
  for (final segmento in segmentos) {
    final cd = RegExp(
      r'^(?:cd|dvd|blu-?ray|disco|ep|álbum|album)\s+(.+)$',
      caseSensitive: false,
    ).firstMatch(segmento);
    if (cd != null) {
      album ??= cd.group(1)!.trim();
      continue;
    }
    // O artista costuma ser o nome da pasta e aparecer de novo no arquivo.
    if (pasta.isNotEmpty && segmento.toLowerCase() == pasta.toLowerCase()) {
      artista = segmento;
      continue;
    }
    restantes.add(segmento);
  }

  // Sem artista identificado, a **ordem dos pedaços** diz o padrão:
  // com álbum, é "Música - Artista - Álbum" (o caso do acervo do dono);
  // sem álbum, "Artista - Música".
  if (artista == null) {
    if (album != null && restantes.length >= 2) {
      artista = restantes[1];
      restantes.removeAt(1);
    } else if (album == null && restantes.length == 2) {
      artista = restantes[0];
      restantes.removeAt(0);
    }
  }
  var titulo = restantes.isEmpty ? '' : restantes.first;
  // "(CD …)" no meio do título também é álbum, não título.
  final cdNoTitulo = RegExp(
    r'\(\s*(?:cd|dvd|blu-?ray|disco|ep|álbum|album)\s+([^)]+)\)',
    caseSensitive: false,
  ).firstMatch(titulo);
  if (cdNoTitulo != null) {
    album ??= cdNoTitulo.group(1)!.trim();
    titulo = titulo.replaceAll(cdNoTitulo.group(0)!, '').trim();
  }
  if (titulo.isEmpty && restantes.length > 1) titulo = restantes.last;
  // A pasta é o artista quando o arquivo não o repete — o layout do acervo.
  artista ??= (pasta.isEmpty ? null : pasta);
  return (artista: artista, album: album, titulo: titulo.isEmpty ? nome : titulo);
}
