//! A sessão do palco: posição canônica, leitura livre, pausa e reSync.
import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/stage/sessao_de_palco.dart';

SessaoDePalco _sessao() =>
    SessaoDePalco(musicas: const <String>['a', 'b', 'c']);

void main() {
  test('sincronizado: andar move a canônica junto', () {
    final s = _sessao();
    s.proxima();
    expect(s.local, 1);
    expect(s.canonico, 1, reason: 'o líder andou para a banda');

    s.anterior();
    expect(s.local, 0);
    expect(s.canonico, 0);
  });

  test('livre: o músico anda sozinho e a canônica fica', () {
    final s = _sessao()..desligarSync();
    s.proxima();
    expect(s.local, 1);
    expect(s.canonico, 0, reason: 'a banda não se moveu');
    expect(s.estado, EstadoDaSessao.livre);
  });

  test('reSync volta para a posição da banda e sincroniza', () {
    final s = _sessao()
      ..desligarSync()
      ..proxima()
      ..proxima();
    expect(s.local, 2);
    s.reSync();
    expect(s.local, 0);
    expect(s.estado, EstadoDaSessao.sincronizado);
  });

  test('pausado: a canônica congela; retomar volta para ela', () {
    final s = _sessao()..pausar();
    s.proxima();
    expect(s.local, 1);
    expect(s.canonico, 0, reason: 'pausado não move a canônica');
    expect(s.estado, EstadoDaSessao.pausado);

    s.retomar();
    expect(s.local, 0);
    expect(s.estado, EstadoDaSessao.sincronizado);
  });

  test('não anda além dos limites', () {
    final s = _sessao();
    s.anterior();
    expect(s.local, 0);
    s.proxima();
    s.proxima();
    s.proxima();
    expect(s.local, 2);
  });

  test('sem música, a sessão fica vazia e não quebra', () {
    final s = SessaoDePalco(musicas: const <String>[]);
    expect(s.musicaLocal, isNull);
    s.proxima();
    expect(s.local, 0);
  });
}
