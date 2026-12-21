import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/biblioteca_dir.dart';

/// Os nomes que o binário do whisper.cpp pode ter: o Homebrew instala
/// `whisper-cli`; builds antigos/aliases usam `whisper_cli`. O app procura os
/// dois — o nome não pode ser a diferença entre achar e não achar.
const List<String> nomesDoWhisperCli = <String>['whisper-cli', 'whisper_cli'];

/// Caminhos comuns quando o app é aberto sem o `PATH` do shell (Finder, dock)
/// ou numa instalação que não está no `PATH` do processo: Homebrew (Apple
/// Silicon/Intel), build local do runbook e, no Windows, Scoop, winget,
/// Chocolatey e build local do whisper.cpp (`Release`/`Debug`).
List<String> caminhosComunsDoWhisperNoSistema({
  required bool windows,
  required Map<String, String> ambiente,
}) {
  if (!windows) {
    return const <String>[
      '/opt/homebrew/bin/whisper-cli',
      '/usr/local/bin/whisper-cli',
      '/opt/homebrew/bin/whisper_cli',
      '/usr/local/bin/whisper_cli',
      '/tmp/whisper.cpp/build/bin/whisper-cli',
    ];
  }
  final userProfile = ambiente['USERPROFILE']?.trim() ?? '';
  final localAppData = ambiente['LOCALAPPDATA']?.trim() ?? '';
  final programFiles = ambiente['ProgramFiles']?.trim() ?? r'C:\Program Files';
  final raizes = <String>[
    if (userProfile.isNotEmpty) userProfile,
    if (localAppData.isNotEmpty) localAppData,
    programFiles,
  ];
  final dirs = <String>[
    for (final raiz in raizes) ...[
      '$raiz\\scoop\\shims',
      '$raiz\\whisper.cpp\\build\\bin\\Release',
      '$raiz\\whisper.cpp\\build\\bin\\Debug',
    ],
    if (localAppData.isNotEmpty) '$localAppData\\Programs\\whisper.cpp',
    if (localAppData.isNotEmpty) '$localAppData\\Microsoft\\WinGet\\Links',
    r'C:\ProgramData\chocolatey\bin',
    r'C:\whisper.cpp\build\bin\Release',
    r'C:\whisper.cpp\build\bin\Debug',
  ];
  return <String>[
    for (final dir in dirs) ...[
      '$dir\\whisper-cli.exe',
      '$dir\\whisper_cli.exe',
    ],
  ];
}

/// Encontra o `whisper-cli` (ou `whisper_cli`) instalado no host.
///
/// Ordem: `WHISPER_CLI` explícito → diretórios do `PATH` → caminhos comuns
/// (Homebrew/build antigo; no Windows Scoop/winget/Chocolatey/build local).
/// O app de desktop aberto pelo Finder/dock ou por atalho não herda o `PATH`
/// completo do shell; por isso os caminhos comuns entram depois do `PATH` e
/// antes de desistir. No Windows o binário é `.exe` e os nomes incluem
/// `whisper-cli.exe` e `whisper_cli.exe`; no Unix, `whisper-cli` e
/// `whisper_cli`. Função pura (com `windows` injetável) para os testes provarem
/// os dois sistemas.
String? encontrarWhisperCli({
  Map<String, String>? ambiente,
  List<String>? caminhosComuns,
  bool Function(String)? existe,
  bool? windows,
}) {
  final ehWindows = windows ?? Platform.isWindows;
  final env = ambiente ?? Platform.environment;
  final arquivoExiste =
      existe ?? (String caminho) => File(caminho).existsSync();
  final separador = ehWindows ? ';' : ':';
  final separadorDePasta = ehWindows ? '\\' : '/';
  final nomes = ehWindows
      ? const <String>['whisper-cli.exe', 'whisper_cli.exe']
      : nomesDoWhisperCli;
  final candidatos = <String>[];
  final direto = env['WHISPER_CLI']?.trim().replaceAll('"', '');
  if (direto != null && direto.isNotEmpty) candidatos.add(direto);
  final path = env['PATH'] ?? '';
  for (final pasta in path.split(separador)) {
    final limpa = pasta.trim().replaceAll('"', '');
    if (limpa.isEmpty) continue;
    for (final nome in nomes) {
      final terminaComSeparador =
          limpa.endsWith('/') || limpa.endsWith('\\');
      candidatos.add(
        terminaComSeparador ? '$limpa$nome' : '$limpa$separadorDePasta$nome',
      );
    }
  }
  final comuns =
      caminhosComuns ??
      caminhosComunsDoWhisperNoSistema(windows: ehWindows, ambiente: env);
  candidatos.addAll(comuns);
  for (final candidato in candidatos) {
    if (arquivoExiste(candidato)) return candidato;
  }
  return null;
}

