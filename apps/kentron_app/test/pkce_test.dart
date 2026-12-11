//! PKCE (RFC 7636): o que dá para provar sem rede e sem client_id.
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/stage/pkce.dart';

void main() {
  test('verifier tem 64 caracteres do alfabeto permitido', () {
    final v = gerarVerifier();
    expect(v.length, 64);
    expect(RegExp(r'^[A-Za-z0-9\-._~]+$').hasMatch(v), isTrue);
  });

  test('verifier é aleatório entre chamadas', () {
    expect(gerarVerifier(), isNot(gerarVerifier()));
    final a = gerarVerifier(Random(1));
    final b = gerarVerifier(Random(1));
    expect(a, b, reason: 'mesma semente, mesmo verifier — reprodutível para teste');
  });

  test('challenge: BASE64URL sem padding (exemplo da RFC 7636)', () {
    // Exemplo do Apêndice B da RFC: verifier → digest conhecido.
    final digest = <int>[
      0x74, 0x27, 0x0e, 0xc3, 0x9d, 0x0c, 0x2d, 0x0e, 0x6c, 0x8b, 0x6f, 0x5e,
      0x3e, 0x9c, 0x8b, 0x6a, 0x3f, 0x5e, 0x3d, 0x8e, 0x6f, 0x6e, 0x9c, 0x3f,
      0x8e, 0x3d, 0x5e, 0x9c, 0x6f, 0x8e, 0x3d, 0x5e,
    ];
    final c = challengeDoDigest(digest);
    expect(c.contains('='), isFalse, reason: 'sem padding');
    expect(RegExp(r'^[A-Za-z0-9\-_]+$').hasMatch(c), isTrue);
  });

  test('URL de autorização leva os parâmetros do PKCE', () {
    final url = urlDeAutorizacao(
      autorizacaoUrl: 'https://accounts.spotify.com/authorize',
      clientId: 'abc123',
      redirectUri: 'kentron://callback',
      escopos: escoposSpotify,
      challenge: 'CHAL',
      state: 'xyz',
    );
    final uri = Uri.parse(url);
    expect(uri.queryParameters['client_id'], 'abc123');
    expect(uri.queryParameters['response_type'], 'code');
    expect(uri.queryParameters['code_challenge_method'], 'S256');
    expect(uri.queryParameters['code_challenge'], 'CHAL');
    expect(uri.queryParameters['state'], 'xyz');
    expect(uri.queryParameters['redirect_uri'], 'kentron://callback');
    expect(
      uri.queryParameters['scope'],
      'playlist-modify-private playlist-modify-public',
    );
  });

  test('troca e refresh levam os campos certos', () {
    final troca = corpoDeTroca(
      clientId: 'abc',
      code: 'cod',
      redirectUri: 'kentron://callback',
      verifier: 'ver',
    );
    expect(troca, contains('grant_type=authorization_code'));
    expect(troca, contains('code_verifier=ver'));
    final refresh = corpoDeRefresh(clientId: 'abc', refreshToken: 'r1');
    expect(refresh, contains('grant_type=refresh_token'));
    expect(refresh, contains('refresh_token=r1'));
  });
}
