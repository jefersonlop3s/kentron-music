import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:kentron_app/src/stage/biblioteca_dir.dart';

/// O **`whisper-cli`** do host, no caminho do runbook. O dono constrói o
/// whisper.cpp **fora do repositório**; o app só o chama quando existe — nada de
/// modelo é empacotado (F4.3, termo §7.6).
const String caminhoWhisperPadrao = '/tmp/whisper.cpp/build/bin/whisper-cli';

/// O modelo do usuário **não é empacotado** (F4.3) e vive na pasta de dados do
/// app — `~/.kentron/whisper/` no Unix, `%APPDATA%\kentron\whisper` no Windows,
/// o diretório privado no mobile. Antes era `/tmp/whisper.cpp/models/`, que o
/// sistema apaga (foi o `Exception: modelo não encontrado` do uso real).
String get caminhoModeloPadrao =>
    '${raizDoApp()}/whisper/ggml-small-q5_1.bin';

/// A transcrição experimental é **de desktop**: o `whisper-cli` é um binário do
/// host, não roda no mobile. No web, `dart:io` nem existe.
bool ehPlataformaDesktop() =>
    !kIsWeb && (Platform.isMacOS || Platform.isLinux || Platform.isWindows);

/// O modelo **instalado no disco** (o primeiro `ggml-*.bin` da pasta), para a
/// transcrição usar o que o usuário escolheu — sem perguntar à ponte.
String? modeloInstaladoNoDisco() {
  final pasta = Directory('${raizDoApp()}/whisper');
  if (!pasta.existsSync()) return null;
  final arquivos = pasta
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
bool whisperDisponivel([String? caminhoBinario, String? caminhoModelo]) =>
    File(caminhoBinario ?? caminhoWhisperPadrao).existsSync() &&
    File(caminhoModelo ?? caminhoModeloPadrao).existsSync();

/// Falta só o modelo (o binário está lá) — é o caso que oferece o download.
bool faltaModeloWhisper() =>
    File(caminhoWhisperPadrao).existsSync() &&
    !File(caminhoModeloPadrao).existsSync();

/// Monta os argumentos do `whisper-cli` com os caminhos **em forma absoluta**.
///
/// O valor de `-m`/`-f` começando com `-` seria lido como **flag** pelo getopt
/// do whisper.cpp (injeção de argumento — o radar de segurança do pre-push
/// apontou). Um caminho absoluto nunca começa com `-`; o que vem do seletor de
/// arquivo já é absoluto, e o relativo é resolvido contra o diretório corrente.
/// Existe como função pura para o teste provar o **sentido negativo**.
List<String> argumentosDoWhisper(String caminhoAudio, String caminhoModelo) {
  final audio = File(caminhoAudio).absolute.path;
  final modelo = File(caminhoModelo).absolute.path;
  // `-sns` (suppress non-speech) é **obrigatório** em voz cantada: sem ele o
  // modelo devolve `[música] [música] …` (medido, não hipótese — nota §2).
  return <String>[
    '-m',
    modelo,
    '-f',
    audio,
    '-l',
    'pt',
    '-np',
    '-nt',
    '-sns',
  ];
}

/// Roda **um passe** de transcrição sobre o áudio como veio — o mix, não a voz
/// separada (a nota técnica mediu que separar a voz **não paga**; §4).
///
/// O texto devolvido é **ponto de partida**, nunca letra final: a conferência
/// humana é obrigatória antes de qualquer uso (termo §7.6). Erros são legíveis
/// e falham em voz alta, sem silêncio.
Future<String> transcreverComWhisper(
  String caminhoAudio, {
  String? caminhoWhisper,
  String? caminhoModelo,
}) async {
  final binario = File(caminhoWhisper ?? caminhoWhisperPadrao).absolute.path;
  final modelo =
      File(caminhoModelo ?? modeloInstaladoNoDisco() ?? caminhoModeloPadrao)
          .absolute
          .path;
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
  final resultado = await Process.run(binario, argumentosDoWhisper(
    caminhoAudio,
    modelo,
  ));
  if (resultado.exitCode != 0) {
    final stderr = resultado.stderr.toString().trim();
    throw Exception('whisper-cli falhou (${resultado.exitCode})'
        '${stderr.isEmpty ? '' : ': $stderr'}');
  }
  return resultado.stdout.toString().trim();
}
