import 'dart:convert';
import 'dart:math';

/// O fluxo **PKCE** (RFC 7636) — autorização sem segredo de cliente.
///
/// É o que permite criar playlist **na conta do usuário** sem servidor nosso: o
/// app gera um `code_verifier` aleatório, manda o `challenge` (S256) para a
/// plataforma e troca o `code` pelo token **no aparelho**. O `client_id` é
/// público; não existe segredo no repositório.
///
/// O que **não** dá para fazer com o perfil do Spotify (`open.spotify.com/user/…`):
/// nada de API — o perfil é uma página pública. A autorização exige um **app
/// registrado** no Spotify for Developers, que devolve o **Client ID**.

/// Tamanho do `code_verifier` (43–128 caracteres, RFC 7636).
const int tamanhoDoVerifier = 64;

const String _alfabeto =
    'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~';

/// Gera o `code_verifier` com o alfabeto e o tamanho que a RFC exige.
String gerarVerifier([Random? aleatorio]) {
  final rng = aleatorio ?? Random.secure();
  final b = StringBuffer();
  for (var i = 0; i < tamanhoDoVerifier; i++) {
    b.write(_alfabeto[rng.nextInt(_alfabeto.length)]);
  }
  return b.toString();
}

/// `code_challenge` = BASE64URL(SHA256(verifier)) sem padding.
///
/// SHA-256 é calculado aqui em Dart puro? Não: o teste passa o digest pronto.
/// A função recebe o **digest** de 32 bytes e só codifica — assim a
/// criptografia fica na plataforma (`crypto`/`pointycastle`) e esta função
/// continua pura e testável.
String challengeDoDigest(List<int> digest) {
  final base64 = base64Url.encode(digest).replaceAll('=', '');
  return base64;
}

/// A URL que abre a tela de autorização da plataforma.
///
/// `redirectUri` é o endereço de retorno **registrado no app** (esquema próprio,
/// ex. `kentron://callback`, ou loopback no desktop). `state` é o valor que volta
/// e tem de ser conferido — proteção contra CSRF.
String urlDeAutorizacao({
  required String autorizacaoUrl,
  required String clientId,
  required String redirectUri,
  required List<String> escopos,
  required String challenge,
  required String state,
}) {
  final uri = Uri.parse(autorizacaoUrl).replace(queryParameters: <String, String>{
    'client_id': clientId,
    'response_type': 'code',
    'redirect_uri': redirectUri,
    'code_challenge_method': 'S256',
    'code_challenge': challenge,
    'state': state,
    'scope': escopos.join(' '),
  });
  return uri.toString();
}

/// O corpo da troca de `code` por token (application/x-www-form-urlencoded).
String corpoDeTroca({
  required String clientId,
  required String code,
  required String redirectUri,
  required String verifier,
}) =>
    Uri(queryParameters: <String, String>{
      'grant_type': 'authorization_code',
      'client_id': clientId,
      'code': code,
      'redirect_uri': redirectUri,
      'code_verifier': verifier,
    }).query;

/// O corpo do `refresh` — o token de acesso expira (≈1 h); o de refresh, não.
String corpoDeRefresh({required String clientId, required String refreshToken}) =>
    Uri(queryParameters: <String, String>{
      'grant_type': 'refresh_token',
      'client_id': clientId,
      'refresh_token': refreshToken,
    }).query;

/// Escopos do Spotify para **criar e atualizar** playlist na conta do usuário.
const List<String> escoposSpotify = <String>[
  'playlist-modify-private',
  'playlist-modify-public',
];
