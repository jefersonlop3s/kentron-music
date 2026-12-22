//! Prova (sentido negativo) do endurecimento de argumentos da transcrição
//! experimental (E-005 F4.3): um caminho começando com `-` era lido como flag
//! pelo getopt do whisper-cli — agora vira absoluto e deixa de injetar flag.

import 'dart:convert';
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

  group('créditos inventados e voz engolida (GAP 2026-12-22)', () {
    // Formato real do `-oj`: segmentos com texto e offsets em ms.
    String json(List<(int, int, String)> segs) => jsonEncode(<String, dynamic>{
      'transcription': <Map<String, dynamic>>[
        for (final (de, ate, texto) in segs)
          <String, dynamic>{
            'text': texto,
            'offsets': <String, int>{'from': de, 'to': ate},
          },
      ],
    });

    test('reconhece os créditos medidos e não toca em letra comum', () {
      expect(ehCreditoAlucinado('A CIDADE NO BRASIL'), isTrue);
      expect(ehCreditoAlucinado('Legenda por Sônia Ruberti'), isTrue);
      expect(ehCreditoAlucinado('Transcrição e Legendas Pedro Negri'), isTrue);
      expect(ehCreditoAlucinado('Luto pra sobreviver'), isFalse);
      expect(ehCreditoAlucinado(''), isFalse);
      // Uma letra longa que cite a palavra não é crédito: só segmento curto é.
      expect(
        ehCreditoAlucinado(
          'a cidade no brasil inteiro canta uma legenda de amor e de paz aqui',
        ),
        isFalse,
      );
    });

    test('a janela que o crédito engoliu é marcada (o caso medido)', () {
      final j = json(<(int, int, String)>[
        (76500, 80500, 'um dois três quatro cinco seis'),
        (85700, 93000, 'sete oito nove dez onze doze treze quatorze quinze dezesseis'),
        (94800, 124800, 'A CIDADE NO BRASIL'),
        (124800, 133400, 'cinco palavras de canto de novo'),
      ]);
      expect(janelasSuspeitasDoJson(j), <JanelaSuspeita>[
        (deMs: 94800, ateMs: 124800),
      ]);
    });

    test('segmento longo e quase vazio é suspeito mesmo sem crédito', () {
      final j = json(<(int, int, String)>[
        (0, 3000, 'uma frase curta de canto normal'),
        (3000, 28000, 'só duas palavras'),
      ]);
      expect(janelasSuspeitasDoJson(j), <JanelaSuspeita>[
        (deMs: 3000, ateMs: 28000),
      ]);
    });

    test('sem reparo, o crédito sai e o resto fica intacto', () {
      final j = json(<(int, int, String)>[
        (0, 5000, 'A CIDADE NO BRASIL'),
        (5000, 9000, 'primeira linha de canto aqui'),
        (262000, 266000, 'Legenda por Sônia Ruberti'),
      ]);
      final limpo = aplicarReparosAoJsonDoWhisper(j, <JanelaSuspeita, String>{});
      expect(textoDoJsonDoWhisper(limpo), 'primeira linha de canto aqui');
    });

    test('o reparo recupera a voz que o crédito engoliu', () {
      final original = json(<(int, int, String)>[
        (85700, 93000, 'linha antes do buraco com algumas palavras'),
        (94800, 124800, 'A CIDADE NO BRASIL'),
        (124800, 133400, 'linha depois do buraco com palavras'),
      ]);
      final reparo = json(<(int, int, String)>[
        (93000, 105760, 'oito palavras de canto que estavam perdidas'),
        (105760, 109320, 'cinco palavras de canto aqui'),
        (109320, 124800, 'outras seis palavras de canto também'),
      ]);
      final limpo = aplicarReparosAoJsonDoWhisper(original, <JanelaSuspeita, String>{
        (deMs: 94800, ateMs: 124800): reparo,
      });
      final texto = textoDoJsonDoWhisper(limpo);
      expect(texto, contains('estavam perdidas'));
      expect(texto, contains('linha antes do buraco'));
      expect(texto, contains('linha depois do buraco'));
      expect(texto.toLowerCase(), isNot(contains('cidade no brasil')));
    });

    test('um reparo que volta com crédito ou com menos texto não troca nada', () {
      final original = json(<(int, int, String)>[
        (3000, 28000, 'quatro palavras que ficam aqui'),
      ]);
      final pior = json(<(int, int, String)>[
        (3000, 28000, 'Legenda por Sônia Ruberti'),
      ]);
      final limpo = aplicarReparosAoJsonDoWhisper(original, <JanelaSuspeita, String>{
        (deMs: 3000, ateMs: 28000): pior,
      });
      expect(textoDoJsonDoWhisper(limpo), 'quatro palavras que ficam aqui');
    });

    test('o idioma não é decidido por um crédito inventado no fim', () async {
      if (Platform.isWindows) return;
      final dir = Directory.systemTemp.createTempSync('kentron-whisper-credito-');
      addTearDown(() => dir.deleteSync(recursive: true));
      final audio = File('${dir.path}/a.wav')..writeAsStringSync('');
      final modelo = File('${dir.path}/m.bin')..writeAsStringSync('');
      // O fake: sem `-ot` devolve a transcrição com o buraco; com `-ot`
      // (o reparo) devolve o canto que foi engolido.
      final script = File('${dir.path}/whisper-fake.sh')
        ..writeAsStringSync(r"""#!/bin/sh
reparo=0; out=
while [ $# -gt 0 ]; do
  case "$1" in
    -ot) reparo=1; shift 2;;
    -of) out="$2"; shift 2;;
    *) shift;;
  esac
done
if [ "$reparo" = 1 ]; then
  printf '{"transcription":[{"text":"canto recuperado aqui hoje sim agora","offsets":{"from":94000,"to":120000},"tokens":[{"text":" canto","p":0.9,"offsets":{"from":94000,"to":95000}}]}]}' > "$out.json"
else
  printf '{"transcription":[{"text":"linha normal de canto aqui","offsets":{"from":1000,"to":9000},"tokens":[{"text":" linha","p":0.9,"offsets":{"from":1000,"to":2000}}]},{"text":"A CIDADE NO BRASIL","offsets":{"from":94800,"to":124800},"tokens":[{"text":" A","p":0.05,"offsets":{"from":94800,"to":95000}}]}]}' > "$out.json"
fi
echo ok
""");
      await Process.run('chmod', <String>['+x', script.path]);
      final r = await transcreverComWhisper(
        audio.path,
        caminhoWhisper: script.path,
        caminhoModelo: modelo.path,
      );
      expect(r.texto, contains('canto recuperado'));
      expect(r.texto.toLowerCase(), isNot(contains('cidade no brasil')));
      expect(r.texto, contains('linha normal'));
    });
  });

  group('idioma pela média do texto (GAP 2026-12-22)', () {
    test('a média ignora o fecho inventado que o p_min do último premiava', () {
      // Português: texto bom (p 0,95) e um "Obrigado." final com p baixo.
      const pt =
          '{"transcription":[{"text":"letra em portugues cantada aqui","tokens":['
          '{"text":" letra","p":0.95},{"text":" em","p":0.95},'
          '{"text":" portugues","p":0.95}]},'
          '{"text":"Obrigado.","tokens":[{"text":" Obrigado.","p":0.10}]}]}';
      // Espanhol: texto ruim (p 0,60) e um "Gracias." final com p alto.
      const es =
          '{"transcription":[{"text":"letra em portugues cantada aqui","tokens":['
          '{"text":" letra","p":0.60},{"text":" em","p":0.60},'
          '{"text":" portugues","p":0.60}]},'
          '{"text":"Gracias.","tokens":[{"text":" Gracias.","p":0.90}]}]}';
      // O critério antigo escolhia o espanhol…
      expect(pMinimoDoJsonDoWhisper(es), greaterThan(pMinimoDoJsonDoWhisper(pt)));
      // …a média escolhe o português.
      expect(pMedioDoJsonDoWhisper(pt), greaterThan(pMedioDoJsonDoWhisper(es)));
    });

    test('JSON inválido ou sem p devolve 0', () {
      expect(pMedioDoJsonDoWhisper('não é json'), 0.0);
      expect(pMedioDoJsonDoWhisper('{"transcription":[]}'), 0.0);
    });

    test('o fluxo do app fica em pt quando o espanhol só ganha no fecho', () async {
      if (Platform.isWindows) return;
      final dir = Directory.systemTemp.createTempSync('kentron-whisper-idioma-');
      addTearDown(() => dir.deleteSync(recursive: true));
      final audio = File('${dir.path}/a.wav')..writeAsStringSync('');
      final modelo = File('${dir.path}/m.bin')..writeAsStringSync('');
      final script = File('${dir.path}/whisper-fake.sh')
        ..writeAsStringSync(r"""#!/bin/sh
lingua=pt; out=
while [ $# -gt 0 ]; do
  case "$1" in
    -l) lingua="$2"; shift 2;;
    -of) out="$2"; shift 2;;
    *) shift;;
  esac
done
case "$lingua" in
  es) txt="linea mal entendida"; p=0.6; fim="Gracias."; pf=0.9;;
  en) txt="english guess"; p=0.5; fim="Thank you."; pf=0.8;;
  *) txt="texto certo em portugues"; p=0.95; fim="Obrigado."; pf=0.1;;
esac
tk=""; for w in 1 2 3 4 5 6; do tk="$tk{\"text\":\" w$w\",\"p\":$p,\"offsets\":{\"from\":1000,\"to\":2000}},"; done
tk="${tk%,}"
printf '{"transcription":[{"text":"%s","offsets":{"from":1000,"to":9000},"tokens":[%s]},{"text":"%s","offsets":{"from":9000,"to":10000},"tokens":[{"text":" %s","p":%s,"offsets":{"from":9000,"to":10000}}]}]}' "$txt" "$tk" "$fim" "$fim" "$pf" > "$out.json"
echo ok
""");
      await Process.run('chmod', <String>['+x', script.path]);
      final r = await transcreverComWhisper(
        audio.path,
        caminhoWhisper: script.path,
        caminhoModelo: modelo.path,
      );
      expect(r.texto, contains('texto certo em portugues'));
    });
  });
}
