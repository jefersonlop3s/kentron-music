import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:kentron_app/src/rust/bridge.dart'
    show CompassoResumo, ResumoAnalise;
import 'package:kentron_app/src/stage/biblioteca_dir.dart' show raizDoApp;
import 'package:kentron_app/src/stage/idioma.dart' show arquivoDeAjustes;

/// A chave, no `ajustes.json`, da opção "registrar minhas escolhas de compasso".
const String chaveDoRegistroDeCompasso = 'registro_de_compasso';

/// Versão do formato de cada linha do registro.
const int versaoDoRegistroDeCompasso = 1;

/// O registro local do par **o que o motor disse × o que o músico escolheu**
/// para o compasso.
///
/// **O que é:** um arquivo de linhas JSON (`feedback/compasso.jsonl`, na pasta
/// de dados do app), com **uma linha por escolha**: o resumo do compasso que a
/// tela mostrou (as batidas, o nome sugerido, as alternativas, a margem
/// numérica), a escolha, e se o músico **viu** a sugestão do motor antes de
/// escolher. Serve para calibrar a confiança do motor, mais adiante.
///
/// **O que ele NÃO é:** gabarito. É um anotador só, que pode se ancorar no que a
/// tela mostrou, com uma lista fixa de opções; o `viu_o_motor` existe para
/// separar a escolha feita **depois** de ver o motor (chip) da feita **antes**
/// (o seletor da etapa do arquivo). Não substitui o golden anotado de fora.
///
/// **Garantias:**
/// - **desligado por padrão** (opt-in), e lido a cada gravação, então desligar
///   vale na hora;
/// - **só neste aparelho**: nenhum código aqui abre soquete, e o arquivo não
///   entra no Backup nem na banda;
/// - **sem o nome do arquivo, o título nem o caminho**: só o hash do áudio
///   (o mesmo da análise salva), para saber que duas linhas são da mesma música;
/// - **apagável** pelo usuário (Ajustes) e contável;
/// - o "automático" **não** gera linha: não escolher não é um rótulo.
File arquivoDoRegistroDeCompasso({String? raiz}) =>
    File('${raiz ?? raizDoApp()}/feedback/compasso.jsonl');

/// Lê a opção. **Desligada** por padrão: arquivo ausente, ilegível ou com a
/// chave em outro tipo devolve `false`.
Future<bool> carregarRegistroDeCompasso({String? raiz}) async {
  if (kIsWeb) return false;
  final arquivo = arquivoDeAjustes(raiz: raiz);
  if (!arquivo.existsSync()) return false;
  try {
    final json = jsonDecode(arquivo.readAsStringSync());
    if (json is! Map<String, dynamic>) return false;
    return json[chaveDoRegistroDeCompasso] == true;
  } on Object {
    return false;
  }
}

/// Grava a opção **preservando as outras chaves** do arquivo de ajustes.
Future<void> salvarRegistroDeCompasso(bool valor, {String? raiz}) async {
  if (kIsWeb) return;
  final arquivo = arquivoDeAjustes(raiz: raiz);
  Map<String, dynamic> json = <String, dynamic>{};
  if (arquivo.existsSync()) {
    try {
      final lido = jsonDecode(arquivo.readAsStringSync());
      if (lido is Map<String, dynamic>) json = lido;
    } on Object {
      // arquivo corrompido: a gravação recomeça o mapa, sem derrubar o app
    }
  }
  json[chaveDoRegistroDeCompasso] = valor;
  arquivo.parent.createSync(recursive: true);
  arquivo.writeAsStringSync(const JsonEncoder.withIndent('  ').convert(json));
}

/// A linha do registro, como vai para o arquivo.
Map<String, Object?> linhaDoRegistroDeCompasso({
  required String audio,
  required CompassoResumo motor,
  required String escolha,
  required bool viuOMotor,
  required DateTime agora,
}) => <String, Object?>{
  'v': versaoDoRegistroDeCompasso,
  'em': agora.toUtc().toIso8601String(),
  'audio': audio,
  'escolha': escolha,
  'viu_o_motor': viuOMotor,
  'motor': <String, Object?>{
    'batidas': motor.batidas,
    'nome': motor.nomeSugerido,
    'alternativas': motor.alternativas,
    'confiavel': motor.confiavel,
    'margem': motor.margem,
    'confianca': motor.confianca,
    'margem_dobra': motor.margemDobra,
    'nivel_ambiguo': motor.nivelAmbiguoBatidas,
  },
};

