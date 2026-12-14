//! O transporte unicast da sessão (ADR-0035, emenda 2), com soquetes reais no
//! loopback: quem vira par, quem não vira, quando o par é esquecido e quando o
//! broadcast assume. E o ACK fora de ordem, que o unicast com broadcast de
//! acompanhamento passou a produzir.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/stage/sessao_de_palco.dart';
import 'package:kentron_app/src/stage/sessao_mesh.dart';

String _estado(int seq) => MensagemDeSessao.estado(
  sessao: 's1',
  lider: 'lider',
  seq: seq,
  musica: 'a',
  indice: 0,
).codificar();

String _ack(int seq, {String device = 'seguidor'}) =>
    MensagemDeSessao.ack(sessao: 's1', device: device, seq: seq).codificar();

/// Guarda o que o transporte recebe, para o teste esperar e conferir.
class _Escuta {
  _Escuta(TransporteDeSessao transporte) {
    _assinatura = transporte.recebidas.listen(textos.add);
  }

  final List<String> textos = <String>[];
  late final StreamSubscription<String> _assinatura;

  Future<void> esperar(int quantos) async {
    final limite = DateTime.now().add(const Duration(seconds: 3));
    while (textos.length < quantos && DateTime.now().isBefore(limite)) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
  }

  Future<void> parar() => _assinatura.cancel();
}

/// Um transporte sem broadcast nenhum: só o unicast chega a alguém.
Future<TransporteUnicast> _sem(
  List<(InternetAddress, int)> pares, {
  DateTime Function()? agora,
}) => TransporteUnicast.abrir(
  porta: 0,
  destinosDeDescoberta: const <InternetAddress>[],
  paresIniciais: pares,
  agora: agora ?? DateTime.now,
);

