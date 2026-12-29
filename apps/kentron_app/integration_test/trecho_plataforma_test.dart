//! O botão Trecho com o motor de áudio de verdade: marcar o começo, o fim e
//! desfazer não podem tirar a pessoa do lugar, e a posição é sempre a da
//! gravação inteira. Foi no aparelho que se viu a posição voltar a 0:00.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kentron_app/src/stage/player_engine.dart';

Uint8List wav(int segundos) {
  const taxa = 44100;
  final n = taxa * segundos * 2;
  final b = ByteData(44 + n);
  void txt(int o, String s) {
    for (var i = 0; i < s.length; i++) {
      b.setUint8(o + i, s.codeUnitAt(i));
    }
  }

  txt(0, 'RIFF');
  b.setUint32(4, 36 + n, Endian.little);
  txt(8, 'WAVEfmt ');
  b.setUint32(16, 16, Endian.little);
  b.setUint16(20, 1, Endian.little);
  b.setUint16(22, 1, Endian.little);
  b.setUint32(24, taxa, Endian.little);
  b.setUint32(28, taxa * 2, Endian.little);
  b.setUint16(32, 2, Endian.little);
  b.setUint16(34, 16, Endian.little);
  txt(36, 'data');
  b.setUint32(40, n, Endian.little);
  return b.buffer.asUint8List();
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('marcar e desfazer o trecho mantém a posição da gravação', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final pasta = Directory.systemTemp.createTempSync('kentron-trecho');
      final arquivo = File('${pasta.path}${Platform.pathSeparator}seis.wav')
        ..writeAsBytesSync(wav(6));
      final motor = JustAudioEngine();
      var posicao = Duration.zero;
      Duration? duracao;
      final assinaturas = [
        motor.posicao.listen((p) => posicao = p),
        motor.duracao.listen((d) => duracao = d),
      ];
      Future<void> assentar() =>
          Future<void>.delayed(const Duration(milliseconds: 800));
      Matcher perto(int ms) => inInclusiveRange(ms - 150, ms + 150);

      await motor.abrir(arquivo.path);
      await motor.buscar(const Duration(seconds: 2));
      await assentar();
      expect(posicao.inMilliseconds, perto(2000));

      await motor.definirLoop(null, null);
      await assentar();
      expect(posicao.inMilliseconds, perto(2000), reason: 'marcou o começo');

      await motor.buscar(const Duration(seconds: 3));
      await motor.definirLoop(
        const Duration(seconds: 2),
        const Duration(seconds: 4),
      );
      await assentar();
      expect(posicao.inMilliseconds, perto(3000), reason: 'dentro do trecho');
      expect(duracao?.inMilliseconds, perto(6000), reason: 'a barra inteira');

      await motor.buscar(const Duration(milliseconds: 2500));
      await assentar();
      expect(posicao.inMilliseconds, perto(2500), reason: 'busca no trecho');

      await motor.tocar();
      await Future<void>.delayed(const Duration(seconds: 3));
      expect(
        posicao.inMilliseconds,
        inInclusiveRange(1900, 4100),
        reason: 'repete entre o começo e o fim',
      );
      await motor.pausar();
      // No Windows o aviso da pausa chega depois e desfaz na tela uma busca
      // pedida no mesmo instante; um toque nunca é tão rápido.
      await assentar();

      await motor.buscar(const Duration(seconds: 3));
      await assentar();
      await motor.definirLoop(null, null);
      await assentar();
      expect(posicao.inMilliseconds, perto(3000), reason: 'desfez o trecho');
      expect(duracao?.inMilliseconds, perto(6000));

      for (final a in assinaturas) {
        await a.cancel();
      }
      await motor.liberar();
      pasta.deleteSync(recursive: true);
    });
  });
}
