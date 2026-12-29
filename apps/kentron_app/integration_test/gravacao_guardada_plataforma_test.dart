//! No celular o seletor entrega o áudio no cache do app, que o sistema apaga
//! quando quer. A biblioteca tem de guardar a própria cópia (ADR-0025, emenda 1),
//! ao criar a música e ao abrir o app com o que já estava anexado.
//!
//!   flutter test integration_test/gravacao_guardada_plataforma_test.dart -d emulator-5554
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/rust/frb_generated.dart';
import 'package:path_provider/path_provider.dart';

/// Um WAV PCM 16-bit mono em silêncio: o vínculo só olha o conteúdo.
Uint8List _wav() {
  const amostras = 8000;
  final bytes = ByteData(44 + amostras * 2);
  void texto(int offset, String valor) {
    for (var i = 0; i < valor.length; i++) {
      bytes.setUint8(offset + i, valor.codeUnitAt(i));
    }
  }

  texto(0, 'RIFF');
  bytes.setUint32(4, 36 + amostras * 2, Endian.little);
  texto(8, 'WAVE');
  texto(12, 'fmt ');
  bytes.setUint32(16, 16, Endian.little);
  bytes.setUint16(20, 1, Endian.little);
  bytes.setUint16(22, 1, Endian.little);
  bytes.setUint32(24, 8000, Endian.little);
  bytes.setUint32(28, 16000, Endian.little);
  bytes.setUint16(32, 2, Endian.little);
  bytes.setUint16(34, 16, Endian.little);
  texto(36, 'data');
  bytes.setUint32(40, amostras * 2, Endian.little);
  return bytes.buffer.asUint8List();
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(RustLib.init);

  testWidgets(
    'a gravação escolhida no cache fica na biblioteca',
    (tester) async {
      final documentos = await getApplicationDocumentsDirectory();
      final temporaria = await getTemporaryDirectory();
      final raiz = await documentos.createTemp('prova-gravacao-');
      final cache = await temporaria.createTemp('escolhido-');
      addTearDown(() {
        for (final pasta in <Directory>[raiz, cache]) {
          if (pasta.existsSync()) pasta.deleteSync(recursive: true);
        }
      });
      final base = '${raiz.path}/library';
      await garantirBiblioteca(baseDir: base);
      final escolhido = File('${cache.path}/ensaio.wav')
        ..writeAsBytesSync(_wav());

      final musica = await salvarGravacaoNaBiblioteca(
        baseDir: base,
        caminhoAudio: escolhido.path,
        titulo: 'Ensaio',
      );
      escolhido.deleteSync();

      Future<GravacaoDaVersao> ler() async =>
          (await gravacaoDaVersao(baseDir: base, versaoId: musica.id))!;
      final guardada = await ler();
      expect(guardada.existe, isTrue, reason: guardada.caminho);
      expect(guardada.caminho, startsWith(base));

      // Como ficou quem anexou antes: o manifesto aponta para o cache.
      escolhido.writeAsBytesSync(_wav());
      final manifesto = File('$base/${musica.id}/meta.json');
      manifesto.writeAsStringSync(
        manifesto.readAsStringSync().replaceAll(
          guardada.caminho,
          escolhido.path,
        ),
      );
      File(guardada.caminho).deleteSync();
      expect((await ler()).caminho, escolhido.path);

      expect(await guardarGravacoes(baseDir: base), 1);
      escolhido.deleteSync();
      final trazida = await ler();
      expect(trazida.existe, isTrue, reason: trazida.caminho);
      expect(trazida.caminho, startsWith(base));
    },
    skip: !(Platform.isAndroid || Platform.isIOS),
  );
}
