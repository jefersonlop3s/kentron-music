/// Playlist local de **referências** de música (ADR-0013, E-007 B1).
///
/// O link resolve a identidade pela API oficial (título, artista, duração e
/// versão) e entra numa lista local de referências — nunca baixa nem guarda
/// áudio, letra ou cifra de terceiro. O arquivo fica em
/// `<raiz do app>/referencias.json` (`~/.kentron` no Unix), fora da biblioteca,
/// e a gravação é fail-loud: lista corrompida não vira lista vazia silenciosa.
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:kentron_app/src/stage/biblioteca_dir.dart';
import 'package:kentron_app/src/stage/identidade_do_link.dart';

/// Nome do arquivo de referências sob a raiz de dados do app.
const String nomeDoArquivoDeReferencias = 'referencias.json';

/// Caminho do arquivo de referências. [raiz] é injetável nos testes.
File arquivoDeReferencias({String? raiz}) =>
    File('${raiz ?? raizDoApp()}/$nomeDoArquivoDeReferencias');

/// Uma referência da playlist local: o link e a identidade que a API oficial
/// devolveu. Nada de áudio, letra ou cifra de terceiro entra aqui.
class ReferenciaDeMusica {
  const ReferenciaDeMusica({
    required this.provedor,
    required this.id,
    required this.urlCanonica,
    required this.titulo,
    required this.artista,
    required this.duracaoSegundos,
    required this.fonte,
    this.versao,
  });

  /// Converte a identidade resolvida para a referência persistida.
  factory ReferenciaDeMusica.daIdentidade(IdentidadeDaObraPorLink identidade) {
    return ReferenciaDeMusica(
      provedor: identidade.provedor,
      id: identidade.id,
      urlCanonica: identidade.urlCanonica,
      titulo: identidade.titulo,
      artista: identidade.artista,
      duracaoSegundos: identidade.duracaoSegundos,
      fonte: identidade.fonte,
      versao: identidade.versao,
    );
  }

  final ProvedorDeLink provedor;
  final String id;
  final Uri urlCanonica;
  final String titulo;
  final String artista;
  final int duracaoSegundos;
  final String fonte;
  final String? versao;

  /// Identidade da referência sem depender do objeto de resolução.
  String get chave => '${provedor.name}:$id';

  Map<String, Object?> paraJson() => <String, Object?>{
    'provedor': provedor.name,
    'id': id,
    'url': urlCanonica.toString(),
    'titulo': titulo,
    'artista': artista,
    'duracaoSegundos': duracaoSegundos,
    'fonte': fonte,
    if (versao != null && versao!.trim().isNotEmpty) 'versao': versao,
  };

