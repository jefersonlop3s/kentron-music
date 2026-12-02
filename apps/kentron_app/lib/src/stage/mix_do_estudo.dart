import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/biblioteca_dir.dart';

/// O **mix do Estudo**: a seleção do mixer (solo/mute/fader) renderizada num WAV
/// só, pelo núcleo.
///
/// Existe porque **um player por stem soma seis relógios** — a defasagem de
/// alguns milissegundos vira *flam* e deforma o timbre (o "só bateria, voz grave,
/// meia velocidade" do uso real, 2026-12-01). Com o mixdown, o Estudo toca **um**
/// arquivo: loop e velocidade voltam a ser operações de um player.
Future<String> mixarStemsNaBiblioteca(
  String caminhoAudio,
  List<({String caminho, double ganho})> canais,
) => mixarStems(
  baseDir: bibliotecaDir(),
  caminhoAudio: caminhoAudio,
  canais: <CanalDeMix>[
    for (final canal in canais)
      CanalDeMix(caminho: canal.caminho, ganho: canal.ganho),
  ],
);
