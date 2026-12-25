import 'perfil_vocal.dart';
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
/// Candidato medido para `-tp` (temperatura do prompt): melhor braço em
/// 17 músicas (0,847 → 0,796) e 3/3 fora da amostra. Ainda **não é padrão**:
/// o default fica com o dono; o parâmetro existe para medir e para a tela
/// decidir depois (E-008 F1).
const double temperaturaDePromptCandidata = 0.4;

List<String> argumentosDoWhisper(
  String caminhoAudio,
  String caminhoModelo, {
  String lingua = 'pt',
  double? temperaturaDePrompt,
}) {
  if (temperaturaDePrompt != null &&
      (!temperaturaDePrompt.isFinite ||
          temperaturaDePrompt < 0 ||
          temperaturaDePrompt > 1)) {
    throw ArgumentError.value(
      temperaturaDePrompt,
      'temperaturaDePrompt',
      'precisa ser um número entre 0 e 1',
    );
  }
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
    if (temperaturaDePrompt != null) ...<String>[
      '-tp',
      // `-0.0` é igual a zero mas o `toString` começa com `-`; normaliza para
      // o argv nunca carregar um token com cara de flag.
      '${temperaturaDePrompt == 0 ? 0.0 : temperaturaDePrompt}',
    ],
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
  PerfilVocal? perfilVocal,
  double? temperaturaDePrompt,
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
    String? melhorJson;
    String? melhorLingua;
    for (final lingua in linguagensDaTranscricao) {
      final saida = File('${pasta.path}/transcricao_$lingua');
      final resultado = await Process.run(binario, <String>[
        ...argumentosDoWhisper(
          caminhoAudio,
          modelo,
          lingua: lingua,
          temperaturaDePrompt: temperaturaDePrompt,
        ),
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
      String? bruto;
      if (json.existsSync()) {
        // O idioma se decide **antes** do reparo e sobre o JSON já sem
        // créditos: refazer janelas nas três línguas custava 3× o trabalho
        // (medido: 120–170 s por faixa contra 30–40 s sem reparo), e duas
        // delas perdem.
        bruto = json.readAsStringSync();
        final limpo = removerAlucinacoesDoJson(bruto, perfil: perfilVocal);
        final doJson = textoDoJsonDoWhisper(limpo);
        if (doJson.isNotEmpty) texto = doJson;
        palavras = palavrasDoJsonDoWhisper(limpo);
        pMin = pMedioDoJsonDoWhisper(limpo);
      }
      // Ties ficam com o primeiro (pt): o laço só troca com p_min maior.
      if (pMin > melhorP) {
        melhorP = pMin;
        melhorTexto = texto;
        melhoresPalavras = palavras;
        melhorJson = bruto;
        melhorLingua = lingua;
      }
    }
    // Só o idioma vencedor tem as janelas suspeitas refeitas.
    if (melhorJson != null && melhorLingua != null) {
      final conteudo = await repararJanelasDoWhisper(
        binario: binario,
        modelo: modelo,
        audio: audio,
        lingua: melhorLingua,
        textoJson: melhorJson,
        pasta: pasta.path,
        perfil: perfilVocal,
        temperaturaDePrompt: temperaturaDePrompt,
      );
      final doJson = textoDoJsonDoWhisper(conteudo);
      if (doJson.isNotEmpty) melhorTexto = doJson;
      melhoresPalavras = palavrasDoJsonDoWhisper(conteudo);
    }
    return (texto: melhorTexto, palavras: melhoresPalavras);
  } finally {
    if (pasta.existsSync()) pasta.deleteSync(recursive: true);
  }
}

/// Frases que o Whisper **inventa** onde não há fala — créditos de legenda do
/// próprio treino (medido em 2026-12-22 em 9 gravações: "A CIDADE NO BRASIL" na
/// introdução e "Legenda por …"/"Transcrição e Legendas …" no fim). Um segmento
/// curto que contém uma delas **nunca** é letra: é descartado.
const List<String> frasesDeCreditoAlucinadas = <String>[
  'cidade no brasil',
  'sonia ruberti',
  'transcricao e legendas',
  'legenda por',
  'legendas por',
  'legendas pela comunidade',
  'amara org',
  'obrigado por assistir',
  'inscreva se no canal',
  'subtitles by',
];

/// Minúsculas, sem acento e sem pontuação — só o que a comparação precisa.
String _normalizarParaComparar(String texto) {
  const de = 'áàâãäéèêëíìîïóòôõöúùûüç';
  const para = 'aaaaaeeeeiiiiooooouuuuc';
  final b = StringBuffer();
  for (final c in texto.toLowerCase().runes) {
    final ch = String.fromCharCode(c);
    final i = de.indexOf(ch);
    b.write(i >= 0 ? para[i] : ch);
  }
  return b
      .toString()
      .replaceAll(RegExp(r'[^a-z0-9\s]'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
}

/// Um trecho de até 8 palavras que carrega um crédito inventado.
///
/// O limite de palavras protege a letra de uma música que, por acaso, diga
/// "legenda": só segmento **curto** é tratado como crédito.
bool ehCreditoAlucinado(String texto) {
  final n = _normalizarParaComparar(texto);
  if (n.isEmpty) return false;
  if (n.split(' ').length > 8) return false;
  return frasesDeCreditoAlucinadas.any(n.contains);
}

/// Um intervalo do áudio, em milissegundos, que a transcrição não tem como
/// confiar.
typedef JanelaSuspeita = ({int deMs, int ateMs});

/// Sem o perfil vocal, só se desconfia do segmento **muito** longo e quase
/// vazio (a regra de 2026-12-22): 20 s ou mais com até 6 palavras.
const int janelaLongaMs = 20000;
const int palavrasDeJanelaEsparsa = 6;

/// Sem o perfil, 12 s ou mais com menos de meia palavra por segundo também.
const int janelaMediaMs = 12000;
const double densidadeSemPerfil = 0.5;

/// **Janela variável** (2026-12-22): com o perfil vocal sabendo que há voz, o
/// segmento a partir de 6 s é suspeito quando rende menos de 0,8 palavra por
/// segundo — canto real fica em 1,5–3; as janelas engolidas, em 0,1–0,7.
const int janelaMinimaMs = 6000;
const double densidadeMinimaDePalavras = 0.8;

/// Um **buraco** entre segmentos (nada transcrito) de 6 s ou mais, onde o
/// perfil diz que há voz, também é janela suspeita.
const int lacunaMinimaMs = 6000;
const double vozMinimaNaLacuna = 0.3;

List<Map<String, dynamic>> _segmentosDoJson(Object? lido) {
  if (lido is! Map<String, dynamic>) return <Map<String, dynamic>>[];
  final segmentos = lido['transcription'];
  if (segmentos is! List) return <Map<String, dynamic>>[];
  return <Map<String, dynamic>>[
    for (final seg in segmentos)
      if (seg is Map<String, dynamic>) seg,
  ];
}

({int de, int ate})? _intervaloDoSegmento(Map<String, dynamic> seg) {
  final off = seg['offsets'];
  if (off is! Map<String, dynamic>) return null;
  final de = off['from'];
  final ate = off['to'];
  if (de is! num || ate is! num) return null;
  return (de: de.toInt(), ate: ate.toInt());
}

int _palavrasDoSegmento(Map<String, dynamic> seg) {
  final t = seg['text'];
  if (t is! String) return 0;
  final n = t.trim();
  return n.isEmpty ? 0 : n.split(RegExp(r'\s+')).length;
}

/// Palavras que **contam como canto**: um segmento de 6 palavras ou mais com
/// menos de 40% de palavras distintas é um **laço** do decodificador ("o que é
/// que é que é que é…", medido em 2026-12-22) e vale zero — senão o reparo
/// trocaria a janela perdida por um laço "com mais palavras".
int _palavrasUteisDoSegmento(Map<String, dynamic> seg) {
  final t = seg['text'];
  if (t is! String) return 0;
  final n = _normalizarParaComparar(t);
  if (n.isEmpty) return 0;
  final palavras = n.split(' ');
  if (palavras.length >= 6 && palavras.toSet().length / palavras.length < 0.4) {
    return 0;
  }
  return palavras.length;
}

/// Onde a transcrição tem de ser **refeita**: o segmento é um crédito inventado,
/// rende pouco para o tempo que ocupa, ou há um buraco com voz.
///
/// Causa medida (2026-12-22): quando o Whisper emite um crédito numa janela
/// **com voz**, a janela inteira some — 30 s de canto viraram quatro palavras.
/// Transcrever só aquele trecho recupera o que foi cantado.
///
/// Com [perfil] o detector **sabe onde há voz**: não perde tempo refazendo
/// introdução instrumental (o crédito dali apenas sai) e enxerga janelas
/// engolidas menores que 20 s, inclusive buracos sem segmento algum.
List<JanelaSuspeita> janelasSuspeitasDoJson(
  String textoJson, {
  PerfilVocal? perfil,
}) {
  final Object? lido;
  try {
    lido = jsonDecode(textoJson);
  } on FormatException {
    return <JanelaSuspeita>[];
  }
  final segs = <({int de, int ate, String texto, int palavras})>[];
  for (final seg in _segmentosDoJson(lido)) {
    final iv = _intervaloDoSegmento(seg);
    if (iv == null) continue;
    segs.add((
      de: iv.de,
      ate: iv.ate,
      texto: seg['text'] is String ? seg['text'] as String : '',
      palavras: _palavrasUteisDoSegmento(seg),
    ));
  }
  segs.sort((a, b) => a.de.compareTo(b.de));
  final janelas = <JanelaSuspeita>[];
  void marcar(int de, int ate) {
    if (perfil != null && !perfil.temVoz(de, ate)) return;
    janelas.add((deMs: de, ateMs: ate));
  }

  var fimAnterior = 0;
  for (final s in segs) {
    final dur = s.ate - s.de;
    final credito = ehCreditoAlucinado(s.texto);
    final bool esparso;
    if (perfil == null) {
      esparso =
          (dur >= janelaLongaMs && s.palavras <= palavrasDeJanelaEsparsa) ||
          (dur >= janelaMediaMs &&
              s.palavras < dur / 1000 * densidadeSemPerfil);
    } else {
      esparso =
          dur >= janelaMinimaMs &&
          s.palavras < dur / 1000 * densidadeMinimaDePalavras;
    }
    if (perfil != null &&
        s.de - fimAnterior >= lacunaMinimaMs &&
        perfil.vozEm(fimAnterior, s.de) >= vozMinimaNaLacuna) {
      janelas.add((deMs: fimAnterior, ateMs: s.de));
    }
    if (credito || esparso) marcar(s.de, s.ate);
    if (s.ate > fimAnterior) fimAnterior = s.ate;
  }
  return janelas;
}

/// Aplica ao JSON do whisper o que a segunda leitura trouxe.
///
/// - Crédito inventado **sempre sai** (com ou sem reparo).
/// - Janela esparsa só é trocada se o reparo trouxe **mais palavras** que o
///   original; senão o original fica (nunca se perde texto por reparar).
/// - O reparo nunca devolve crédito.
String aplicarReparosAoJsonDoWhisper(
  String textoJson,
  Map<JanelaSuspeita, String> reparos,
) {
  final Object? lido;
  try {
    lido = jsonDecode(textoJson);
  } on FormatException {
    return textoJson;
  }
  if (lido is! Map<String, dynamic>) return textoJson;
  final originais = _segmentosDoJson(lido);
  final saida = <Map<String, dynamic>>[];
  final substituidas = <JanelaSuspeita>{};

  for (final entrada in reparos.entries) {
    final janela = entrada.key;
    final novos = <Map<String, dynamic>>[];
    Object? doReparo;
    try {
      doReparo = jsonDecode(entrada.value);
    } on FormatException {
      continue;
    }
    for (final seg in _segmentosDoJson(doReparo)) {
      final iv = _intervaloDoSegmento(seg);
      if (iv == null) continue;
      final texto = seg['text'] is String ? (seg['text'] as String).trim() : '';
      if (texto.isEmpty || ehCreditoAlucinado(texto)) continue;
      // O reparo começa um segundo antes da janela e o Whisper alinha o
      // primeiro segmento por conta própria: aceita o que **toca** a janela...
      if (iv.ate <= janela.deMs - 500 || iv.de >= janela.ateMs + 1500) continue;
      // ...mas nunca duplica um segmento bom que o original já tinha fora dela.
      var duplica = false;
      for (final o in originais) {
        final ov = _intervaloDoSegmento(o);
        if (ov == null) continue;
        if (ov.de >= janela.deMs && ov.ate <= janela.ateMs) continue;
        final ot = o['text'] is String ? o['text'] as String : '';
        if (ehCreditoAlucinado(ot)) continue;
        final cruzado = (iv.ate < ov.ate ? iv.ate : ov.ate) -
            (iv.de > ov.de ? iv.de : ov.de);
        if (cruzado > (iv.ate - iv.de) ~/ 2) duplica = true;
      }
      if (duplica) continue;
      novos.add(seg);
    }
    final palavrasNovas = novos.fold<int>(
      0,
      (n, s) => n + _palavrasUteisDoSegmento(s),
    );
    var palavrasAntigas = 0;
    var tinhaCredito = false;
    for (final seg in originais) {
      final iv = _intervaloDoSegmento(seg);
      if (iv == null) continue;
      if (iv.de >= janela.deMs && iv.ate <= janela.ateMs) {
        final texto = seg['text'] is String ? seg['text'] as String : '';
        if (!ehCreditoAlucinado(texto)) {
          palavrasAntigas += _palavrasUteisDoSegmento(seg);
        } else {
          tinhaCredito = true;
        }
      }
    }
    // Janela engolida por crédito, ou buraco sem nada, aceita qualquer ganho.
    // Janela que **já tinha canto** só troca por ganho claro (50% e 4 palavras):
    // medido em 2026-12-22, trocar por +2 ou +3 palavras só somava ruído e
    // custava 3 pontos de precisão.
    final aceita = (tinhaCredito || palavrasAntigas == 0)
        ? palavrasNovas > palavrasAntigas
        : palavrasNovas >= palavrasAntigas * 1.5 &&
              palavrasNovas >= palavrasAntigas + 4;
    if (aceita) {
      substituidas.add(janela);
      saida.addAll(novos);
    }
  }

  for (final seg in originais) {
    final iv = _intervaloDoSegmento(seg);
    final texto = seg['text'] is String ? seg['text'] as String : '';
    if (ehCreditoAlucinado(texto)) continue;
    final dentro = iv != null &&
        substituidas.any((j) => iv.de >= j.deMs && iv.ate <= j.ateMs);
    if (dentro) continue;
    saida.add(seg);
  }
  saida.sort((a, b) {
    final ia = _intervaloDoSegmento(a)?.de ?? 0;
    final ib = _intervaloDoSegmento(b)?.de ?? 0;
    return ia.compareTo(ib);
  });
  return jsonEncode(<String, dynamic>{...lido, 'transcription': saida});
}

/// Quantas janelas suspeitas se refazem por rodada, quantas rodadas, e o teto
/// de execuções do whisper gastas com reparo (o custo é do app).
const int maximoDeReparosPorTranscricao = 8;
const int maximoDeRodadasDeReparo = 2;
const int maximoDeExecucoesDeReparo = 30;

/// A **escada** da autocorreção: tamanhos de janela (ms) tentados em ordem. O
/// 0 é a janela suspeita inteira; se ela continuar rala, é refeita em pedaços
/// de 15 s e depois de 8 s — a grade de 30 s do Whisper cai em outro lugar, e o
/// decodificador que se perdeu num pedaço grande acerta o pequeno.
const List<int> escadaDeJanelaDoReparo = <int>[0, 15000, 8000];

/// Divide [janela] em pedaços de [tamanhoMs]. Tamanho 0 (ou maior que a
/// janela) devolve a própria janela.
List<JanelaSuspeita> dividirJanela(JanelaSuspeita janela, int tamanhoMs) {
  final dur = janela.ateMs - janela.deMs;
  if (tamanhoMs <= 0 || tamanhoMs >= dur) return <JanelaSuspeita>[janela];
  final pedacos = <JanelaSuspeita>[];
  for (var de = janela.deMs; de < janela.ateMs; de += tamanhoMs) {
    final ate = de + tamanhoMs;
    // Um resto curto demais gruda no pedaço anterior.
    if (janela.ateMs - ate < tamanhoMs ~/ 2) {
      pedacos.add((deMs: de, ateMs: janela.ateMs));
      break;
    }
    pedacos.add((deMs: de, ateMs: ate));
  }
  return pedacos;
}

/// Fica só com o que o pedaço **pode** ter ouvido. O `-d` do whisper-cli não
/// limita o segmento: medido em 2026-12-22, um pedaço de 15 s devolveu um
/// segmento de 30 s (um laço) que atravessava o pedaço vizinho e, na junção,
/// ganhava do texto bom por ter mais palavras. Segmento que termina mais de 2 s
/// depois do pedaço, ou começa mais de 1 s antes, sai.
String recortarJsonAoPedaco(String textoJson, JanelaSuspeita pedaco) {
  final Object? lido;
  try {
    lido = jsonDecode(textoJson);
  } on FormatException {
    return textoJson;
  }
  if (lido is! Map<String, dynamic>) return textoJson;
  final dentro = <Map<String, dynamic>>[];
  for (final seg in _segmentosDoJson(lido)) {
    final iv = _intervaloDoSegmento(seg);
    if (iv == null) continue;
    if (iv.ate > pedaco.ateMs + 2000 || iv.de < pedaco.deMs - 1000) continue;
    dentro.add(seg);
  }
  return jsonEncode(<String, dynamic>{...lido, 'transcription': dentro});
}

/// Junta o JSON de vários pedaços numa única leitura, sem duplicar o trecho
/// que dois pedaços repetem (a sobreposição de 1 s): fica o segmento com mais
/// palavras.
String juntarJsonsDoWhisper(List<String> jsons) {
  final todos = <Map<String, dynamic>>[];
  for (final texto in jsons) {
    try {
      todos.addAll(_segmentosDoJson(jsonDecode(texto)));
    } on FormatException {
      continue;
    }
  }
  final mantidos = <Map<String, dynamic>>[];
  for (final seg in todos) {
    final iv = _intervaloDoSegmento(seg);
    if (iv == null) continue;
    var repetido = -1;
    for (var i = 0; i < mantidos.length; i++) {
      final m = _intervaloDoSegmento(mantidos[i])!;
      final cruzado =
          (iv.ate < m.ate ? iv.ate : m.ate) - (iv.de > m.de ? iv.de : m.de);
      final menor = (iv.ate - iv.de) < (m.ate - m.de)
          ? iv.ate - iv.de
          : m.ate - m.de;
      if (menor > 0 && cruzado > menor ~/ 2) {
        repetido = i;
        break;
      }
    }
    if (repetido < 0) {
      mantidos.add(seg);
    } else if (_palavrasUteisDoSegmento(seg) >
        _palavrasUteisDoSegmento(mantidos[repetido])) {
      mantidos[repetido] = seg;
    }
  }
  mantidos.sort(
    (a, b) => _intervaloDoSegmento(a)!.de.compareTo(_intervaloDoSegmento(b)!.de),
  );
  return jsonEncode(<String, dynamic>{'transcription': mantidos});
}

/// Palavras de canto (sem crédito) que um JSON traz.
int palavrasDeCantoDoJson(String textoJson) {
  try {
    var n = 0;
    for (final seg in _segmentosDoJson(jsonDecode(textoJson))) {
      final t = seg['text'] is String ? seg['text'] as String : '';
      if (!ehCreditoAlucinado(t)) n += _palavrasUteisDoSegmento(seg);
    }
    return n;
  } on FormatException {
    return 0;
  }
}

/// Frases de enchimento que o Whisper devolve onde **não há voz** (e só ali).
const List<String> frasesDeEnchimentoSemVoz = <String>[
  'musica',
  'music',
  'thank you',
  'thanks for watching',
  'obrigado',
  'obrigada',
  'gracias',
  'tchau',
  'bye',
  'aplausos',
  'applause',
];

/// O **detector de alucinação**: o que o Whisper escreveu onde o perfil vocal
/// diz que não há voz.
///
/// - Crédito inventado: sempre sai (com ou sem perfil).
/// - Segmento de até 4 palavras sobre um trecho **sem voz** (abaixo de 10% de
///   quadros válidos, o limiar do gate): sai — ali não havia o que ser dito. Letra de verdade
///   num trecho que o separador deu como vazio é rara e, sendo curta, o custo
///   do descarte é pequeno; o inverso (texto inventado na introdução) é o
///   defeito medido.
/// - Sem perfil, nada além do crédito é tocado.
String removerAlucinacoesDoJson(String textoJson, {PerfilVocal? perfil}) {
  final Object? lido;
  try {
    lido = jsonDecode(textoJson);
  } on FormatException {
    return textoJson;
  }
  if (lido is! Map<String, dynamic>) return textoJson;
  final saida = <Map<String, dynamic>>[];
  for (final seg in _segmentosDoJson(lido)) {
    final texto = seg['text'] is String ? seg['text'] as String : '';
    if (ehCreditoAlucinado(texto)) continue;
    final iv = _intervaloDoSegmento(seg);
    if (perfil != null && iv != null && _palavrasDoSegmento(seg) <= 4) {
      final n = _normalizarParaComparar(texto);
      final semVoz = perfil.vozEm(iv.de, iv.ate) < limiarDeVoz;
      if (semVoz && (n.isEmpty || frasesDeEnchimentoSemVoz.any(n.contains))) {
        continue;
      }
    }
    saida.add(seg);
  }
  return jsonEncode(<String, dynamic>{...lido, 'transcription': saida});
}

/// Refaz **só as janelas suspeitas** com o mesmo modelo e idioma, e devolve o
/// JSON já limpo.
///
/// A autocorreção tem três partes:
/// 1. **detecta** pelo perfil vocal (voz sem texto), pela densidade e pelos
///    créditos — a janela tem tamanho variável;
/// 2. **refaz em escada**: a janela inteira e, se ainda estiver rala, em
///    pedaços de 15 s e de 8 s, ficando com a leitura que mais palavras tem;
/// 3. **repete** a detecção sobre o resultado (até [maximoDeRodadasDeReparo]),
///    porque um reparo pode revelar outra janela rala.
///
/// Um reparo que falha não derruba a transcrição: o crédito sai e a janela
/// fica como estava. Trecho **sem voz** nunca é refeito.
Future<String> repararJanelasDoWhisper({
  required String binario,
  required String modelo,
  required String audio,
  required String lingua,
  required String textoJson,
  required String pasta,
  PerfilVocal? perfil,
  double? temperaturaDePrompt,
}) async {
  var atual = textoJson;
  final tentadas = <JanelaSuspeita>{};
  var execucoes = 0;
  var i = 0;

  Future<String?> rodar(JanelaSuspeita pedaco) async {
    if (execucoes >= maximoDeExecucoesDeReparo) return null;
    if (perfil != null && !perfil.temVoz(pedaco.deMs, pedaco.ateMs)) {
      return null;
    }
    execucoes++;
    final de = pedaco.deMs > 500 ? pedaco.deMs - 500 : 0;
    final duracao = pedaco.ateMs - de + 500;
    final saida = '$pasta/reparo_${lingua}_${i++}';
    final r = await Process.run(binario, <String>[
      ...argumentosDoWhisper(
        audio,
        modelo,
        lingua: lingua,
        temperaturaDePrompt: temperaturaDePrompt,
      ),
      '-ot',
      '$de',
      '-d',
      '$duracao',
      '-oj',
      '-ojf',
      '-of',
      saida,
    ]);
    final arquivo = File('$saida.json');
    if (r.exitCode != 0 || !arquivo.existsSync()) return null;
    return recortarJsonAoPedaco(arquivo.readAsStringSync(), pedaco);
  }

  for (var rodada = 0; rodada < maximoDeRodadasDeReparo; rodada++) {
    final janelas = janelasSuspeitasDoJson(atual, perfil: perfil)
        .where((j) => !tentadas.contains(j))
        .take(maximoDeReparosPorTranscricao)
        .toList();
    if (janelas.isEmpty) break;
    final reparos = <JanelaSuspeita, String>{};
    for (final janela in janelas) {
      tentadas.add(janela);
      final segundos = (janela.ateMs - janela.deMs) / 1000;
      String? melhor;
      var melhoresPalavras = 0;
      for (final tamanho in escadaDeJanelaDoReparo) {
        final leituras = <String>[];
        for (final pedaco in dividirJanela(janela, tamanho)) {
          final lido = await rodar(pedaco);
          if (lido != null) leituras.add(lido);
        }
        if (leituras.isEmpty) continue;
        final juntado = leituras.length == 1
            ? leituras.first
            : juntarJsonsDoWhisper(leituras);
        final palavras = palavrasDeCantoDoJson(juntado);
        if (palavras > melhoresPalavras) {
          melhor = juntado;
          melhoresPalavras = palavras;
        }
        // Rendeu o que canto rende: a escada para.
        if (segundos > 0 &&
            melhoresPalavras / segundos >= densidadeMinimaDePalavras) {
          break;
        }
      }
      if (melhor != null) reparos[janela] = melhor;
    }
    atual = aplicarReparosAoJsonDoWhisper(atual, reparos);
  }
  return removerAlucinacoesDoJson(atual, perfil: perfil);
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

/// A **média** de `p` de todos os tokens de fala do texto — o critério que
/// escolhe o idioma por música desde 2026-12-22.
///
/// O critério anterior (o menor `p` do **último** segmento) olhava justamente o
/// fecho que o Whisper inventa ("Thank you.", "Gracias.", "Obrigado."): em 8
/// gravações reais ele errou o idioma em 5 (português saindo em espanhol e em
/// inglês); a média sobre o texto inteiro acertou 7 de 8. Chame sobre o JSON
/// **já limpo** de créditos inventados.
double pMedioDoJsonDoWhisper(String textoJson) {
  final Object? lido;
  try {
    lido = jsonDecode(textoJson);
  } on FormatException {
    return 0.0;
  }
  var soma = 0.0;
  var n = 0;
  for (final segmento in _segmentosDoJson(lido)) {
    final tokens = segmento['tokens'];
    if (tokens is! List) continue;
    for (final token in tokens) {
      if (token is! Map<String, dynamic>) continue;
      final bruto = token['text'];
      if (bruto is! String || bruto.isEmpty || bruto.startsWith('[')) continue;
      final p = token['p'];
      if (p is! num) continue;
      soma += p.toDouble();
      n++;
    }
  }
  return n == 0 ? 0.0 : soma / n;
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
