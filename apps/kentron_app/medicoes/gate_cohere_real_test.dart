//! Prova do gate vocal/instrumental sobre **material real**: stems do HTDemucs
//! do acervo local, com a música completa (voz) e o acompanhamento real
//! (instrumental) passado pelo mesmo separador do app. Usa a função de
//! produção `vocalPresente` (não uma cópia).
//!
//! Como rodar (material fora do repo, em `~/.cache/asr-exp/gate/real`):
//!   flutter test medicoes/gate_cohere_real_test.dart
//! ou aponte `KENTRON_GATE_REAL=<dir>`.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/stage/gate_vocal.dart';

void main() {
  final base =
      Platform.environment['KENTRON_GATE_REAL'] ??
      '${Platform.environment['HOME']}/.cache/asr-exp/gate/real';
  final tracks = Directory(base).existsSync()
      ? (Directory(base)
                .listSync()
                .whereType<Directory>()
                .where((d) => File('${d.path}/full.wav').existsSync())
                .toList()
              ..sort((a, b) => a.path.compareTo(b.path)))
      : const <Directory>[];
  if (tracks.isEmpty) {
    test(
      'gate vocal/instrumental em material real',
      () {},
      skip: 'sem material real em $base (stems/vocal/instrumental fora do repo)',
    );
    return;
  }
  for (final dir in tracks) {
    final nome = dir.path.split(Platform.pathSeparator).last;
    test('gate em $nome: voz passa, instrumental real é rejeitado', () {
      final voz = vocalPresente(
        vocal: '${dir.path}/vocals.wav',
        mix: '${dir.path}/full.wav',
      );
      final inst = vocalPresente(
        vocal: '${dir.path}/separado_inst/vocals.wav',
        mix: '${dir.path}/separado_inst_mix.wav',
      );
      // ignore: avoid_print
      print(
        'GATE $nome voz=${voz.presente} fracao=${voz.fracao.toStringAsFixed(4)} '
        'instrumental=${inst.presente} fracao=${inst.fracao.toStringAsFixed(4)}',
      );
      expect(voz.presente, isTrue, reason: 'música com voz deve passar');
      expect(voz.fracao, greaterThanOrEqualTo(0.1));
      expect(inst.presente, isFalse, reason: 'instrumental real deve ser rejeitado');
      expect(inst.fracao, lessThan(0.1));
    });
  }
}
