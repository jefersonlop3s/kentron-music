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

    expect(
      audio,
      File('-f.wav').absolute.path,
      reason: 'o áudio vira absoluto',
    );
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

  test('o -mc 0 corta o laço de alucinação (sem contexto anterior)', () {
    final args = argumentosDoWhisper('/tmp/musica.wav', '/tmp/modelo.bin');
    expect(args[args.indexOf('-mc') + 1], '0');
  });

  test('junta subtokens em palavras com o segundo de cada uma', () {
    // Forma real do JSON do whisper.cpp (`-ojf`): offsets em ms, palavra nova
    // quando o token começa com espaço, pontuação cola, especial sai.
    const json =
        '{"transcription":[{"tokens":['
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

  test('o idioma é parâmetro; o padrão continua pt', () {
    final padrao = argumentosDoWhisper('/tmp/musica.wav', '/tmp/modelo.bin');
    expect(padrao[padrao.indexOf('-l') + 1], 'pt');
    final en = argumentosDoWhisper(
      '/tmp/musica.wav',
      '/tmp/modelo.bin',
      lingua: 'en',
    );
    expect(en[en.indexOf('-l') + 1], 'en');
  });

  test('p_min é o menor p do último segmento com texto', () {
    const json =
        '{"transcription":['
        '{"text":"a","tokens":[{"text":" a","p":0.5,"offsets":{"from":0,"to":1}}]},'
        '{"text":"b","tokens":[{"text":" b","p":0.9,"offsets":{"from":2,"to":3}},'
        '{"text":" c","p":0.2,"offsets":{"from":4,"to":5}}]}'
        ']}';
    expect(pMinimoDoJsonDoWhisper(json), closeTo(0.2, 1e-9));
    expect(pMinimoDoJsonDoWhisper('não é json'), 0.0);
    expect(pMinimoDoJsonDoWhisper('{}'), 0.0);
  });

  test('encontra whisper-cli no PATH, whisper_cli e caminhos comuns', () {
    final bin = <String>{
      '/opt/homebrew/bin/whisper-cli',
      '/house/bin/whisper_cli',
    };
    expect(
      encontrarWhisperCli(
        windows: false,
        ambiente: const <String, String>{
          'PATH': '/usr/bin:/house/bin',
        },
        caminhosComuns: const <String>['/opt/homebrew/bin/whisper-cli'],
        existe: bin.contains,
      ),
      '/house/bin/whisper_cli',
      reason: 'PATH tem prioridade e aceita whisper_cli',
    );
    expect(
      encontrarWhisperCli(
        windows: false,
        ambiente: const <String, String>{'PATH': ''},
        caminhosComuns: const <String>['/opt/homebrew/bin/whisper-cli'],
        existe: bin.contains,
      ),
      '/opt/homebrew/bin/whisper-cli',
      reason: 'sem PATH (Finder/dock), cai nos caminhos comuns do Homebrew',
    );
    expect(
      encontrarWhisperCli(
        windows: false,
        ambiente: const <String, String>{
          'WHISPER_CLI': '/meu/whisper-cli',
          'PATH': '/usr/bin',
        },
        caminhosComuns: const <String>[],
        existe: (p) => p == '/meu/whisper-cli',
      ),
      '/meu/whisper-cli',
      reason: 'a variável explícita vem primeiro',
    );
    expect(
      encontrarWhisperCli(
        windows: false,
        ambiente: const <String, String>{'PATH': '/usr/bin'},
        caminhosComuns: const <String>[],
        existe: (_) => false,
      ),
      isNull,
    );
  });

  test('no Windows aceita .exe, PATH com ";" e caminhos comuns', () {
    expect(
      encontrarWhisperCli(
        windows: true,
        ambiente: const <String, String>{
          'PATH': r'C:\Tools;"C:\Program Files\Whisper"',
        },
        caminhosComuns: const <String>[],
        existe: (p) => p == r'C:\Program Files\Whisper\whisper-cli.exe',
      ),
      r'C:\Program Files\Whisper\whisper-cli.exe',
      reason: 'PATH do Windows usa ";" e o nome do binário é whisper-cli.exe',
    );
    expect(
      encontrarWhisperCli(
        windows: true,
        ambiente: const <String, String>{
          'USERPROFILE': r'C:\Users\Jeferson',
          'LOCALAPPDATA': r'C:\Users\Jeferson\AppData\Local',
          'PATH': '',
        },
        existe: (p) => p == r'C:\Users\Jeferson\scoop\shims\whisper-cli.exe',
      ),
      r'C:\Users\Jeferson\scoop\shims\whisper-cli.exe',
      reason: 'sem PATH, encontra a instalação do Scoop',
    );
    expect(
      encontrarWhisperCli(
        windows: true,
        ambiente: const <String, String>{
          'PATH': r'C:\Tools',
        },
        caminhosComuns: const <String>[],
        existe: (p) => p == r'C:\Tools\whisper_cli.exe',
      ),
      r'C:\Tools\whisper_cli.exe',
      reason: 'aceita também whisper_cli.exe',
    );
  });

  test('escolhe o idioma pelo p_min (fake do whisper-cli)', () async {
    if (Platform.isWindows) return; // o fake é um sh; o alvo é Unix
    final dir = Directory.systemTemp.createTempSync('kentron-whisper-teste-');
    addTearDown(() => dir.deleteSync(recursive: true));
    final audio = File('${dir.path}/a.wav')..writeAsStringSync('');
    final modelo = File('${dir.path}/m.bin')..writeAsStringSync('');
    final script = File('${dir.path}/whisper-fake.sh')
      ..writeAsStringSync(r'''#!/bin/sh
lingua=pt; out=
while [ $# -gt 0 ]; do
  case "$1" in
    -l) lingua="$2"; shift 2;;
    -of) out="$2"; shift 2;;
    *) shift;;
  esac
done
case "$lingua" in
  en) p=0.9; txt="english line";;
  es) p=0.2; txt="linea";;
  *) p=0.1; txt="palavras";;
esac
printf '{"transcription":[{"text":"%s","tokens":[{"text":" %s","p":%s,"offsets":{"from":0,"to":1000}}]}]}' "$txt" "$txt" "$p" > "$out.json"
echo "$txt"
''');
    await Process.run('chmod', <String>['+x', script.path]);
    final r = await transcreverComWhisper(
      audio.path,
      caminhoWhisper: script.path,
      caminhoModelo: modelo.path,
    );
    expect(r.texto, 'english line');
    expect(r.palavras, isNotEmpty);
  });
}