void main() {
  test(
    'o par é descoberto pelo remetente e a volta passa a ser unicast',
    () async {
      final a = await _sem(const <(InternetAddress, int)>[]);
      final b = await _sem(<(InternetAddress, int)>[
        (InternetAddress.loopbackIPv4, a.portaLocal),
      ]);
      final noA = _Escuta(a);
      final noB = _Escuta(b);
      addTearDown(() async {
        await noA.parar();
        await noB.parar();
        await a.fechar();
        await b.fechar();
      });

      expect(a.totalDePares, 0, reason: 'A ainda não conhece ninguém');
      b.enviar(_ack(1));
      await noA.esperar(1);
      expect(noA.textos, <String>[_ack(1)]);
      expect(a.totalDePares, 1, reason: 'A aprendeu B pelo remetente do ACK');

      // Sem broadcast configurado, só o unicast pode levar isto a B.
      a.enviar(_estado(2));
      await noB.esperar(1);
      expect(noB.textos, <String>[_estado(2)]);
      expect(
        a.totalDePares,
        1,
        reason: 'o mesmo remetente não vira dois pares',
      );
    },
  );

  test('datagrama que não é do protocolo não vira par', () async {
    final a = await _sem(const <(InternetAddress, int)>[]);
    final intruso = await RawDatagramSocket.bind(
      InternetAddress.loopbackIPv4,
      0,
    );
    final noA = _Escuta(a);
    addTearDown(() async {
      await noA.parar();
      await a.fechar();
      intruso.close();
    });

    intruso.send(
      utf8.encode('lixo'),
      InternetAddress.loopbackIPv4,
      a.portaLocal,
    );
    await noA.esperar(1);
    expect(noA.textos, <String>['lixo']);
    expect(a.totalDePares, 0);
  });

  test('esta ponta nunca vira par de si mesma', () async {
    // O broadcast volta para o próprio soquete: aqui o "broadcast" é o
    // loopback na própria porta, o mesmo desenho.
    const porta = 40613;
    final a = await TransporteUnicast.abrir(
      porta: porta,
      portaDeDescoberta: porta,
      destinosDeDescoberta: <InternetAddress>[InternetAddress.loopbackIPv4],
    );
    final noA = _Escuta(a);
    addTearDown(() async {
      await noA.parar();
      await a.fechar();
    });

    a.enviar(_estado(1));
    await noA.esperar(1);
    expect(noA.textos, <String>[_estado(1)], reason: 'o eco chegou');
    expect(a.totalDePares, 0);
  });

  test('o par mudo é esquecido depois da validade', () async {
    var agora = DateTime(2026, 12, 14, 12);
    final a = await _sem(const <(InternetAddress, int)>[], agora: () => agora);
    final b = await _sem(<(InternetAddress, int)>[
      (InternetAddress.loopbackIPv4, a.portaLocal),
    ]);
    final noA = _Escuta(a);
    final noB = _Escuta(b);
    addTearDown(() async {
      await noA.parar();
      await noB.parar();
      await a.fechar();
      await b.fechar();
    });

    b.enviar(_ack(1));
    await noA.esperar(1);
    expect(a.totalDePares, 1);

    // Dentro da validade, o unicast ainda chega a B.
    agora = agora.add(TransporteUnicast.validadeDoPar);
    a.enviar(_estado(2));
    await noB.esperar(1);
    expect(noB.textos, <String>[_estado(2)]);

    // Passada a validade sem notícia de B, A o esquece e para de falar com ele.
    agora = agora.add(const Duration(seconds: 1));
    a.enviar(_estado(3));
    await Future<void>.delayed(const Duration(milliseconds: 300));
    expect(a.totalDePares, 0);
    expect(noB.textos, <String>[_estado(2)], reason: 'o 3 não devia chegar');
  });

  test('o teto de pares limita o que um abuso consegue guardar', () async {
    final a = await _sem(const <(InternetAddress, int)>[]);
    final noA = _Escuta(a);
    final remetentes = <RawDatagramSocket>[];
    addTearDown(() async {
      await noA.parar();
      await a.fechar();
      for (final r in remetentes) {
        r.close();
      }
    });

    const total = TransporteUnicast.maximoDePares + 8;
    for (var i = 0; i < total; i++) {
      final r = await RawDatagramSocket.bind(InternetAddress.loopbackIPv4, 0);
      remetentes.add(r);
      r.send(
        utf8.encode(_ack(i, device: 'd$i')),
        InternetAddress.loopbackIPv4,
        a.portaLocal,
      );
    }
    await noA.esperar(total);
    expect(noA.textos.length, total, reason: 'nenhum datagrama se perdeu');
    expect(a.totalDePares, TransporteUnicast.maximoDePares);
  });

  test(
    'o envio que falha vira broadcast e o soquete que cai se reabre',
    () async {
      // O Dart fecha o soquete depois de um `send` que falha (medido: a stream
      // dá onError e onDone, e dali em diante ele não envia nem recebe).
      final radar = await _sem(const <(InternetAddress, int)>[]);
      final c = await _sem(const <(InternetAddress, int)>[]);
      final noRadar = _Escuta(radar);
      final noC = _Escuta(c);
      // O "broadcast" de A é o loopback na porta do radar.
      final a = await TransporteUnicast.abrir(
        porta: 0,
        portaDeDescoberta: radar.portaLocal,
        destinosDeDescoberta: <InternetAddress>[InternetAddress.loopbackIPv4],
      );
      final noA = _Escuta(a);
      addTearDown(() async {
        await noRadar.parar();
        await noC.parar();
        await noA.parar();
        await a.fechar();
        await c.fechar();
        await radar.fechar();
      });

      // Sem par nenhum, o primeiro envio é a descoberta: vai ao "broadcast".
      a.enviar(_estado(1));
      await noRadar.esperar(1);
      expect(noRadar.textos, <String>[_estado(1)]);

      // Agora há um par bom (C) e um destino que falha (IPv6 num soquete IPv4).
      a.semearPar(InternetAddress.loopbackIPv4, c.portaLocal);
      a.semearPar(InternetAddress.loopbackIPv6, 9);
      expect(a.totalDePares, 2);
      a.enviar(_estado(2));
      await noC.esperar(1);
      await noRadar.esperar(2);
      expect(noC.textos, <String>[_estado(2)], reason: 'o unicast bom saiu');
      expect(noRadar.textos, <String>[
        _estado(1),
        _estado(2),
      ], reason: 'o par que falhou levou o datagrama ao broadcast');
      expect(a.totalDePares, 1, reason: 'o par que falhou foi esquecido');

      // O soquete do Dart cai no turno seguinte ao envio que falhou; o
      // transporte o reabre na mesma porta, e A volta a receber e a enviar.
      await Future<void>.delayed(const Duration(milliseconds: 500));
      c.semearPar(InternetAddress.loopbackIPv4, a.portaLocal);
      c.enviar(_ack(2));
      await noA.esperar(1);
      expect(noA.textos, <String>[_ack(2)], reason: 'A recebe depois de cair');
      a.enviar(_estado(3));
      await noC.esperar(2);
      expect(noC.textos, <String>[_estado(2), _estado(3)]);
    },
  );

  test('o ACK de um estado antigo não recua o placar do líder', () async {
    final (ladoLider, ladoSeguidor) = TransporteEmMemoria.par();
    final sessao = SessaoDePalco(musicas: const <String>['a', 'b', 'c']);
    final lider = PublicadorDeSessao(
      transporte: ladoLider,
      sessao: sessao,
      device: 'lider',
      sessaoId: 's1',
      intervalo: const Duration(hours: 1),
    );
    addTearDown(() async {
      lider.dispose();
      await ladoLider.fechar();
      await ladoSeguidor.fechar();
    });

    sessao.proxima(); // seq 2 (o 1 foi o da criação)
    expect(lider.seq, 2);
    ladoSeguidor.enviar(_ack(2));
    await pumpEventQueue();
    expect(lider.emSync, 1);

    // O ACK do estado 1 chega depois (o broadcast de acompanhamento).
    ladoSeguidor.enviar(_ack(1));
    await pumpEventQueue();
    expect(lider.emSync, 1, reason: 'o ACK atrasado não pode zerar o placar');
  });
}
