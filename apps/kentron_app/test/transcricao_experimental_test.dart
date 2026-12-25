//! Prova (sentido negativo) do endurecimento de argumentos da transcrição
//! experimental (E-005 F4.3): um caminho começando com `-` era lido como flag
//! pelo getopt do whisper-cli — agora vira absoluto e deixa de injetar flag.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/stage/gate_vocal.dart';
import 'package:kentron_app/src/stage/perfil_vocal.dart';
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

  test('o -tp fica fora do padrão e entra só quando pedido (E-008)', () {
    final padrao = argumentosDoWhisper('/tmp/musica.wav', '/tmp/modelo.bin');
    expect(padrao, isNot(contains('-tp')));
    final comTp = argumentosDoWhisper(
      '/tmp/musica.wav',
      '/tmp/modelo.bin',
      temperaturaDePrompt: temperaturaDePromptCandidata,
    );
    expect(comTp[comTp.indexOf('-tp') + 1], '0.4');
    final zeroNegativo = argumentosDoWhisper(
      '/tmp/musica.wav',
      '/tmp/modelo.bin',
      temperaturaDePrompt: -0.0,
    );
    expect(zeroNegativo[zeroNegativo.indexOf('-tp') + 1], '0.0');
    expect(
      () => argumentosDoWhisper(
        '/tmp/musica.wav',
        '/tmp/modelo.bin',
        temperaturaDePrompt: 1.5,
      ),
      throwsArgumentError,
    );
    expect(
      () => argumentosDoWhisper(
        '/tmp/musica.wav',
        '/tmp/modelo.bin',
        temperaturaDePrompt: double.nan,
      ),
      throwsArgumentError,
    );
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

  group('gate vocal por trecho, janela variável e autocorreção (GAP 2026-12-22)', () {
    String seg(List<(int, int, String)> itens) => jsonEncode(<String, dynamic>{
      'transcription': <Map<String, dynamic>>[
        for (final (de, ate, texto) in itens)
          <String, dynamic>{
            'text': texto,
            'offsets': <String, int>{'from': de, 'to': ate},
          },
      ],
    });

    /// Perfil de passo 500 ms: diz, por segundo, se há voz.
    PerfilVocal perfil(List<bool> comVozPorSegundo) => PerfilVocal(
      passoMs: 500,
      fracoes: <double>[
        for (final v in comVozPorSegundo) ...<double>[
          v ? 1.0 : 0.0,
          v ? 1.0 : 0.0,
        ],
      ],
    );

    List<bool> segundos(int n, bool Function(int) f) => <bool>[
      for (var i = 0; i < n; i++) f(i),
    ];

    test('o perfil por quadros dá a voz de cada trecho; fora dele é "não sei"', () {
      final p = perfilDeQuadros(
        valido: <bool>[for (var i = 0; i < 30; i++) i >= 10 && i < 20],
        saltoMs: 10,
        passoMs: 100,
      );
      expect(p.fracoes, <double>[0.0, 1.0, 0.0]);
      expect(p.vozEm(0, 100), 0.0);
      expect(p.vozEm(100, 200), 1.0);
      expect(p.temVoz(100, 200), isTrue);
      expect(p.temVoz(0, 100), isFalse);
      // Depois do fim do perfil não se sabe: nunca descartar por isso.
      expect(p.vozEm(5000, 6000), 1.0);
    });

    test('janela menor que 20 s, com voz e pouco texto, é suspeita só com o perfil', () {
      final j = seg(<(int, int, String)>[
        (0, 4000, 'primeira linha de canto normal aqui'),
        (4000, 16000, 'um dois três quatro cinco seis sete oito'),
      ]);
      // 8 palavras em 12 s = 0,67 p/s: o detector antigo não via.
      expect(janelasSuspeitasDoJson(j), isEmpty);
      final comVoz = perfil(segundos(20, (_) => true));
      expect(janelasSuspeitasDoJson(j, perfil: comVoz), <JanelaSuspeita>[
        (deMs: 4000, ateMs: 16000),
      ]);
    });

    test('o mesmo trecho sem voz (instrumental) não é refeito', () {
      final j = seg(<(int, int, String)>[
        (0, 4000, 'primeira linha de canto normal aqui'),
        (4000, 16000, 'um dois três quatro cinco seis sete oito'),
        (16000, 22000, 'A CIDADE NO BRASIL'),
      ]);
      final semVoz = perfil(segundos(30, (s) => s < 4));
      expect(janelasSuspeitasDoJson(j, perfil: semVoz), isEmpty);
    });

    test('um buraco sem segmento, onde há voz, é janela suspeita', () {
      final j = seg(<(int, int, String)>[
        (0, 5000, 'linha antes do buraco com canto'),
        (15000, 20000, 'linha depois do buraco com canto'),
      ]);
      final voz = perfil(segundos(25, (_) => true));
      expect(janelasSuspeitasDoJson(j, perfil: voz), <JanelaSuspeita>[
        (deMs: 5000, ateMs: 15000),
      ]);
      // O mesmo buraco num trecho instrumental é só uma introdução.
      final instr = perfil(segundos(25, (s) => s < 5 || s >= 15));
      expect(janelasSuspeitasDoJson(j, perfil: instr), isEmpty);
    });

    test('alucinação: o enchimento sem voz sai; com voz, ou sem perfil, fica', () {
      final j = seg(<(int, int, String)>[
        (0, 3000, 'Thank you.'),
        (3000, 9000, 'linha de canto verdadeira aqui'),
        (9000, 12000, 'Música'),
        (12000, 14000, 'uma frase de cinco palavras'),
      ]);
      final p = perfil(segundos(14, (s) => s >= 3 && s < 9));
      final limpo = textoDoJsonDoWhisper(removerAlucinacoesDoJson(j, perfil: p));
      expect(limpo, 'linha de canto verdadeira aqui uma frase de cinco palavras');
      // O mesmo "Thank you." num trecho COM voz é canto: fica.
      final comVoz = perfil(segundos(14, (_) => true));
      expect(
        textoDoJsonDoWhisper(removerAlucinacoesDoJson(j, perfil: comVoz)),
        contains('Thank you.'),
      );
    });

    test('um ganho marginal de palavras não troca uma janela que já tinha canto', () {
      final original = seg(<(int, int, String)>[
        (0, 12000, 'um dois três quatro cinco seis sete'),
      ]);
      final quaseIgual = seg(<(int, int, String)>[
        (0, 12000, 'um dois três quatro cinco seis sete oito nove'),
      ]);
      final claro = seg(<(int, int, String)>[
        (0, 12000, 'um dois três quatro cinco seis sete oito nove dez onze doze'),
      ]);
      const j = (deMs: 0, ateMs: 12000);
      expect(
        textoDoJsonDoWhisper(
          aplicarReparosAoJsonDoWhisper(original, <JanelaSuspeita, String>{j: quaseIgual}),
        ),
        'um dois três quatro cinco seis sete',
      );
      expect(
        textoDoJsonDoWhisper(
          aplicarReparosAoJsonDoWhisper(original, <JanelaSuspeita, String>{j: claro}),
        ),
        contains('doze'),
      );
    });

    test('um laço do decodificador não conta como canto recuperado', () {
      final original = seg(<(int, int, String)>[
        (0, 12000, 'A CIDADE NO BRASIL'),
      ]);
      final laco = seg(<(int, int, String)>[
        (0, 12000, 'o que é que é que é que é que é que é que é'),
      ]);
      final canto = seg(<(int, int, String)>[
        (0, 12000, 'noite já cai começo a tratar minhas feridas olho pros céus'),
      ]);
      const j = (deMs: 0, ateMs: 12000);
      expect(
        textoDoJsonDoWhisper(
          aplicarReparosAoJsonDoWhisper(original, <JanelaSuspeita, String>{j: laco}),
        ),
        isEmpty,
      );
      expect(
        textoDoJsonDoWhisper(
          aplicarReparosAoJsonDoWhisper(original, <JanelaSuspeita, String>{j: canto}),
        ),
        contains('feridas'),
      );
      // E um segmento que já é laço no original é suspeito (a janela é refeita).
      final preso = seg(<(int, int, String)>[
        (0, 12000, 'o que é que é que é que é que é que é que é'),
      ]);
      expect(
        janelasSuspeitasDoJson(preso, perfil: perfil(segundos(12, (_) => true))),
        <JanelaSuspeita>[j],
      );
    });

    test('o pedaço não herda segmento que atravessa o pedaço vizinho', () {
      // O whisper devolveu, para o pedaço 95–110 s, um laço que vai até 125 s.
      final bruto = seg(<(int, int, String)>[
        (95080, 125060, 'o que é que é que é que é que é que é a vida'),
        (95500, 109000, 'linha que o pedaço realmente ouviu aqui dentro'),
      ]);
      final r = recortarJsonAoPedaco(bruto, (deMs: 95580, ateMs: 110580));
      expect(textoDoJsonDoWhisper(r), 'linha que o pedaço realmente ouviu aqui dentro');
      // E na junção, o laço (mesmo com mais palavras) não vence o texto bom.
      final laco = seg(<(int, int, String)>[
        (95080, 125060, 'o que é que é que é que é que é que é a vida'),
      ]);
      final bom = seg(<(int, int, String)>[
        (110000, 118000, 'olho pros céus com os joelhos no chão'),
      ]);
      expect(
        textoDoJsonDoWhisper(juntarJsonsDoWhisper(<String>[laco, bom])),
        contains('joelhos'),
      );
    });

    test('"Música" sobre trecho com vazamento baixo do separador (abaixo de 10%) sai', () {
      final j = seg(<(int, int, String)>[
        (30000, 53000, 'Música'),
        (53000, 60000, 'linha de canto verdadeira aqui dentro'),
      ]);
      // 5% de quadros válidos no trecho: o gate já o dá como sem voz.
      final p = PerfilVocal(
        passoMs: 500,
        fracoes: <double>[
          for (var i = 0; i < 120; i++) i < 106 ? 0.05 : 1.0,
        ],
      );
      expect(
        textoDoJsonDoWhisper(removerAlucinacoesDoJson(j, perfil: p)),
        'linha de canto verdadeira aqui dentro',
      );
    });

    test('sem perfil só o crédito é tocado', () {
      final j = seg(<(int, int, String)>[
        (0, 3000, 'Thank you.'),
        (3000, 6000, 'Legenda por Sônia Ruberti'),
      ]);
      expect(textoDoJsonDoWhisper(removerAlucinacoesDoJson(j)), 'Thank you.');
    });

    test('dividirJanela parte a janela e gruda o resto curto', () {
      const j = (deMs: 0, ateMs: 30000);
      expect(dividirJanela(j, 0), <JanelaSuspeita>[j]);
      expect(dividirJanela(j, 40000), <JanelaSuspeita>[j]);
      expect(dividirJanela(j, 15000), <JanelaSuspeita>[
        (deMs: 0, ateMs: 15000),
        (deMs: 15000, ateMs: 30000),
      ]);
      final p = dividirJanela(j, 8000);
      expect(p.first, (deMs: 0, ateMs: 8000));
      expect(p.last.ateMs, 30000);
      // 25 s em pedaços de 8 s: o resto de 1 s gruda no último pedaço.
      final q = dividirJanela((deMs: 0, ateMs: 25000), 8000);
      expect(q.last, (deMs: 16000, ateMs: 25000));
    });

    test('juntar pedaços não duplica o trecho que dois pedaços repetem', () {
      final a = seg(<(int, int, String)>[(0, 8000, 'um dois três quatro')]);
      final b = seg(<(int, int, String)>[
        (500, 8000, 'um dois três quatro cinco seis'),
        (8000, 12000, 'sete oito nove dez'),
      ]);
      final j = juntarJsonsDoWhisper(<String>[a, b]);
      expect(
        textoDoJsonDoWhisper(j),
        'um dois três quatro cinco seis sete oito nove dez',
      );
    });

    Future<({File whisper, File log, String audio, String modelo})> montar(
      String corpoDoFake,
    ) async {
      final dir = Directory.systemTemp.createTempSync('kentron-whisper-escada-');
      addTearDown(() => dir.deleteSync(recursive: true));
      final audio = File('${dir.path}/a.wav')..writeAsStringSync('');
      final modelo = File('${dir.path}/m.bin')..writeAsStringSync('');
      final log = File('${dir.path}/chamadas.log')..writeAsStringSync('');
      final script = File('${dir.path}/whisper-fake.sh')
        ..writeAsStringSync(corpoDoFake.replaceAll('__LOG__', log.path));
      await Process.run('chmod', <String>['+x', script.path]);
      return (whisper: script, log: log, audio: audio.path, modelo: modelo.path);
    }

    const cabecalho = r"""#!/bin/sh
ot=-1; d=0; out=
while [ $# -gt 0 ]; do
  case "$1" in
    -ot) ot="$2"; shift 2;;
    -d) d="$2"; shift 2;;
    -of) out="$2"; shift 2;;
    *) shift;;
  esac
done
""";

    test('autocorreção em escada: a janela inteira rala, os pedaços de 15 s acertam', () async {
      if (Platform.isWindows) return;
      final f = await montar(cabecalho + r"""
if [ "$ot" = -1 ]; then
  printf '{"transcription":[{"text":"linha normal de canto aqui","offsets":{"from":0,"to":5000},"tokens":[{"text":" linha","p":0.9}]},{"text":"duas palavras","offsets":{"from":5000,"to":35000},"tokens":[{"text":" duas","p":0.9}]}]}' > "$out.json"
else
  echo "$ot $d" >> __LOG__
  fim=$((ot + d))
  if [ "$d" -ge 20000 ]; then
    printf '{"transcription":[{"text":"so duas","offsets":{"from":%s,"to":%s}}]}' "$ot" "$fim" > "$out.json"
  else
    printf '{"transcription":[{"text":"p1 p2 p3 p4 p5 p6 p7 p8 p9 p10 p11 p12 p13 p14 p15 p16 c%s","offsets":{"from":%s,"to":%s}}]}' "$ot" "$((ot + 500))" "$fim" > "$out.json"
  fi
fi
echo ok
""");
      final r = await transcreverComWhisper(
        f.audio,
        caminhoWhisper: f.whisper.path,
        caminhoModelo: f.modelo,
        perfilVocal: perfil(segundos(40, (_) => true)),
      );
      // Só o idioma vencedor é reparado: a janela inteira + 2 pedaços de 15 s
      // (antes eram 3 línguas × 3 = 9 execuções).
      expect(f.log.readAsLinesSync().length, 3);
      expect(r.texto, contains('p16'));
      expect(r.texto, isNot(contains('so duas')));
      expect(r.texto, contains('linha normal'));
    });

    test('na escada, o segmento largo de um pedaço não engole o pedaço vizinho', () async {
      if (Platform.isWindows) return;
      final f = await montar(cabecalho + r"""
if [ "$ot" = -1 ]; then
  printf '{"transcription":[{"text":"linha normal de canto aqui","offsets":{"from":0,"to":5000},"tokens":[{"text":" linha","p":0.9}]},{"text":"duas palavras","offsets":{"from":5000,"to":35000},"tokens":[{"text":" duas","p":0.9}]}]}' > "$out.json"
else
  echo "$ot $d" >> __LOG__
  fim=$((ot + d))
  if [ "$d" -ge 20000 ]; then
    printf '{"transcription":[{"text":"so duas","offsets":{"from":%s,"to":%s}}]}' "$ot" "$fim" > "$out.json"
  elif [ "$ot" = 4500 ]; then
    # o primeiro pedaço devolve um segmento de 30 s, bem além do pedaço
    printf '{"transcription":[{"text":"w1 w2 w3 w4 w5 w6 w7 w8 w9 w10 w11 w12 w13 w14 w15 w16 w17 w18 w19 w20 w21 w22 w23 w24 w25 w26","offsets":{"from":4500,"to":34500}}]}' > "$out.json"
  else
    printf '{"transcription":[{"text":"p1 p2 p3 p4 p5 p6 p7 p8 p9 p10 p11 p12 p13 p14 p15 p16 c%s","offsets":{"from":%s,"to":%s}}]}' "$ot" "$((ot + 500))" "$fim" > "$out.json"
  fi
fi
echo ok
""");
      final r = await transcreverComWhisper(
        f.audio,
        caminhoWhisper: f.whisper.path,
        caminhoModelo: f.modelo,
        perfilVocal: perfil(segundos(40, (_) => true)),
      );
      expect(r.texto, contains('p16'));
      expect(r.texto, isNot(contains('w26')));
    });

    test('trecho sem voz nunca é refeito; o crédito dele só sai', () async {
      if (Platform.isWindows) return;
      final f = await montar(cabecalho + r"""
if [ "$ot" = -1 ]; then
  printf '{"transcription":[{"text":"A CIDADE NO BRASIL","offsets":{"from":0,"to":30000},"tokens":[{"text":" A","p":0.9}]},{"text":"linha de canto de verdade aqui","offsets":{"from":30000,"to":36000},"tokens":[{"text":" linha","p":0.9}]}]}' > "$out.json"
else
  echo "$ot $d" >> __LOG__
  printf '{"transcription":[{"text":"inventado inventado inventado","offsets":{"from":0,"to":3000}}]}' > "$out.json"
fi
echo ok
""");
      final r = await transcreverComWhisper(
        f.audio,
        caminhoWhisper: f.whisper.path,
        caminhoModelo: f.modelo,
        perfilVocal: perfil(segundos(40, (s) => s >= 30)),
      );
      expect(f.log.readAsStringSync(), isEmpty, reason: 'o reparo não rodou');
      expect(r.texto, 'linha de canto de verdade aqui');
    });

    test('na escada, o pedaço sem voz é pulado e o com voz é refeito', () async {
      if (Platform.isWindows) return;
      final f = await montar(cabecalho + r"""
if [ "$ot" = -1 ]; then
  printf '{"transcription":[{"text":"linha normal de canto aqui","offsets":{"from":0,"to":5000},"tokens":[{"text":" linha","p":0.9}]},{"text":"duas palavras","offsets":{"from":5000,"to":35000},"tokens":[{"text":" duas","p":0.9}]}]}' > "$out.json"
else
  echo "$ot $d" >> __LOG__
  fim=$((ot + d))
  printf '{"transcription":[{"text":"so duas","offsets":{"from":%s,"to":%s}}]}' "$ot" "$fim" > "$out.json"
fi
echo ok
""");
      await transcreverComWhisper(
        f.audio,
        caminhoWhisper: f.whisper.path,
        caminhoModelo: f.modelo,
        // Voz só até os 20 s: o que vem depois é instrumental.
        perfilVocal: perfil(segundos(40, (s) => s < 20)),
      );
      final inicios = <int>[
        for (final l in f.log.readAsLinesSync()) int.parse(l.split(' ').first),
      ];
      expect(inicios, isNotEmpty);
      expect(
        inicios.every((ot) => ot < 20000),
        isTrue,
        reason: 'nenhum reparo começa no trecho instrumental: $inicios',
      );
    });

    test('o custo do reparo tem teto, mesmo quando nada resolve', () async {
      if (Platform.isWindows) return;
      final f = await montar(cabecalho + r"""
if [ "$ot" = -1 ]; then
  printf '{"transcription":[{"text":"a b","offsets":{"from":0,"to":25000}},{"text":"c d","offsets":{"from":25000,"to":50000}},{"text":"e f","offsets":{"from":50000,"to":75000}},{"text":"g h","offsets":{"from":75000,"to":100000}}]}' > "$out.json"
else
  echo "$ot $d" >> __LOG__
  fim=$((ot + d))
  printf '{"transcription":[{"text":"x","offsets":{"from":%s,"to":%s}}]}' "$ot" "$fim" > "$out.json"
fi
echo ok
""");
      await transcreverComWhisper(
        f.audio,
        caminhoWhisper: f.whisper.path,
        caminhoModelo: f.modelo,
        perfilVocal: perfil(segundos(110, (_) => true)),
      );
      final n = f.log.readAsLinesSync().length;
      expect(n, greaterThan(0));
      expect(n, lessThanOrEqualTo(maximoDeExecucoesDeReparo));
    });
  });
}
