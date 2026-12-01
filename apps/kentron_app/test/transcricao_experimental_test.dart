//! Prova (sentido negativo) do endurecimento de argumentos da transcrição
//! experimental (E-005 F4.3): um caminho começando com `-` era lido como flag
//! pelo getopt do whisper-cli — agora vira absoluto e deixa de injetar flag.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/stage/transcricao_experimental.dart';

void main() {
  test('o valor de -f e -m nunca começa com "-", mesmo vindo assim', () {
    // Um nome de arquivo (ou modelo) que o músico não controla, começando com
    // `-`: antes do fix, o getopt o lia como flag (injeção de argumento).
    final args = argumentosDoWhisper('-f.wav', '-modelo.bin');

    // A ordem é fixa: ['-m', modelo, '-f', audio, '-l', 'pt', '-np', '-nt', '-sns'].
    final modelo = args[1];
    final audio = args[3];

    expect(audio, File('-f.wav').absolute.path, reason: 'o áudio vira absoluto');
    expect(modelo, File('-modelo.bin').absolute.path, reason: 'o modelo idem');
    expect(audio.startsWith('-'), isFalse, reason: 'o caminho não injeta flag');
    expect(modelo.startsWith('-'), isFalse);
  });

  test('o -sns é obrigatório e a língua é pt (voz cantada)', () {
    final args = argumentosDoWhisper('/tmp/musica.wav', '/tmp/modelo.bin');
    expect(args, contains('-sns'));
    expect(args, contains('-np'));
    expect(args, contains('-nt'));
    expect(args[args.indexOf('-l') + 1], 'pt');
  });
}