/// O caminho resolvido agora (ou `null` quando nenhum `whisper-cli` está
/// instalado). Mantido como getter para a tela e o runbook não fixarem um só
/// caminho.
String? get caminhoWhisper => encontrarWhisperCli();

/// O modelo do usuário **não é empacotado** (F4.3) e vive na pasta de dados do
/// app — `~/.kentron/whisper/` no Unix, `%APPDATA%\kentron\whisper` no Windows,
/// o diretório privado no mobile. Antes era `/tmp/whisper.cpp/models/`, que o
/// sistema apaga (foi o `Exception: modelo não encontrado` do uso real).
String get caminhoModeloPadrao => '${raizDoApp()}/whisper/ggml-small-q5_1.bin';

/// A transcrição experimental é **de desktop**: o `whisper-cli` é um binário do
/// host, não roda no mobile. No web, `dart:io` nem existe.
bool ehPlataformaDesktop() =>
    !kIsWeb && (Platform.isMacOS || Platform.isLinux || Platform.isWindows);

/// O modelo **instalado no disco** (o primeiro `ggml-*.bin` da pasta), para a
/// transcrição usar o que o usuário escolheu — sem perguntar à ponte.
String? modeloInstaladoNoDisco() {
  final pasta = Directory('${raizDoApp()}/whisper');
  if (!pasta.existsSync()) return null;
  final arquivos =
      pasta
          .listSync()
          .whereType<File>()
          .map((f) => f.path)
          .where((p) => p.endsWith('.bin'))
          .toList()
        ..sort();
  return arquivos.isEmpty ? null : arquivos.first;
}

/// A transcrição está pronta: **binário e modelo** presentes.
///
/// Antes a checagem só olhava o binário; com o modelo ausente o botão ligava e
/// estourava em `Exception` no clique. Agora a tela mostra o motivo e oferece o
/// download.
bool whisperDisponivel([String? caminhoBinario, String? caminhoModelo]) {
  final binario = caminhoBinario ?? encontrarWhisperCli();
  if (binario == null) return false;
  return File(binario).existsSync() &&
      File(caminhoModelo ?? caminhoModeloPadrao).existsSync();
}

/// Falta só o modelo (o binário está lá) — é o caso que oferece o download.
bool faltaModeloWhisper() =>
    encontrarWhisperCli() != null &&
    !File(caminhoModeloPadrao).existsSync();

/// Monta os argumentos do `whisper-cli` com os caminhos **em forma absoluta**.
///
/// O valor de `-m`/`-f` começando com `-` seria lido como **flag** pelo getopt
/// do whisper.cpp (injeção de argumento — o radar de segurança do pre-push
/// apontou). Um caminho absoluto nunca começa com `-`; o que vem do seletor de
/// arquivo já é absoluto, e o relativo é resolvido contra o diretório corrente.
/// Existe como função pura para o teste provar o **sentido negativo**.
List<String> argumentosDoWhisper(
  String caminhoAudio,
  String caminhoModelo, {
  String lingua = 'pt',
}) {
  final audio = File(caminhoAudio).absolute.path;
  final modelo = File(caminhoModelo).absolute.path;
  // `-sns` (suppress non-speech) é **obrigatório** em voz cantada: sem ele o
  // modelo devolve `[música] [música] …` (medido, não hipótese — nota §2).
  //
  // **Sem `-nt`**: medido em 2026-12-06 no JSON (`-ojf`), o `-nt` (no
  // timestamps) deixa **todos os offsets iguais** ao início do trecho — o
  // timestamp que a cifra precisa some. O texto vem do JSON, não do stdout.
  //
  // **`-mc 0`** (sem o texto anterior como contexto): é o que corta o laço de
  // alucinação. Medido em 2026-12-21 em 3 gravações reais, com os argumentos
  // do app: uma frase que voltava 423× passou a 6×, outra 49× a 4×, e a
  // terceira 13× a 5× (o texto muda; não há verdade de letra para comparar).
  return <String>[
    '-m', modelo, '-f', audio, '-l', lingua, '-np', '-sns', '-mc', '0', //
  ];
}

