//! A caixa de cifras da âncora (ADR-0039) com a ponte real e soquetes no
//! loopback: o membro manda e busca pelo mesmo ouvinte TCP do pareamento, o
//! pedido vem selado com a chave do par e o autor é **a chave que selou**.
//! Quem não é da banda, e quem foi removido, não consegue nada.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/stage/cifras_da_banda.dart';
import 'package:kentron_app/src/stage/pareamento_da_banda.dart';

import 'suporte/ancora_de_teste.dart';
import 'suporte/banda_de_teste.dart' show limiteDaRedeDeTeste;
import 'suporte/ponte_real.dart';

const _cho = '{title: Santo}\n{lyrics_scope: grupo}\n[C]Santo, santo\n';

void main() {
  setUpAll(abrirPonteReal);

  late AncoraDeTeste a;

  setUp(() async {
    a = await AncoraDeTeste.abrir();
  });

  tearDown(() async {
    await a.fechar();
  });

  CaixaDeCifras caixa() => a.ancora.servidor.caixa;

  group('o membro manda e a banda busca', () {
    test('a obra chega à caixa com a chave de quem a mandou', () async {
      final ana = await a.entrar('Violão');
      final r = await ana.transporte.enviarCifra(
        tipo: TipoDeEnvio.obra,
        id: 'santo',
        conteudo: _cho,
      );
      expect(r.ok, isTrue);
      expect(r.n, 1);
      final item = caixa().porN(1)!;
      expect(item.autor, ana.chave);
      expect(item.id, 'santo');
      expect(item.conteudo, _cho, reason: 'a origem e o escopo vão junto');
    });

    test(
      'a obra leva o hash e o pai de que partiu, e o item os devolve',
      () async {
        final ana = await a.entrar('Violão');
        final beto = await a.entrar('Baixo');
        final hash = 'a' * 64;
        final pai = 'b' * 64;

        await ana.transporte.enviarCifra(
          tipo: TipoDeEnvio.obra,
          id: 'santo',
          conteudo: _cho,
          hash: hash,
          pai: pai,
        );

        final guardado = caixa().porN(1)!;
        expect(guardado.hash, hash);
        expect(guardado.pai, pai);
        final item = await beto.transporte.pedirCifra(1);
        expect(item!.hash, hash);
        expect(item.pai, pai);
      },
    );

    test('outro membro lista, busca e recebe o mesmo texto', () async {
      final ana = await a.entrar('Violão');
      final beto = await a.entrar('Baixo');
      await ana.transporte.enviarCifra(
        tipo: TipoDeEnvio.obra,
        id: 'santo',
        conteudo: _cho,
      );
      await ana.transporte.enviarCifra(
        tipo: TipoDeEnvio.evento,
        id: 'domingo',
        conteudo: '{"nome":"Domingo"}',
      );

      final lista = await beto.transporte.listarCifras(desde: 0);
      expect(
        lista.itens.map((i) => '${i.tipo.codigo}:${i.id}').toList(),
        <String>['obra:santo', 'evento:domingo'],
      );
      expect(lista.itens.every((i) => i.autor == ana.chave), isTrue);

      final item = await beto.transporte.pedirCifra(1);
      expect(item!.conteudo, _cho);
      expect(item.autor, ana.chave);

      final depois = await beto.transporte.listarCifras(desde: lista.ultimo);
      expect(depois.itens, isEmpty);
      expect(depois.ultimo, 2);
    });

    test('a lista pagina e o cliente junta as páginas', () async {
      final ana = await a.entrar('Violão');
      final beto = await a.entrar('Baixo');
      for (var i = 0; i < 30; i++) {
        // Dois autores: cada um fica abaixo da cota por autor (16) e a lista
        // passa de uma página (24).
        await (i.isEven ? ana : beto).transporte.enviarCifra(
          tipo: TipoDeEnvio.obra,
          id: 'obra-$i',
          conteudo: _cho,
        );
      }
      final todas = await ana.transporte.todasAsCifrasDesde(0);
      expect(todas.itens.map((i) => i.id).toList(), <String>[
        for (var i = 0; i < 30; i++) 'obra-$i',
      ]);
    });

    test('um item que não existe volta como nulo', () async {
      final ana = await a.entrar('Violão');
      expect(await ana.transporte.pedirCifra(99), isNull);
    });
  });

  group('o que a âncora não aceita', () {
    test(
      'o que o membro alega no pedido não vale: o autor é o do selo',
      () async {
        final ana = await a.entrar('Violão');
        final r = RespostaDoEnvio.ler(
          await ana.transporte.conversarComAsCifras(
            jsonEncode(<String, Object?>{
              'v': 1,
              'op': 'enviar',
              'tipo': 'obra',
              'id': 'santo',
              'cho': _cho,
              'autor': 'k-OUTRO',
            }),
          ),
        )!;
        expect(r.ok, isTrue);
        expect(caixa().porN(r.n!)!.autor, ana.chave);
        expect(caixa().desde(0).where((e) => e.autor == 'k-OUTRO'), isEmpty);
      },
    );

    test(
      'grande a ponto de nem caber num quadro: recusa devolvida, sem erro',
      () async {
        final ana = await a.entrar('Violão');
        // Passa dos 16 KiB do quadro: sem a recusa local, o envio estouraria.
        final r = await ana.transporte.enviarCifra(
          tipo: TipoDeEnvio.obra,
          id: 'santo',
          conteudo: 'a' * (20 * 1024),
        );
        expect(r.ok, isFalse);
        expect(r.motivo, MotivoDaRecusa.grandeDemais);
      },
    );

    test('grande demais: recusado no membro, sem abrir conexão', () async {
      final ana = await a.entrar('Violão');
      final r = await ana.transporte.enviarCifra(
        tipo: TipoDeEnvio.obra,
        id: 'santo',
        conteudo: 'a' * (cifraMaximaEmBytes + 1),
      );
      expect(r.ok, isFalse);
      expect(r.motivo, MotivoDaRecusa.grandeDemais);
      expect(caixa().entradas, 0);
    });

    test(
      'grande demais: a âncora recusa de novo se o membro não recusou',
      () async {
        final ana = await a.entrar('Violão');
        // Cabe no quadro (13 KiB < 16 KiB) mas passa do limite da obra (12 KiB).
        final r = RespostaDoEnvio.ler(
          await ana.transporte.conversarComAsCifras(
            jsonEncode(<String, Object?>{
              'v': 1,
              'op': 'enviar',
              'tipo': 'obra',
              'id': 'santo',
              'cho': 'a' * (13 * 1024),
            }),
          ),
        )!;
        expect(r.ok, isFalse);
        expect(r.motivo, MotivoDaRecusa.grandeDemais);
        expect(caixa().entradas, 0);
      },
    );

    test(
      'quem não é da banda leva a conexão fechada e a caixa não muda',
      () async {
        final ouvinte = a.ancora.servidor;
        final socket = await Socket.connect(
          InternetAddress.loopbackIPv4,
          a.ancora.porta,
        );
        final fim = Completer<void>();
        final recebido = BytesBuilder();
        socket.listen(
          recebido.add,
          onDone: fim.complete,
          onError: (Object _) => fim.complete(),
        );
        // O modo da caixa, e um pedido "selado" por quem não tem chave nenhuma.
        socket.add(<int>[0, 0, 0, 1, modoDeCifra]);
        final lixo = Uint8List.fromList(List<int>.generate(120, (i) => i));
        socket.add(<int>[0, 0, 0, lixo.length, ...lixo]);
        await socket.flush();
        await fim.future.timeout(limiteDaRedeDeTeste);
        expect(recebido.length, 0, reason: 'sem resposta, sem motivo');
        expect(ouvinte.caixa.entradas, 0);
        await socket.close();
      },
    );

    test(
      'quem fala sem ser da banda conta como falha e cai em quarentena',
      () async {
        Future<void> intruso() async {
          final socket = await Socket.connect(
            InternetAddress.loopbackIPv4,
            a.ancora.porta,
          );
          final fim = Completer<void>();
          socket.listen(
            (_) {},
            onDone: fim.complete,
            onError: (Object _) => fim.complete(),
          );
          socket.add(<int>[0, 0, 0, 1, modoDeCifra]);
          final lixo = List<int>.generate(120, (i) => i);
          socket.add(<int>[0, 0, 0, lixo.length, ...lixo]);
          await socket.flush();
          await fim.future.timeout(limiteDaRedeDeTeste);
          await socket.close();
        }

        expect(a.ancora.servidor.emQuarentena('127.0.0.1'), isFalse);
        const limite = LimitesDoOuvinte();
        for (var i = 0; i < limite.falhasParaQuarentena - 1; i++) {
          await intruso();
        }
        expect(
          a.ancora.servidor.emQuarentena('127.0.0.1'),
          isFalse,
          reason: 'ainda abaixo do limite de falhas',
        );
        await intruso();
        expect(a.ancora.servidor.emQuarentena('127.0.0.1'), isTrue);
        expect(a.ancora.servidor.caixa.entradas, 0);
      },
    );

    test(
      'remover o músico tira da caixa o que ele tinha mandado (N-19)',
      () async {
        final ana = await a.entrar('Violão');
        final beto = await a.entrar('Baixo');
        await ana.transporte.enviarCifra(
          tipo: TipoDeEnvio.obra,
          id: 'santo-ana',
          conteudo: _cho,
        );
        await beto.transporte.enviarCifra(
          tipo: TipoDeEnvio.obra,
          id: 'santo-beto',
          conteudo: _cho,
        );
        expect(caixa().entradas, 2);

        await a.ancora.removerMembro(ana.chave);
        expect(caixa().desde(0).map((e) => e.autor).toList(), <String>[
          beto.chave,
        ]);
        expect(caixa().bytes, utf8.encode(_cho).length);
      },
    );

    test('quem foi removido da banda não manda mais nada', () async {
      final ana = await a.entrar('Violão');
      expect(
        (await ana.transporte.enviarCifra(
          tipo: TipoDeEnvio.obra,
          id: 'santo',
          conteudo: _cho,
        )).ok,
        isTrue,
      );
      a.host.remover(membro: ana.chave);
      await expectLater(
        ana.transporte.enviarCifra(
          tipo: TipoDeEnvio.obra,
          id: 'outra',
          conteudo: _cho,
        ),
        throwsA(isA<ErroDePareamento>()),
      );
      expect(caixa().desde(0).map((e) => e.id).toList(), <String>['santo']);
    });
  });

  test(
    'a caixa não atrapalha o pareamento: um músico novo entra com ela em uso',
    () async {
      final ana = await a.entrar('Violão');
      await ana.transporte.enviarCifra(
        tipo: TipoDeEnvio.obra,
        id: 'santo',
        conteudo: _cho,
      );
      final beto = await a.entrar('Baixo');
      expect((await beto.transporte.listarCifras(desde: 0)).itens.length, 1);
    },
  );
}
