//! A ponte real do corte C: `notacao_da_analise` leva a notação do motor até o
//! Dart com o cdylib de verdade (sem dublê).

import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/score_renderer.dart';

import 'suporte/ponte_real.dart';

const int _taxa = 44100;

/// Progressão sintética de 4/4 a 120 BPM (a mesma que o teste Rust do motor
/// usa): harmonia mudando a cada compasso, sem percussão — o caso que o motor
/// transcreve sem modelo.
Uint8List _wavProgressao() {
  const bpm = 120.0;
  const compasso = 4;
  const duracaoS = 24.0;
  const acordes = <List<double>>[
    <double>[130.81, 164.81, 196.00],
    <double>[110.00, 130.81, 164.81],
    <double>[87.31, 130.81, 174.61],
    <double>[98.00, 123.47, 196.00],
  ];
  final n = (duracaoS * _taxa).round();
  final amostras = Float32List(n);
  const periodo = 60.0 / bpm;
  var t = 0.0;
  var i = 0;
  while (t < duracaoS) {
    final acorde = acordes[i % acordes.length];
    const compassoS = periodo * compasso;
    final fim = math.min(t + compassoS, duracaoS);
    var b = 0;
    while (t + b * periodo < fim) {
      final tb = t + b * periodo;
      final j0 = (tb * _taxa).round().clamp(0, n);
      final j1 = ((tb + periodo) * _taxa).round().clamp(0, n);
      for (var k = j0; k < j1 && k < n; k++) {
        final tt = k / _taxa - tb;
        final env = math.exp(-4.0 * tt);
        var s = 0.0;
        for (var h = 1; h <= 6; h++) {
          s += env * (1.0 / h) * math.sin(2 * math.pi * acorde[0] * h * tt);
        }
        for (var f = 1; f < acorde.length; f++) {
          for (var h = 1; h <= 4; h++) {
            s +=
                0.35 *
                env *
                (1.0 / h) *
                math.sin(2 * math.pi * acorde[f] * h * tt);
          }
        }
        amostras[k] += s;
      }
      b++;
    }
    t += compassoS;
    i++;
  }
  var pico = 0.0;
  for (final x in amostras) {
    if (x.abs() > pico) pico = x.abs();
  }
  final dados = Uint8List(n * 2);
  final dv = ByteData.sublistView(dados);
  for (var k = 0; k < n; k++) {
    final valor = ((amostras[k] / (pico == 0 ? 1 : pico)) * 0.8 * 32767)
        .round()
        .clamp(-32768, 32767);
    dv.setInt16(k * 2, valor, Endian.little);
  }
  final out = Uint8List(44 + dados.length);
  final b = ByteData.sublistView(out);
  out.setAll(0, ascii.encode('RIFF'));
  b.setUint32(4, 36 + dados.length, Endian.little);
  out.setAll(8, ascii.encode('WAVE'));
  out.setAll(12, ascii.encode('fmt '));
  b.setUint32(16, 16, Endian.little);
  b.setUint16(20, 1, Endian.little);
  b.setUint16(22, 1, Endian.little);
  b.setUint32(24, _taxa, Endian.little);
  b.setUint32(28, _taxa * 2, Endian.little);
  b.setUint16(32, 2, Endian.little);
  b.setUint16(34, 16, Endian.little);
  out.setAll(36, ascii.encode('data'));
  b.setUint32(40, dados.length, Endian.little);
  out.setAll(44, dados);
  return out;
}

void main() {
  setUpAll(abrirPonteReal);

  test(
    'notacao_da_analise devolve a partitura/tablatura pelo cdylib real',
    () async {
      final dir = Directory.systemTemp.createTempSync('kentron-notacao-');
      addTearDown(() => dir.deleteSync(recursive: true));
      final arquivo = File('${dir.path}/sintetico.wav')
        ..writeAsBytesSync(_wavProgressao());

      final notacao = await notacaoDaAnalise(
        caminho: arquivo.path,
        titulo: 'Sintetico 4/4',
      );

      expect(notacao.titulo, 'Sintetico 4/4');
      expect(notacao.compassoNum, 4);
      expect(notacao.compassoDen, 4);
      expect(notacao.bpm, closeTo(120, 5));
      expect(notacao.compassos, isNotEmpty);
      expect(temEventos(notacao), isTrue);
      expect(notacao.afinacao.toList(), <int>[28, 33, 38, 43]);
      expect(notacao.notasForaDaAfinacao, greaterThanOrEqualTo(0));
    },
    // A análise real de 24 s de áudio leva ~8 s sozinha; com a suíte inteira
    // em paralelo numa máquina ocupada, 30 s não bastam (medido: 3 de 3
    // rodadas com 20 processos de carga estouraram o limite).
    timeout: const Timeout(Duration(seconds: 90)),
  );

  test('notacao_da_analise falha alto em arquivo inexistente', () async {
    await expectLater(
      notacaoDaAnalise(caminho: '/nao/existe.wav', titulo: 'x'),
      throwsA(predicate((Object e) => '$e'.contains('não encontrado'))),
    );
  });

  test(
    'notacao_polifonica_da_analise falha alto sem o peso do modelo',
    () async {
      final dir = Directory.systemTemp.createTempSync('kentron-polifonica-');
      addTearDown(() => dir.deleteSync(recursive: true));
      final arquivo = File('${dir.path}/audio.wav')..writeAsBytesSync(<int>[0]);
      final info = await informacoesPesoPolifonico(baseDir: dir.path);
      expect(info.instalado, isFalse);
      expect(info.url, contains('basic-pitch'));
      await expectLater(
        notacaoPolifonicaDaAnalise(
          baseDir: dir.path,
          caminho: arquivo.path,
          titulo: 'Teste',
        ),
        throwsA(
          predicate((Object e) => '$e'.contains('transcrição polifônica')),
        ),
      );
    },
  );
}
