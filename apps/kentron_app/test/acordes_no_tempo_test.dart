//! A leitura do "agora" e do "depois" sobre os trechos do motor.
import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/acordes_no_tempo.dart';

TrechoAcorde _t(double inicio, double fim, String acorde) => TrechoAcorde(
  inicioS: inicio,
  fimS: fim,
  acorde: acorde,
  confianca: 1,
  origemTerca: 'template',
  diatonico: true,
  acordeAvancado: acorde,
  extensoes: const <ExtensaoResumo>[],
  micro: false,
);

void main() {
  final trechos = <TrechoAcorde>[
    _t(0, 4, 'Dm'),
    _t(4, 8, 'Dm'),
    _t(8, 12, 'Bb'),
    _t(12, 16, 'F'),
  ];

  test('o acorde em cada instante é o trecho que cobre o segundo', () {
    expect(acordeEm(trechos, 0)?.acorde, 'Dm');
    expect(acordeEm(trechos, 3.9)?.acorde, 'Dm');
    expect(acordeEm(trechos, 8)?.acorde, 'Bb');
    expect(acordeEm(trechos, 15.9)?.acorde, 'F');
    expect(
      acordeEm(trechos, 16),
      isNull,
      reason: 'fora do relatório não inventa',
    );
  });

  test('o índice do trecho corrente acompanha a leitura por tempo', () {
    expect(indiceDoAcordeEm(trechos, 0), 0);
    expect(
      indiceDoAcordeEm(trechos, 6),
      1,
      reason: 'o segundo trecho é Dm de novo',
    );
    expect(indiceDoAcordeEm(trechos, 8), 2);
    expect(indiceDoAcordeEm(trechos, 16), isNull);
  });

  test('o depois pula a repetição e diz quanto falta', () {
    final depois = proximoAcorde(trechos, 1);
    expect(
      depois?.acorde.acorde,
      'Bb',
      reason: 'não repete o Dm do trecho seguinte',
    );
    expect(depois?.faltamS, 7);
  });

  test('sem próximo trecho, não há "depois"', () {
    expect(proximoAcorde(trechos, 14), isNull);
  });

  test('antes do primeiro trecho, o depois é o primeiro acorde', () {
    final depois = proximoAcorde(trechos, 0);
    expect(depois?.acorde.acorde, 'Bb');
  });
}
