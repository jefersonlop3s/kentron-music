//! A fatia D da ADR-0037 (emenda 2) com a ponte real e soquetes no loopback: o
//! relé do condutor pela âncora, os comandos dos membros com a autoridade da
//! tabela, o autor do ACK que vem da chave (C-9/A-14), o failover do condutor
//! dentro de 800 ms, a renovação da chave sem derrubar a sessão (C-7), a cópia
//! do sucessor por TCP (C-5), a sucessão manual com farol e prova de geração
//! (C-10) e o que **não** pode passar (endereço desviado por um só datagrama,
//! prova ou farol forjados, comando sem poder, quem foi removido).
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/rust/banda.dart';
import 'package:kentron_app/src/stage/ancora_da_banda.dart';
import 'package:kentron_app/src/stage/pareamento_da_banda.dart';
import 'package:kentron_app/src/stage/transporte_da_banda.dart';

import 'suporte/ancora_de_teste.dart';
import 'suporte/banda_de_teste.dart';
import 'suporte/ponte_real.dart';

/// Manda bytes crus de um soquete próprio (o intruso, ou quem reenvia).
Future<RawDatagramSocket> _soqueteCru() =>
    RawDatagramSocket.bind(InternetAddress.loopbackIPv4, 0);

void main() {
  setUpAll(abrirPonteReal);

  late AncoraDeTeste a;
  final extras = <Future<void> Function()>[];

  setUp(() async {
    a = await AncoraDeTeste.abrir();
    extras.clear();
  });

  tearDown(() async {
    for (final fechar in extras) {
      await fechar();
    }
    await a.fechar();
  });

  /// Espera o membro [m] saber que [condutor] conduz.
  Future<bool> sabeQueConduz(MembroNaBanda m, String? condutor) =>
      esperar(() => m.transporte.condutorAtual == condutor);

  group('o relé do condutor', () {
    test('o condutor publica, a âncora retransmite aos outros e ao app dela; '
        'a batida não vai a ninguém', () async {
      final c1 = await a.entrar('Teclado');
      final c2 = await a.entrar('Baixo');
      final c3 = await a.entrar('Violão');
      a.dar(c1, conduzirBit);
      final naAncora = <String>[];
      final inscricao = a.ancora.recebidas.listen(naAncora.add);
      extras.add(() async => inscricao.cancel());

      await a.ancora.definirCondutor(c1.chave);
      for (final m in [c1, c2, c3]) {
        expect(await sabeQueConduz(m, c1.chave), isTrue);
      }
      expect(c1.transporte.souCondutor, isTrue);
      expect(c2.transporte.souCondutor, isFalse);

      c1.transporte.enviar('{"t":"estado","i":7}');
      expect(
        await esperar(
          () =>
              c2.recebidas.contains('{"t":"estado","i":7}') &&
              c3.recebidas.contains('{"t":"estado","i":7}') &&
              naAncora.contains('{"t":"estado","i":7}'),
        ),
        isTrue,
      );
      expect(
        c1.recebidas,
        isNot(contains('{"t":"estado","i":7}')),
        reason: 'o condutor não recebe de volta o que publicou',
      );

      // O condutor bate o ponto a cada 150 ms (claro vazio): isso mantém a
      // âncora sabendo que ele vive, mas **não** vai ao app nem aos outros.
      await Future<void>.delayed(const Duration(milliseconds: 700));
      expect(c2.recebidas.where((t) => t.isEmpty), isEmpty);
      expect(naAncora.where((t) => t.isEmpty), isEmpty);
      expect(a.ancora.transporte.failovers, 0, reason: 'sem falso alarme');
    });

    test(
      'só quem conduz bate o ponto; quem entra depois já sabe quem conduz',
      () async {
        final c1 = await a.entrar('Teclado');
        final c2 = await a.entrar('Baixo');
        a.dar(c1, conduzirBit);
        a.dar(c2, conduzirBit);
        expect(c1.transporte.batendoPonto, isFalse);
        await a.ancora.definirCondutor(c1.chave);
        expect(await esperar(() => c1.transporte.batendoPonto), isTrue);
        expect(c2.transporte.batendoPonto, isFalse);

        // Quem chega depois do aviso em massa fica sabendo pelo primeiro "olá".
        final tardio = await a.entrar('Violão');
        expect(await sabeQueConduz(tardio, c1.chave), isTrue);

        // Passada a condução, quem perdeu o posto para de bater.
        await a.ancora.definirCondutor(c2.chave);
        expect(await esperar(() => c2.transporte.batendoPonto), isTrue);
        expect(await esperar(() => !c1.transporte.batendoPonto), isTrue);
      },
    );

    test(
      'uma persistência lenta não faz a vigília derrubar o condutor recém-definido',
      () async {
        var atrasar = false;
        final ancora = await AncoraDeTeste.abrir(
          aoPersistir: () async {
            if (atrasar) {
              await Future<void>.delayed(const Duration(milliseconds: 700));
            }
          },
        );
        addTearDown(ancora.fechar);
        // O condutor não fica batendo "olá": o único sinal de vida dele é a
        // batida que ele só começa depois de receber o aviso da âncora.
        final condutor = await ancora.entrar(
          'Condutor',
          intervaloDeOla: const Duration(hours: 1),
        );
        final ouvinte = await ancora.entrar('Músico');
        ancora.dar(condutor, conduzirBit);
        // A vigília já está contando desde que a âncora abriu; passa da tolerância.
        await Future<void>.delayed(const Duration(milliseconds: 600));
        atrasar = true;
        await ancora.ancora.definirCondutor(condutor.chave);
        expect(
          ancora.host.condutor(),
          condutor.chave,
          reason: 'a vigília não pode falhar o condutor antes do anúncio',
        );
        expect(
          await sabeQueConduz(ouvinte, condutor.chave),
          isTrue,
          reason: 'o aviso do condutor ainda tem de chegar ao ouvinte',
        );
      },
    );

    test('com outro membro conduzindo, a âncora não publica', () async {
      final c1 = await a.entrar('Teclado');
      final c2 = await a.entrar('Baixo');
      a.dar(c1, conduzirBit);
      await a.ancora.definirCondutor(c1.chave);
      expect(await sabeQueConduz(c2, c1.chave), isTrue);
      a.ancora.enviar('{"t":"estado","i":1}');
      await Future<void>.delayed(const Duration(milliseconds: 300));
      expect(c2.recebidas, isNot(contains('{"t":"estado","i":1}')));

      // Devolvida a condução, a âncora publica de novo.
      await a.ancora.definirCondutor(null);
      expect(await sabeQueConduz(c2, null), isTrue);
      expect(c1.transporte.souCondutor, isFalse);
      a.ancora.enviar('{"t":"estado","i":2}');
      expect(
        await esperar(() => c2.recebidas.contains('{"t":"estado","i":2}')),
        isTrue,
      );
    });

    test('quem não é o condutor não é retransmitido', () async {
      final c1 = await a.entrar('Teclado');
      final c2 = await a.entrar('Baixo');
      final c3 = await a.entrar('Violão');
      a.dar(c1, conduzirBit);
      await a.ancora.definirCondutor(c1.chave);
      expect(await sabeQueConduz(c3, c1.chave), isTrue);
      c3.transporte.enviar('{"t":"impostor"}');
      await Future<void>.delayed(const Duration(milliseconds: 300));
      expect(c2.recebidas, isNot(contains('{"t":"impostor"}')));
      expect(c1.recebidas, isNot(contains('{"t":"impostor"}')));
    });
  });

  group('o autor do ACK vem da chave (C-9 e A-14)', () {
    const ack = '{"t":"ack","sessao":"s1","device":"OUTRO","seq":5,"v":1}';

    const falta =
        '{"t":"falta","sessao":"s1","device":"OUTRO","seq":5,"v":1,"musica":"santo"}';

    String? deviceDe(List<String> textos, {String tipo = 'ack'}) {
      for (final texto in textos) {
        final json = jsonDecode(texto) as Map<String, dynamic>;
        if (json['t'] == tipo) return json['device'] as String;
      }
      return null;
    }

    test(
      'o app da âncora vê a chave de quem selou, não o device escrito',
      () async {
        final m = await a.entrar('Violão');
        final naAncora = <String>[];
        final inscricao = a.ancora.recebidas.listen(naAncora.add);
        extras.add(() async => inscricao.cancel());
        m.transporte.enviar(ack);
        expect(await esperar(() => deviceDe(naAncora) != null), isTrue);
        expect(deviceDe(naAncora), m.chave);
        expect(naAncora.where((t) => t.contains('OUTRO')), isEmpty);
      },
    );

    test(
      'a falta de obra também leva a chave de quem selou, não o device '
      'escrito (F5.3c)',
      () async {
        final m = await a.entrar('Violão');
        final naAncora = <String>[];
        final inscricao = a.ancora.recebidas.listen(naAncora.add);
        extras.add(() async => inscricao.cancel());
        m.transporte.enviar(falta);
        expect(
          await esperar(() => deviceDe(naAncora, tipo: 'falta') != null),
          isTrue,
        );
        expect(deviceDe(naAncora, tipo: 'falta'), m.chave);
        expect(naAncora.where((t) => t.contains('OUTRO')), isEmpty);
      },
    );

    test('o ACK vai também ao condutor, com o autor autenticado', () async {
      final c1 = await a.entrar('Teclado');
      final c2 = await a.entrar('Baixo');
      a.dar(c1, conduzirBit);
      await a.ancora.definirCondutor(c1.chave);
      expect(await sabeQueConduz(c2, c1.chave), isTrue);
      c2.transporte.enviar(ack);
      expect(await esperar(() => deviceDe(c1.recebidas) != null), isTrue);
      expect(deviceDe(c1.recebidas), c2.chave);
    });

    test('quem conduz recebe o ACK do aviso e as respostas do aparelho '
        'principal, cada um com a chave dele', () async {
      final c1 = await a.entrar('Teclado');
      final c2 = await a.entrar('Baixo');
      a.dar(c1, conduzirBit);
      await a.ancora.definirCondutor(c1.chave);
      expect(await sabeQueConduz(c2, c1.chave), isTrue);

      c2.transporte.enviar(ack.replaceFirst('"ack"', '"ack_cue"'));
      expect(
        await esperar(() => deviceDe(c1.recebidas, tipo: 'ack_cue') != null),
        isTrue,
      );
      expect(deviceDe(c1.recebidas, tipo: 'ack_cue'), c2.chave);

      // O aparelho principal também segue: responde a quem conduz, e só isso.
      final principal = a.host.membros().firstWhere((m) => m.ehHost).chave;
      a.ancora.transporte.enviar('{"t":"estado","v":1}');
      a.ancora.transporte.enviar(ack);
      expect(await esperar(() => deviceDe(c1.recebidas) != null), isTrue);
      expect(deviceDe(c1.recebidas), principal);
      expect(
        c1.recebidas.where((t) => t.contains('"estado"')),
        isEmpty,
        reason: 'quem não conduz não publica',
      );
      expect(deviceDe(c2.recebidas), isNull, reason: 'resposta não é da roda');
    });
  });

  group('os comandos dos membros', () {
    test('sem a capacidade a âncora nega; com ela executa', () async {
      final lider = await a.entrar('Líder');
      final baixo = await a.entrar('Baixo');

      final negado = await baixo.transporte.remover(lider.chave);
      expect(negado.resultado, ResultadoDoComando.negado);
      expect(negado.motivo, MotivoDaNegativa.semPermissao);
      expect(a.host.membros().length, 3);

      a.dar(lider, removerBit);
      final feito = await lider.transporte.remover(baixo.chave);
      expect(feito.resultado, ResultadoDoComando.feito);
      expect(
        a.host.membros().map((m) => m.chave),
        isNot(contains(baixo.chave)),
      );
      expect(
        a.ancora.transporte.destinoDe(baixo.chave),
        isNull,
        reason: 'quem saiu da lista perde o endereço',
      );
      expect(
        a.persistencias.last,
        2,
        reason: 'o estado mudou e foi mandado gravar',
      );
    });

    test(
      'um membro aprova a entrada de outro: a resposta chega a quem pediu',
      () async {
        final lider = await a.entrar('Líder');
        a.dar(lider, aprovarBit);

        final aparelho = AparelhoDaBanda.gerar();
        final portaUdp = await portaUdpLivre();
        final novo = a.ancora.novosPedidos.first;
        final entrada = entrarNaBanda(
          convite: a.ancora.convidar(ip: '127.0.0.1'),
          aparelho: aparelho,
          nome: 'Teclado novo',
          portaUdp: portaUdp,
        );
        final pedido = await novo.timeout(limiteDaRedeDeTeste);

        final lista = await lider.transporte.listarPedidos();
        expect(lista.resultado, ResultadoDoComando.pedidos);
        expect(lista.pedidos.single.codigo, pedido.codigo);

        final feito = await lider.transporte.aprovar(pedido.id);
        expect(feito.resultado, ResultadoDoComando.feito);
        final resposta = await entrada.timeout(limiteDaRedeDeTeste);
        expect(resposta.tipo, TipoDeResposta.aprovado);
        expect(resposta.filiacao, isNotNull);
        expect(
          a.host.membros().map((m) => m.chave),
          contains(aparelho.publica()),
        );
        expect(
          await esperar(
            () => a.ancora.transporte.destinoDe(aparelho.publica()) != null,
          ),
          isTrue,
        );
        expect(
          a.ancora.transporte.destinoDe(aparelho.publica())?.$2,
          portaUdp,
          reason: 'a confirmação selada semeou o endereço do novo membro',
        );
      },
    );

    test('quem não pode aprovar não decide pedido nenhum', () async {
      final baixo = await a.entrar('Baixo');
      final aparelho = AparelhoDaBanda.gerar();
      final novo = a.ancora.novosPedidos.first;
      final entrada = entrarNaBanda(
        convite: a.ancora.convidar(ip: '127.0.0.1'),
        aparelho: aparelho,
        nome: 'Intruso',
        esperaDaAprovacao: const Duration(milliseconds: 600),
      );
      final pedido = await novo.timeout(limiteDaRedeDeTeste);
      final negado = await baixo.transporte.aprovar(pedido.id);
      expect(negado.resultado, ResultadoDoComando.negado);
      await expectLater(entrada, throwsA(isA<ErroDePareamento>()));
      expect(
        a.host.membros().map((m) => m.chave),
        isNot(contains(aparelho.publica())),
      );
    });

    test('a condução passa por comando de quem pode nomear', () async {
      final lider = await a.entrar('Líder');
      final teclado = await a.entrar('Teclado');
      a.dar(lider, nomearBit);
      a.dar(teclado, conduzirBit);
      final feito = await lider.transporte.definirCondutor(teclado.chave);
      expect(feito.resultado, ResultadoDoComando.feito);
      expect(await sabeQueConduz(lider, teclado.chave), isTrue);
      expect(await sabeQueConduz(teclado, teclado.chave), isTrue);
      expect(teclado.transporte.souCondutor, isTrue);
    });
  });

  group('o failover do condutor', () {
    test('o condutor some: a condução passa ao próximo que pode, em menos de '
        '800 ms', () async {
      final c1 = await a.entrar('Teclado');
      final c2 = await a.entrar('Baixo');
      final c3 = await a.entrar('Violão');
      a.dar(c1, conduzirBit);
      a.dar(c2, conduzirBit);
      await a.ancora.definirCondutor(c1.chave);
      expect(await sabeQueConduz(c3, c1.chave), isTrue);
      // O condutor vive uma temporada (batida de 150 ms contra tolerância de 500 ms).
      await Future<void>.delayed(const Duration(milliseconds: 800));
      expect(a.ancora.transporte.failovers, 0);

      final relogio = Stopwatch()..start();
      await c1.transporte.fechar();
      expect(await sabeQueConduz(c2, c2.chave), isTrue);
      final ate = relogio.elapsedMilliseconds;
      expect(await sabeQueConduz(c3, c2.chave), isTrue);
      // ignore: avoid_print
      print('failover do condutor: $ate ms até o novo condutor saber');
      expect(ate, lessThan(800), reason: 'o critério da F5.17 é < 800 ms');
      expect(c2.transporte.souCondutor, isTrue);
      expect(a.ancora.transporte.failovers, 1);
      expect(a.host.condutor(), c2.chave);

      // O novo condutor publica e os outros recebem.
      c2.transporte.enviar('{"t":"estado","i":9}');
      expect(
        await esperar(() => c3.recebidas.contains('{"t":"estado","i":9}')),
        isTrue,
      );
    });

    test(
      'sem outro que possa conduzir, volta à âncora, que publica de novo',
      () async {
        final c1 = await a.entrar('Teclado');
        final c2 = await a.entrar('Baixo');
        a.dar(c1, conduzirBit);
        await a.ancora.definirCondutor(c1.chave);
        expect(await sabeQueConduz(c2, c1.chave), isTrue);
        await c1.transporte.fechar();
        expect(await sabeQueConduz(c2, null), isTrue);
        expect(a.host.condutor(), isNull);
        a.ancora.enviar('{"t":"estado","i":3}');
        expect(
          await esperar(() => c2.recebidas.contains('{"t":"estado","i":3}')),
          isTrue,
        );
      },
    );

    test(
      'o condutor mudo (app travado) que acorda sabe que não conduz mais',
      () async {
        // Sem batida e sem "olá" por 30 s: o aparelho está vivo, mas calado.
        final c1 = await a.entrar(
          'Teclado',
          intervaloDeOla: const Duration(seconds: 30),
          batidaDoCondutor: const Duration(seconds: 30),
        );
        final c2 = await a.entrar('Baixo');
        a.dar(c1, conduzirBit);
        a.dar(c2, conduzirBit);
        await a.ancora.definirCondutor(c1.chave);
        expect(await sabeQueConduz(c2, c1.chave), isTrue);
        expect(c1.transporte.souCondutor, isTrue);
        expect(await sabeQueConduz(c2, c2.chave), isTrue, reason: 'failover');
        // O aviso em massa chega ao antigo condutor também: ele para de publicar.
        expect(await sabeQueConduz(c1, c2.chave), isTrue);
        expect(c1.transporte.souCondutor, isFalse);
      },
    );
  });

  group('a renovação da chave (C-7, A-4 e A-7)', () {
    test(
      'renovar troca a chave sem derrubar a sessão e a velha deixa de valer',
      () async {
        final gravados = <Uint8List>[];
        final m = await a.entrar(
          'Baixo',
          aoRenovar: (b) async => gravados.add(b),
        );
        final naAncora = <String>[];
        final inscricao = a.ancora.recebidas.listen(naAncora.add);
        extras.add(() async => inscricao.cancel());
        a.ancora.enviar('{"t":"estado","i":1}');
        expect(
          await esperar(() => m.recebidas.contains('{"t":"estado","i":1}')),
          isTrue,
        );
        final velha = m.membro.filiacao.cifra(aparelho: m.membro.aparelho);

        expect(await m.transporte.renovarChave(), TipoDeResposta.renovado);
        expect(m.transporte.renovacoes, 1);
        expect(gravados, hasLength(1), reason: 'a filiação nova foi ao cofre');

        // A sessão segue nos dois sentidos com a chave nova.
        a.ancora.enviar('{"t":"estado","i":2}');
        expect(
          await esperar(() => m.recebidas.contains('{"t":"estado","i":2}')),
          isTrue,
        );
        m.transporte.enviar('{"t":"ack","sessao":"s","device":"x","seq":2}');
        expect(
          await esperar(() => naAncora.any((t) => t.contains('"seq":2'))),
          isTrue,
        );

        // O que foi selado com a chave velha o host descarta.
        final antes = a.ancora.transporte.descartados;
        final intruso = await _soqueteCru();
        extras.add(() async => intruso.close());
        intruso.send(
          velha.selar(claro: Uint8List.fromList(utf8.encode('{"t":"ola"}'))),
          InternetAddress.loopbackIPv4,
          a.ancora.porta,
        );
        expect(
          await esperar(() => a.ancora.transporte.descartados > antes),
          isTrue,
        );
      },
    );

    test('a âncora que gira as chaves: o membro percebe o silêncio e renova '
        'sozinho', () async {
      final m = await a.entrar('Baixo');
      a.ancora.enviar('{"t":"estado","i":1}');
      expect(
        await esperar(() => m.recebidas.contains('{"t":"estado","i":1}')),
        isTrue,
      );
      a.host.girarChaves();
      // Com o "olá" a cada 100 ms, a janela de silêncio é de 1,3 s.
      expect(
        await esperar(
          () => m.transporte.renovacoes >= 1,
          limite: const Duration(seconds: 6),
        ),
        isTrue,
      );
      a.ancora.enviar('{"t":"estado","i":2}');
      expect(
        await esperar(() => m.recebidas.contains('{"t":"estado","i":2}')),
        isTrue,
        reason: 'a sessão voltou com a chave nova',
      );
    });

    test('reabrir do cofre gira as chaves; sem isso, a chave velha ainda vale '
        '(o que a política da âncora fecha)', () async {
      final m = await a.entrar('Baixo');
      final bytes = a.host.paraOCofre();

      // Controle: reabrindo SEM girar, a chave velha segue valendo (a janela
      // anti-repetição volátil perdida é a brecha que a política fecha).
      final sem = await AncoraDeTeste.abrir(
        host: HostDaBanda.doCofre(bytes: bytes),
      );
      extras.add(sem.fechar);
      final recebidasSem = <String>[];
      final i1 = sem.ancora.recebidas.listen(recebidasSem.add);
      extras.add(() async => i1.cancel());
      final antigo = await TransporteDoMembro.abrir(
        filiacao: m.membro.filiacao,
        aparelho: m.membro.aparelho,
        endereco: InternetAddress.loopbackIPv4,
        portaDoHost: sem.ancora.porta,
        intervaloDeOla: const Duration(milliseconds: 100),
      );
      extras.add(antigo.fechar);
      expect(
        await esperar(() => recebidasSem.contains('{"t":"ola","v":1}')),
        isTrue,
      );

      // Com a política, a âncora gira antes de ouvir e manda gravar.
      final com = await AncoraDeTeste.abrir(
        host: HostDaBanda.doCofre(bytes: bytes),
        reaberturaDoCofre: true,
      );
      extras.add(com.fechar);
      expect(com.persistencias, isNotEmpty, reason: 'a rotação foi ao cofre');
      final recebidasCom = <String>[];
      final i2 = com.ancora.recebidas.listen(recebidasCom.add);
      extras.add(() async => i2.cancel());
      final velho = await TransporteDoMembro.abrir(
        filiacao: m.membro.filiacao,
        aparelho: m.membro.aparelho,
        endereco: InternetAddress.loopbackIPv4,
        portaDoHost: com.ancora.porta,
        intervaloDeOla: const Duration(milliseconds: 100),
        renovarAoAbrir: true,
      );
      extras.add(velho.fechar);
      // A chave velha não abre mais; o músico renova e só então a sessão anda.
      expect(await esperar(() => velho.renovacoes >= 1), isTrue);
      expect(
        await esperar(() => recebidasCom.contains('{"t":"ola","v":1}')),
        isTrue,
      );
    });

    test('quem foi removido descobre ao renovar e para de falar', () async {
      var avisado = 0;
      final m = await a.entrar('Baixo', aoSerRemovido: () => avisado += 1);
      a.host.remover(membro: m.chave);
      expect(await m.transporte.renovarChave(), TipoDeResposta.naoMembro);
      expect(m.transporte.removido, isTrue);
      expect(avisado, 1);
      final antes = a.ancora.transporte.descartados;
      m.transporte.enviar('{"t":"ola","v":1}');
      await Future<void>.delayed(const Duration(milliseconds: 200));
      expect(a.ancora.transporte.descartados, antes, reason: 'nem tenta mais');
    });
  });

  group('a cópia do sucessor (C-5 e C-6)', () {
    test(
      'só o sucessor designado recebe a cópia, só se o estado mudou',
      () async {
        final sucessora = await a.entrar('Sucessora');
        final outro = await a.entrar('Outro');
        a.host.designarSucessor(membro: sucessora.chave);

        final copia = await sucessora.transporte.pedirCopia();
        expect(copia, isNotNull);
        final bytes = copia!.paraOCofre();
        expect(bytes, isNotEmpty);
        expect(bytes.length, lessThanOrEqualTo(8 * 1024));
        // Em dia: nada de novo.
        expect(await sucessora.transporte.pedirCopia(), isNull);
        // O estado muda (uma capacidade nova): a cópia velha precisa ser trocada.
        a.dar(outro, conduzirBit);
        expect(await sucessora.transporte.pedirCopia(), isNotNull);
        expect(await sucessora.transporte.pedirCopia(), isNull);
        // A sucessora pode forçar (ao abrir o app, sem saber se ainda a tem).
        expect(await sucessora.transporte.pedirCopia(forcar: true), isNotNull);

        // Quem não é o sucessor leva a conexão fechada: nada de cópia.
        await expectLater(
          outro.transporte.pedirCopia(),
          throwsA(isA<ErroDePareamento>()),
        );
      },
    );

    test('a cópia servida e a cópia recusada não são falha (A-11)', () async {
      await a.fechar();
      a = await AncoraDeTeste.abrir(
        limites: const LimitesDoOuvinte(falhasParaQuarentena: 3),
      );
      final sucessora = await a.entrar('Sucessora');
      final outro = await a.entrar('Outro');
      a.host.designarSucessor(membro: sucessora.chave);
      for (var i = 0; i < 6; i++) {
        expect(
          await sucessora.transporte.pedirCopia(forcar: true),
          isNotNull,
          reason: 'cópia $i servida',
        );
      }
      expect(await sucessora.transporte.pedirCopia(), isNull, reason: 'em dia');
      expect(
        a.ancora.servidor.emQuarentena('127.0.0.1'),
        isFalse,
        reason: 'sete cópias servidas, nenhuma falha',
      );
      // Quem não é o sucessor é recusado a cada ciclo (e quem foi trocado no
      // posto continua pedindo até saber): é o protocolo, não abuso, e não conta.
      for (var i = 0; i < 6; i++) {
        await expectLater(
          outro.transporte.pedirCopia(),
          throwsA(isA<ErroDePareamento>()),
        );
      }
      expect(a.ancora.servidor.emQuarentena('127.0.0.1'), isFalse);
    });

    test('a sondagem mantém a cópia em dia dentro do intervalo', () async {
      final sucessora = await a.entrar('Sucessora');
      final outro = await a.entrar('Outro');
      a.host.designarSucessor(membro: sucessora.chave);
      final copias = <Uint8List>[];
      sucessora.transporte.sincronizarCopia(
        aoReceber: (c) async => copias.add(c.paraOCofre()),
        intervalo: const Duration(milliseconds: 200),
      );
      expect(
        await esperar(() => copias.length == 1),
        isTrue,
        reason: 'ao ligar',
      );
      await Future<void>.delayed(const Duration(milliseconds: 500));
      expect(
        copias,
        hasLength(1),
        reason: 'em dia: a âncora não manda de novo',
      );
      a.dar(outro, conduzirBit);
      expect(
        await esperar(
          () => copias.length == 2,
          limite: const Duration(seconds: 2),
        ),
        isTrue,
        reason: 'o estado mudou: a cópia nova chega em até um intervalo',
      );
    });

    test('lixo no modo de cópia fecha a conexão e não muda nada', () async {
      final antes = a.host.membros().length;
      final socket = await Socket.connect(
        InternetAddress.loopbackIPv4,
        a.ancora.porta,
      );
      var recebeu = 0;
      var fechou = false;
      socket.listen(
        (d) => recebeu += d.length,
        onDone: () => fechou = true,
        onError: (Object _) => fechou = true,
      );
      Uint8List quadro(List<int> carga) {
        final saida = Uint8List(4 + carga.length);
        ByteData.view(saida.buffer).setUint32(0, carga.length);
        saida.setRange(4, saida.length, carga);
        return saida;
      }

      socket
        ..add(quadro(<int>[modoDeCopia]))
        ..add(quadro(List<int>.generate(90, (i) => i)));
      expect(await esperar(() => fechou), isTrue);
      expect(
        recebeu,
        0,
        reason: 'sem pergunta válida, nenhum byte de resposta',
      );
      expect(a.host.membros().length, antes);
      socket.destroy();
    });
  });

  group('a sucessão manual (C-10)', () {
    test('a sucessora assume: farol, sonda, prova de geração e a sessão volta '
        'pelo caminho novo', () async {
      final s = await a.entrar('Sucessora', comFarol: true);
      final m1 = await a.entrar('Teclado', comFarol: true);
      final m2 = await a.entrar('Baixo', comFarol: true);
      a.host.designarSucessor(membro: s.chave);
      final copia = await s.transporte.pedirCopia(forcar: true);
      expect(copia, isNotNull);
      final filiacao = s.transporte.filiacao;
      final aparelho = s.membro.aparelho;
      final portaAntiga = a.ancora.porta;
      await s.fechar();

      final nova = await assumirComoAncora(
        copia: copia!,
        aparelho: aparelho,
        filiacao: filiacao,
        porta: 0,
        enderecoDaAncoraAntiga: (InternetAddress.loopbackIPv4, portaAntiga),
        destinosDoFarol: [
          (InternetAddress.loopbackIPv4, m1.portaDoFarol),
          (InternetAddress.loopbackIPv4, m2.portaDoFarol),
        ],
        intervaloDoFarol: const Duration(milliseconds: 100),
      );
      extras.add(nova.fechar);
      expect(nova.host.geracao(), 2);

      // Os membros reencontram a âncora pela sonda que o farol provoca.
      expect(
        await esperar(
          () =>
              m1.transporte.destinoDoHost.$2 == nova.porta &&
              m2.transporte.destinoDoHost.$2 == nova.porta,
        ),
        isTrue,
      );
      expect(m1.transporte.filiacao.geracao(), 2);
      // A âncora antiga recebeu a prova assinada e parou.
      expect(await esperar(() => a.ancora.rebaixada), isTrue);
      expect(a.rebaixos, 1);

      // A sessão anda pelo caminho novo.
      final naNova = <String>[];
      final inscricao = nova.recebidas.listen(naNova.add);
      extras.add(() async => inscricao.cancel());
      m1.transporte.enviar('{"t":"ack","sessao":"s","device":"x","seq":1}');
      expect(await esperar(() => naNova.isNotEmpty), isTrue);
      nova.enviar('{"t":"estado","i":1}');
      expect(
        await esperar(
          () =>
              m1.recebidas.contains('{"t":"estado","i":1}') &&
              m2.recebidas.contains('{"t":"estado","i":1}'),
        ),
        isTrue,
      );
      // A antiga não opera mais: nada sai dela.
      a.ancora.enviar('{"t":"velha"}');
      await Future<void>.delayed(const Duration(milliseconds: 300));
      expect(m1.recebidas, isNot(contains('{"t":"velha"}')));
    });

    test(
      'a prova forjada ou de geração que não supera não derruba a âncora',
      () async {
        final intruso = await _soqueteCru();
        extras.add(() async => intruso.close());
        final lixo = Uint8List.fromList(<int>[
          magiaDaProva,
          ...List<int>.generate(68, (i) => i * 3),
        ]);
        intruso.send(lixo, InternetAddress.loopbackIPv4, a.ancora.porta);
        // A prova verdadeira da geração **atual** (1): confere, mas não supera.
        intruso.send(
          Uint8List.fromList(<int>[magiaDaProva, ...a.host.provaDeGeracao()]),
          InternetAddress.loopbackIPv4,
          a.ancora.porta,
        );
        await Future<void>.delayed(const Duration(milliseconds: 300));
        expect(a.ancora.rebaixada, isFalse);
        expect(a.rebaixos, 0);
        expect(a.ancora.transporte.descartados, greaterThanOrEqualTo(1));
      },
    );

    test(
      'um farol forjado só provoca uma sonda selada; o destino não se move',
      () async {
        final m = await a.entrar('Teclado', comFarol: true);
        final antes = m.transporte.destinoDoHost;
        final intruso = await _soqueteCru();
        extras.add(() async => intruso.close());
        final sondas = <Datagram>[];
        intruso.listen((e) {
          if (e != RawSocketEvent.read) return;
          for (var d = intruso.receive(); d != null; d = intruso.receive()) {
            sondas.add(d);
          }
        });
        // O farol com o id da banda e uma geração alta, de um soquete que não tem chave.
        final id = a.host.bandaId();
        final bytesDoId = List<int>.generate(
          16,
          (i) => int.parse(id.substring(2 * i, 2 * i + 2), radix: 16),
        );
        final farol = Uint8List.fromList(<int>[
          magiaDoFarol,
          ...bytesDoId,
          0,
          0,
          0,
          99,
        ]);
        intruso.send(farol, InternetAddress.loopbackIPv4, m.portaDoFarol);
        expect(
          await esperar(() => sondas.isNotEmpty),
          isTrue,
          reason: 'a sonda saiu',
        );
        final sonda = sondas.first.data;
        expect(sonda[0], 3, reason: 'é um datagrama do fio v3, selado');
        expect(
          utf8.decode(sonda, allowMalformed: true).contains('ola'),
          isFalse,
          reason: 'o "olá" vai cifrado',
        );
        // O intruso responde com lixo e com a própria sonda de volta: nada move o destino.
        intruso
          ..send(sonda, InternetAddress.loopbackIPv4, m.transporte.portaLocal)
          ..send(
            Uint8List.fromList(List<int>.generate(120, (i) => i)),
            InternetAddress.loopbackIPv4,
            m.transporte.portaLocal,
          );
        await Future<void>.delayed(const Duration(milliseconds: 300));
        expect(m.transporte.destinoDoHost, antes);

        // Um farol da mesma banda, mas de geração que o membro já viu, não provoca
        // sonda. Antes, deixa passar o intervalo mínimo entre sondas (500 ms): sem
        // isso o limite de ritmo calaria a sonda e o teste passaria sem a regra.
        await Future<void>.delayed(const Duration(milliseconds: 700));
        final antesDaGeracao = sondas.length;
        intruso.send(
          Uint8List.fromList(<int>[magiaDoFarol, ...bytesDoId, 0, 0, 0, 1]),
          InternetAddress.loopbackIPv4,
          m.portaDoFarol,
        );
        await Future<void>.delayed(const Duration(milliseconds: 700));
        expect(sondas.length, antesDaGeracao);

        // Um farol de outra banda nem provoca sonda.
        final antesDasSondas = sondas.length;
        final outraBanda = Uint8List.fromList(<int>[
          magiaDoFarol,
          ...List<int>.filled(16, 7),
          0,
          0,
          0,
          99,
        ]);
        intruso.send(outraBanda, InternetAddress.loopbackIPv4, m.portaDoFarol);
        await Future<void>.delayed(const Duration(milliseconds: 700));
        expect(sondas.length, antesDasSondas);
      },
    );
  });

  group('o endereço da âncora, para o membro, também não é desviado por um só '
      '(A-12)', () {
    test(
      'o primeiro datagrama de outro lugar é candidato; o segundo move',
      () async {
        final m = await a.entrar(
          'Baixo',
          intervaloDeOla: const Duration(seconds: 30),
        );
        // Deixa o eco da âncora ao primeiro "olá" chegar: um datagrama do lugar de
        // sempre desfaz qualquer candidato, e o teste precisa começar sem ruído.
        await Future<void>.delayed(const Duration(milliseconds: 300));
        final original = m.transporte.destinoDoHost;
        expect(original.$2, a.ancora.porta);
        final desvio = await _soqueteCru();
        extras.add(() async => desvio.close());
        // Datagramas autênticos da âncora a este membro, reenviados de outro lugar.
        Uint8List dasAncora() => a.host.selarPara(
          membro: m.chave,
          claro: Uint8List.fromList(utf8.encode('{"t":"estado","i":4}')),
        );
        desvio.send(
          dasAncora(),
          InternetAddress.loopbackIPv4,
          m.transporte.portaLocal,
        );
        await Future<void>.delayed(const Duration(milliseconds: 200));
        expect(
          m.transporte.destinoDoHost,
          original,
          reason: 'um só não desvia',
        );
        desvio.send(
          dasAncora(),
          InternetAddress.loopbackIPv4,
          m.transporte.portaLocal,
        );
        expect(
          await esperar(() => m.transporte.destinoDoHost.$2 == desvio.port),
          isTrue,
          reason: 'o segundo, seguido e do mesmo lugar, move',
        );
      },
    );
  });

  group('o endereço de um membro não é desviado por um datagrama só (A-12)', () {
    test(
      'o primeiro de um lugar novo é candidato; o segundo, seguido, move',
      () async {
        final m = await a.entrar(
          'Baixo',
          intervaloDeOla: const Duration(seconds: 30),
        );
        expect(
          await esperar(() => a.ancora.transporte.destinoDe(m.chave) != null),
          isTrue,
        );
        final original = a.ancora.transporte.destinoDe(m.chave)!;
        // Quem reenvia datagramas autênticos de outro lugar (o selo é válido).
        final outra = m.membro.filiacao.cifra(aparelho: m.membro.aparelho);
        final desvio = await _soqueteCru();
        extras.add(() async => desvio.close());
        Uint8List ola() => outra.selar(
          claro: Uint8List.fromList(utf8.encode('{"t":"ola","v":1}')),
        );

        desvio.send(ola(), InternetAddress.loopbackIPv4, a.ancora.porta);
        await Future<void>.delayed(const Duration(milliseconds: 200));
        expect(
          a.ancora.transporte.destinoDe(m.chave),
          original,
          reason: 'um datagrama só não desvia',
        );
        desvio.send(ola(), InternetAddress.loopbackIPv4, a.ancora.porta);
        expect(
          await esperar(
            () => a.ancora.transporte.destinoDe(m.chave)?.$2 == desvio.port,
          ),
          isTrue,
          reason:
              'o segundo seguido, do mesmo lugar, move (a rede mudou de fato)',
        );
      },
    );

    test('um datagrama do lugar de sempre desfaz o candidato', () async {
      final m = await a.entrar(
        'Baixo',
        intervaloDeOla: const Duration(seconds: 30),
      );
      expect(
        await esperar(() => a.ancora.transporte.destinoDe(m.chave) != null),
        isTrue,
      );
      final original = a.ancora.transporte.destinoDe(m.chave)!;
      final outra = m.membro.filiacao.cifra(aparelho: m.membro.aparelho);
      final desvio = await _soqueteCru();
      extras.add(() async => desvio.close());
      Uint8List ola(CifraDaSessao c) =>
          c.selar(claro: Uint8List.fromList(utf8.encode('{"t":"ola","v":1}')));
      desvio.send(ola(outra), InternetAddress.loopbackIPv4, a.ancora.porta);
      await Future<void>.delayed(const Duration(milliseconds: 100));
      // O membro verdadeiro fala do endereço de sempre: o candidato cai.
      m.transporte.enviar('{"t":"ola","v":1}');
      await Future<void>.delayed(const Duration(milliseconds: 100));
      desvio.send(ola(outra), InternetAddress.loopbackIPv4, a.ancora.porta);
      await Future<void>.delayed(const Duration(milliseconds: 200));
      expect(
        a.ancora.transporte.destinoDe(m.chave),
        original,
        reason: 'os dois do desvio não foram seguidos',
      );
    });
  });

  group('o teto por endereço protege o aparelho (A-11)', () {
    test('um só endereço não ocupa todas as conexões', () async {
      await a.fechar();
      a = await AncoraDeTeste.abrir(maximoPorEndereco: 2);
      Future<Socket> abrir() =>
          Socket.connect(InternetAddress.loopbackIPv4, a.ancora.porta);
      final um = await abrir();
      final dois = await abrir();
      expect(
        await esperar(() => a.ancora.servidor.conexoesAbertas == 2),
        isTrue,
      );
      final tres = await abrir();
      var fechou = false;
      tres.listen(
        (_) {},
        onDone: () => fechou = true,
        onError: (Object _) => fechou = true,
      );
      expect(await esperar(() => fechou), isTrue, reason: 'a terceira cai');
      um.destroy();
      dois.destroy();
      tres.destroy();
      expect(
        await esperar(() => a.ancora.servidor.conexoesAbertas == 0),
        isTrue,
      );
      // Liberado o endereço, o pareamento volta a funcionar.
      final m = await a.entrar('Voz');
      expect(m.membro.resposta.tipo, TipoDeResposta.aprovado);
    });
  });

  group('o outro lado que fecha antes da hora', () {
    test('a escrita recusada vira erro da banda e não escapa sozinha', () async {
      final m = await a.entrar('Teclado');
      final porta = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      extras.add(() async => porta.close());
      porta.listen((c) => c.destroy());
      final soltos = <Object>[];
      for (var i = 0; i < 20; i++) {
        final fim = Completer<Object?>();
        runZonedGuarded(
          () async {
            final conexao = await Socket.connect(
              InternetAddress.loopbackIPv4,
              porta.port,
            );
            // Tempo de o outro lado derrubar a conexão: a escrita já encontra a
            // porta fechada.
            await Future<void>.delayed(const Duration(milliseconds: 20));
            await IOOverrides.runZoned(
              () => pedirCopiaDaAncora(
                cifra: m.membro.filiacao.cifra(aparelho: m.membro.aparelho),
                receptor: m.membro.filiacao.receptor(),
                endereco: InternetAddress.loopbackIPv4,
                porta: porta.port,
              ).then<void>(
                (_) => fim.complete(null),
                onError: (Object erro) => fim.complete(erro),
              ),
              socketConnect:
                  (_, _, {sourceAddress, sourcePort = 0, timeout}) async =>
                      conexao,
            );
          },
          (erro, _) => soltos.add(erro),
        );
        expect(await fim.future, isA<ErroDePareamento>());
      }
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(soltos, isEmpty, reason: 'ninguém ouvia o erro da escrita');
    });
  });

  group('o salto extra do relé (8 transportes no loopback)', () {
    test('o condutor passa pela âncora: mede o custo do salto', () async {
      final condutor = await a.entrar('Condutor');
      final ouvintes = <MembroNaBanda>[];
      for (var i = 0; i < 7; i++) {
        ouvintes.add(await a.entrar('Músico $i'));
      }
      a.dar(condutor, conduzirBit);
      final relogio = Stopwatch()..start();
      final latencias = <String, List<int>>{'direto': <int>[], 'relé': <int>[]};
      String? fase;
      final inscricoes = <StreamSubscription<String>>[];
      for (final o in ouvintes) {
        inscricoes.add(
          o.transporte.recebidas.listen((texto) {
            final json = jsonDecode(texto);
            if (json is! Map<String, dynamic> || json['t'] != 'medida') return;
            latencias[json['f'] as String]!.add(
              relogio.elapsedMicroseconds - (json['u'] as int),
            );
          }),
        );
      }
      extras.add(() async {
        for (final i in inscricoes) {
          await i.cancel();
        }
      });
      for (final o in ouvintes) {
        expect(await sabeQueConduz(o, null), isTrue);
      }
      // Fase 1: a âncora publica direto a cada ouvinte (um salto).
      fase = 'direto';
      for (var i = 0; i < 100; i++) {
        a.ancora.enviar(
          jsonEncode({
            't': 'medida',
            'f': fase,
            'i': i,
            'u': relogio.elapsedMicroseconds,
          }),
        );
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      // Fase 2: o condutor publica e a âncora retransmite (dois saltos).
      await a.ancora.definirCondutor(condutor.chave);
      for (final o in ouvintes) {
        expect(await sabeQueConduz(o, condutor.chave), isTrue);
      }
      fase = 'relé';
      for (var i = 0; i < 100; i++) {
        condutor.transporte.enviar(
          jsonEncode({
            't': 'medida',
            'f': fase,
            'i': i,
            'u': relogio.elapsedMicroseconds,
          }),
        );
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      await Future<void>.delayed(const Duration(milliseconds: 300));

      double percentil(List<int> v, double p) {
        final o = List<int>.of(v)..sort();
        return o[((o.length - 1) * p).round()] / 1000;
      }

      for (final entrada in latencias.entries) {
        final v = entrada.value;
        // ignore: avoid_print
        print(
          'salto ${entrada.key}: ${v.length}/700 recebidos, '
          'p50 ${percentil(v, .5).toStringAsFixed(2)} ms, '
          'p95 ${percentil(v, .95).toStringAsFixed(2)} ms, '
          'máx ${percentil(v, 1).toStringAsFixed(2)} ms',
        );
        expect(
          v.length,
          greaterThan(650),
          reason: 'quase nada se perde no loopback',
        );
        expect(percentil(v, .95), lessThan(50));
      }
    });
  });
}