const List<String> linguagensDaTranscricao = <String>['pt', 'en', 'es'];

/// O texto transcrito **e** as palavras com o segundo em que foram cantadas.
typedef ResultadoTranscricao = ({String texto, List<PalavraTempo> palavras});

/// Roda **um passe por idioma** (pt/en/es) e escolhe pelo **p_min** do último
/// segmento — o `-l auto`/`-l en` erra a 08 (0,056 → 0,306) e acerta a 11
/// (0,265 → 0,235); o p_min escolhe por música (medido 2026-12-08).
///
/// O texto devolvido é **ponto de partida**, nunca letra final: a conferência
/// humana é obrigatória antes de qualquer uso (termo §7.6). Erros são legíveis
/// e falham em voz alta, sem silêncio.
///
/// Com `-ojf` o whisper grava o JSON com **os tokens e os offsets**; o parser
/// junta os subtokens em palavras e devolve o segundo de cada uma — é o que
/// permite a cifra alinhar a letra ao que se canta (2026-12-06).
Future<ResultadoTranscricao> transcreverComWhisper(
  String caminhoAudio, {
  String? caminhoWhisper,
  String? caminhoModelo,
}) async {
  final resolvido = caminhoWhisper != null
      ? File(caminhoWhisper).absolute.path
      : encontrarWhisperCli();
  if (resolvido == null) {
    throw Exception(
      'whisper-cli/whisper_cli não encontrado no PATH nem nos caminhos comuns',
    );
  }
  final binario = resolvido;
  final modelo = File(
    caminhoModelo ?? modeloInstaladoNoDisco() ?? caminhoModeloPadrao,
  ).absolute.path;
  final audio = File(caminhoAudio).absolute.path;
  if (!File(binario).existsSync()) {
    throw Exception('whisper-cli não encontrado em $binario');
  }
  if (!File(modelo).existsSync()) {
    throw Exception('modelo não encontrado em $modelo');
  }
  if (!File(audio).existsSync()) {
    throw Exception('áudio não encontrado em $audio');
  }
  final pasta = Directory.systemTemp.createTempSync('kentron-whisper-');
  try {
    var melhorTexto = '';
    var melhoresPalavras = <PalavraTempo>[];
    var melhorP = -1.0;
    for (final lingua in linguagensDaTranscricao) {
      final saida = File('${pasta.path}/transcricao_$lingua');
      final resultado = await Process.run(binario, <String>[
        ...argumentosDoWhisper(caminhoAudio, modelo, lingua: lingua),
        '-oj',
        '-ojf',
        '-of',
        saida.path,
      ]);
      if (resultado.exitCode != 0) {
        final stderr = resultado.stderr.toString().trim();
        throw Exception(
          'whisper-cli falhou em $lingua (${resultado.exitCode})'
          '${stderr.isEmpty ? '' : ': $stderr'}',
        );
      }
      final stdoutTexto = resultado.stdout.toString().trim();
      final json = File('${saida.path}.json');
      var texto = stdoutTexto;
      var palavras = <PalavraTempo>[];
      var pMin = 0.0;
      if (json.existsSync()) {
        final conteudo = json.readAsStringSync();
        final doJson = textoDoJsonDoWhisper(conteudo);
        if (doJson.isNotEmpty) texto = doJson;
        palavras = palavrasDoJsonDoWhisper(conteudo);
        pMin = pMinimoDoJsonDoWhisper(conteudo);
      }
      // Ties ficam com o primeiro (pt): o laço só troca com p_min maior.
      if (pMin > melhorP) {
        melhorP = pMin;
        melhorTexto = texto;
        melhoresPalavras = palavras;
      }
    }
    return (texto: melhorTexto, palavras: melhoresPalavras);
  } finally {
    if (pasta.existsSync()) pasta.deleteSync(recursive: true);
  }
}

