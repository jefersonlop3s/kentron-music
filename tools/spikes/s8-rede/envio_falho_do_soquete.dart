// Sonda: o que o `RawDatagramSocket` do Dart faz quando um envio falha.
//
// Medido no macOS (2026-12-14): um `send` que falha (destino IPv6 num soquete IPv4,
// 255.255.255.255 sem `broadcastEnabled`, porta 0) devolve 0 sem lançar; no turno
// seguinte a stream do soquete dá `onError` (`SocketException: Send failed`) e `onDone`;
// depois disso o soquete não envia mais (devolve 0) e não recebe. É o que o
// `TransporteUnicast` trata ao reabrir o soquete (docs/insights/2026-12-14-transporte-
// unicast-da-sessao-ao-vivo.md). Só o macOS foi medido.
//
// Como rodar (sem pacote, sem rede externa):  dart run tools/spikes/s8-rede/envio_falho_do_soquete.dart
import 'dart:io';
import 'dart:convert';

Future<void> cenario(
  String nome,
  InternetAddress ruim,
  int portaRuim, {
  bool broadcast = false,
}) async {
  final c = await RawDatagramSocket.bind(InternetAddress.loopbackIPv4, 0);
  final noC = <String>[];
  c.listen((e) {
    if (e == RawSocketEvent.read) {
      final d = c.receive();
      if (d != null) noC.add(utf8.decode(d.data));
    }
  });
  final a = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
  a.broadcastEnabled = broadcast;
  final aPorta = a.port;
  final noA = <String>[];
  final log = <String>[];
  a.listen(
    (e) {
      if (e == RawSocketEvent.read) {
        final d = a.receive();
        if (d != null) noA.add(utf8.decode(d.data));
      }
    },
    onError: (Object err) =>
        log.add('onError(${err.toString().split(",").first})'),
    onDone: () => log.add('onDone'),
  );
  String tenta(String rotulo, InternetAddress dest, int porta) {
    try {
      return '$rotulo=${a.send(utf8.encode(rotulo), dest, porta)}';
    } on Object catch (e) {
      return '$rotulo=LANCOU(${e.toString().split(",").first})';
    }
  }

  final saidas = <String>[];
  saidas.add(tenta('ok1', InternetAddress.loopbackIPv4, c.port));
  await Future<void>.delayed(const Duration(milliseconds: 50));
  saidas.add(tenta('ruim', ruim, portaRuim));
  await Future<void>.delayed(const Duration(milliseconds: 200));
  saidas.add(tenta('ok2', InternetAddress.loopbackIPv4, c.port));
  await Future<void>.delayed(const Duration(milliseconds: 100));
  // e o recebimento, depois da falha?
  c.send(utf8.encode('para-a'), InternetAddress.loopbackIPv4, aPorta);
  await Future<void>.delayed(const Duration(milliseconds: 200));
  print('[$nome] envios: ${saidas.join(' ')}');
  print(
    '   stream de a: ${log.isEmpty ? '(nada)' : log.join(', ')} | a recebeu $noA | c recebeu $noC',
  );
  try {
    a.close();
  } on Object catch (_) {}
  c.close();
}

Future<void> main() async {
  await cenario('IPv6 num soquete IPv4', InternetAddress.loopbackIPv6, 9);
  await cenario(
    '255.255.255.255 sem permissao',
    InternetAddress('255.255.255.255'),
    9,
  );
  await cenario('porta 0', InternetAddress.loopbackIPv4, 0);
  exit(0);
}
