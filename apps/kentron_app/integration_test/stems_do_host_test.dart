//! Prova do caminho **desktop/host** (E-005): um aparelho que a guarda de
//! memória **recusa** importa um pacote de stems feito no computador e usa os
//! stems **sem carregar o modelo** — o *cache hit* não passa pela guarda.
//!
//! O material não entra no repositório: o áudio e o pacote (seis WAV +
//! `manifest.json`) são empurrados para o aparelho. Sem `REAL_AUDIO`, o teste
//! **salta**.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/rust/frb_generated.dart';
import 'package:kentron_app/src/stage/biblioteca_dir.dart';
import 'package:kentron_app/src/stage/pesos_do_separador.dart';
import 'package:path_provider/path_provider.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  const nome = String.fromEnvironment('REAL_AUDIO');
  binding.reportData = {'realAudio': nome};

  setUpAll(() async {
    await RustLib.init();
    await inicializarBibliotecaDir();
  });

  testWidgets('aparelho recusado usa os stems feitos no host, sem modelo', (
    tester,
  ) async {
    if (nome.isEmpty) {
      markTestSkipped('sem --dart-define=REAL_AUDIO: prova real não solicitada');
      return;
    }
    final apoio = await getApplicationSupportDirectory();
    final audio = File('${apoio.path}/$nome');
    expect(audio.existsSync(), isTrue, reason: 'áudio em ${audio.path}');
    const stemsNomes = <String>[
      'drums',
      'bass',
      'other',
      'vocals',
      'guitar',
      'piano',
    ];
    final arquivos = <String>[
      for (final s in stemsNomes) '${apoio.path}/pacote/$s.wav',
      '${apoio.path}/pacote/manifest.json',
    ];
    for (final a in arquivos) {
      expect(File(a).existsSync(), isTrue, reason: 'pacote: falta $a');
    }

    // 1) A guarda RECUSA este aparelho — é o cenário que motiva o caminho.
    final memoria = await diagnosticoDeMemoriaDoAparelho();
    // ignore: avoid_print
    print(
      'MEMORIA disponivel=${memoria.disponivelBytes} pode=${memoria.pode}',
    );
    expect(memoria.pode, isFalse, reason: 'o teste pressupõe aparelho recusado');

    // 2) A importação confere os hashes e registra no cache.
    final importados = await importarStems(
      baseDir: bibliotecaDir(),
      caminhoAudio: audio.path,
      arquivos: arquivos,
    );
    for (final caminho in <String>[
      importados.voz,
      importados.bateria,
      importados.baixo,
      importados.outros,
      importados.guitarra,
      importados.piano,
    ]) {
      expect(File(caminho).existsSync(), isTrue, reason: caminho);
    }
    // ignore: avoid_print
    print('IMPORTADOS dir=${importados.diretorio}');

    // 3) O uso: a separação serve do cache **sem** o modelo e **sem** a guarda
    //    (ela está no caminho que separa de verdade, não no cache).
    final servido = await separarStems(
      baseDir: bibliotecaDir(),
      caminho: audio.path,
    );
    expect(servido.cacheado, isTrue, reason: 'veio do pacote importado');
    expect(servido.diretorio, importados.diretorio);
    // ignore: avoid_print
    print('CACHE servido=true separador=${servido.separador}');
  }, timeout: const Timeout(Duration(minutes: 10)));
}
