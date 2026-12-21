//! Mede o player **real** (`just_audio`) na plataforma: abre um WAV gerado,
//! toca, e a posição tem de andar — sem o `MissingPluginException` do
//! equalizador que o `AndroidEqualizer` provocava fora do Android (2026-12-11).
//!
//!   flutter test integration_test/estudo_audio_plataforma_test.dart -d macos
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show debugPrint;

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kentron_app/src/stage/player_engine.dart';

/// Um WAV PCM 16-bit mono com um tom de 440 Hz — o áudio mínimo para o player
/// abrir e andar.
Uint8List _wav(double segundos, int taxa) {
  final total = (segundos * taxa).round();
  final bytes = ByteData(44 + total * 2);
  void texto(int offset, String valor) {
    for (var i = 0; i < valor.length; i++) {
      bytes.setUint8(offset + i, valor.codeUnitAt(i));
    }
  }

  texto(0, 'RIFF');
  bytes.setUint32(4, 36 + total * 2, Endian.little);
  texto(8, 'WAVE');
  texto(12, 'fmt ');
  bytes.setUint32(16, 16, Endian.little);
  bytes.setUint16(20, 1, Endian.little); // PCM
  bytes.setUint16(22, 1, Endian.little); // mono
  bytes.setUint32(24, taxa, Endian.little);
  bytes.setUint32(28, taxa * 2, Endian.little);
  bytes.setUint16(32, 2, Endian.little);
  bytes.setUint16(34, 16, Endian.little);
  texto(36, 'data');
  bytes.setUint32(40, total * 2, Endian.little);
  for (var i = 0; i < total; i++) {
    final amostra = (math.sin(2 * math.pi * 440 * i / taxa) * 12000).round();
    bytes.setInt16(44 + i * 2, amostra, Endian.little);
  }
  return bytes.buffer.asUint8List();
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('o player abre e anda sem o erro do equalizador', (tester) async {
    final pasta = await Directory.systemTemp.createTemp('kentron-audio');
    addTearDown(() {
      if (pasta.existsSync()) pasta.deleteSync(recursive: true);
    });
    final arquivo = File('${pasta.path}/tom.wav');
    await arquivo.writeAsBytes(_wav(1.5, 44100));

    final motor = JustAudioEngine();
    var posicao = Duration.zero;
    final assinatura = motor.posicao.listen((p) => posicao = p);
    Object? erro;
    int? msDoTocar;
    try {
      await motor.abrir(arquivo.path);
      // Regressão de 2026-12-21: o `play()` do just_audio completa ao pausar/
      // terminar; `tocar()` tem de devolver no início (não depois de 1,5 s).
      final relogio = Stopwatch()..start();
      await motor.tocar();
      msDoTocar = relogio.elapsedMilliseconds;
      // Tempo real: o player toca de verdade nesta plataforma.
      await Future<void>.delayed(const Duration(milliseconds: 900));
    } on Object catch (falha) {
      erro = falha;
    }
    await motor.pausar();
    await assinatura.cancel();
    await motor.liberar();

    // A medição fica no log do dispositivo — é o registro do GAP.
    debugPrint(
      'MEDICAO player: erro=$erro ms_do_tocar=$msDoTocar '
      'posicao=${posicao.inMilliseconds} ms plataforma=${Platform.operatingSystem}',
    );
    expect(erro, isNull, reason: 'nenhum MissingPluginException no caminho');
    expect(
      msDoTocar,
      isNotNull,
      reason: 'o tocar() voltou no início da reprodução',
    );
    expect(
      msDoTocar!,
      lessThan(1000),
      reason:
          'tocar() não pode esperar a música terminar (medido: $msDoTocar ms)',
    );
    expect(
      posicao.inMilliseconds,
      greaterThan(0),
      reason: 'a posição do áudio tem de andar',
    );
  });
}
