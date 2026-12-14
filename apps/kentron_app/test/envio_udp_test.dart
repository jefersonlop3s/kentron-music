//! A fila de envio UDP (`FilaDeEnvio`): o datagrama que o soquete não aceitou
//! agora espera o aviso de escrita, em ordem, em vez de se perder — e só onde o
//! 0 do `send` é "ocupado" (Windows). O soquete é simulado: o que a fila decide
//! com um 0, uma exceção ou uma recusa repetida não depende de rede.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/stage/envio_udp.dart';

/// Um soquete que, como o do Windows, só aceita **um** envio por aviso de
/// escrita: depois de aceitar um, devolve 0 até o aviso seguinte.
class _SoqueteOcupado {
  bool livre = true;
  int avisosPedidos = 0;
  final List<int> saiu = <int>[];

  int enviar(List<int> bytes, InternetAddress endereco, int porta) {
    if (!livre) return 0;
    livre = false;
    saiu.add(bytes.first);
    return bytes.length;
  }

  void pedirAviso() => avisosPedidos += 1;
}

final InternetAddress _destino = InternetAddress.loopbackIPv4;

void main() {
  FilaDeEnvio fila(
    _SoqueteOcupado s, {
    bool adiarZero = true,
    int limite = 512,
    int recusasAteFalhar = 3,
    void Function(InternetAddress, int, List<int>)? aoFalhar,
  }) => FilaDeEnvio(
    enviar: s.enviar,
    pedirAviso: s.pedirAviso,
    aoFalhar: aoFalhar,
    limite: limite,
    recusasAteFalhar: recusasAteFalhar,
    adiarZero: adiarZero,
  );

  /// Entrega o aviso de escrita até a fila esvaziar (no máximo [maximo] avisos).
  void avisar(FilaDeEnvio f, _SoqueteOcupado s, {int maximo = 50}) {
    for (var i = 0; i < maximo && f.pendentes > 0; i++) {
      s.livre = true;
      f.aoPoderEscrever();
    }
  }

  test('um envio que o soquete aceita sai na hora e não passa pela fila', () {
    final s = _SoqueteOcupado();
    final f = fila(s);
    expect(f.enviar(<int>[1], _destino, 9), isTrue);
    expect(s.saiu, <int>[1]);
    expect(f.adiados, 0);
    expect(f.pendentes, 0);
    expect(s.avisosPedidos, 0);
  });

  test('o que o soquete ocupado adia espera o aviso e sai em ordem', () {
    final s = _SoqueteOcupado();
    final f = fila(s);
    // Três destinos em sequência: o primeiro sai; os outros dois voltam 0.
    for (final b in <int>[1, 2, 3]) {
      expect(f.enviar(<int>[b], _destino, 9), isTrue, reason: 'não é falha');
    }
    expect(s.saiu, <int>[1]);
    expect(f.adiados, 2);
    expect(f.pendentes, 2);
    expect(s.avisosPedidos, greaterThan(0), reason: 'pediu o aviso de escrita');

    // Um novo envio com a fila andando entra atrás: a ordem se mantém, mesmo com
    // o soquete livre de novo (senão o 4 furaria a fila).
    s.livre = true;
    expect(f.enviar(<int>[4], _destino, 9), isTrue);
    expect(s.saiu, <int>[1], reason: 'nada furou a fila');
    expect(f.pendentes, 3);

    avisar(f, s);
    expect(s.saiu, <int>[1, 2, 3, 4]);
    expect(f.pendentes, 0);
    expect(f.perdidos, 0);
    expect(f.falhas, 0);
  });

  test('um 0 no meio da sequência não condena nem com uma recusa só', () {
    final s = _SoqueteOcupado();
    final falhas = <int>[];
    final f = fila(
      s,
      recusasAteFalhar: 1,
      aoFalhar: (e, p, bytes) => falhas.add(p),
    );
    for (final b in <int>[1, 2, 3]) {
      f.enviar(<int>[b], _destino, b);
    }
    avisar(f, s);
    expect(s.saiu, <int>[1, 2, 3]);
    expect(falhas, isEmpty);
    expect(f.falhas, 0);
  });

  test('um aviso esvazia só o que o soquete aceita e pede o próximo', () {
    final s = _SoqueteOcupado();
    final f = fila(s);
    for (final b in <int>[1, 2, 3]) {
      f.enviar(<int>[b], _destino, 9);
    }
    final pedidosAntes = s.avisosPedidos;
    s.livre = true;
    f.aoPoderEscrever();
    expect(s.saiu, <int>[1, 2], reason: 'um por aviso');
    expect(f.pendentes, 1);
    expect(s.avisosPedidos, greaterThan(pedidosAntes));
    expect(f.falhas, 0, reason: 'um 0 no meio da sequência não é falha');
  });

  test('passado o limite, sai o mais antigo e a perda é contada', () {
    final s = _SoqueteOcupado();
    final f = fila(s, limite: 3);
    for (final b in <int>[1, 2, 3, 4, 5, 6]) {
      f.enviar(<int>[b], _destino, 9);
    }
    // O 1 saiu; ficaram 2..6 para uma fila de 3: o 2 e o 3 foram descartados.
    expect(f.pendentes, 3);
    expect(f.perdidos, 2);
    avisar(f, s);
    expect(s.saiu, <int>[1, 4, 5, 6]);
  });

  test('fora do Windows o 0 é falha do destino, na hora, sem fila', () {
    final s = _SoqueteOcupado()..livre = false;
    final f = fila(s, adiarZero: false);
    expect(f.enviar(<int>[1], _destino, 9), isFalse);
    expect(f.pendentes, 0);
    expect(f.adiados, 0);
    expect(s.avisosPedidos, 0);
  });

  test('um envio que lança é falha do destino, na hora', () {
    final f = FilaDeEnvio(
      enviar: (_, _, _) => throw const SocketException('sem rota'),
      pedirAviso: () {},
      adiarZero: true,
    );
    expect(f.enviar(<int>[1], _destino, 9), isFalse);
    expect(f.pendentes, 0);
  });

  test('o que lança na fila é dado por falho e a fila segue', () {
    final falhas = <(String, int, int)>[];
    final saiu = <int>[];
    var primeiro = true;
    final f = FilaDeEnvio(
      enviar: (bytes, endereco, porta) {
        if (primeiro) {
          primeiro = false;
          return 0; // adiado
        }
        if (bytes.first == 1) throw const SocketException('destino ruim');
        saiu.add(bytes.first);
        return bytes.length;
      },
      pedirAviso: () {},
      aoFalhar: (e, p, bytes) => falhas.add((e.address, p, bytes.first)),
      adiarZero: true,
    );
    f
      ..enviar(<int>[1], InternetAddress('10.0.0.9'), 77)
      ..enviar(<int>[2], _destino, 9);
    expect(f.pendentes, 2);
    f.aoPoderEscrever();
    expect(falhas, <(String, int, int)>[
      ('10.0.0.9', 77, 1),
    ], reason: 'a falha diz qual destino e qual datagrama');
    expect(saiu, <int>[2], reason: 'o seguinte não esperou o destino ruim');
    expect(f.falhas, 1);
    expect(f.pendentes, 0);
  });

  test('o soquete pronto que recusa vezes seguidas dá o destino por ruim', () {
    final falhas = <int>[];
    var avisos = 0;
    final f = FilaDeEnvio(
      enviar: (_, _, _) => 0,
      pedirAviso: () => avisos += 1,
      aoFalhar: (e, p, bytes) => falhas.add(p),
      recusasAteFalhar: 3,
      adiarZero: true,
    );
    f.enviar(<int>[1], _destino, 55);
    expect(f.pendentes, 1);
    f.aoPoderEscrever();
    f.aoPoderEscrever();
    expect(falhas, isEmpty, reason: 'duas recusas ainda não condenam');
    expect(f.pendentes, 1);
    f.aoPoderEscrever();
    expect(falhas, <int>[55]);
    expect(f.pendentes, 0);
    expect(f.falhas, 1);
    expect(avisos, greaterThanOrEqualTo(3));
  });

  test('o soquete que cai culpa o último datagrama que ele recusou', () {
    final s = _SoqueteOcupado();
    final culpados = <int>[];
    final f = fila(s, aoFalhar: (e, p, bytes) => culpados.add(bytes.first));
    for (final b in <int>[1, 2, 3]) {
      f.enviar(<int>[b], _destino, 9);
    }
    // O 1 saiu; o 2 foi recusado (o soquete estava ocupado); o 3 nem foi tentado.
    expect(f.pendentes, 2);
    f.aoSoqueteCair();
    expect(culpados, <int>[2], reason: 'só o que o soquete recusou');
    expect(f.falhas, 1);
    expect(f.pendentes, 1, reason: 'o 3 não foi tentado e continua esperando');
    f.aoSoqueteCair();
    expect(culpados, <int>[2], reason: 'o 3 nunca foi recusado: não é culpado');
    expect(f.pendentes, 1);
    final pedidosAntes = s.avisosPedidos;
    f.retomar();
    expect(
      s.avisosPedidos,
      pedidosAntes + 1,
      reason: 'sobrou fila: pede aviso',
    );
    avisar(f, s);
    expect(s.saiu, <int>[1, 3], reason: 'o resto da fila saiu no soquete novo');
  });

  test('quem o soquete recusa numa tentativa da fila também vira suspeito', () {
    final s = _SoqueteOcupado();
    final culpados = <int>[];
    final f = fila(s, aoFalhar: (e, p, bytes) => culpados.add(bytes.first));
    for (final b in <int>[1, 2, 3]) {
      f.enviar(<int>[b], _destino, 9);
    }
    // No aviso, o 2 sai e o 3 é recusado (o soquete aceita um só por aviso).
    s.livre = true;
    f.aoPoderEscrever();
    expect(s.saiu, <int>[1, 2]);
    expect(f.pendentes, 1);
    f.aoSoqueteCair();
    expect(culpados, <int>[3]);
    expect(f.pendentes, 0);
  });

  test('um soquete que cai sem nada recusado não culpa ninguém', () {
    final s = _SoqueteOcupado();
    final culpados = <int>[];
    final f = fila(s, aoFalhar: (e, p, bytes) => culpados.add(bytes.first));
    f.aoSoqueteCair();
    expect(culpados, isEmpty);
    expect(f.falhas, 0);
    final pedidosAntes = s.avisosPedidos;
    f.retomar();
    expect(s.avisosPedidos, pedidosAntes, reason: 'fila vazia: nada a pedir');
  });

  test('limpar descarta o que espera', () {
    final s = _SoqueteOcupado();
    final f = fila(s);
    for (final b in <int>[1, 2, 3]) {
      f.enviar(<int>[b], _destino, 9);
    }
    expect(f.pendentes, 2);
    f.limpar();
    expect(f.pendentes, 0);
    avisar(f, s);
    expect(s.saiu, <int>[1], reason: 'nada do que foi limpo saiu depois');
  });

  test(
    'sem fila e com o soquete livre de novo, o envio volta a ser direto',
    () {
      final s = _SoqueteOcupado();
      final f = fila(s);
      f
        ..enviar(<int>[1], _destino, 9)
        ..enviar(<int>[2], _destino, 9);
      avisar(f, s);
      s.livre = true;
      expect(f.enviar(<int>[3], _destino, 9), isTrue);
      expect(s.saiu, <int>[1, 2, 3]);
      expect(f.pendentes, 0);
    },
  );
}
