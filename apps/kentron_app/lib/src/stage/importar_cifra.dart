import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/rust/revisoes.dart';

/// Um arquivo escolhido para importar: caminho no disco e nome exibido.
typedef ArquivoDeCifraEscolhido = ({String caminho, String nome});

/// Abre o seletor de arquivo (ChordPro ou MusicXML). Função de topo para o teste
/// injetar um arquivo sem abrir diálogo.
Future<ArquivoDeCifraEscolhido?> escolherCifraParaImportar() async {
  final arquivo = await openFile(
    acceptedTypeGroups: <XTypeGroup>[
      const XTypeGroup(
        label: 'Cifra',
        extensions: <String>['cho', 'pro', 'txt', 'xml', 'musicxml'],
        // `cho`/`pro`/`musicxml` são UTIs dinâmicos no iOS e caem em
        // `public.data`; o filtro por extensão continua valendo no Android.
        uniformTypeIdentifiers: <String>[
          'public.plain-text',
          'public.xml',
          'public.data',
        ],
      ),
    ],
  );
  if (arquivo == null) return null;
  return (caminho: arquivo.path, nome: arquivo.name);
}

/// Lê o texto do arquivo escolhido (UTF-8). Injetável no teste.
Future<String> lerArquivoDeCifra(String caminho) =>
    File(caminho).readAsString();

/// O título da obra importada — o parser do núcleo decide (ChordPro ou MusicXML).
Future<String> tituloDeCifra(String texto, {required bool musicXml}) async {
  final resumo = musicXml
      ? await parseMusicxml(input: texto)
      : await parseSong(input: texto);
  return resumo.title;
}

/// O id que nasce do título: minúsculas, só `[a-z0-9]`, hífens nas pontas fora.
///
/// Translitera os acentos do português/espanhol como o `slug_do_titulo` do
/// núcleo — `Canção` vira `cancao`, e não `can-o` (nome de diretório opaco).
String slugDeCifra(String texto) {
  const mapa = <String, String>{
    'á': 'a',
    'à': 'a',
    'â': 'a',
    'ã': 'a',
    'ä': 'a',
    'é': 'e',
    'è': 'e',
    'ê': 'e',
    'ë': 'e',
    'í': 'i',
    'ì': 'i',
    'î': 'i',
    'ï': 'i',
    'ó': 'o',
    'ò': 'o',
    'ô': 'o',
    'õ': 'o',
    'ö': 'o',
    'ú': 'u',
    'ù': 'u',
    'û': 'u',
    'ü': 'u',
    'ç': 'c',
    'ñ': 'n',
  };
  final buffer = StringBuffer();
  for (final rune in texto.toLowerCase().runes) {
    final char = String.fromCharCode(rune);
    buffer.write(mapa[char] ?? char);
  }
  return buffer
      .toString()
      .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
      .replaceAll(RegExp(r'^-+|-+$'), '');
}

/// Um id que ainda não existe na biblioteca (não sobrescreve em silêncio).
String idUnicoDeCifra(String base, Iterable<String> idsExistentes) {
  final existentes = idsExistentes.toSet();
  if (!existentes.contains(base)) return base;
  for (var sufixo = 2; sufixo < 100; sufixo++) {
    final candidato = '$base-$sufixo';
    if (!existentes.contains(candidato)) return candidato;
  }
  return '$base-${DateTime.now().millisecondsSinceEpoch}';
}

/// Importa uma cifra de arquivo (ChordPro ou MusicXML) para a biblioteca.
///
/// É o caminho único de importação de arquivo — a Biblioteca e o onboarding
/// usam o mesmo, com o mesmo id único (não sobrescreve) e a mesma origem
/// `arquivo`/`musicxml` (ADR-0040). Devolve `null` quando o usuário cancela o
/// seletor; erros de leitura, parser ou gravação sobem para a tela (fail-loud).
Future<({String titulo, String id})?> importarCifraDeArquivo({
  required String baseDir,
  required Iterable<String> idsExistentes,
  Future<ArquivoDeCifraEscolhido?> Function() escolherArquivo =
      escolherCifraParaImportar,
  Future<String> Function(String caminho) lerArquivo = lerArquivoDeCifra,
  Future<String> Function(String texto, {required bool musicXml}) tituloDe =
      tituloDeCifra,
  Future<ResultadoDaCifra> Function({
        required String baseDir,
        required String id,
        required String chordpro,
        OrigemDaCifra? origem,
      })
      salvarCifra =
      salvarNaBiblioteca,
  Future<ResultadoDaCifra> Function({
        required String baseDir,
        required String id,
        required String fonte,
      })
      salvarMusicXml =
      salvarMusicxmlNaBiblioteca,
}) async {
  final escolhido = await escolherArquivo();
  if (escolhido == null) return null;
  final texto = await lerArquivo(escolhido.caminho);
  if (texto.trim().isEmpty) {
    throw StateError('arquivo vazio');
  }
  final minusculo = escolhido.nome.toLowerCase();
  final ehMusicXml =
      minusculo.endsWith('.xml') || minusculo.endsWith('.musicxml');
  final titulo = await tituloDe(texto, musicXml: ehMusicXml);
  final nome = titulo.isNotEmpty
      ? titulo
      : escolhido.nome.replaceAll(RegExp(r'\.[^.]+$'), '');
  final base = slugDeCifra(nome);
  final id = idUnicoDeCifra(base.isEmpty ? 'cifra' : base, idsExistentes);
  if (ehMusicXml) {
    await salvarMusicXml(baseDir: baseDir, id: id, fonte: texto);
  } else {
    await salvarCifra(
      baseDir: baseDir,
      id: id,
      chordpro: texto,
      origem: OrigemDaCifra.arquivo,
    );
  }
  return (titulo: titulo.isNotEmpty ? titulo : escolhido.nome, id: id);
}
