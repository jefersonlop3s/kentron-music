//! Prova no aparelho/emulador: carrega os 7 arquivos do Cohere Nano da pasta
//! de dados do app, transcreve um WAV real pelo runtime Rust/ONNX e reporta
//! tempo e memória (Android: /proc/self/status VmHWM/VmRSS).
//!
//! Antes de rodar, os pesos e o WAV de teste são copiados para
//! `<documentos>/.kentron/cohere/nano/` e `<documentos>/.kentron/cohere-teste.wav`.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/rust/frb_generated.dart';
import 'package:kentron_app/src/stage/biblioteca_dir.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Cohere Nano transcreve no aparelho com os pesos reais', (
    tester,
  ) async {
    await RustLib.init();
    await inicializarBibliotecaDir();
    final raiz = raizDoApp();
    final audio = '$raiz/cohere-teste.wav';
    expect(
      File(audio).existsSync(),
      isTrue,
      reason: 'WAV de teste ausente em $audio',
    );
    final cronometro = Stopwatch()..start();
    final resultado = await transcreverCohere(
      raiz: raiz,
      audio: audio,
      idioma: 'auto',
    );
    cronometro.stop();
    var memoria = '';
    if (Platform.isAndroid) {
      final status = File('/proc/self/status').readAsStringSync();
      final hwm = RegExp(r'VmHWM:\s+(\d+)').firstMatch(status)?.group(1);
      final rss = RegExp(r'VmRSS:\s+(\d+)').firstMatch(status)?.group(1);
      memoria = ' vmHWM_kB=${hwm ?? '?'} vmRSS_kB=${rss ?? '?'}';
    }
    // ignore: avoid_print
    print(
      'COHERE_MOBILE_OK elapsed_ms=${cronometro.elapsedMilliseconds} '
      'chars=${resultado.texto.length} words=${resultado.palavras.length}$memoria',
    );
    // ignore: avoid_print
    print('COHERE_MOBILE_TEXT=${resultado.texto}');
    expect(resultado.texto.trim(), isNotEmpty);
    expect(resultado.palavras, isNotEmpty);
  });
}
