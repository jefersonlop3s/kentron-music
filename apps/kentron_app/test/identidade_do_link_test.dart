import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/stage/identidade_do_link.dart';

void main() {
  group('parser de link de música (ADR-0013)', () {
    const id = 'dQw4w9WgXcQ';

    test('aceita as formas canônicas e variantes do YouTube', () {
      final links = <String>[
        'https://www.youtube.com/watch?v=$id',
        'https://youtube.com/watch?v=$id&t=42s',
        'https://m.youtube.com/watch?v=$id',
        'https://music.youtube.com/watch?v=$id',
        'https://youtu.be/$id',
        'https://youtu.be/$id?si=abc',
        'https://www.youtube.com/shorts/$id',
        'https://www.youtube.com/embed/$id',
        'https://www.youtube.com/live/$id',
        'https://www.youtube-nocookie.com/embed/$id',
        '  https://youtu.be/$id  ',
      ];
      for (final texto in links) {
        final link = analisarLinkDeMusica(texto);
        expect(link, isNotNull, reason: texto);
        expect(link!.provedor, ProvedorDeLink.youtube);
        expect(link.id, id);
        expect(
          link.urlCanonica.toString(),
          'https://www.youtube.com/watch?v=$id',
        );
      }
    });

    test('recusa hosts, caminhos e ids que não são vídeo', () {
      for (final texto in <String>[
        '',
        'não é um link',
        'ftp://youtu.be/$id',
        'https://example.com/watch?v=$id',
        'https://www.youtube.com/playlist?list=PL123',
        'https://www.youtube.com/watch?v=curto',
        'https://www.youtube.com/watch?v=1234567890!',
        'https://youtu.be/',
        'https://www.youtube.com/watch?v=abcdefghijk extra',
      ]) {
        expect(analisarLinkDeMusica(texto), isNull, reason: texto);
      }
    });

    test('duração ISO-8601 vira segundos e texto inválido vira null', () {
      expect(duracaoIso8601EmSegundos('PT4M13S'), 253);
      expect(duracaoIso8601EmSegundos('PT1H2M3S'), 3723);
      expect(duracaoIso8601EmSegundos('P1DT2H3M4S'), 93784);
      expect(duracaoIso8601EmSegundos('PT0S'), 0);
      expect(duracaoIso8601EmSegundos('PT13.6S'), 14);
      expect(duracaoIso8601EmSegundos(''), isNull);
      expect(duracaoIso8601EmSegundos('P'), isNull);
      expect(duracaoIso8601EmSegundos('PT'), isNull);
      expect(duracaoIso8601EmSegundos('4M13S'), isNull);
    });
  });

  group('resolver identidade pela API oficial', () {
    late HttpServer servidor;
    late List<Uri> pedidos;
    late String corpoDaResposta;
    late int statusDaResposta;

    setUp(() async {
      pedidos = <Uri>[];
      statusDaResposta = 200;
      corpoDaResposta = jsonEncode(<String, dynamic>{
        'items': <Map<String, dynamic>>[
          <String, dynamic>{
            'id': 'dQw4w9WgXcQ',
            'snippet': <String, dynamic>{
              'title': 'Santo (Ao Vivo)',
              'channelTitle': 'Banda X',
            },
            'contentDetails': <String, dynamic>{'duration': 'PT4M13S'},
          },
        ],
      });
      servidor = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      servidor.listen((pedido) async {
        pedidos.add(pedido.uri);
        pedido.response.statusCode = statusDaResposta;
        pedido.response.headers.contentType = ContentType.json;
        pedido.response.write(corpoDaResposta);
        await pedido.response.close();
      });
    });

    tearDown(() async {
      await servidor.close(force: true);
    });

    Uri endpointLocal() => Uri.parse(
      'http://127.0.0.1:${servidor.port}/youtube/v3/videos',
    );

    test('resolve título, artista, duração e versão num servidor HTTP local', () async {
      final r = await resolverIdentidadeDoLink(
        'https://youtu.be/dQw4w9WgXcQ',
        chaveApi: 'chave-de-teste-nao-real',
        endpoint: endpointLocal(),
      );

      expect(r.provedor, ProvedorDeLink.youtube);
      expect(r.id, 'dQw4w9WgXcQ');
      expect(r.titulo, 'Santo (Ao Vivo)');
      expect(r.artista, 'Banda X');
      expect(r.duracaoSegundos, 253);
      expect(r.versao, 'Ao Vivo');
      expect(r.fonte, 'YouTube Data API v3');
      expect(pedidos, hasLength(1));
      expect(pedidos.single.path, '/youtube/v3/videos');
      expect(pedidos.single.queryParameters['part'], 'snippet,contentDetails');
      expect(pedidos.single.queryParameters['id'], 'dQw4w9WgXcQ');
      expect(
        pedidos.single.queryParameters['key'],
        'chave-de-teste-nao-real',
      );
    });

    test('título sem marca de versão devolve versao nula', () async {
      corpoDaResposta = corpoDaResposta.replaceAll(
        'Santo (Ao Vivo)',
        'Santo',
      );
      final r = await resolverIdentidadeDoLink(
        'https://www.youtube.com/watch?v=dQw4w9WgXcQ',
        chaveApi: 'chave-de-teste-nao-real',
        endpoint: endpointLocal(),
      );
      expect(r.titulo, 'Santo');
      expect(r.versao, isNull);
    });

    test('chave ausente falha alto sem tocar a rede', () async {
      await expectLater(
        resolverIdentidadeDoLink(
          'https://youtu.be/dQw4w9WgXcQ',
          chaveApi: '',
          endpoint: endpointLocal(),
        ),
        throwsA(
          isA<ErroDeLink>().having(
            (e) => e.mensagem,
            'mensagem',
            contains('KENTRON_YOUTUBE_API_KEY'),
          ),
        ),
      );
      expect(pedidos, isEmpty);
    });

    test('link inválido falha alto sem tocar a rede', () async {
      await expectLater(
        resolverIdentidadeDoLink(
          'https://example.com/musica',
          chaveApi: 'chave-de-teste-nao-real',
          endpoint: endpointLocal(),
        ),
        throwsA(
          isA<ErroDeLink>().having(
            (e) => e.mensagem,
            'mensagem',
            contains('link não reconhecido'),
          ),
        ),
      );
      expect(pedidos, isEmpty);
    });

    test('erro HTTP mostra a mensagem da API e nunca a chave', () async {
      statusDaResposta = 403;
      const chave = 'chave-secreta-que-nao-pode-vazar';
      corpoDaResposta = jsonEncode(<String, dynamic>{
        'error': <String, dynamic>{
          'code': 403,
          'message': 'quota excedida para $chave',
        },
      });
      await expectLater(
        resolverIdentidadeDoLink(
          'https://youtu.be/dQw4w9WgXcQ',
          chaveApi: chave,
          endpoint: endpointLocal(),
        ),
        throwsA(
          isA<ErroDeLink>().having(
            (e) => e.mensagem,
            'mensagem',
            allOf(contains('403'), contains('quota excedida'), isNot(contains(chave))),
          ),
        ),
      );
    });

    test('JSON sem item, duração inválida ou campo vazio falha alto', () async {
      for (final corpo in <String>[
        'não é json',
        '{"items":[]}',
        '{"items":[{"id":"dQw4w9WgXcQ","snippet":{"title":"Santo","channelTitle":"Banda"},"contentDetails":{"duration":"inválida"}}]}',
        '{"items":[{"id":"dQw4w9WgXcQ","snippet":{"title":"","channelTitle":"Banda"},"contentDetails":{"duration":"PT1M"}}]}',
        '{"items":[{"id":"outro","snippet":{"title":"Santo","channelTitle":"Banda"},"contentDetails":{"duration":"PT1M"}}]}',
      ]) {
        corpoDaResposta = corpo;
        await expectLater(
          resolverIdentidadeDoLink(
            'https://youtu.be/dQw4w9WgXcQ',
            chaveApi: 'chave-de-teste-nao-real',
            endpoint: endpointLocal(),
          ),
          throwsA(isA<ErroDeLink>()),
          reason: corpo,
        );
      }
    });
  });
}
