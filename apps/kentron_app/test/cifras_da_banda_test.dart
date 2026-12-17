import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/stage/cifras_da_banda.dart';
import 'package:kentron_app/src/stage/pareamento_da_banda.dart'
    show quadroMaximo;

/// A caixa de cifras da âncora (ADR-0039): o que um membro manda à banda fica
/// aqui até os outros buscarem. Memória só, limites duros, nunca sobrescreve a
/// versão de outro autor e sempre diz **quem** mandou pela chave que selou.
const _cho = '{title: Santo}\n[C]Santo, santo\n';

CaixaDeCifras _caixa({
  int maxEntradas = 64,
  int maxBytes = 512 * 1024,
  int? maxEntradasPorAutor,
  int? maxBytesPorAutor,
}) => CaixaDeCifras(
  maxEntradas: maxEntradas,
  maxBytes: maxBytes,
  maxEntradasPorAutor: maxEntradasPorAutor,
  maxBytesPorAutor: maxBytesPorAutor,
  agora: () => 7,
);

void main() {
  group('o que a caixa aceita', () {
    test('guarda a obra com a chave de quem a mandou', () {
      final caixa = _caixa();
      final r = caixa.guardar(
        autor: 'k-ana',
        tipo: TipoDeEnvio.obra,
        id: 'santo',
        conteudo: _cho,
      );
      expect(r.ok, isTrue);
      expect(r.n, 1);
      final item = caixa.porN(1)!;
      expect(item.autor, 'k-ana');
      expect(item.id, 'santo');
      expect(item.conteudo, _cho);
      expect(item.tipo, TipoDeEnvio.obra);
      expect(item.emMs, 7);
      expect(caixa.entradas, 1);
      expect(caixa.bytes, utf8.encode(_cho).length);
    });

    test('o mesmo conteúdo do mesmo autor não duplica', () {
      final caixa = _caixa();
      final a = caixa.guardar(
        autor: 'k-ana',
        tipo: TipoDeEnvio.obra,
        id: 'santo',
        conteudo: _cho,
      );
      final b = caixa.guardar(
        autor: 'k-ana',
        tipo: TipoDeEnvio.obra,
        id: 'santo',
        conteudo: _cho,
      );
      expect(b.ok, isTrue);
      expect(b.n, a.n, reason: 'a entrada que já existia');
      expect(caixa.entradas, 1);
      expect(caixa.ultimo, 1, reason: 'repetir não gera estado novo');
    });

    test('a versão nova do mesmo autor troca a dele, e só a dele', () {
      final caixa = _caixa();
      caixa.guardar(
        autor: 'k-ana',
        tipo: TipoDeEnvio.obra,
        id: 'santo',
        conteudo: _cho,
      );
      caixa.guardar(
        autor: 'k-beto',
        tipo: TipoDeEnvio.obra,
        id: 'santo',
        conteudo: '{title: Santo}\n[D]Santo\n',
      );
      final nova = caixa.guardar(
        autor: 'k-ana',
        tipo: TipoDeEnvio.obra,
        id: 'santo',
        conteudo: '{title: Santo}\n[E]Santo\n',
      );
      expect(nova.n, 3);
      expect(caixa.entradas, 2, reason: 'a da Ana foi trocada, a do Beto não');
      expect(caixa.desde(0).map((e) => '${e.autor}:${e.n}').toList(), <String>[
        'k-beto:2',
        'k-ana:3',
      ]);
    });

    test('obra e evento com o mesmo id são coisas diferentes', () {
      final caixa = _caixa();
      caixa.guardar(
        autor: 'k-ana',
        tipo: TipoDeEnvio.obra,
        id: 'domingo',
        conteudo: _cho,
      );
      caixa.guardar(
        autor: 'k-ana',
        tipo: TipoDeEnvio.evento,
        id: 'domingo',
        conteudo: '{"nome":"Domingo"}',
      );
      expect(caixa.entradas, 2);
    });
  });

  group('o que a caixa recusa, e por quê', () {
    MotivoDaRecusa? motivo(
      String id,
      String conteudo, {
      TipoDeEnvio tipo = TipoDeEnvio.obra,
    }) => _caixa()
        .guardar(autor: 'k-ana', tipo: tipo, id: id, conteudo: conteudo)
        .motivo;

    test('id que não serve de nome de arquivo', () {
      for (final id in <String>[
        '',
        '..',
        '../santo',
        'a/b',
        r'a\b',
        '.oculto',
        'a b',
        'santo\n',
        'x' * 97,
      ]) {
        expect(motivo(id, _cho), MotivoDaRecusa.idInvalido, reason: id);
      }
      expect(motivo('santo-1.v2_b', _cho), isNull);
    });

    test('conteúdo vazio, em branco ou com NUL', () {
      expect(motivo('santo', ''), MotivoDaRecusa.conteudoInvalido);
      expect(motivo('santo', '  \n '), MotivoDaRecusa.conteudoInvalido);
      expect(motivo('santo', 'a\u0000b'), MotivoDaRecusa.conteudoInvalido);
    });

    test('grande demais: no limite passa, um byte a mais não', () {
      final noLimite = 'a' * cifraMaximaEmBytes;
      expect(motivo('santo', noLimite), isNull);
      expect(
        motivo('santo', '${noLimite}a'),
        MotivoDaRecusa.grandeDemais,
        reason: 'conta bytes, não caracteres',
      );
      // 3 bytes por caractere: 4.096 deles passam do limite de 12 KiB.
      expect(motivo('santo', '€' * 4097), MotivoDaRecusa.grandeDemais);
    });

    test('o limite do quadro conta o JSON escapado, não só o texto', () {
      // Aspas e quebras de linha dobram de tamanho no JSON: 12 KiB de aspas
      // cabem no limite do texto e **não** cabem no quadro.
      final aspas = '"' * cifraMaximaEmBytes;
      expect(motivo('santo', aspas), MotivoDaRecusa.grandeDemais);
    });

    test('um evento é JSON; texto solto não vale', () {
      expect(
        motivo('domingo', 'isto não é json', tipo: TipoDeEnvio.evento),
        MotivoDaRecusa.conteudoInvalido,
      );
      expect(
        motivo('domingo', '[1,2]', tipo: TipoDeEnvio.evento),
        MotivoDaRecusa.conteudoInvalido,
        reason: 'o evento é um objeto',
      );
      expect(
        motivo('domingo', '{"nome":"x"}', tipo: TipoDeEnvio.evento),
        isNull,
      );
    });

    test('o maior item que a caixa aceita cabe num quadro cifrado', () {
      // Para cada tipo de caractere, o texto mais longo que a caixa aceita, com
      // o id e a chave no tamanho máximo: o que ela devolve tem que caber no
      // quadro do transporte cifrado (o selo gasta 61 bytes).
      expect(quadroDeCifraMaximo + 61, lessThanOrEqualTo(quadroMaximo));
      for (final unidade in <String>['\n', '"', r'\', 'a', '€']) {
        var baixo = 1; // aceito
        var alto = cifraMaximaEmBytes + 1; // recusado
        while (alto - baixo > 1) {
          final meio = (baixo + alto) ~/ 2;
          final aceito =
              validarEnvio(
                tipo: TipoDeEnvio.obra,
                id: 'x' * 96,
                conteudo: 'a${unidade * meio}',
              ) ==
              null;
          if (aceito) {
            baixo = meio;
          } else {
            alto = meio;
          }
        }
        final caixa = _caixa();
        final id = 'x' * 96;
        final r = caixa.guardar(
          autor: 'f' * 64,
          tipo: TipoDeEnvio.obra,
          id: id,
          conteudo: 'a${unidade * baixo}',
        );
        expect(r.ok, isTrue, reason: 'o maior aceito de "$unidade"');
        final resposta = caixa.responder(
          autor: 'a' * 64,
          pedido: PedidoDaCaixa.pedir(n: 1),
        );
        expect(
          utf8.encode(resposta).length,
          lessThanOrEqualTo(quadroDeCifraMaximo),
          reason: 'a resposta de "$unidade" × $baixo',
        );
        final pedidoDeEnvio = PedidoDaCaixa.enviar(
          tipo: TipoDeEnvio.obra,
          id: id,
          conteudo: 'a${unidade * baixo}',
          hash: 'f' * 64,
          pai: 'f' * 64,
        );
        expect(
          utf8.encode(pedidoDeEnvio).length,
          lessThanOrEqualTo(quadroDeCifraMaximo),
        );
        expect(
          validarEnvio(
            tipo: TipoDeEnvio.obra,
            id: id,
            conteudo: 'a${unidade * (baixo + 1)}',
          ),
          MotivoDaRecusa.grandeDemais,
        );
      }
    });
  });

  group('os limites da caixa', () {
    test('no limite de entradas a mais antiga sai', () {
      final caixa = _caixa(maxEntradas: 3);
      for (var i = 1; i <= 5; i++) {
        caixa.guardar(
          autor: 'k-ana',
          tipo: TipoDeEnvio.obra,
          id: 'obra-$i',
          conteudo: _cho,
        );
      }
      expect(caixa.entradas, 3);
      expect(caixa.desde(0).map((e) => e.id).toList(), <String>[
        'obra-3',
        'obra-4',
        'obra-5',
      ]);
      expect(caixa.porN(1), isNull);
    });

    test('no limite de bytes as mais antigas saem até caber', () {
      final caixa = _caixa(maxBytes: 3000);
      final mil = 'a' * 1000;
      for (var i = 1; i <= 4; i++) {
        caixa.guardar(
          autor: 'k-ana',
          tipo: TipoDeEnvio.obra,
          id: 'obra-$i',
          conteudo: mil,
        );
      }
      expect(caixa.bytes, lessThanOrEqualTo(3000));
      expect(caixa.entradas, 3);
      expect(caixa.porN(1), isNull);
      expect(caixa.porN(4), isNotNull);
    });

    test(
      'a cota por autor não deixa um membro expulsar as cifras dos outros',
      () {
        // N-17: o teto global é 3 e a cota por autor é 2. Com o Beto primeiro,
        // a quarta entrada da Ana não pode levar a do Beto: leva a mais antiga
        // da própria Ana.
        final caixa = _caixa(maxEntradas: 3, maxEntradasPorAutor: 2);
        caixa.guardar(
          autor: 'k-beto',
          tipo: TipoDeEnvio.obra,
          id: 'b1',
          conteudo: _cho,
        );
        for (var i = 1; i <= 3; i++) {
          caixa.guardar(
            autor: 'k-ana',
            tipo: TipoDeEnvio.obra,
            id: 'a$i',
            conteudo: _cho,
          );
        }
        expect(caixa.entradas, 3);
        expect(caixa.desde(0).map((e) => e.id).toList(), <String>[
          'b1',
          'a2',
          'a3',
        ]);
        expect(
          caixa.porN(2),
          isNull,
          reason: 'a1 saiu, foi a mais antiga da Ana',
        );
      },
    );

    test('a cota de bytes por autor também tira só do próprio autor', () {
      final caixa = _caixa(
        maxEntradas: 10,
        maxBytes: 5000,
        maxBytesPorAutor: 2000,
      );
      caixa.guardar(
        autor: 'k-beto',
        tipo: TipoDeEnvio.obra,
        id: 'b1',
        conteudo: 'b' * 1500,
      );
      for (var i = 1; i <= 3; i++) {
        caixa.guardar(
          autor: 'k-ana',
          tipo: TipoDeEnvio.obra,
          id: 'a$i',
          conteudo: 'a' * 1000,
        );
      }
      expect(caixa.porN(1), isNotNull, reason: 'a do Beto continua');
      expect(caixa.desde(0).map((e) => '${e.autor}:${e.id}').toList(), <String>[
        'k-beto:b1',
        'k-ana:a2',
        'k-ana:a3',
      ]);
      expect(caixa.bytes, 3500);
    });

    test('remover o autor tira as entradas dele e não mexe nas dos outros', () {
      final caixa = _caixa();
      caixa.guardar(
        autor: 'k-ana',
        tipo: TipoDeEnvio.obra,
        id: 'a1',
        conteudo: _cho,
      );
      caixa.guardar(
        autor: 'k-beto',
        tipo: TipoDeEnvio.obra,
        id: 'b1',
        conteudo: _cho,
      );
      caixa.guardar(
        autor: 'k-ana',
        tipo: TipoDeEnvio.evento,
        id: 'a2',
        conteudo: '{"nome":"Domingo"}',
      );
      final removidos = caixa.removerAutor('k-ana');
      expect(removidos, 2);
      expect(caixa.entradas, 1);
      expect(caixa.desde(0).single.id, 'b1');
      expect(caixa.bytes, utf8.encode(_cho).length);
      expect(caixa.ultimo, 3, reason: 'a numeração não recua');
      expect(caixa.removerAutor('k-ninguem'), 0);
    });

    test('removerAutoresFora poda quem saiu e preserva quem ficou', () {
      final caixa = _caixa();
      for (final autor in <String>['k-ana', 'k-beto', 'k-caio']) {
        caixa.guardar(
          autor: autor,
          tipo: TipoDeEnvio.obra,
          id: 'santo',
          conteudo: _cho,
        );
      }
      final removidos = caixa.removerAutoresFora(<String>{'k-beto'});
      expect(removidos, 2);
      expect(caixa.desde(0).map((e) => e.autor).toList(), <String>['k-beto']);
      expect(caixa.bytes, utf8.encode(_cho).length);
    });

    test(
      'a numeração só cresce, mesmo depois de a caixa expulsar entradas',
      () {
        final caixa = _caixa(maxEntradas: 1);
        caixa.guardar(
          autor: 'k-ana',
          tipo: TipoDeEnvio.obra,
          id: 'a',
          conteudo: _cho,
        );
        caixa.guardar(
          autor: 'k-ana',
          tipo: TipoDeEnvio.obra,
          id: 'b',
          conteudo: _cho,
        );
        expect(caixa.ultimo, 2);
        expect(caixa.desde(1).single.id, 'b');
        expect(caixa.desde(2), isEmpty);
      },
    );
  });

  group('quem é a caixa', () {
    test('cada caixa tem a sua identidade, e a lista a carrega', () {
      final a = _caixa();
      final b = _caixa();
      expect(a.id, isNot(b.id), reason: 'uma âncora nova, uma caixa nova');
      final lida = RespostaDaLista.ler(
        a.responder(autor: 'k', pedido: PedidoDaCaixa.listar(desde: 0)),
      )!;
      expect(lida.caixa, a.id);
      expect(
        RespostaDaLista.ler('{"ok":true,"ultimo":0,"itens":[]}')!.caixa,
        isNull,
        reason: 'uma âncora que não diz continua legível',
      );
    });
  });

  group('juntar as páginas da lista', () {
    ResumoDeEnvio resumo(int n) => ResumoDeEnvio(
      n: n,
      tipo: TipoDeEnvio.obra,
      id: 'o$n',
      autor: 'k',
      bytes: 1,
      emMs: 0,
    );

    test('segue o cursor até a última página', () async {
      final pedidos = <int>[];
      final todas = await juntarPaginas(
        desde: 0,
        buscar: (desde) async {
          pedidos.add(desde);
          return switch (desde) {
            0 => RespostaDaLista(
              ultimo: 2,
              mais: true,
              caixa: 'c1',
              itens: [resumo(1), resumo(2)],
            ),
            2 => RespostaDaLista(ultimo: 3, caixa: 'c1', itens: [resumo(3)]),
            _ => throw StateError('cursor inesperado $desde'),
          };
        },
      );
      expect(pedidos, <int>[0, 2]);
      expect(todas.caixa, 'c1', reason: 'a caixa da primeira página');
      expect(todas.itens.map((i) => i.n).toList(), <int>[1, 2, 3]);
      expect(todas.ultimo, 3, reason: 'o cursor é o da última página');
    });

    test(
      'uma âncora que diz "há mais" sem avançar o cursor não prende o app',
      () async {
        var chamadas = 0;
        await expectLater(
          juntarPaginas(
            desde: 5,
            buscar: (desde) async {
              chamadas++;
              return RespostaDaLista(
                ultimo: desde,
                mais: true,
                itens: [resumo(6)],
              );
            },
          ),
          throwsA(isA<RespostaIncoerente>()),
        );
        expect(chamadas, 1, reason: 'desiste na primeira página, não no teto');
      },
    );

    test('uma lista que nunca acaba também para', () {
      var n = 0;
      expect(
        juntarPaginas(
          desde: 0,
          maximoDePaginas: 5,
          buscar: (desde) async =>
              RespostaDaLista(ultimo: ++n, mais: true, itens: [resumo(n)]),
        ),
        throwsA(isA<RespostaIncoerente>()),
      );
    });
  });

  group('a conversa (o pedido selado já aberto pela âncora)', () {
    Map<String, dynamic> falar(
      CaixaDeCifras caixa,
      String autor,
      String json,
    ) =>
        jsonDecode(caixa.responder(autor: autor, pedido: json))
            as Map<String, dynamic>;

    test('enviar: o autor é o da chave; o que o pedido alega não conta', () {
      final caixa = _caixa();
      final resposta = falar(
        caixa,
        'k-ana',
        jsonEncode(<String, Object?>{
          'v': 1,
          'op': 'enviar',
          'tipo': 'obra',
          'id': 'santo',
          'cho': _cho,
          'autor': 'k-OUTRO',
        }),
      );
      expect(resposta['ok'], isTrue);
      expect(resposta['n'], 1);
      expect(caixa.porN(1)!.autor, 'k-ana');
      expect(caixa.desde(0).where((e) => e.autor == 'k-OUTRO'), isEmpty);
    });

    test('enviar recusado diz o motivo', () {
      final caixa = _caixa();
      final resposta = falar(
        caixa,
        'k-ana',
        jsonEncode(<String, Object?>{
          'v': 1,
          'op': 'enviar',
          'tipo': 'obra',
          'id': '../x',
          'cho': _cho,
        }),
      );
      expect(resposta['ok'], isFalse);
      expect(resposta['motivo'], 'id');
      expect(caixa.entradas, 0);
    });

    test('listar devolve só o resumo do que passou do cursor', () {
      final caixa = _caixa();
      for (final id in <String>['a', 'b', 'c']) {
        caixa.guardar(
          autor: 'k-ana',
          tipo: TipoDeEnvio.obra,
          id: id,
          conteudo: _cho,
        );
      }
      final resposta = falar(
        caixa,
        'k-beto',
        jsonEncode(<String, Object?>{'v': 1, 'op': 'listar', 'desde': 1}),
      );
      expect(resposta['ok'], isTrue);
      expect(resposta['ultimo'], 3);
      final itens = (resposta['itens'] as List<dynamic>)
          .cast<Map<String, dynamic>>();
      expect(itens.map((i) => i['id']).toList(), <String>['b', 'c']);
      expect(
        itens.every((i) => !i.containsKey('cho')),
        isTrue,
        reason: 'a lista não carrega o conteúdo',
      );
      expect(itens.first['autor'], 'k-ana');
      expect(itens.first['bytes'], utf8.encode(_cho).length);
    });

    test('a lista pagina e cada página cabe no quadro cifrado', () {
      final caixa = _caixa();
      final autores = <String>['a' * 64, 'b' * 64, 'c' * 64, 'd' * 64];
      for (var i = 0; i < 64; i++) {
        caixa.guardar(
          autor: autores[i % autores.length],
          tipo: TipoDeEnvio.evento,
          id: '${'x' * 90}${i.toString().padLeft(6, '0')}',
          conteudo: '{"i":$i}',
        );
      }
      expect(caixa.entradas, 64);
      var cursor = 0;
      final vistos = <int>[];
      var paginas = 0;
      while (true) {
        final bruto = caixa.responder(
          autor: 'a' * 64,
          pedido: PedidoDaCaixa.listar(desde: cursor),
        );
        expect(
          utf8.encode(bruto).length,
          lessThanOrEqualTo(quadroDeCifraMaximo),
        );
        final pagina = RespostaDaLista.ler(bruto)!;
        expect(pagina.itens.length, lessThanOrEqualTo(paginaDaLista));
        vistos.addAll(pagina.itens.map((i) => i.n));
        cursor = pagina.ultimo;
        paginas++;
        if (!pagina.mais) break;
      }
      expect(paginas, 3, reason: '64 entradas, 24 por página');
      expect(vistos, List<int>.generate(64, (i) => i + 1));
      expect(cursor, 64);
    });

    test('pedir devolve o item inteiro, ou diz que não existe', () {
      final caixa = _caixa();
      caixa.guardar(
        autor: 'k-ana',
        tipo: TipoDeEnvio.obra,
        id: 'santo',
        conteudo: _cho,
      );
      final achou = falar(
        caixa,
        'k-beto',
        jsonEncode(<String, Object?>{'v': 1, 'op': 'pedir', 'n': 1}),
      );
      expect(achou['ok'], isTrue);
      final item = achou['item'] as Map<String, dynamic>;
      expect(item['id'], 'santo');
      expect(item['cho'], _cho);
      expect(item['autor'], 'k-ana');
      expect(item['tipo'], 'obra');

      final nao = falar(
        caixa,
        'k-beto',
        jsonEncode(<String, Object?>{'v': 1, 'op': 'pedir', 'n': 9}),
      );
      expect(nao['ok'], isFalse);
      expect(nao['motivo'], 'inexistente');
    });

    test(
      'lixo, versão desconhecida e operação desconhecida não derrubam nada',
      () {
        final caixa = _caixa();
        for (final pedido in <String>[
          'isto não é json',
          '[]',
          '{}',
          '{"v":2,"op":"listar","desde":0}',
          '{"v":1,"op":"apagar"}',
          '{"v":1,"op":"listar","desde":"x"}',
          '{"v":1,"op":"pedir"}',
          '{"v":1,"op":"enviar","tipo":"bola","id":"a","cho":"x"}',
          '{"v":1,"op":"enviar","tipo":"obra","id":"a","cho":7}',
        ]) {
          final resposta = falar(caixa, 'k-ana', pedido);
          expect(resposta['ok'], isFalse, reason: pedido);
        }
        expect(caixa.entradas, 0);
      },
    );

    test('a resposta lida pelo cliente bate com a que a caixa escreveu', () {
      final caixa = _caixa();
      caixa.guardar(
        autor: 'k-ana',
        tipo: TipoDeEnvio.evento,
        id: 'domingo',
        conteudo: '{"nome":"Domingo"}',
      );
      final lista = RespostaDaLista.ler(
        caixa.responder(
          autor: 'k-beto',
          pedido: PedidoDaCaixa.listar(desde: 0),
        ),
      )!;
      expect(lista.ultimo, 1);
      expect(lista.itens.single.n, 1);
      expect(lista.itens.single.tipo, TipoDeEnvio.evento);
      expect(lista.itens.single.id, 'domingo');
      expect(lista.itens.single.autor, 'k-ana');

      final item = RespostaDoItem.ler(
        caixa.responder(autor: 'k-beto', pedido: PedidoDaCaixa.pedir(n: 1)),
      )!;
      expect(item.item!.conteudo, '{"nome":"Domingo"}');

      final envio = RespostaDoEnvio.ler(
        caixa.responder(
          autor: 'k-beto',
          pedido: PedidoDaCaixa.enviar(
            tipo: TipoDeEnvio.obra,
            id: 'santo',
            conteudo: _cho,
          ),
        ),
      )!;
      expect(envio.ok, isTrue);
      expect(envio.n, 2);
      expect(RespostaDoEnvio.ler('lixo'), isNull);
    });
  });

  group('hash e pai da revisão (ADR-0040, fatia 4)', () {
    final hash = 'a1' * 32;
    final pai = 'b2' * 32;

    test('viajam com a obra: quem a pede recebe os dois', () {
      final caixa = _caixa();
      caixa.guardar(
        autor: 'k-ana',
        tipo: TipoDeEnvio.obra,
        id: 'santo',
        conteudo: _cho,
        hash: hash,
        pai: pai,
      );
      final item = RespostaDoItem.ler(
        caixa.responder(autor: 'k-beto', pedido: PedidoDaCaixa.pedir(n: 1)),
      )!.item!;
      expect(item.hash, hash);
      expect(item.pai, pai);
    });

    test('pelo pedido selado de enviar também chegam, e o autor segue sendo o '
        'da chave', () {
      final caixa = _caixa();
      final r = RespostaDoEnvio.ler(
        caixa.responder(
          autor: 'k-ana',
          pedido: PedidoDaCaixa.enviar(
            tipo: TipoDeEnvio.obra,
            id: 'santo',
            conteudo: _cho,
            hash: hash,
            pai: pai,
          ),
        ),
      )!;
      expect(r.ok, isTrue);
      final item = caixa.porN(1)!;
      expect(item.hash, hash);
      expect(item.pai, pai);
      expect(item.autor, 'k-ana');
    });

    test(
      'sem os campos (um aparelho antigo) a obra é aceita do mesmo jeito',
      () {
        final caixa = _caixa();
        final r = caixa.guardar(
          autor: 'k-ana',
          tipo: TipoDeEnvio.obra,
          id: 'santo',
          conteudo: _cho,
        );
        expect(r.ok, isTrue);
        expect(caixa.porN(1)!.hash, isNull);
        expect(caixa.porN(1)!.pai, isNull);
        final json =
            jsonDecode(
                  caixa.responder(
                    autor: 'k-beto',
                    pedido: PedidoDaCaixa.pedir(n: 1),
                  ),
                )
                as Map<String, dynamic>;
        expect(
          (json['item'] as Map<String, dynamic>).containsKey('hash'),
          isFalse,
          reason: 'o formato antigo segue o mesmo',
        );
      },
    );

    for (final c in <({String nome, String valor})>[
      (nome: 'maiúsculas', valor: 'A1' * 32),
      (nome: 'curto demais', valor: 'a1' * 31),
      (nome: 'comprido demais', valor: 'a1' * 33),
      (nome: 'não é hexadecimal', valor: 'zz' * 32),
      (nome: 'um caminho', valor: '../' * 21 + 'x'),
      (nome: 'vazio', valor: ''),
    ]) {
      test('um valor que não é uma identidade de revisão ($c.nome) é como se '
          'não tivesse vindo, e a obra é aceita', () {
        final caixa = _caixa();
        final r = caixa.guardar(
          autor: 'k-ana',
          tipo: TipoDeEnvio.obra,
          id: 'santo',
          conteudo: _cho,
          hash: c.valor,
          pai: c.valor,
        );
        expect(r.ok, isTrue);
        expect(caixa.porN(1)!.hash, isNull);
        expect(caixa.porN(1)!.pai, isNull);
      });
    }

    test('um valor que não é texto (pelo pedido) também é descartado', () {
      final caixa = _caixa();
      final resposta =
          jsonDecode(
                caixa.responder(
                  autor: 'k-ana',
                  pedido: jsonEncode(<String, Object?>{
                    'v': 1,
                    'op': 'enviar',
                    'tipo': 'obra',
                    'id': 'santo',
                    'cho': _cho,
                    'hash': 7,
                    'pai': <String>[pai],
                  }),
                ),
              )
              as Map<String, dynamic>;
      expect(resposta['ok'], isTrue);
      expect(caixa.porN(1)!.hash, isNull);
      expect(caixa.porN(1)!.pai, isNull);
    });

    test('o evento não tem ascendência: os campos são descartados', () {
      final caixa = _caixa();
      caixa.guardar(
        autor: 'k-ana',
        tipo: TipoDeEnvio.evento,
        id: 'domingo',
        conteudo: '{"nome":"Domingo"}',
        hash: hash,
        pai: pai,
      );
      expect(caixa.porN(1)!.hash, isNull);
      expect(caixa.porN(1)!.pai, isNull);
    });

    test('a lista não os leva: só o item, com o texto', () {
      final caixa = _caixa();
      caixa.guardar(
        autor: 'k-ana',
        tipo: TipoDeEnvio.obra,
        id: 'santo',
        conteudo: _cho,
        hash: hash,
        pai: pai,
      );
      final json =
          jsonDecode(
                caixa.responder(
                  autor: 'k-beto',
                  pedido: PedidoDaCaixa.listar(desde: 0),
                ),
              )
              as Map<String, dynamic>;
      final item =
          (json['itens'] as List<dynamic>).single as Map<String, dynamic>;
      expect(item.containsKey('hash'), isFalse);
      expect(item.containsKey('pai'), isFalse);
    });

    test('a versão nova do mesmo autor leva a ascendência nova', () {
      final caixa = _caixa();
      caixa.guardar(
        autor: 'k-ana',
        tipo: TipoDeEnvio.obra,
        id: 'santo',
        conteudo: _cho,
        hash: hash,
        pai: pai,
      );
      final r = caixa.guardar(
        autor: 'k-ana',
        tipo: TipoDeEnvio.obra,
        id: 'santo',
        conteudo: '$_cho[G]mais\n',
        hash: 'c3' * 32,
        pai: hash,
      );
      expect(r.ok, isTrue);
      final item = caixa.porN(r.n!)!;
      expect(item.hash, 'c3' * 32);
      expect(item.pai, hash);
    });
  });
}
