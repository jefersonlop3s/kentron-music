import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/stage/gate_vocal.dart';

/// Escreve um WAV PCM (16-bit ou 8-bit) com a mesma amostra nos canais.
Uint8List _wav(
  List<double> amostras, {
  int taxa = 44100,
  int canais = 2,
  int bits = 16,
}) {
  final bytesPorAmostra = bits ~/ 8;
  final dataLen = amostras.length * canais * bytesPorAmostra;
  final bytes = Uint8List(44 + dataLen);
  final bd = ByteData.sublistView(bytes);
  bytes.setRange(0, 4, 'RIFF'.codeUnits);
  bd.setUint32(4, 36 + dataLen, Endian.little);
  bytes.setRange(8, 12, 'WAVE'.codeUnits);
  bytes.setRange(12, 16, 'fmt '.codeUnits);
  bd.setUint32(16, 16, Endian.little);
  bd.setUint16(20, 1, Endian.little);
  bd.setUint16(22, canais, Endian.little);
  bd.setUint32(24, taxa, Endian.little);
  bd.setUint32(28, taxa * canais * bytesPorAmostra, Endian.little);
  bd.setUint16(32, canais * bytesPorAmostra, Endian.little);
  bd.setUint16(34, bits, Endian.little);
  bytes.setRange(36, 40, 'data'.codeUnits);
  bd.setUint32(40, dataLen, Endian.little);
  var off = 44;
  for (final a in amostras) {
    for (var c = 0; c < canais; c++) {
      if (bits == 16) {
        bd.setInt16(
          off,
          (a * 32767).round().clamp(-32768, 32767).toInt(),
          Endian.little,
        );
        off += 2;
      } else {
        bd.setUint8(off, ((a + 1) * 127.5).round().clamp(0, 255).toInt());
        off += 1;
      }
    }
  }
  return bytes;
}

List<double> _seno(double amplitude, {int taxa = 44100, double s = 1}) =>
    List<double>.generate(
      (taxa * s).round(),
      (i) => amplitude * sin(2 * pi * 440 * i / taxa),
    );

void main() {
  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('gate-'));
  tearDown(() => dir.deleteSync(recursive: true));

  String escrever(String nome, Uint8List bytes) {
    final f = File('${dir.path}/$nome')..writeAsBytesSync(bytes);
    return f.path;
  }

  test('voz presente quando a razão vocal/mix é alta', () {
    final mix = _seno(0.5);
    final vocal = mix.map((a) => a * 0.6).toList();
    final r = vocalPresente(
      vocal: escrever('voz.wav', _wav(vocal)),
      mix: escrever('mix.wav', _wav(mix)),
    );
    expect(r.presente, isTrue);
    expect(r.fracao, greaterThan(0.9));
  });

  test('instrumental quando a razão é baixa (vazamento)', () {
    final mix = _seno(0.5);
    final vocal = mix.map((a) => a * 0.01).toList();
    final r = vocalPresente(
      vocal: escrever('voz.wav', _wav(vocal)),
      mix: escrever('mix.wav', _wav(mix)),
    );
    expect(r.presente, isFalse);
    expect(r.fracao, lessThan(0.1));
  });

  test('WAV de 8 bits falha alto', () {
    final p = escrever('voz8.wav', _wav(_seno(0.5), bits: 8));
    final m = escrever('mix.wav', _wav(_seno(0.5)));
    expect(
      () => vocalPresente(vocal: p, mix: m),
      throwsA(isA<GateVocalErro>()),
    );
  });

  test('taxas diferentes falham', () {
    final p = escrever('voz48.wav', _wav(_seno(0.5, taxa: 48000), taxa: 48000));
    final m = escrever('mix.wav', _wav(_seno(0.5)));
    expect(
      () => vocalPresente(vocal: p, mix: m),
      throwsA(isA<GateVocalErro>()),
    );
  });

  test('arquivo que não é WAV falha alto', () {
    final p = escrever('texto.txt', Uint8List.fromList('não é wav'.codeUnits));
    expect(
      () => vocalPresente(vocal: p, mix: p),
      throwsA(isA<GateVocalErro>()),
    );
  });

  test('o perfil diz ONDE há voz: 3 s de voz, 3 s só do instrumento', () {
    final mix = <double>[..._seno(0.5, s: 6)];
    // Voz só nos 3 primeiros segundos; depois, quase nada (vazamento).
    final vocal = <double>[
      for (var i = 0; i < mix.length; i++) i < 3 * 44100 ? mix[i] * 0.6 : mix[i] * 0.01,
    ];
    final r = vocalPresente(
      vocal: escrever('voz.wav', _wav(vocal)),
      mix: escrever('mix.wav', _wav(mix)),
    );
    expect(r.presente, isTrue);
    final perfil = r.perfil!;
    expect(perfil.vozEm(500, 2500), greaterThan(0.9));
    expect(perfil.vozEm(3500, 5500), lessThan(0.05));
    expect(perfil.temVoz(500, 2500), isTrue);
    expect(perfil.temVoz(3500, 5500), isFalse);
  });
}
