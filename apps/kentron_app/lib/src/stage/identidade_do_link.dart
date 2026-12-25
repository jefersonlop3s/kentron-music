/// Link de música como **referência** (ADR-0013): o app resolve a identidade
/// (título, artista, duração e versão) pela API oficial, sem baixar áudio.
///
/// O módulo é a parte **sem tela** de E-007 B1: o parser é puro e o cliente
/// HTTP é injetável, para o teste falar com um servidor local de verdade sem
/// chave real. A chave vem do ambiente (`KENTRON_YOUTUBE_API_KEY`), nunca do
/// repositório; ausência é erro legível (fail-loud), sem fallback silencioso.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:kentron_app/src/stage/titulo_da_obra.dart';

/// Variável de ambiente que guarda a chave da YouTube Data API v3.
const String variavelDaChaveYoutube = 'KENTRON_YOUTUBE_API_KEY';

/// Endpoint oficial para metadados de vídeo.
const String endpointYoutubeVideos =
    'https://www.googleapis.com/youtube/v3/videos';

/// Provedores que o resolver entende hoje. Spotify fica adiado por decisão do
/// dono (ADR-0013, emenda) e não é aceito como se fosse YouTube.
enum ProvedorDeLink { youtube }

/// Um link reconhecido como referência de uma música/fonograma.
class LinkDeMusica {
  const LinkDeMusica({
    required this.provedor,
    required this.id,
    required this.urlCanonica,
  });

  final ProvedorDeLink provedor;
  final String id;
  final Uri urlCanonica;

  @override
  String toString() => 'LinkDeMusica(${provedor.name}:$id)';
}

/// A identidade resolvida pela API oficial — sem áudio, sem letra.
class IdentidadeDaObraPorLink {
  const IdentidadeDaObraPorLink({
    required this.provedor,
    required this.id,
    required this.urlCanonica,
    required this.titulo,
    required this.artista,
    required this.duracaoSegundos,
    required this.fonte,
    this.versao,
  });

  final ProvedorDeLink provedor;
  final String id;
  final Uri urlCanonica;
  final String titulo;
  final String artista;
  final int duracaoSegundos;

  /// Marca de versão que o título trazia (ex.: `Ao Vivo`), quando havia;
  /// `null` quando o título não declara uma versão.
  final String? versao;

  /// De onde veio a identidade (`YouTube Data API v3`).
  final String fonte;
}

/// Falha ao reconhecer ou resolver um link. A mensagem nunca carrega a chave.
class ErroDeLink implements Exception {
  const ErroDeLink(this.mensagem);

  final String mensagem;

  @override
  String toString() => mensagem;
}

final RegExp _idYoutube = RegExp(r'^[A-Za-z0-9_-]{11}$');

String? _idDeUriYoutube(Uri uri) {
  final host = uri.host.toLowerCase();
  final segmentos = uri.pathSegments.where((s) => s.isNotEmpty).toList();
  String? bruto;
  if (host == 'youtu.be' || host == 'www.youtu.be') {
    bruto = segmentos.isNotEmpty ? segmentos.first : null;
  } else if (host == 'youtube.com' ||
      host == 'www.youtube.com' ||
      host == 'm.youtube.com' ||
      host == 'music.youtube.com' ||
      host == 'www.youtube-nocookie.com') {
    if (segmentos.isEmpty) return null;
    final primeiro = segmentos.first;
    if (primeiro == 'watch') {
      bruto = uri.queryParameters['v'];
    } else if (primeiro == 'shorts' ||
        primeiro == 'embed' ||
        primeiro == 'live' ||
        primeiro == 'v') {
      bruto = segmentos.length > 1 ? segmentos[1] : null;
    }
  }
  final id = bruto?.trim();
  if (id == null || !_idYoutube.hasMatch(id)) return null;
  return id;
}

