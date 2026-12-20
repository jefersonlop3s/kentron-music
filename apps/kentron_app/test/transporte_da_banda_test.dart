//! A sessão ao vivo em unicast **selado por par** (ADR-0037, emenda 1), com a
//! ponte real e soquetes UDP no loopback: líder e dois músicos que entraram pelo
//! pareamento de verdade, o `PublicadorDeSessao` e o `SeguidorDeSessao` sem
//! mudança nenhuma, e a bateria do que **não** pode passar (membro removido,
//! datagrama forjado, repetido, selado para outro, de outra banda, de membro
//! fingindo ser o host).
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/stage/pareamento_da_banda.dart';
import 'package:kentron_app/src/stage/sessao_de_palco.dart';
import 'package:kentron_app/src/stage/sessao_mesh.dart';
import 'package:kentron_app/src/stage/transporte_da_banda.dart';

import 'suporte/banda_de_teste.dart';
import 'suporte/ponte_real.dart';

const String _ola = '{"t":"ola","v":1}';

/// Um soquete UDP cru que fala **sem** passar pelo transporte: é o intruso do
/// teste (ou o músico que reenvia um datagrama capturado).
Future<void> _mandarCru(List<int> bytes, int porta) async {
  final socket = await RawDatagramSocket.bind(InternetAddress.loopbackIPv4, 0);
  socket.send(bytes, InternetAddress.loopbackIPv4, porta);
  // O `send` do Dart é síncrono; um turno do laço de eventos garante a saída.
  await Future<void>.delayed(const Duration(milliseconds: 20));
  socket.close();
}

/// Um membro com a sessão aberta: transporte e seguidor.
class _Ponta {
  _Ponta(this.membro, this.transporte, this.seguidor);

  final MembroDeTeste membro;
  final TransporteDoMembro transporte;
  final SeguidorDeSessao seguidor;
}

