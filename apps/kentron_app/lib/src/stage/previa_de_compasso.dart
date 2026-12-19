import 'dart:async';

import 'package:just_audio/just_audio.dart';
import 'package:kentron_app/src/rust/bridge.dart' as ponte;
import 'package:kentron_app/src/stage/biblioteca_dir.dart';

/// Toca a **prévia do compasso**: um trecho da música com o click no compasso que o
/// músico está em dúvida (a mesma grade que a cifra terá se ele o escolher), para
/// decidir de ouvido entre `3/4` e `6/8`, por exemplo.
///
/// Abstraído em função para a tela receber um dublê nos testes (nenhum teste abre
/// áudio nem escreve na biblioteca).
typedef OuvirPrevia =
    Future<void> Function({
      required String caminho,
      required String compasso,
      required double bpm,
      required double inicioS,
    });

/// Quanto da música a prévia traz: o bastante para ouvir três ou quatro barras.
const double duracaoDaPreviaS = 12;

final AudioPlayer _tocador = AudioPlayer();

/// A prévia de verdade: a ponte mistura, o `just_audio` toca. O `play()` não é
/// aguardado (ele só completa no fim do som) para a tela poder parar a qualquer hora.
Future<void> ouvirPreviaDoCompasso({
  required String caminho,
  required String compasso,
  required double bpm,
  required double inicioS,
}) async {
  await _tocador.stop();
  final previa = await ponte.previaDeCompasso(
    baseDir: bibliotecaDir(),
    id: 'previa',
    caminho: caminho,
    compasso: compasso,
    bpm: bpm,
    inicioS: inicioS,
    duracaoS: duracaoDaPreviaS,
  );
  await _tocador.setFilePath(previa);
  unawaited(_tocador.play());
}

/// Para a prévia que estiver tocando.
Future<void> pararPreviaDoCompasso() => _tocador.stop();
