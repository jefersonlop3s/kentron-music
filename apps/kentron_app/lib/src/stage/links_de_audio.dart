/// Onde ouvir a obra — e a resposta para quem **não** tem o áudio nem os stems.
///
/// O desenho (2026-12-10): a obra carrega os links do "áudio equivalente"
/// (`audio_youtube`, `audio_deezer`, `audio_spotify`). Quando o link existe, ele é
/// usada **exato** — evita cair no cover ou na versão ao vivo. Quando não existe,
/// a busca por `título + artista` é o caminho, e ela sempre existe.
///
/// **YouTube por link apenas** (decisão do dono): não há OAuth do YouTube agora.
/// Spotify e Deezer terão OAuth (playlist na conta do usuário) quando o app
/// estiver registrado; a resolução de link é a mesma nos dois casos.
class LinksDeAudio {
  const LinksDeAudio({
    required this.youtube,
    required this.deezer,
    required this.spotify,
    required this.exato,
  });

  final String youtube;
  final String deezer;
  final String spotify;

  /// `true` quando ao menos uma plataforma veio do **metadado da obra** (link
  /// exato), e não de busca.
  final bool exato;
}

/// Chaves do metadado da obra (as mesmas do ChordPro e do MusicXML).
const String chaveYoutube = 'audio_youtube';
const String chaveDeezer = 'audio_deezer';
const String chaveSpotify = 'audio_spotify';

/// Consulta da busca: título + artista, sem espaços sobrando.
String consultaDeBusca(String titulo, String? artista) {
  final partes = <String>[
    titulo.trim(),
    if ((artista ?? '').trim().isNotEmpty) artista!.trim(),
  ];
  return partes.where((p) => p.isNotEmpty).join(' ');
}

/// Resolve os três links. O exato ganha; a busca é o plano B — e nunca falha.
LinksDeAudio resolverLinks({
  required String titulo,
  String? artista,
  Map<String, String>? metadados,
}) {
  final meta = metadados ?? const <String, String>{};
  final consulta = consultaDeBusca(titulo, artista);
  final codificada = Uri.encodeQueryComponent(consulta);

  String exatoOu(String chave, String busca) {
    final link = (meta[chave] ?? '').trim();
    return link.isEmpty ? busca : link;
  }

  final youtube = exatoOu(
    chaveYoutube,
    'https://www.youtube.com/results?search_query=$codificada',
  );
  final deezer = exatoOu(
    chaveDeezer,
    'https://www.deezer.com/search/$codificada',
  );
  final spotify = exatoOu(
    chaveSpotify,
    'https://open.spotify.com/search/$codificada',
  );
  final exato = <String>[chaveYoutube, chaveDeezer, chaveSpotify]
      .any((c) => (meta[c] ?? '').trim().isNotEmpty);

  return LinksDeAudio(
    youtube: youtube,
    deezer: deezer,
    spotify: spotify,
    exato: exato,
  );
}