void main() {
  setUpAll(abrirPonteReal);

  late BandaDeTeste banda;
  late TransporteDoLider lider;
  final fechaveis = <Future<void> Function()>[];

  setUp(() async {
    banda = await BandaDeTeste.abrir();
    lider = await TransporteDoLider.abrir(host: banda.host, porta: 0);
    banda.lider = lider;
    fechaveis.clear();
  });

  tearDown(() async {
    for (final fechar in fechaveis) {
      await fechar();
    }
    await banda.fechar();
  });

  Future<_Ponta> entrar(String nome, {int portaUdp = 0, int? porta}) async {
    final membro = await banda.parear(nome, portaUdp: portaUdp);
    final transporte = await TransporteDoMembro.abrir(
      filiacao: membro.filiacao,
      aparelho: membro.aparelho,
      endereco: InternetAddress.loopbackIPv4,
      portaDoHost: lider.portaLocal,
      porta: porta ?? portaUdp,
      intervaloDeOla: const Duration(milliseconds: 100),
    );
    final seguidor = SeguidorDeSessao(transporte: transporte, device: nome);
    fechaveis.add(() async {
      seguidor.dispose();
      await transporte.fechar();
    });
    return _Ponta(membro, transporte, seguidor);
  }

  test(
    'o líder publica, dois músicos seguem e confirmam: tudo selado por par',
    () async {
      final a = await entrar('baixo');
      final b = await entrar('teclado');
      final sessao = SessaoDePalco(musicas: <String>['a', 'b', 'c']);
      final publicador = PublicadorDeSessao(
        transporte: lider,
        sessao: sessao,
        device: 'lider',
        intervalo: const Duration(milliseconds: 100),
      );
      addTearDown(publicador.dispose);

      expect(
        await esperar(() => publicador.emSync == 2),
        isTrue,
        reason:
            'os dois ACKs voltaram ao líder, abertos com a chave de cada par',
      );
      expect(a.seguidor.ultima?.musica, 'a');
      expect(b.seguidor.ultima?.musica, 'a');

      sessao.proxima();
      expect(
        await esperar(
          () =>
              a.seguidor.ultima?.musica == 'b' &&
              b.seguidor.ultima?.musica == 'b' &&
              publicador.emSync == 2,
        ),
        isTrue,
      );
      expect(lider.descartados, 0, reason: 'nada legítimo foi descartado');
      expect(a.transporte.descartados, 0);
      expect(b.transporte.descartados, 0);
    },
  );

  test('o texto da sessão não aparece no datagrama que vai ao fio', () async {
    final a = await entrar('baixo');
    final claro = utf8.encode(
      MensagemDeSessao.estado(
        sessao: 's1',
        lider: 'lider',
        seq: 1,
        musica: 'Espelhos Mágicos',
        indice: 0,
      ).codificar(),
    );
    final selado = banda.host.selarPara(membro: a.membro.chave, claro: claro);
    expect(selado.length, greaterThan(claro.length), reason: 'cabeçalho + tag');
    expect(
      latin1.decode(selado, allowInvalid: true).contains('Espelhos'),
      isFalse,
    );
    expect(
      latin1.decode(selado, allowInvalid: true).contains('estado'),
      isFalse,
    );
  });

  test(
    'a semente do pareamento dá o endereço ao líder antes de qualquer "olá"',
    () async {
      final porta = await portaUdpLivre();
      // O músico confirma a entrega dizendo a porta UDP; o transporte do líder
      // ainda não ouviu NADA do transporte do membro (ele nem foi aberto).
      final membro = await banda.parear('baixo', portaUdp: porta);
      expect(lider.totalDeDestinos, 1, reason: 'semeado pelo pareamento');

      final transporte = await TransporteDoMembro.abrir(
        filiacao: membro.filiacao,
        aparelho: membro.aparelho,
        endereco: InternetAddress.loopbackIPv4,
        portaDoHost: lider.portaLocal,
        porta: porta,
        intervaloDeOla: const Duration(hours: 1),
      );
      fechaveis.add(transporte.fechar);
      final recebidas = <String>[];
      transporte.recebidas.listen(recebidas.add);
      // Síncrono, no mesmo turno: o "olá" do membro ainda não chegou ao líder,
      // então este envio só tem o endereço da semente.
      lider.enviar('semeado');
      expect(await esperar(() => recebidas.contains('semeado')), isTrue);
    },
  );

  test(
    'semente de quem não é membro (ou do próprio host) é ignorada',
    () async {
      lider.semear('ab' * 32, InternetAddress.loopbackIPv4, 40000);
      expect(lider.totalDeDestinos, 0, reason: 'chave que não está na lista');
      final hostChave = banda.host.membros().single.chave;
      lider.semear(hostChave, InternetAddress.loopbackIPv4, 40000);
      expect(
        lider.totalDeDestinos,
        0,
        reason: 'o host não é destino de si mesmo',
      );
      final membro = await banda.parear('baixo');
      lider.semear(membro.chave, InternetAddress.loopbackIPv4, 0);
      lider.semear(membro.chave, InternetAddress.loopbackIPv4, 70000);
      expect(lider.totalDeDestinos, 0, reason: 'porta fora da faixa');
    },
  );

  test(
    'quem foi removido não ouve mais e o que ele manda é descartado',
    () async {
      final a = await entrar('baixo');
      final b = await entrar('teclado');
      final sessao = SessaoDePalco(musicas: <String>['a', 'b', 'c']);
      final publicador = PublicadorDeSessao(
        transporte: lider,
        sessao: sessao,
        device: 'lider',
        intervalo: const Duration(milliseconds: 100),
      );
      addTearDown(publicador.dispose);
      expect(await esperar(() => publicador.emSync == 2), isTrue);

      banda.host.remover(membro: b.membro.chave);
      final antesB = b.seguidor.ultima?.seq ?? 0;
      sessao.proxima();
      expect(
        await esperar(() => a.seguidor.ultima?.musica == 'b'),
        isTrue,
        reason: 'quem ficou continua seguindo',
      );
      await Future<void>.delayed(const Duration(milliseconds: 400));
      expect(
        b.seguidor.ultima?.seq ?? 0,
        antesB,
        reason: 'o líder não sela mais nada para o removido',
      );
      expect(
        await esperar(() => lider.descartados > 0),
        isTrue,
        reason: 'o "olá" e o que mais o removido manda não abre',
      );
      expect(lider.totalDeDestinos, 1, reason: 'o endereço do removido saiu');
    },
  );

  test(
    'forjado, vazio e lixo são descartados; nada entra no protocolo',
    () async {
      await entrar('baixo');
      final entregues = <String>[];
      lider.recebidas.listen(entregues.add);
      final antes = lider.descartados;

      // O datagrama vazio nem sai: o `send` do Dart devolve 0 e nada chega
      // (medido em 2026-12-14, macOS). Um byte solto é o menor que existe.
      await _mandarCru(Uint8List.fromList(<int>[2]), lider.portaLocal);
      await _mandarCru(Uint8List(41), lider.portaLocal);
      await _mandarCru(
        Uint8List.fromList(List<int>.generate(200, (i) => i)),
        lider.portaLocal,
      );
      expect(
        await esperar(() => lider.descartados >= antes + 3),
        isTrue,
        reason: 'três datagramas, três descartes',
      );
      expect(
        entregues.where((t) => t.contains('ack') || t.contains('estado')),
        isEmpty,
      );
    },
  );

  test('o datagrama repetido é descartado; o primeiro vale', () async {
    final a = await entrar('baixo');
    final entregues = <String>[];
    lider.recebidas.listen(entregues.add);
    // Uma cifra nova do mesmo membro: execução própria, então o primeiro passa.
    final cifra = a.membro.filiacao.cifra(aparelho: a.membro.aparelho);
    final datagrama = cifra.selar(claro: utf8.encode(_ola));
    final antes = lider.descartados;

    await _mandarCru(datagrama, lider.portaLocal);
    expect(await esperar(() => entregues.contains(_ola)), isTrue);
    final entreguesAntes = entregues.length;
    await _mandarCru(datagrama, lider.portaLocal);
    expect(
      await esperar(() => lider.descartados == antes + 1),
      isTrue,
      reason: 'a cópia exata não passa',
    );
    expect(entregues.length, entreguesAntes);
  });

  test('o selado para um membro não abre em outro', () async {
    final a = await entrar('baixo');
    final b = await entrar('teclado');
    final paraA = banda.host.selarPara(
      membro: a.membro.chave,
      claro: utf8.encode('{"t":"estado"}'),
    );
    final antes = b.transporte.descartados;
    await _mandarCru(paraA, b.transporte.portaLocal);
    expect(
      await esperar(() => b.transporte.descartados == antes + 1),
      isTrue,
      reason: 'a chave do par de B não abre o que foi selado com a de A',
    );
  });

  test('um membro não se passa pelo host diante de outro membro', () async {
    final a = await entrar('baixo');
    final b = await entrar('teclado');
    // B sela com a chave do próprio par e manda a A como se fosse o host.
    final deB = b.membro.filiacao
        .cifra(aparelho: b.membro.aparelho)
        .selar(claro: utf8.encode('{"t":"estado"}'));
    final antes = a.transporte.descartados;
    await _mandarCru(deB, a.transporte.portaLocal);
    expect(
      await esperar(() => a.transporte.descartados == antes + 1),
      isTrue,
      reason: 'o receptor só aceita o host como remetente',
    );
    expect(a.seguidor.ultima, isNull);
  });

  test('o datagrama de outra banda não entra', () async {
    await entrar('baixo');
    final outra = await BandaDeTeste.abrir(nome: 'Outra banda');
    addTearDown(outra.fechar);
    final membroDeFora = await outra.parear('intruso');
    final deFora = membroDeFora.filiacao
        .cifra(aparelho: membroDeFora.aparelho)
        .selar(claro: utf8.encode(_ola));
    final antes = lider.descartados;
    await _mandarCru(deFora, lider.portaLocal);
    expect(await esperar(() => lider.descartados == antes + 1), isTrue);
  });

  test('a porta do QR serve o pareamento em TCP e a sessão em UDP', () async {
    // O mesmo número, duas famílias de porta: nenhum dos dois atrapalha o outro.
    final tcp = await ServidorDePareamento.abrir(
      host: banda.host,
      porta: 0,
      endereco: InternetAddress.loopbackIPv4,
    );
    addTearDown(tcp.fechar);
    final udp = await TransporteDoLider.abrir(
      host: banda.host,
      porta: tcp.porta,
    );
    addTearDown(udp.fechar);
    expect(udp.portaLocal, tcp.porta);
  });
}
