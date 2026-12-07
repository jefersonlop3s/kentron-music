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
    // `-nt` **zera os offsets** no JSON do whisper (medido 2026-12-06): sem
    // ele, o timestamp das palavras existe; o texto vem do JSON.
    expect(args, isNot(contains('-nt')));
    expect(args[args.indexOf('-l') + 1], 'pt');
  });

  test('junta subtokens em palavras com o segundo de cada uma', () {
    // Forma real do JSON do whisper.cpp (`-ojf`): offsets em ms, palavra nova
    // quando o token começa com espaço, pontuação cola, especial sai.
    const json = '{"transcription":[{"tokens":['
        '{"text":" E","offsets":{"from":870,"to":3000}},'
        '{"text":" aí","offsets":{"from":3000,"to":4000}},'
        '{"text":"!","offsets":{"from":4000,"to":4100}},'
        '{"text":"[_EOT_]","offsets":{"from":4100,"to":4100}}'
        ']}]}';
    final palavras = palavrasDoJsonDoWhisper(json);
    expect(palavras.map((p) => p.texto).toList(), <String>['E', 'aí!']);
    expect(palavras[0].inicioS, closeTo(0.87, 0.001));
    expect(palavras[0].fimS, closeTo(3.0, 0.001));
    expect(palavras[1].inicioS, closeTo(3.0, 0.001));
    expect(palavras[1].fimS, closeTo(4.1, 0.001));
  });

  test('JSON inválido não derruba a transcrição: devolve sem tempos', () {
    expect(palavrasDoJsonDoWhisper('não é json'), isEmpty);
    expect(palavrasDoJsonDoWhisper('{}'), isEmpty);
  });
}
