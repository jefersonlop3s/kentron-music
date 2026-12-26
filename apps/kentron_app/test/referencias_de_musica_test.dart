import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/stage/identidade_do_link.dart';
import 'package:kentron_app/src/stage/referencias_de_musica.dart';

ReferenciaDeMusica _ref({
  String id = 'dQw4w9WgXcQ',
  String titulo = 'Santo (Ao Vivo)',
  String artista = 'Banda X',
  int duracao = 253,
  String? versao = 'Ao Vivo',
}) => ReferenciaDeMusica(
  provedor: ProvedorDeLink.youtube,
  id: id,
  urlCanonica: Uri.parse('https://www.youtube.com/watch?v=$id'),
  titulo: titulo,
  artista: artista,
  duracaoSegundos: duracao,
  fonte: 'YouTube Data API v3',
  versao: versao,
);

void main() {
  group('ReferenciaDeMusica', () {
    test('identidade resolvida vira referência sem perder campos', () {
      final identidade = IdentidadeDaObraPorLink(
        provedor: ProvedorDeLink.youtube,
        id: 'dQw4w9WgXcQ',
        urlCanonica: Uri.parse('https://www.youtube.com/watch?v=dQw4w9WgXcQ'),
        titulo: 'Santo (Ao Vivo)',
        artista: 'Banda X',
        duracaoSegundos: 253,
        versao: 'Ao Vivo',
        fonte: 'YouTube Data API v3',
      );
      final r = ReferenciaDeMusica.daIdentidade(identidade);
      expect(r.chave, 'youtube:dQw4w9WgXcQ');
      expect(r.titulo, 'Santo (Ao Vivo)');
      expect(r.artista, 'Banda X');
      expect(r.duracaoSegundos, 253);
      expect(r.versao, 'Ao Vivo');
      expect(r.paraJson()['provedor'], 'youtube');
    });

    test('ida e volta pelo JSON preserva versão ausente como null', () {
      final r = _ref(versao: null);
      final lido = ReferenciaDeMusica.deJson(r.paraJson());
      expect(lido, r);
      expect(lido.versao, isNull);
      expect(lido.paraJson().containsKey('versao'), isFalse);
    });

    test('JSON inválido falha alto', () {
      for (final Object? ruim in <Object?>[
        null,
        <String, Object?>{},
        <String, Object?>{..._ref().paraJson(), 'provedor': 'spotify'},
        <String, Object?>{..._ref().paraJson(), 'id': ''},
        <String, Object?>{..._ref().paraJson(), 'url': 'não é url'},
        <String, Object?>{..._ref().paraJson(), 'titulo': ''},
        <String, Object?>{..._ref().paraJson(), 'artista': 1},
        <String, Object?>{..._ref().paraJson(), 'duracaoSegundos': -1},
        <String, Object?>{..._ref().paraJson(), 'fonte': ''},
        <String, Object?>{..._ref().paraJson(), 'versao': 1},
      ]) {
        expect(
          () => ReferenciaDeMusica.deJson(ruim),
          throwsFormatException,
          reason: '$ruim',
        );
      }
    });
  });

  group('arquivo local referencias.json', () {
    late Directory tmp;

    setUp(() => tmp = Directory.systemTemp.createTempSync('kentron-ref-'));
    tearDown(() => tmp.deleteSync(recursive: true));

    test('arquivo ausente é playlist vazia', () async {
      expect(await carregarReferencias(raiz: tmp.path), isEmpty);
    });

    test('grava e lê preservando a ordem e os dados', () async {
      final a = _ref();
      final b = _ref(
        id: 'abcdefghijk',
        titulo: 'Outra',
        artista: 'Banda Y',
        duracao: 100,
        versao: null,
      );
      await salvarReferencias(<ReferenciaDeMusica>[a, b], raiz: tmp.path);
      final arquivo = arquivoDeReferencias(raiz: tmp.path);
      expect(arquivo.existsSync(), isTrue);
      expect(arquivo.readAsStringSync(), contains('"schema": 1'));
      expect(await carregarReferencias(raiz: tmp.path), <ReferenciaDeMusica>[
        a,
        b,
      ]);
    });

    test('JSON corrompido não vira playlist vazia silenciosamente', () async {
      final arquivo = arquivoDeReferencias(raiz: tmp.path);
      arquivo.writeAsStringSync('{ não é json');
      await expectLater(
        carregarReferencias(raiz: tmp.path),
        throwsFormatException,
      );
      arquivo.writeAsStringSync(jsonEncode(<String, Object?>{'schema': 1}));
      await expectLater(
        carregarReferencias(raiz: tmp.path),
        throwsFormatException,
      );
      arquivo.writeAsStringSync(
        jsonEncode(<String, Object?>{
          'schema': 1,
          'referencias': <Object?>[
            <String, Object?>{'provedor': 'youtube', 'id': 'x'},
          ],
        }),
      );
      await expectLater(
        carregarReferencias(raiz: tmp.path),
        throwsFormatException,
      );
    });
  });

  group('operações da playlist', () {
    test('adicionar deduplica pelo provedor e id e atualiza no lugar', () {
      final a = _ref();
      final b = _ref(id: 'abcdefghijk', titulo: 'Outra');
      final r1 = adicionarReferencia(<ReferenciaDeMusica>[a], b);
      expect(r1.jaExistia, isFalse);
      expect(r1.lista, <ReferenciaDeMusica>[a, b]);

      final aNovo = _ref(titulo: 'Santo (Ao Vivo) — remaster');
      final r2 = adicionarReferencia(r1.lista, aNovo);
      expect(r2.jaExistia, isTrue);
      expect(r2.lista, <ReferenciaDeMusica>[aNovo, b]);
    });

    test('remover tira só a chave pedida', () {
      final a = _ref();
      final b = _ref(id: 'abcdefghijk');
      expect(removerReferencia(<ReferenciaDeMusica>[a, b], a.chave), <
        ReferenciaDeMusica
      >[b]);
      expect(removerReferencia(<ReferenciaDeMusica>[a, b], 'youtube:nao'), <
        ReferenciaDeMusica
      >[a, b]);
    });

    test('mover troca a posição e nunca sai dos limites', () {
      final a = _ref();
      final b = _ref(id: 'abcdefghijk');
      final c = _ref(id: 'zyxwvutsrqp');
      expect(
        moverReferencia(<ReferenciaDeMusica>[a, b, c], b.chave, -1),
        <ReferenciaDeMusica>[b, a, c],
      );
      expect(
        moverReferencia(<ReferenciaDeMusica>[a, b, c], b.chave, 1),
        <ReferenciaDeMusica>[a, c, b],
      );
      expect(
        moverReferencia(<ReferenciaDeMusica>[a, b, c], a.chave, -1),
        <ReferenciaDeMusica>[a, b, c],
      );
      expect(
        moverReferencia(<ReferenciaDeMusica>[a, b, c], c.chave, 1),
        <ReferenciaDeMusica>[a, b, c],
      );
    });
  });
}