/// Registra uma escolha **se a opção estiver ligada**. Devolve `true` só quando
/// escreveu uma linha.
///
/// - Opção desligada, web, `escolha` vazia ou `audio` vazio: não escreve.
/// - **A mesma escolha, da mesma música, pelo mesmo caminho, logo em seguida**
///   (regerar a cifra, tocar e destocar) não repete a linha: o registro conta
///   decisões, não toques.
/// - Falha de disco devolve `false` em vez de estourar: registrar é secundário
///   e **nunca** pode derrubar a geração da cifra.
Future<bool> registrarEscolhaDeCompasso({
  required String audio,
  required CompassoResumo motor,
  required String escolha,
  required bool viuOMotor,
  String? raiz,
  DateTime? agora,
}) async {
  if (kIsWeb || audio.isEmpty || escolha.isEmpty) return false;
  if (!await carregarRegistroDeCompasso(raiz: raiz)) return false;
  try {
    final arquivo = arquivoDoRegistroDeCompasso(raiz: raiz);
    final nova = linhaDoRegistroDeCompasso(
      audio: audio,
      motor: motor,
      escolha: escolha,
      viuOMotor: viuOMotor,
      agora: agora ?? DateTime.now(),
    );
    if (arquivo.existsSync()) {
      final linhas = arquivo
          .readAsLinesSync()
          .where((l) => l.trim().isNotEmpty)
          .toList();
      if (linhas.isNotEmpty) {
        try {
          final ultima = jsonDecode(linhas.last);
          if (ultima is Map<String, dynamic> &&
              ultima['audio'] == audio &&
              ultima['escolha'] == escolha &&
              ultima['viu_o_motor'] == viuOMotor) {
            return false;
          }
        } on Object {
          // última linha ilegível: segue e acrescenta a nova
        }
      }
    }
    arquivo.parent.createSync(recursive: true);
    arquivo.writeAsStringSync(
      '${jsonEncode(nova)}\n',
      mode: FileMode.append,
      flush: true,
    );
    return true;
  } on Object {
    return false;
  }
}

/// Quantas escolhas estão registradas (linhas não vazias).
Future<int> contarEscolhasDeCompasso({String? raiz}) async {
  if (kIsWeb) return 0;
  final arquivo = arquivoDoRegistroDeCompasso(raiz: raiz);
  if (!arquivo.existsSync()) return 0;
  try {
    return arquivo.readAsLinesSync().where((l) => l.trim().isNotEmpty).length;
  } on Object {
    return 0;
  }
}

/// Apaga o registro inteiro. Não mexe na opção (ligada continua ligada) nem nos
/// outros arquivos; devolve o texto que havia, para o “Desfazer”.
Future<String> apagarEscolhasDeCompasso({String? raiz}) async {
  if (kIsWeb) return '';
  final arquivo = arquivoDoRegistroDeCompasso(raiz: raiz);
  if (!arquivo.existsSync()) return '';
  final apagado = arquivo.readAsStringSync();
  arquivo.deleteSync();
  return apagado;
}

/// Devolve o que [apagarEscolhasDeCompasso] tirou, antes do que tiver sido
/// guardado depois.
Future<void> devolverEscolhasDeCompasso(String apagado, {String? raiz}) async {
  if (kIsWeb || apagado.isEmpty) return;
  final arquivo = arquivoDoRegistroDeCompasso(raiz: raiz);
  final depois = arquivo.existsSync() ? arquivo.readAsStringSync() : '';
  final emenda = apagado.endsWith('\n') ? '' : '\n';
  arquivo.parent.createSync(recursive: true);
  arquivo.writeAsStringSync('$apagado$emenda$depois', flush: true);
}

/// O gravador que a tela de importação usa: tira do resumo o hash do áudio e o
/// compasso que a tela mostrou, e deixa [registrarEscolhaDeCompasso] decidir se
/// a opção está ligada.
Future<void> registrarCompassoNoDisco(
  ResumoAnalise resumo,
  String escolha, {
  required bool viuOMotor,
}) async {
  await registrarEscolhaDeCompasso(
    audio: resumo.hashEntrada,
    motor: resumo.compasso,
    escolha: escolha,
    viuOMotor: viuOMotor,
  );
}
