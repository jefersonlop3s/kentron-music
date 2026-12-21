import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/biblioteca_dir.dart';
import 'package:kentron_app/src/stage/idioma.dart' show arquivoDeAjustes;

/// O **foco de escuta** do player: a mix completa (a música como veio) ou um
/// instrumento destacado a partir do stem já separado.
///
/// A separação por stem já entrega bateria, baixo, voz e os demais canais; o
/// foco não pede um segundo modelo de identidade — só escolhe qual stem fica à
/// frente e atenua os outros (o ganho preserva o mix inteiro).
enum FocoDeEscuta {
  mixCompleta,
  bateria,
  baixo,
  voz,
  violaoGuitarra,
  teclado,
  outros,
}

/// O catálogo na ordem em que aparece no seletor do player.
const List<FocoDeEscuta> kFocosDeEscuta = <FocoDeEscuta>[
  FocoDeEscuta.mixCompleta,
  FocoDeEscuta.bateria,
  FocoDeEscuta.baixo,
  FocoDeEscuta.voz,
  FocoDeEscuta.violaoGuitarra,
  FocoDeEscuta.teclado,
  FocoDeEscuta.outros,
];

/// Ganho dos stems que **não** são o foco (α do ganho por timbre): o alvo fica
/// em 1,0 e os demais em 0,2 — a mix continua soando, sem o mute duro.
const double atenuacaoDosOutros = 0.2;

/// A chave no `ajustes.json` — nome estável, separado das outras telas.
const String chaveFocoDeEscuta = 'estudo_foco_escuta';

String idDoFocoDeEscuta(FocoDeEscuta foco) => switch (foco) {
  FocoDeEscuta.mixCompleta => 'mix',
  FocoDeEscuta.bateria => 'bateria',
  FocoDeEscuta.baixo => 'baixo',
  FocoDeEscuta.voz => 'voz',
  FocoDeEscuta.violaoGuitarra => 'violao_guitarra',
  FocoDeEscuta.teclado => 'teclado',
  FocoDeEscuta.outros => 'outros',
};

FocoDeEscuta focoDeEscutaDoId(Object? id) {
  for (final foco in kFocosDeEscuta) {
    if (idDoFocoDeEscuta(foco) == id) return foco;
  }
  return FocoDeEscuta.mixCompleta;
}

/// Lê o foco salvo no `ajustes.json` de [raiz] (ou da pasta do app).
///
/// Arquivo ausente, JSON inválido ou id desconhecido voltam para a mix
/// completa — um ajuste corrompido não impede o Estudo de abrir.
FocoDeEscuta carregarFocoDeEscuta({String? raiz}) {
  if (kIsWeb) return FocoDeEscuta.mixCompleta;
  final arquivo = arquivoDeAjustes(raiz: raiz);
  if (!arquivo.existsSync()) return FocoDeEscuta.mixCompleta;
  try {
    final lido = jsonDecode(arquivo.readAsStringSync());
    if (lido is! Map<String, dynamic>) return FocoDeEscuta.mixCompleta;
    return focoDeEscutaDoId(lido[chaveFocoDeEscuta]);
  } on Object {
    return FocoDeEscuta.mixCompleta;
  }
}

/// Grava o foco **preservando as outras chaves** do `ajustes.json`.
///
/// Se a gravação falhar, a exceção sobe para a tela — o músico não fica com a
/// impressão de que a escolha foi salva.
void salvarFocoDeEscuta(FocoDeEscuta foco, {String? raiz}) {
  if (kIsWeb) return;
  final arquivo = arquivoDeAjustes(raiz: raiz);
  arquivo.parent.createSync(recursive: true);
  Map<String, dynamic> json = <String, dynamic>{};
  if (arquivo.existsSync()) {
    try {
      final lido = jsonDecode(arquivo.readAsStringSync());
      if (lido is Map<String, dynamic>) json = lido;
    } on Object {
      // arquivo corrompido: recomeça o mapa, sem derrubar o app
    }
  }
  json[chaveFocoDeEscuta] = idDoFocoDeEscuta(foco);
  arquivo.writeAsStringSync(
    '${const JsonEncoder.withIndent('  ').convert(json)}\n',
  );
}

