import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/perfil_vocal.dart';
import 'package:kentron_app/src/stage/voz_sem_texto.dart';

PalavraTempo _p(double de, double ate) =>
    PalavraTempo(texto: 'x', inicioS: de, fimS: ate);

/// Perfil de passo 500 ms: [vozPorSegundo] diz se há voz em cada segundo.
PerfilVocal _perfil(List<bool> vozPorSegundo) => PerfilVocal(
  passoMs: 500,
  fracoes: <double>[
    for (final v in vozPorSegundo) ...<double>[v ? 1.0 : 0.0, v ? 1.0 : 0.0],
  ],
);

void main() {
  group('voz sem texto (F5, GAP 2026-12-22)', () {
    test('o buraco com voz vira trecho com minuto e segundo', () {
      // 60 s de voz; palavras só até 20 s e depois dos 50 s.
      final perfil = _perfil(List<bool>.filled(60, true));
      final palavras = <PalavraTempo>[
        for (var s = 0; s < 20; s++) _p(s.toDouble(), s + 0.8),
        for (var s = 50; s < 60; s++) _p(s.toDouble(), s + 0.8),
      ];
      final t = trechosComVozSemTexto(perfil, palavras);
      expect(t.length, 1);
      // Com 1,5 s de folga em cada ponta: de ~21,8 a ~48,5 s.
      expect(t.single.deMs, inInclusiveRange(21000, 22500));
      expect(t.single.ateMs, inInclusiveRange(48000, 49000));
      expect(descreverTrechos(t), matches(RegExp(r'^0:2\d–0:4\d$')));
    });

    test('instrumental sem palavra não é aviso: só voz sem texto é', () {
      final perfil = _perfil(<bool>[
        for (var s = 0; s < 60; s++) s < 10,
      ]);
      expect(trechosComVozSemTexto(perfil, const <PalavraTempo>[]).length, 1);
      // Mesmo trecho, mas sem voz no perfil: nada a avisar.
      final mudo = _perfil(List<bool>.filled(60, false));
      expect(trechosComVozSemTexto(mudo, const <PalavraTempo>[]), isEmpty);
    });

    test('nota sustentada e pausa curta não viram aviso', () {
      final perfil = _perfil(List<bool>.filled(30, true));
      // Uma palavra a cada 4 s: os vãos de 3 s ficam dentro da folga.
      final palavras = <PalavraTempo>[
        for (var s = 0; s < 30; s += 4) _p(s.toDouble(), s + 1.0),
      ];
      expect(trechosComVozSemTexto(perfil, palavras), isEmpty);
    });

    test('trecho abaixo do mínimo (6 s) não avisa', () {
      final perfil = _perfil(<bool>[for (var s = 0; s < 30; s++) s < 4 || s > 20]);
      final palavras = <PalavraTempo>[for (var s = 21; s < 30; s++) _p(s.toDouble(), s + 0.8)];
      expect(trechosComVozSemTexto(perfil, palavras), isEmpty);
    });

    test('dois buracos separados viram dois trechos', () {
      final perfil = _perfil(List<bool>.filled(100, true));
      final palavras = <PalavraTempo>[
        for (var s = 0; s < 10; s++) _p(s.toDouble(), s + 0.8),
        for (var s = 40; s < 60; s++) _p(s.toDouble(), s + 0.8),
        for (var s = 90; s < 100; s++) _p(s.toDouble(), s + 0.8),
      ];
      final t = trechosComVozSemTexto(perfil, palavras);
      expect(t.length, 2);
      expect(t.first.deMs, lessThan(t.last.deMs));
    });

    test('minuto e segundo: 95 s é 1:35 e 5 s é 0:05', () {
      expect(minutoESegundo(95000), '1:35');
      expect(minutoESegundo(5000), '0:05');
      expect(minutoESegundo(3600000), '60:00');
      expect(
        descreverTrechos(<TrechoSemTexto>[
          (deMs: 95000, ateMs: 125000),
          (deMs: 190000, ateMs: 200000),
        ]),
        '1:35–2:05, 3:10–3:20',
      );
    });
  });
}
