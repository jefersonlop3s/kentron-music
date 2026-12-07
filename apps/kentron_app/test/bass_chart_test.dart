import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/stage/bass_chart.dart';

void main() {
  test('G1 sobe uma oitava para caber na pauta; G2 fica', () {
    // G1 = MIDI 31; G2 = 43 (a linha de baixo da pauta de fá).
    expect(BassChart.deslocamentoDaOitava(<int>[31]), 7);
    expect(BassChart.deslocamentoDaOitava(<int>[43]), 0);
  });

  test('nota alta desce uma oitava (8va)', () {
    // G3 = MIDI 55: 7 passos acima da pauta.
    expect(BassChart.deslocamentoDaOitava(<int>[55]), -7);
  });

  test('a mediana manda quando há notas em oitavas diferentes', () {
    // Duas notas na pauta e uma muito grave: a mediana fica na pauta.
    expect(BassChart.deslocamentoDaOitava(<int>[43, 45, 31]), 0);
  });
}
