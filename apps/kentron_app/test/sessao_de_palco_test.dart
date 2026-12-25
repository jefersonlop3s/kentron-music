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

  test('sair da rede: fica a música da tela, sem pausa nem contagem', () {
    final s = _sessao()
      ..mudarRede(ligada: true)
      ..desligarSync()
      ..proxima()
      ..retomarParaTodos();
    addTearDown(s.dispose);
    expect(s.contagem, 4);

    s.mudarRede(ligada: false);
    expect(s.emRede, isFalse);
    expect(s.local, 1, reason: 'a música que está na tela');
    expect(s.canonico, 1, reason: 'não há banda para onde voltar');
    expect(s.contagem, isNull);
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

  test('a retomada do líder também tira o seguidor da pausa (sync geral)', () {
    final s = _sessao();
    s.aplicarRemoto(1, pausado: true);
    expect(s.estado, EstadoDaSessao.pausado);
    expect(s.local, 1);

    s.aplicarRemoto(1);
    expect(s.estado, EstadoDaSessao.sincronizado, reason: 'retomou com todos');
    expect(s.local, 1);
  });

  test('quem desligou o sync não é puxado pela posição do líder', () {
    final s = _sessao()..desligarSync();
    s.aplicarRemoto(2);
    expect(s.estado, EstadoDaSessao.livre);
    expect(s.local, 0, reason: 'a leitura local manda');
    expect(s.canonico, 2, reason: 'mas ele sabe onde a banda está');
  });

  testWidgets('retomarParaTodos conta 3→2→1 e retoma sincronizado', (
    tester,
  ) async {
    final s = _sessao()..desligarSync();
    s.proxima();
    s.pausar();
    s.retomarParaTodos(segundos: 3);
    expect(s.contagem, 3);
    expect(s.estado, EstadoDaSessao.pausado);

    await tester.pump(const Duration(seconds: 1));
    expect(s.contagem, 2);
    await tester.pump(const Duration(seconds: 1));
    expect(s.contagem, 1);
    await tester.pump(const Duration(seconds: 1));
    expect(s.contagem, isNull);
    expect(s.estado, EstadoDaSessao.sincronizado);
    expect(s.local, s.canonico, reason: 'retomou na posição da banda');
  });

  test('o seguidor mostra a contagem que veio do líder e retoma ao zerar', () {
    final s = _sessao();
    s.aplicarRemoto(1, pausado: true, contagem: 3);
    expect(s.contagem, 3);
    expect(s.estado, EstadoDaSessao.pausado);
    s.aplicarRemoto(1, pausado: true, contagem: 1);
    expect(s.contagem, 1);
    s.aplicarRemoto(1);
    expect(s.contagem, isNull);
    expect(s.estado, EstadoDaSessao.sincronizado);
    expect(s.local, 1);
    // Quem está livre não é puxado nem ganha a contagem.
    final livre = _sessao()..desligarSync();
    livre.aplicarRemoto(2, pausado: true, contagem: 2);
    expect(livre.contagem, isNull);
    expect(livre.local, 0);
    expect(livre.canonico, 2);
  });
}