/// Reconhece um link de vídeo do YouTube e devolve a forma canônica, ou `null`
/// quando não é um link de música/fonograma suportado.
///
/// Não acessa a rede. Aceita `watch?v=`, `youtu.be/`, `/shorts/`, `/embed/`,
/// `/live/` e `/v/`, com ou sem `www.`/`m.`/`music.`; playlist e canal ficam
/// de fora (não são uma obra/fonograma).
LinkDeMusica? analisarLinkDeMusica(String entrada) {
  final texto = entrada.trim();
  if (texto.isEmpty) return null;
  final uri = Uri.tryParse(texto);
  if (uri == null || !(uri.isScheme('http') || uri.isScheme('https'))) {
    return null;
  }
  final id = _idDeUriYoutube(uri);
  if (id == null) return null;
  return LinkDeMusica(
    provedor: ProvedorDeLink.youtube,
    id: id,
    urlCanonica: Uri.https('www.youtube.com', '/watch', <String, String>{
      'v': id,
    }),
  );
}

/// Converte a duração ISO-8601 da API (`PT4M13S`) em segundos inteiros.
/// Devolve `null` para um texto inválido ou vazio — quem chama decide se falha.
int? duracaoIso8601EmSegundos(String texto) {
  final m = RegExp(
    r'^P(?:(\d+)D)?(?:T(?:(\d+)H)?(?:(\d+)M)?(?:(\d+(?:\.\d+)?)S)?)?$',
  ).firstMatch(texto.trim());
  if (m == null) return null;
  if (m.group(1) == null &&
      m.group(2) == null &&
      m.group(3) == null &&
      m.group(4) == null) {
    return null;
  }
  int inteiro(int grupo) => int.tryParse(m.group(grupo) ?? '') ?? 0;
  final segundos = (double.tryParse(m.group(4) ?? '') ?? 0).round();
  return inteiro(1) * 86400 +
      inteiro(2) * 3600 +
      inteiro(3) * 60 +
      segundos;
}

/// Resposta HTTP mínima para o cliente ser injetável no teste.
typedef LeitorHttp =
    Future<({int status, String corpo})> Function(Uri url, Duration prazo);

Future<({int status, String corpo})> _lerHttpPadrao(
  Uri url,
  Duration prazo,
) async {
  final client = HttpClient()..connectionTimeout = prazo;
  try {
    final pedido = await client.getUrl(url).timeout(prazo);
    // A URL leva a chave na query: não seguir redirecionamento impede que um
    // 3xx mande a chave para outro host.
    pedido.followRedirects = false;
    pedido.headers.set(HttpHeaders.acceptHeader, 'application/json');
    final resposta = await pedido.close().timeout(prazo);
    final corpo = await resposta.transform(utf8.decoder).join().timeout(prazo);
    return (status: resposta.statusCode, corpo: corpo);
  } on TimeoutException {
    throw const ErroDeLink('tempo esgotado ao consultar a API oficial do YouTube');
  } on Object catch (erro) {
    throw ErroDeLink(
      'não foi possível consultar a API oficial do YouTube '
      '(${erro.runtimeType})',
    );
  } finally {
    client.close(force: true);
  }
}

String _sanitizar(String texto, String chave) =>
    chave.isEmpty ? texto : texto.replaceAll(chave, '***');

String? _mensagemDeErroDaApi(String corpo, String chave) {
  try {
    final json = jsonDecode(corpo);
    if (json is Map<String, dynamic>) {
      final erro = json['error'];
      if (erro is Map<String, dynamic>) {
        final mensagem = erro['message'];
        if (mensagem is String && mensagem.trim().isNotEmpty) {
          return _sanitizar(mensagem.trim(), chave);
        }
      }
    }
  } on FormatException {
    return null;
  }
  return null;
}

String? _versaoDoTitulo(String titulo) {
  final base = tituloSemVersao(titulo);
  if (base == titulo) return null;
  final resto = titulo
      .substring(base.length)
      .replaceAll(RegExp(r'^[\s\-–—:\(\[]+|[\s\-–—:\)\]]+$'), '')
      .trim();
  return resto.isEmpty ? null : resto;
}