  factory ReferenciaDeMusica.deJson(Object? lido) {
    if (lido is! Map<String, dynamic>) {
      throw const FormatException('referência não é um objeto JSON');
    }
    final provedorNome = lido['provedor'];
    ProvedorDeLink? provedor;
    for (final p in ProvedorDeLink.values) {
      if (p.name == provedorNome) {
        provedor = p;
        break;
      }
    }
    if (provedor == null) {
      throw FormatException('provedor desconhecido: $provedorNome');
    }
    final id = lido['id'];
    final url = lido['url'];
    final titulo = lido['titulo'];
    final artista = lido['artista'];
    final duracao = lido['duracaoSegundos'];
    final fonte = lido['fonte'];
    final versao = lido['versao'];
    if (id is! String || id.trim().isEmpty) {
      throw const FormatException('referência sem id');
    }
    if (url is! String) {
      throw const FormatException('referência sem url');
    }
    final urlCanonica = Uri.tryParse(url);
    if (urlCanonica == null || !urlCanonica.hasScheme) {
      throw FormatException('url inválida na referência: $url');
    }
    if (titulo is! String || titulo.trim().isEmpty) {
      throw const FormatException('referência sem título');
    }
    if (artista is! String) {
      throw const FormatException('referência sem artista');
    }
    if (duracao is! int || duracao < 0) {
      throw const FormatException('duração inválida na referência');
    }
    if (fonte is! String || fonte.trim().isEmpty) {
      throw const FormatException('referência sem fonte');
    }
    if (versao != null && versao is! String) {
      throw const FormatException('versão inválida na referência');
    }
    final versaoTexto = versao is String ? versao.trim() : null;
    return ReferenciaDeMusica(
      provedor: provedor,
      id: id.trim(),
      urlCanonica: urlCanonica,
      titulo: titulo.trim(),
      artista: artista.trim(),
      duracaoSegundos: duracao,
      fonte: fonte.trim(),
      versao: versaoTexto == null || versaoTexto.isEmpty ? null : versaoTexto,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ReferenciaDeMusica &&
          provedor == other.provedor &&
          id == other.id &&
          urlCanonica == other.urlCanonica &&
          titulo == other.titulo &&
          artista == other.artista &&
          duracaoSegundos == other.duracaoSegundos &&
          fonte == other.fonte &&
          versao == other.versao;

  @override
  int get hashCode => Object.hash(
    provedor,
    id,
    urlCanonica,
    titulo,
    artista,
    duracaoSegundos,
    fonte,
    versao,
  );

  @override
  String toString() => 'ReferenciaDeMusica($chave, $titulo — $artista)';
}

/// Lê a playlist local. Arquivo ausente é lista vazia; JSON ou item inválido
/// falha alto (`FormatException`), para o defeito aparecer em vez de apagar a
/// playlist da vista.
Future<List<ReferenciaDeMusica>> carregarReferencias({String? raiz}) async {
  if (kIsWeb) return const <ReferenciaDeMusica>[];
  final arquivo = arquivoDeReferencias(raiz: raiz);
  if (!arquivo.existsSync()) return const <ReferenciaDeMusica>[];
  final lido = jsonDecode(await arquivo.readAsString());
  if (lido is! Map<String, dynamic>) {
    throw const FormatException('referencias.json não é um objeto JSON');
  }
  final lista = lido['referencias'];
  if (lista is! List) {
    throw const FormatException('referencias.json sem a lista referencias');
  }
  return <ReferenciaDeMusica>[
    for (final item in lista) ReferenciaDeMusica.deJson(item),
  ];
}

/// Grava a playlist local preservando a ordem recebida.
Future<void> salvarReferencias(
  List<ReferenciaDeMusica> referencias, {
  String? raiz,
}) async {
  if (kIsWeb) return;
  final arquivo = arquivoDeReferencias(raiz: raiz);
  await arquivo.parent.create(recursive: true);
  final conteudo = <String, Object?>{
    'schema': 1,
    'referencias': <Map<String, Object?>>[
      for (final r in referencias) r.paraJson(),
    ],
  };
  await arquivo.writeAsString(
    '${const JsonEncoder.withIndent('  ').convert(conteudo)}\n',
  );
}

/// Adiciona [nova] ao fim da lista; se a mesma referência (mesmo provedor e
/// id) já existia, atualiza os metadados **na posição dela** e não duplica.
({List<ReferenciaDeMusica> lista, bool jaExistia}) adicionarReferencia(
  List<ReferenciaDeMusica> atuais,
  ReferenciaDeMusica nova,
) {
  final i = atuais.indexWhere((r) => r.chave == nova.chave);
  if (i < 0) {
    return (lista: <ReferenciaDeMusica>[...atuais, nova], jaExistia: false);
  }
  final copia = <ReferenciaDeMusica>[...atuais];
  copia[i] = nova;
  return (lista: copia, jaExistia: true);
}

/// Remove a referência [chave]. Chave ausente devolve a lista como veio.
List<ReferenciaDeMusica> removerReferencia(
  List<ReferenciaDeMusica> atuais,
  String chave,
) => <ReferenciaDeMusica>[
  for (final r in atuais)
    if (r.chave != chave) r,
];

/// Move a referência [chave] uma posição para cima (-1) ou para baixo (+1).
/// Fora dos limites devolve a lista na mesma ordem.
List<ReferenciaDeMusica> moverReferencia(
  List<ReferenciaDeMusica> atuais,
  String chave,
  int passo,
) {
  final i = atuais.indexWhere((r) => r.chave == chave);
  final destino = i + passo;
  if (i < 0 || destino < 0 || destino >= atuais.length) {
    return <ReferenciaDeMusica>[...atuais];
  }
  final copia = <ReferenciaDeMusica>[...atuais];
  final item = copia.removeAt(i);
  copia.insert(destino, item);
  return copia;
}
