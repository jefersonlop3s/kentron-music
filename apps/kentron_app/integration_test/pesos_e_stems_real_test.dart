//! Prova, em dispositivo, do caminho que fecha o aceite (a) da E-005:
//! **instalar o peso pelo app** (download real, com retomada e sha256) e
//! **separar uma gravação real** com o motor.
//!
//! A gravação **não** entra no repositório: é empurrada para o dispositivo e
//! apontada por `--dart-define=REAL_AUDIO=<arquivo>`. Sem o define, o teste
//! **salta** — a suíte roda no CI sem o material do dono.
//!
//! O download é o de produção (136 MB, da origem oficial). Se o peso já estiver
//! instalado de uma execução anterior, a etapa é pulada — e o teste diz isso no
//! `print`, para o "passou" não esconder o que não foi exercitado.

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

  testWidgets('instala o peso e separa uma gravação real', (tester) async {
    if (nome.isEmpty) {
      markTestSkipped('sem --dart-define=REAL_AUDIO: prova real não solicitada');
      return;
    }
    final apoio = await getApplicationSupportDirectory();
    final audio = File('${apoio.path}/$nome');
    expect(
      audio.existsSync(),
      isTrue,
      reason: 'a gravação precisa estar em ${audio.path}',
    );

    // 0) A guarda de memória (E-005): com menos de 4 GB livres a separação
    // **nem começa** — e é isso que se prova num aparelho pequeno.
    final memoria = await diagnosticoDeMemoriaDoAparelho();
    // ignore: avoid_print
    print(
      'MEMORIA disponivel=${memoria.disponivelBytes} '
      'requisito=${memoria.requisitoBytes} pode=${memoria.pode} '
      'motivo=${memoria.motivo}',
    );
    if (!memoria.pode) {
      await expectLater(
        separarStems(baseDir: bibliotecaDir(), caminho: audio.path),
        throwsA(
          predicate(
            (Object e) => e.toString().contains('incompatível'),
            'a recusa da guarda de memória',
          ),
        ),
      );
      // ignore: avoid_print
      print('GUARDA recusou antes de carregar o modelo — como projetado');
      return;
    }

    // 1) Estado do peso — o mesmo que a tela consulta.
    final antes = await informacoesDosPesosNaBiblioteca();
    // ignore: avoid_print
    print(
      'PESOS estado instalado=${antes.instalado} bytes=${antes.bytes} '
      'url=${antes.url}',
    );

    // 2) Instalação pelo caminho de produção (download real + sha256).
    final cronometroPeso = Stopwatch()..start();
    var ultimoDecil = -1;
    final depois = antes.instalado
        ? antes
        : await baixarEInstalarPesosNaBiblioteca(
            aoProgredir: (p) {
              final decil = (p.fracao * 10).floor();
              if (decil != ultimoDecil) {
                ultimoDecil = decil;
                // ignore: avoid_print
                print(
                  'PESOS ${(p.fracao * 100).toStringAsFixed(0)}% '
                  '${p.recebidos}/${p.total} retomado=${p.retomado}',
                );
              }
            },
          );
    cronometroPeso.stop();
    expect(depois.instalado, isTrue, reason: 'o peso tem de ficar instalado');
    expect(File(depois.caminho).existsSync(), isTrue);
    // ignore: avoid_print
    print(
      'PESOS pronto em ${cronometroPeso.elapsed.inSeconds}s '
      '(baixou=${!antes.instalado})',
    );

    // 3) Separação com o motor real, no aparelho.
    final cronometroStems = Stopwatch()..start();
    final stems = await separarStems(
      baseDir: bibliotecaDir(),
      caminho: audio.path,
    );
    cronometroStems.stop();
    for (final caminho in <String>[
      stems.voz,
      stems.bateria,
      stems.baixo,
      stems.outros,
      stems.guitarra,
      stems.piano,
    ]) {
      expect(File(caminho).existsSync(), isTrue, reason: caminho);
      expect(File(caminho).lengthSync(), greaterThan(1024));
    }
    expect(stems.hashModelo.length, 64);
    // ignore: avoid_print
    print(
      'STEMS ${stems.separador} cache=${stems.cacheado} '
      '${cronometroStems.elapsed.inSeconds}s dir=${stems.diretorio}',
    );
  }, timeout: const Timeout(Duration(minutes: 30)));
}