/// Resolve o link pela YouTube Data API v3.
///
/// A chave sai de [chaveApi] ou de `KENTRON_YOUTUBE_API_KEY`; qualquer erro de
/// entrada, chave ausente, HTTP, JSON ou campo obrigatório vazio é [ErroDeLink].
/// O alvo web não tem `dart:io`: falha alto em vez de fingir resolução.
Future<IdentidadeDaObraPorLink> resolverIdentidadeDoLink(
  String entrada, {
  String? chaveApi,
  LeitorHttp? lerHttp,
  Uri? endpoint,
  Duration prazo = const Duration(seconds: 8),
}) async {
  final link = analisarLinkDeMusica(entrada);
  if (link == null) {
    throw const ErroDeLink(
      'link não reconhecido: informe um link de vídeo do YouTube '
      '(watch, youtu.be, shorts, embed ou live)',
    );
  }
  if (kIsWeb) {
    throw const ErroDeLink(
      'resolver link pela API oficial não está disponível no alvo web '
      '(sem cliente HTTP nativo)',
    );
  }
  final chave = (chaveApi ??
          Platform.environment[variavelDaChaveYoutube] ??
          '')
      .trim();
  if (chave.isEmpty) {
    throw const ErroDeLink(
      'chave da API oficial do YouTube ausente: defina '
      'KENTRON_YOUTUBE_API_KEY no ambiente (nunca no repositório)',
    );
  }
  final base = endpoint ?? Uri.parse(endpointYoutubeVideos);
  final url = base.replace(
    queryParameters: <String, String>{
      'part': 'snippet,contentDetails',
      'id': link.id,
      'key': chave,
    },
  );
  final resposta = await (lerHttp ?? _lerHttpPadrao)(url, prazo);
  if (resposta.status != 200) {
    final mensagem = _mensagemDeErroDaApi(resposta.corpo, chave);
    throw ErroDeLink(
      'API oficial do YouTube respondeu ${resposta.status}'
      '${mensagem == null ? '' : ': $mensagem'}',
    );
  }
  final Object? lido;
  try {
    lido = jsonDecode(resposta.corpo);
  } on FormatException {
    throw const ErroDeLink('API oficial do YouTube devolveu JSON inválido');
  }
  if (lido is! Map<String, dynamic>) {
    throw const ErroDeLink('API oficial do YouTube devolveu resposta inesperada');
  }
  final itens = lido['items'];
  if (itens is! List || itens.isEmpty) {
    throw const ErroDeLink(
      'nenhum vídeo público encontrado para o link (id inexistente ou privado)',
    );
  }
  final item = itens.first;
  if (item is! Map<String, dynamic>) {
    throw const ErroDeLink('API oficial do YouTube devolveu vídeo inválido');
  }
  final idDevolvido = item['id'];
  if (idDevolvido is String && idDevolvido.isNotEmpty && idDevolvido != link.id) {
    throw const ErroDeLink(
      'API oficial do YouTube devolveu um id diferente do link',
    );
  }
  final snippet = item['snippet'];
  final detalhes = item['contentDetails'];
  if (snippet is! Map<String, dynamic> ||
      detalhes is! Map<String, dynamic>) {
    throw const ErroDeLink(
      'API oficial do YouTube não trouxe snippet/contentDetails',
    );
  }
  final titulo = (snippet['title'] is String
          ? snippet['title'] as String
          : '')
      .trim();
  final artista = (snippet['channelTitle'] is String
          ? snippet['channelTitle'] as String
          : '')
      .trim();
  if (titulo.isEmpty || artista.isEmpty) {
    throw const ErroDeLink(
      'API oficial do YouTube não trouxe título e artista do vídeo',
    );
  }
  final duracaoTexto = detalhes['duration'];
  final duracao = duracaoTexto is String
      ? duracaoIso8601EmSegundos(duracaoTexto)
      : null;
  if (duracao == null) {
    throw const ErroDeLink(
      'API oficial do YouTube não trouxe uma duração válida',
    );
  }
  return IdentidadeDaObraPorLink(
    provedor: link.provedor,
    id: link.id,
    urlCanonica: link.urlCanonica,
    titulo: titulo,
    artista: artista,
    duracaoSegundos: duracao,
    versao: _versaoDoTitulo(titulo),
    fonte: 'YouTube Data API v3',
  );
}