/// O texto cantado, **sem os carimbos de tempo** que o stdout traria.
String textoDoJsonDoWhisper(String textoJson) {
  final Object? lido;
  try {
    lido = jsonDecode(textoJson);
  } on FormatException {
    return '';
  }
  if (lido is! Map<String, dynamic>) return '';
  final segmentos = lido['transcription'];
  if (segmentos is! List) return '';
  final partes = <String>[];
  for (final segmento in segmentos) {
    if (segmento is! Map<String, dynamic>) continue;
    final texto = segmento['text'];
    if (texto is String && texto.trim().isNotEmpty) partes.add(texto.trim());
  }
  return partes.join(' ').trim();
}

/// O menor `p` entre os tokens do **último segmento com texto** — o critério
/// que escolhe o idioma por música (2026-12-08: 08→pt, 0,497 × 0,132; 11→en,
/// 0,254 × 0,093). JSON inválido ou sem `p` devolve 0, e o primeiro idioma
/// (pt) vence no empate.
double pMinimoDoJsonDoWhisper(String textoJson) {
  final Object? lido;
  try {
    lido = jsonDecode(textoJson);
  } on FormatException {
    return 0.0;
  }
  if (lido is! Map<String, dynamic>) return 0.0;
  final segmentos = lido['transcription'];
  if (segmentos is! List) return 0.0;
  Map<String, dynamic>? ultimo;
  for (final segmento in segmentos) {
    if (segmento is! Map<String, dynamic>) continue;
    final texto = segmento['text'];
    if (texto is String && texto.trim().isNotEmpty) ultimo = segmento;
  }
  if (ultimo == null) return 0.0;
  final tokens = ultimo['tokens'];
  if (tokens is! List) return 0.0;
  var minimo = double.infinity;
  for (final token in tokens) {
    if (token is! Map<String, dynamic>) continue;
    final bruto = token['text'];
    if (bruto is! String || bruto.isEmpty || bruto.startsWith('[')) continue;
    final p = token['p'];
    if (p is! num) continue;
    if (p.toDouble() < minimo) minimo = p.toDouble();
  }
  return minimo.isFinite ? minimo : 0.0;
}

/// Junta os tokens do JSON do whisper (`-ojf`) em **palavras com tempo**.
///
/// No whisper cada palavra começa com um token que traz o espaço (`" E"`);
/// pontuação e subtokens continuam a palavra. Tokens especiais (`[_EOT_]`,
/// `[_BEG_]`) e offsets negativos ficam de fora. Os offsets do JSON são em ms.
List<PalavraTempo> palavrasDoJsonDoWhisper(String textoJson) {
  final Object? lido;
  try {
    lido = jsonDecode(textoJson);
  } on FormatException {
    return const <PalavraTempo>[];
  }
  if (lido is! Map<String, dynamic>) return const <PalavraTempo>[];
  final segmentos = lido['transcription'];
  if (segmentos is! List) return const <PalavraTempo>[];

  final palavras = <PalavraTempo>[];
  for (final segmento in segmentos) {
    if (segmento is! Map<String, dynamic>) continue;
    final tokens = segmento['tokens'];
    if (tokens is! List) continue;
    String? atual;
    var inicio = 0.0;
    var fim = 0.0;
    void fechar() {
      final limpa = atual?.trim() ?? '';
      if (limpa.isNotEmpty) {
        palavras.add(
          PalavraTempo(
            texto: limpa,
            inicioS: inicio / 1000.0,
            fimS: fim / 1000.0,
          ),
        );
      }
      atual = null;
    }

    for (final token in tokens) {
      if (token is! Map<String, dynamic>) continue;
      final bruto = token['text'];
      if (bruto is! String || bruto.isEmpty || bruto.startsWith('[')) continue;
      final offsets = token['offsets'];
      if (offsets is! Map) continue;
      final de = (offsets['from'] as num?)?.toDouble() ?? -1;
      final ate = (offsets['to'] as num?)?.toDouble() ?? -1;
      if (de < 0 || ate < 0) continue;
      if (bruto.startsWith(' ')) {
        fechar();
        atual = bruto.trim();
        inicio = de;
        fim = ate;
      } else {
        atual = '${atual ?? ''}$bruto';
        fim = ate;
      }
    }
    fechar();
  }
  return palavras;
}
