//! O protocolo e os papéis da sessão (ADR-0035), num par em memória.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/stage/cues_de_palco.dart';
import 'package:kentron_app/src/stage/sessao_de_palco.dart';
import 'package:kentron_app/src/stage/sessao_mesh.dart';

SessaoDePalco _sessao() =>
    SessaoDePalco(musicas: const <String>['a', 'b', 'c']);

void main() {
  test('o broadcast do v1 é o /24 da interface', () {
    expect(broadcast24(InternetAddress('192.168.6.130')), '192.168.6.255');
    expect(broadcast24(InternetAddress('10.0.0.42')), '10.0.0.255');
  });

  test('o estado codifica e decodifica sem perder o que importa', () {
    final msg = MensagemDeSessao.estado(
      sessao: 's1',
      lider: 'dev-1',
      seq: 7,
      musica: 'b',
      indice: 1,
      pausado: true,
    );
    final lida = MensagemDeSessao.decodificar(msg.codificar())!;
    expect(lida.ehEstado, isTrue);
    expect(lida.sessao, 's1');
    expect(lida.device, 'dev-1');
    expect(lida.seq, 7);
    expect(lida.musica, 'b');
    expect(lida.indice, 1);
    expect(lida.pausado, isTrue);
    // O pacote não leva conteúdo de cifra/letra.
    expect(msg.codificar(), isNot(contains('Santo')));
  });

  test('pacote ilegível ou de versão desconhecida é ignorado', () {
    expect(MensagemDeSessao.decodificar('lixo'), isNull);
    expect(MensagemDeSessao.decodificar('{"t":"estado","v":9}'), isNull);
    expect(MensagemDeSessao.decodificar('{"t":"outro","v":1}'), isNull);
  });

  test('o líder que lê sozinho ou pausou não leva a banda junto', () async {
    final (ladoLider, ladoSeguidor) = TransporteEmMemoria.par();
    final recebidas = <MensagemDeSessao>[];
    ladoSeguidor.recebidas.listen(
      (texto) => recebidas.add(MensagemDeSessao.decodificar(texto)!),
    );
    final sessao = _sessao();
    final lider = PublicadorDeSessao(
      transporte: ladoLider,
      sessao: sessao,
      device: 'lider',
      sessaoId: 's1',
      intervalo: const Duration(hours: 1),
    );
    Future<(String?, int?, bool)> daBanda() async {
      await Future<void>.delayed(Duration.zero);
      final m = recebidas.last;
      return (m.musica, m.indice, m.pausado);
    }

    sessao
      ..desligarSync()
      ..proxima();
    expect(sessao.musicaLocal, 'b');
    expect(await daBanda(), ('a', 0, false), reason: 'livre: a banda fica');

    sessao
      ..reSync()
      ..proxima();
    expect(await daBanda(), ('b', 1, false), reason: 'conduzindo: ela vai');

    sessao
      ..pausar()
      ..proxima();
    expect(sessao.musicaLocal, 'c');
    expect(await daBanda(), ('b', 1, true), reason: 'pausado: a banda fica');

    // Quem não tem a música é contado pela da banda, não pela que ele lê.
    ladoSeguidor.enviar(
      MensagemDeSessao.falta(
        sessao: 's1',
        device: 'baixo',
        seq: recebidas.last.seq,
        musica: 'b',
      ).codificar(),
    );
    await Future<void>.delayed(Duration.zero);
    expect(lider.semAObra, <String>['baixo']);

    lider.dispose();
    await ladoLider.fechar();
    await ladoSeguidor.fechar();
  });

  test('o líder publica a posição e conta o ACK do seguidor', () async {
    final (ladoLider, ladoSeguidor) = TransporteEmMemoria.par();
    final sessao = _sessao();
    // O seguidor escuta **antes** de o líder publicar o primeiro estado.
    final seguidor = SeguidorDeSessao(
      transporte: ladoSeguidor,
      device: 'seguidor',
    );
    final lider = PublicadorDeSessao(
      transporte: ladoLider,
      sessao: sessao,
      device: 'lider',
      sessaoId: 's1',
      intervalo: const Duration(hours: 1),
    );

    await pumpEventQueue();
    expect(seguidor.ultima?.musica, 'a');
    expect(seguidor.ultima?.indice, 0);

    sessao.proxima();
    await pumpEventQueue();
    expect(seguidor.ultima?.musica, 'b');
    expect(seguidor.ultima?.indice, 1);

    // O ACK do seguidor chegou ao líder.
    expect(lider.emSync, 1);
    expect(seguidor.emSync, isTrue);

    lider.dispose();
    seguidor.dispose();
    await ladoLider.fechar();
    await ladoSeguidor.fechar();
  });

  test('o seguidor ignora seq atrasado e não segue a si mesmo', () async {
    final (a, b) = TransporteEmMemoria.par();
    final seguidor = SeguidorDeSessao(transporte: a, device: 'eu');
    b.enviar(
      MensagemDeSessao.estado(
        sessao: 's1',
        lider: 'outro',
        seq: 5,
        musica: 'b',
        indice: 1,
      ).codificar(),
    );
    await pumpEventQueue();
    expect(seguidor.ultima?.indice, 1);

    // seq menor não volta a posição.
    b.enviar(
      MensagemDeSessao.estado(
        sessao: 's1',
        lider: 'outro',
        seq: 4,
        musica: 'a',
        indice: 0,
      ).codificar(),
    );
    await pumpEventQueue();
    expect(seguidor.ultima?.indice, 1, reason: 'atrasado é ignorado');

    // A própria mensagem não é aplicada.
    a.enviar(
      MensagemDeSessao.estado(
        sessao: 's1',
        lider: 'eu',
        seq: 9,
        musica: 'c',
        indice: 2,
      ).codificar(),
    );
    await pumpEventQueue();
    expect(seguidor.ultima?.indice, 1);

    seguidor.dispose();
    await a.fechar();
    await b.fechar();
  });

  test('a falta de obra codifica, decodifica e só vale com a música', () {
    final falta = MensagemDeSessao.falta(
      sessao: 's1',
      device: 'ana',
      seq: 3,
      musica: 'santo',
    );
    final lida = MensagemDeSessao.decodificar(falta.codificar())!;
    expect(lida.ehFalta, isTrue);
    expect(lida.ehAck, isFalse);
    expect(lida.device, 'ana');
    expect(lida.seq, 3);
    expect(lida.musica, 'santo');
    // Falta sem dizer qual obra não é pacote válido.
    expect(
      MensagemDeSessao.decodificar(
        '{"t":"falta","v":1,"sessao":"s1","device":"ana","seq":3}',
      ),
      isNull,
    );
  });

  group('o ACK só vale para quem tem a obra (F5.3c)', () {
    test(
      'sem a obra o seguidor avisa a falta e o líder não o conta em sync',
      () async {
        final (ladoLider, ladoSeguidor) = TransporteEmMemoria.par();
        final sessao = _sessao();
        final seguidor = SeguidorDeSessao(
          transporte: ladoSeguidor,
          device: 'ana',
          // A obra `b` não está neste aparelho.
          possui: (String musica) => musica != 'b',
        );
        final lider = PublicadorDeSessao(
          transporte: ladoLider,
          sessao: sessao,
          device: 'lider',
          sessaoId: 's1',
          intervalo: const Duration(hours: 1),
        );
        await pumpEventQueue();
        // Na `a` o seguidor tem a obra: ACK normal.
        expect(lider.emSync, 1);
        expect(lider.semAObra, isEmpty);
        expect(seguidor.faltaA, isNull);

        sessao.proxima(); // `b`: não existe neste aparelho
        await pumpEventQueue();
        expect(lider.emSync, 0, reason: 'quem não tem a obra não está em sync');
        expect(lider.semAObra, <String>['ana']);
        expect(seguidor.faltaA, 'b');
        // O seguidor segue sabendo onde o líder está: só não finge que chegou.
        expect(seguidor.ultima?.musica, 'b');

        sessao.proxima(); // `c`: volta a ter a obra
        await pumpEventQueue();
        expect(lider.emSync, 1);
        expect(lider.semAObra, isEmpty);
        expect(seguidor.faltaA, isNull);

        lider.dispose();
        seguidor.dispose();
        await ladoLider.fechar();
        await ladoSeguidor.fechar();
      },
    );

    test('o líder ignora a falta de outra sessão, de música que já passou '
        'e de estado velho', () async {
      final (ladoLider, ladoSeguidor) = TransporteEmMemoria.par();
      final sessao = _sessao();
      final lider = PublicadorDeSessao(
        transporte: ladoLider,
        sessao: sessao,
        device: 'lider',
        sessaoId: 's1',
        intervalo: const Duration(hours: 1),
      );
      sessao.proxima(); // o líder está na `b`
      await pumpEventQueue();

      void enviar(String sessaoId, int seq, String musica) =>
          ladoSeguidor.enviar(
            MensagemDeSessao.falta(
              sessao: sessaoId,
              device: 'ana',
              seq: seq,
              musica: musica,
            ).codificar(),
          );

      enviar('outra', lider.seq, 'b');
      enviar('s1', lider.seq, 'a'); // a música já passou
      enviar('s1', lider.seq - 5, 'b'); // estado velho
      await pumpEventQueue();
      expect(lider.semAObra, isEmpty);

      enviar('s1', lider.seq, 'b');
      await pumpEventQueue();
      expect(lider.semAObra, <String>['ana']);

      // Um datagrama velho que chega depois não apaga a falta mais nova.
      enviar('s1', lider.seq - 5, 'b');
      await pumpEventQueue();
      expect(lider.semAObra, <String>['ana']);

      lider.dispose();
      await ladoLider.fechar();
      await ladoSeguidor.fechar();
    });

    test(
      'o ACK de quem passou a ter a obra apaga a falta, na mesma música',
      () async {
        final (ladoLider, ladoSeguidor) = TransporteEmMemoria.par();
        final lider = PublicadorDeSessao(
          transporte: ladoLider,
          sessao: _sessao(),
          device: 'lider',
          sessaoId: 's1',
          intervalo: const Duration(hours: 1),
        );
        await pumpEventQueue();
        ladoSeguidor.enviar(
          MensagemDeSessao.falta(
            sessao: 's1',
            device: 'ana',
            seq: lider.seq,
            musica: 'a',
          ).codificar(),
        );
        await pumpEventQueue();
        expect(lider.semAObra, <String>['ana']);

        // O líder segue na mesma música (estado novo) e a Ana já a recebeu.
        lider.publicar();
        ladoSeguidor.enviar(
          MensagemDeSessao.ack(
            sessao: 's1',
            device: 'ana',
            seq: lider.seq,
          ).codificar(),
        );
        await pumpEventQueue();
        expect(lider.semAObra, isEmpty, reason: 'quem confirmou tem a obra');
        expect(lider.emSync, 1);

        lider.dispose();
        await ladoLider.fechar();
        await ladoSeguidor.fechar();
      },
    );

    test(
      'a falta vale por dois estados; quem para de avisar sai sozinho',
      () async {
        final (ladoLider, ladoSeguidor) = TransporteEmMemoria.par();
        final lider = PublicadorDeSessao(
          transporte: ladoLider,
          sessao: _sessao(),
          device: 'lider',
          sessaoId: 's1',
          intervalo: const Duration(hours: 1),
        );
        await pumpEventQueue();
        ladoSeguidor.enviar(
          MensagemDeSessao.falta(
            sessao: 's1',
            device: 'ana',
            seq: lider.seq,
            musica: 'a',
          ).codificar(),
        );
        await pumpEventQueue();
        lider.publicar();
        lider.publicar();
        expect(lider.semAObra, <String>['ana'], reason: 'dois estados atrás');
        lider.publicar();
        expect(lider.semAObra, isEmpty, reason: 'três estados sem aviso');

        lider.dispose();
        await ladoLider.fechar();
        await ladoSeguidor.fechar();
      },
    );

    test('uma falta velha que chega depois não rebaixa a mais nova', () async {
      final (ladoLider, ladoSeguidor) = TransporteEmMemoria.par();
      final lider = PublicadorDeSessao(
        transporte: ladoLider,
        sessao: _sessao(),
        device: 'lider',
        sessaoId: 's1',
        intervalo: const Duration(hours: 1),
      );
      for (var i = 0; i < 5; i++) {
        lider.publicar();
      }
      void faltar(int seq) => ladoSeguidor.enviar(
        MensagemDeSessao.falta(
          sessao: 's1',
          device: 'ana',
          seq: seq,
          musica: 'a',
        ).codificar(),
      );
      faltar(lider.seq);
      await pumpEventQueue();
      expect(lider.semAObra, <String>['ana']);

      faltar(lider.seq - 4); // datagrama atrasado, de um estado muito velho
      await pumpEventQueue();
      expect(lider.semAObra, <String>['ana']);

      lider.dispose();
      await ladoLider.fechar();
      await ladoSeguidor.fechar();
    });

    test('uma falta atrasada não desfaz o ACK que já chegou', () async {
      final (ladoLider, ladoSeguidor) = TransporteEmMemoria.par();
      final sessao = _sessao();
      final lider = PublicadorDeSessao(
        transporte: ladoLider,
        sessao: sessao,
        device: 'lider',
        sessaoId: 's1',
        intervalo: const Duration(hours: 1),
      );
      await pumpEventQueue();
      final seq = lider.seq;
      ladoSeguidor.enviar(
        MensagemDeSessao.ack(sessao: 's1', device: 'ana', seq: seq).codificar(),
      );
      await pumpEventQueue();
      expect(lider.emSync, 1);

      // A falta do MESMO estado chega depois do ACK (datagramas fora de ordem).
      ladoSeguidor.enviar(
        MensagemDeSessao.falta(
          sessao: 's1',
          device: 'ana',
          seq: seq,
          musica: 'a',
        ).codificar(),
      );
      await pumpEventQueue();
      expect(lider.semAObra, isEmpty);
      expect(lider.emSync, 1);

      lider.dispose();
      await ladoLider.fechar();
      await ladoSeguidor.fechar();
    });
  });

  test('o líder não conta ACK de outra sessão', () async {
    final (ladoLider, ladoSeguidor) = TransporteEmMemoria.par();
    final lider = PublicadorDeSessao(
      transporte: ladoLider,
      sessao: _sessao(),
      device: 'lider',
      sessaoId: 's1',
      intervalo: const Duration(hours: 1),
    );
    ladoSeguidor.enviar(
      MensagemDeSessao.ack(
        sessao: 'outra',
        device: 'intruso',
        seq: lider.seq,
      ).codificar(),
    );
    await pumpEventQueue();
    expect(lider.emSync, 0);

    lider.dispose();
    await ladoLider.fechar();
    await ladoSeguidor.fechar();
  });

  group('o seguidor só segue a sessão em que entrou (F5.3 a e b)', () {
    MensagemDeSessao estado(
      String sessao,
      int seq,
      String musica,
      int indice,
    ) => MensagemDeSessao.estado(
      sessao: sessao,
      lider: 'lider-$sessao',
      seq: seq,
      musica: musica,
      indice: indice,
    );

    test('líder novo: a sessão antiga calou e o seq recomeça em 1', () async {
      var agora = DateTime(2026, 12, 15, 12);
      final (ladoLider, ladoSeguidor) = TransporteEmMemoria.par();
      final seguidor = SeguidorDeSessao(
        transporte: ladoSeguidor,
        device: 'ana',
        agora: () => agora,
      );
      final respostas = <MensagemDeSessao>[];
      final escuta = ladoLider.recebidas.listen((String texto) {
        final m = MensagemDeSessao.decodificar(texto);
        if (m != null) respostas.add(m);
      });

      ladoLider.enviar(estado('s1', 50, 'b', 1).codificar());
      await pumpEventQueue();
      expect(seguidor.ultima?.musica, 'b');

      agora = agora.add(const Duration(seconds: 4)); // a s1 calou
      ladoLider.enviar(estado('s2', 1, 'c', 2).codificar());
      await pumpEventQueue();
      expect(seguidor.ultima?.sessao, 's2');
      expect(seguidor.ultima?.musica, 'c');
      // O ACK volta com a sessão nova e o seq dela, não com os da antiga.
      expect(respostas.last.ehAck, isTrue);
      expect(respostas.last.sessao, 's2');
      expect(respostas.last.seq, 1);

      // Dentro da sessão nova o seq volta a valer: o 2 é aceito, o 1 repetido não.
      ladoLider.enviar(estado('s2', 2, 'a', 0).codificar());
      await pumpEventQueue();
      expect(seguidor.ultima?.musica, 'a');
      ladoLider.enviar(estado('s2', 1, 'c', 2).codificar());
      await pumpEventQueue();
      expect(seguidor.ultima?.musica, 'a', reason: 'seq atrasado da s2');

      await escuta.cancel();
      seguidor.dispose();
      await ladoLider.fechar();
      await ladoSeguidor.fechar();
    });

    test(
      'enquanto a sessão em que entrou está viva, outra não a puxa',
      () async {
        var agora = DateTime(2026, 12, 15, 12);
        final (ladoLider, ladoSeguidor) = TransporteEmMemoria.par();
        final seguidor = SeguidorDeSessao(
          transporte: ladoSeguidor,
          device: 'ana',
          agora: () => agora,
        );
        ladoLider.enviar(estado('sala-1', 5, 'b', 1).codificar());
        await pumpEventQueue();
        expect(seguidor.ultima?.sessao, 'sala-1');

        agora = agora.add(const Duration(seconds: 1));
        ladoLider.enviar(estado('sala-2', 6, 'c', 2).codificar());
        await pumpEventQueue();
        expect(seguidor.ultima?.sessao, 'sala-1');
        expect(seguidor.ultima?.musica, 'b');

        // A sala em que entrou segue valendo.
        ladoLider.enviar(estado('sala-1', 7, 'a', 0).codificar());
        await pumpEventQueue();
        expect(seguidor.ultima?.sessao, 'sala-1');
        expect(seguidor.ultima?.musica, 'a');

        seguidor.dispose();
        await ladoLider.fechar();
        await ladoSeguidor.fechar();
      },
    );

    test(
      'depois da troca, a sessão antiga que volta a falar é ignorada',
      () async {
        var agora = DateTime(2026, 12, 15, 12);
        final (ladoLider, ladoSeguidor) = TransporteEmMemoria.par();
        final seguidor = SeguidorDeSessao(
          transporte: ladoSeguidor,
          device: 'ana',
          agora: () => agora,
        );
        ladoLider.enviar(estado('s1', 50, 'b', 1).codificar());
        await pumpEventQueue();
        agora = agora.add(const Duration(seconds: 4));
        ladoLider.enviar(estado('s2', 1, 'c', 2).codificar());
        await pumpEventQueue();
        expect(seguidor.ultima?.sessao, 's2');

        ladoLider.enviar(estado('s1', 51, 'a', 0).codificar());
        await pumpEventQueue();
        expect(seguidor.ultima?.sessao, 's2');
        expect(seguidor.ultima?.musica, 'c');

        seguidor.dispose();
        await ladoLider.fechar();
        await ladoSeguidor.fechar();
      },
    );

    test(
      'o silêncio conta da última mensagem aceita, e a recusada não o renova',
      () async {
        var agora = DateTime(2026, 12, 15, 12);
        final (ladoLider, ladoSeguidor) = TransporteEmMemoria.par();
        final seguidor = SeguidorDeSessao(
          transporte: ladoSeguidor,
          device: 'ana',
          agora: () => agora,
        );
        ladoLider.enviar(estado('s1', 1, 'a', 0).codificar());
        await pumpEventQueue();
        agora = agora.add(const Duration(seconds: 2));
        ladoLider.enviar(estado('s1', 2, 'a', 0).codificar()); // viva em t+2
        await pumpEventQueue();

        agora = agora.add(
          const Duration(seconds: 2),
        ); // t+4: só 2 s de silêncio
        ladoLider.enviar(estado('s2', 1, 'c', 2).codificar());
        await pumpEventQueue();
        expect(
          seguidor.ultima?.sessao,
          's1',
          reason: '2 s de silêncio não bastam',
        );

        agora = agora.add(const Duration(milliseconds: 1500)); // t+5,5: 3,5 s
        ladoLider.enviar(estado('s2', 2, 'c', 2).codificar());
        await pumpEventQueue();
        expect(
          seguidor.ultima?.sessao,
          's2',
          reason: 'a recusada em t+4 não renovou o silêncio',
        );

        seguidor.dispose();
        await ladoLider.fechar();
        await ladoSeguidor.fechar();
      },
    );
  });

  test('o estado carrega a contagem regressiva e a ignora quando inválida', () {
    final msg = MensagemDeSessao.estado(
      sessao: 's1',
      lider: 'lider',
      seq: 2,
      musica: 'a',
      indice: 0,
      pausado: true,
      contagem: 4,
    );
    expect(MensagemDeSessao.decodificar(msg.codificar())!.contagem, 4);
    final sem = MensagemDeSessao.estado(
      sessao: 's1',
      lider: 'lider',
      seq: 3,
      musica: 'a',
      indice: 0,
    );
    expect(MensagemDeSessao.decodificar(sem.codificar())!.contagem, isNull);
    expect(
      MensagemDeSessao.decodificar(
        '{"t":"estado","v":1,"sessao":"s1","device":"d","seq":1,'
        '"musica":"a","indice":0,"contagem":"quatro"}',
      ),
      isNull,
    );
  });

  testWidgets('o líder publica a contagem e depois a retomada', (tester) async {
    final (ladoLider, ladoSeguidor) = TransporteEmMemoria.par();
    final recebidas = <MensagemDeSessao>[];
    ladoSeguidor.recebidas.listen(
      (texto) => recebidas.add(MensagemDeSessao.decodificar(texto)!),
    );
    final sessao = _sessao()..pausar();
    final lider = PublicadorDeSessao(
      transporte: ladoLider,
      sessao: sessao,
      device: 'lider',
      sessaoId: 's1',
      intervalo: const Duration(hours: 1),
    );
    sessao.retomarParaTodos(segundos: 2);
    await tester.pump();
    expect(recebidas.last.contagem, 2);
    expect(recebidas.last.pausado, isTrue);
    await tester.pump(const Duration(seconds: 1));
    expect(recebidas.last.contagem, 1);
    await tester.pump(const Duration(seconds: 1));
    expect(recebidas.last.contagem, isNull);
    expect(recebidas.last.pausado, isFalse);
    expect(sessao.sincronizado, isTrue);
    lider.dispose();
    await ladoLider.fechar();
    await ladoSeguidor.fechar();
  });

  test('cue codifica, decodifica e leva modulação/tempo', () {
    final msg = MensagemDeSessao.cue(
      sessao: 's1',
      device: 'lider',
      seq: 3,
      tipo: TipoDeCue.ponteDireta,
      semitons: 2,
      bpm: 72,
      contagem: 4,
    );
    final lida = MensagemDeSessao.decodificar(msg.codificar())!;
    expect(lida.ehCue, isTrue);
    expect(lida.cue, 'ponte_direta');
    expect(lida.semitons, 2);
    expect(lida.bpm, 72);
    expect(lida.contagem, 4, reason: 'a contagem regressiva viaja no cue');
    expect(
      MensagemDeSessao.decodificar(
        '{"t":"cue","v":1,"sessao":"s1","device":"x","seq":1,"cue":"desconhecido"}',
      ),
      isNull,
    );
  });

  test('o líder dispara cue, o seguidor recebe e responde ACK por nó', () async {
    final (ladoLider, ladoSeguidor) = TransporteEmMemoria.par();
    final sessao = _sessao();
    final seguidor = SeguidorDeSessao(
      transporte: ladoSeguidor,
      device: 'seguidor',
    );
    final lider = PublicadorDeSessao(
      transporte: ladoLider,
      sessao: sessao,
      device: 'lider',
      sessaoId: 's1',
      intervalo: const Duration(hours: 1),
    );
    await pumpEventQueue();
    expect(lider.emSync, 1);

    lider.enviarCue(
      TipoDeCue.bandaCompleta,
      semitons: 2,
      bpm: 72,
      contagem: 4,
    );
    await pumpEventQueue();
    expect(lider.ultimoCue?.cue, 'banda_completa');
    expect(seguidor.ultimoCue?.cue, 'banda_completa');
    expect(seguidor.ultimoCue?.semitons, 2);
    expect(seguidor.ultimoCue?.bpm, 72);
    expect(seguidor.ultimoCue?.contagem, 4);
    expect(lider.emSyncCue, 1, reason: 'o seguidor confirmou o cue');

    lider.dispose();
    seguidor.dispose();
    await ladoLider.fechar();
    await ladoSeguidor.fechar();
  });

  group('talkback (E-006 F3.4)', () {
    test('codifica, decodifica e recusa o que não serve', () {
      final msg = MensagemDeSessao.talkback(
        sessao: 's1',
        device: 'lider',
        seq: 2,
        texto: '  Atenção ao refrão  ',
      );
      final lida = MensagemDeSessao.decodificar(msg.codificar())!;
      expect(lida.ehTalkback, isTrue);
      expect(lida.texto, 'Atenção ao refrão');
      expect(lida.seq, 2);
      expect(msg.codificar(), isNot(contains('Santo')));

      expect(normalizarTalkback('   '), isNull);
      expect(normalizarTalkback('a' * 161), isNull);
      expect(normalizarTalkback('a' * 160), hasLength(160));
      expect(normalizarTalkback('oi\nmundo'), isNull);
      expect(
        MensagemDeSessao.decodificar(
          '{"t":"talkback","v":1,"sessao":"s1","device":"lider","seq":1,"texto":""}',
        ),
        isNull,
      );
      expect(
        MensagemDeSessao.decodificar(
          '{"t":"talkback","v":1,"sessao":"s1","device":"lider","seq":1,"texto":123}',
        ),
        isNull,
      );
      expect(
        () => MensagemDeSessao.talkback(
          sessao: 's1',
          device: 'lider',
          seq: 1,
          texto: '',
        ),
        throwsArgumentError,
      );
    });

    test('o líder envia e o seguidor mostra o último talkback, sem aceitar '
        'o próprio, outra sessão ou atrasado', () async {
      final (ladoLider, ladoSeguidor) = TransporteEmMemoria.par();
      final sessao = _sessao();
      final seguidor = SeguidorDeSessao(
        transporte: ladoSeguidor,
        device: 'seguidor',
      );
      final lider = PublicadorDeSessao(
        transporte: ladoLider,
        sessao: sessao,
        device: 'lider',
        sessaoId: 's1',
        intervalo: const Duration(hours: 1),
      );
      await pumpEventQueue();
      expect(seguidor.ultimoTalkback, isNull);

      expect(lider.enviarTalkback('  '), isFalse);
      expect(lider.ultimoTalkback, isNull);
      expect(lider.enviarTalkback('Atenção ao refrão'), isTrue);
      await pumpEventQueue();
      expect(seguidor.ultimoTalkback?.texto, 'Atenção ao refrão');
      expect(seguidor.ultimoTalkback?.seq, 1);

      // O próprio aparelho não aplica o talkback que mandou.
      ladoLider.enviar(
        MensagemDeSessao.talkback(
          sessao: 's1',
          device: 'seguidor',
          seq: 9,
          texto: 'meu próprio',
        ).codificar(),
      );
      await pumpEventQueue();
      expect(seguidor.ultimoTalkback?.texto, 'Atenção ao refrão');

      // Outra sessão não muda o talkback da sessão em que o seguidor entrou.
      ladoLider.enviar(
        MensagemDeSessao.talkback(
          sessao: 'outra',
          device: 'lider',
          seq: 10,
          texto: 'outra sessão',
        ).codificar(),
      );
      // Seq atrasado também é ignorado.
      ladoLider.enviar(
        MensagemDeSessao.talkback(
          sessao: 's1',
          device: 'lider',
          seq: 0,
          texto: 'atrasado',
        ).codificar(),
      );
      await pumpEventQueue();
      expect(seguidor.ultimoTalkback?.texto, 'Atenção ao refrão');

      lider.dispose();
      seguidor.dispose();
      await ladoLider.fechar();
      await ladoSeguidor.fechar();
    });
  });
}