/// O stem que corresponde ao foco (`null` na mix completa).
String? caminhoDoStemNoFoco(Stems stems, FocoDeEscuta foco) => switch (foco) {
  FocoDeEscuta.mixCompleta => null,
  FocoDeEscuta.bateria => stems.bateria,
  FocoDeEscuta.baixo => stems.baixo,
  FocoDeEscuta.voz => stems.voz,
  FocoDeEscuta.violaoGuitarra => stems.guitarra,
  FocoDeEscuta.teclado => stems.piano,
  FocoDeEscuta.outros => stems.outros,
};

/// Os seis canais do mix com o foco: alvo em 1,0, os outros em
/// [atenuacaoDosOutros]. A ordem é fixa e cobre todos os stems da separação.
List<CanalDeMix> canaisDoFoco(Stems stems, FocoDeEscuta foco) {
  final alvo = caminhoDoStemNoFoco(stems, foco);
  return <CanalDeMix>[
    for (final caminho in <String>[
      stems.bateria,
      stems.baixo,
      stems.voz,
      stems.guitarra,
      stems.piano,
      stems.outros,
    ])
      CanalDeMix(
        caminho: caminho,
        ganho: caminho == alvo ? 1.0 : atenuacaoDosOutros,
      ),
  ];
}

/// O caminho que o player deve tocar para [foco]: a mix original ou o mixdown
/// cacheado com o instrumento destacado.
Future<String> mixarComFoco({
  required String mix,
  required Stems stems,
  required FocoDeEscuta foco,
  String? baseDir,
}) async {
  if (foco == FocoDeEscuta.mixCompleta) return mix;
  return mixarStems(
    baseDir: baseDir ?? bibliotecaDir(),
    caminhoAudio: mix,
    canais: canaisDoFoco(stems, foco),
  );
}

/// Revisão do pipeline de separação (espelho de
/// `mir_engine::stems_onnx::REVISAO_PIPELINE`): a revisão 3 corrige o estéreo
/// de 48 kHz (antes os canais crus tocavam 8,84% mais lentos que a mix).
const int revisaoDoSeparador = 3;

/// Os stems em cache de uma gravação, quando os seis WAV e o manifesto estão
/// em `<baseDir>/stems/<hash>/`; `null` quando não há separação para ela (ou
/// quando o cache é de uma revisão antiga do pipeline e precisa ser refeito).
Stems? lerStemsDoCache(String hash, {String? baseDir}) {
  final diretorio = '${baseDir ?? bibliotecaDir()}/stems/$hash';
  const arquivos = <String>[
    'drums.wav',
    'bass.wav',
    'vocals.wav',
    'other.wav',
    'guitar.wav',
    'piano.wav',
  ];
  if (!arquivos.every((nome) => File('$diretorio/$nome').existsSync())) {
    return null;
  }
  String hashModelo = '';
  String separador = 'htdemucs_6s';
  try {
    final texto = File('$diretorio/manifest.json').readAsStringSync();
    final manifesto = jsonDecode(texto);
    if (manifesto is! Map<String, dynamic>) return null;
    if (manifesto['revisao'] != revisaoDoSeparador) return null;
    hashModelo = '${manifesto['hash_modelo'] ?? ''}';
    separador = '${manifesto['separador'] ?? separador}';
  } on Object {
    // sem manifesto legível os WAV ainda servem ao foco? Não: a procedência é
    // parte do contrato; o chamador recebe null e o player fica na mix.
    return null;
  }
  return Stems(
    diretorio: diretorio,
    voz: '$diretorio/vocals.wav',
    bateria: '$diretorio/drums.wav',
    baixo: '$diretorio/bass.wav',
    outros: '$diretorio/other.wav',
    guitarra: '$diretorio/guitar.wav',
    piano: '$diretorio/piano.wav',
    hashEntrada: hash,
    hashModelo: hashModelo,
    separador: separador,
    cacheado: true,
  );
}
