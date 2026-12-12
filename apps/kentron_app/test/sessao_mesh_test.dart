//! O protocolo e os papéis da sessão (ADR-0035), num par em memória.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/stage/sessao_de_palco.dart';
import 'package:kentron_app/src/stage/sessao_mesh.dart';

SessaoDePalco _sessao() =>
    SessaoDePalco(musicas: const <String>['a', 'b', 'c']);

void main() {

  test('o broadcast do v1 é o /24 da interface', () {
    expect(
      broadcast24(InternetAddress('192.168.6.130')),
      '192.168.6.255',
    );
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
}
