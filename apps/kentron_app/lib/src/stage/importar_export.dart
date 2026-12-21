//! Importador do export `.xlsx` do app atual para a Biblioteca local.
//!
//! O repertório do dono **não** entra no repositório: o importador lê o arquivo
//! local escolhido, planeja o que vai gravar (prévia) e só grava depois da
//! confirmação. O mapeamento é conservador: `Song name`/`Artist` viram a obra;
//! `Album`/`Version name`/`Version notes` e as notas ficam no metadado; `Key`
//! (válido) e `BPM` (> 0) viram execução; os links são classificados pelo
//! **domínio**, nunca pelo rótulo da coluna (o campo `Video` pode trazer link de
//! letra). O que não cabe no modelo do app é contado como ignorado.
library;

import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/rust/revisoes.dart';
import 'package:kentron_app/src/stage/export_xlsx.dart';
import 'package:kentron_app/src/stage/importar_cifra.dart'
    show idUnicoDeCifra, slugDeCifra;
import 'package:kentron_app/src/stage/titulo_da_obra.dart';

/// Um arquivo `.xlsx` escolhido para importar.
typedef ArquivoDeExport = ({String caminho, String nome});

/// O filtro da planilha no seletor: extensão para Android/desktop e o UTI do
/// `.xlsx` para iOS/macOS (`file_selector_ios` exige `uniformTypeIdentifiers`
/// e lança `ArgumentError` sem ele).
const XTypeGroup tipoDePlanilhaXlsx = XTypeGroup(
  label: 'Planilha',
  extensions: <String>['xlsx'],
  uniformTypeIdentifiers: <String>['org.openxmlformats.spreadsheetml.sheet'],
);

/// Abre o seletor de planilha `.xlsx`. Função de topo para o teste injetar.
Future<ArquivoDeExport?> escolherExportParaImportar() async {
  final arquivo = await openFile(
    acceptedTypeGroups: const <XTypeGroup>[tipoDePlanilhaXlsx],
  );
  if (arquivo == null) return null;
  return (caminho: arquivo.path, nome: arquivo.name);
}

/// Lê os bytes do arquivo escolhido. Injetável no teste.
Future<List<int>> lerExportDoArquivo(String caminho) =>
    File(caminho).readAsBytes();

/// Uma obra que o importador vai criar (ainda não gravada).
class ObraDoExport {
  const ObraDoExport({
    required this.id,
    required this.titulo,
    required this.artista,
    required this.album,
    required this.tom,
    required this.bpm,
    required this.youtube,
    required this.deezer,
    required this.spotify,
    required this.chordpro,
  });

  final String id;
  final String titulo;
  final String artista;
  final String? album;
  final String? tom;
  final double? bpm;
  final String? youtube;
  final String? deezer;
  final String? spotify;

  /// ChordPro só com metadados (sem seções): o núcleo grava a ficha da obra
  /// sem fabricar uma cifra vazia — `salvar_na_biblioteca` reconhece obra sem
  /// cifra e devolve `SemCifra`.
  final String chordpro;
}

/// Resultado do planejamento (a prévia) de um export.
class PlanoDeImportacaoDoExport {
  const PlanoDeImportacaoDoExport({
    required this.linhasLidas,
    required this.novas,
    required this.existentes,
    required this.duplicadas,
    required this.invalidas,
    required this.bpmIgnorados,
    required this.duracoesIgnoradas,
    required this.tonsIgnorados,
    required this.linksYoutube,
    required this.linksDeezer,
    required this.linksSpotify,
    required this.linksIgnorados,
  });

  /// Linhas de dados lidas (sem o cabeçalho).
  final int linhasLidas;

  /// Obras válidas que serão criadas, com id único e ChordPro montado.
  final List<ObraDoExport> novas;

  /// Linhas cuja música+artista já existe na Biblioteca: não são tocadas.
  final int existentes;

  /// Linhas repetidas no próprio arquivo (mesma música+artista) ou repetição
  /// exata literal de uma linha já vista; a primeira ocorrência vale.
  final int duplicadas;

  /// Linhas sem `Song name` (não têm como virar obra).
  final int invalidas;

  final int bpmIgnorados;
  final int duracoesIgnoradas;
  final int tonsIgnorados;
  final int linksYoutube;
  final int linksDeezer;
  final int linksSpotify;
  final int linksIgnorados;

  int get paraImportar => novas.length;
}

/// Falha ao gravar uma obra durante a importação.
class FalhaDaImportacaoDoExport {
  const FalhaDaImportacaoDoExport({required this.titulo, required this.erro});

  final String titulo;
  final String erro;
}

/// O que a importação fez: obras criadas e falhas individuais (não para na
/// primeira: o que deu certo fica, e o resto é relatado).
class ResultadoDaImportacaoDoExport {
  const ResultadoDaImportacaoDoExport({
    required this.importadas,
    required this.falhas,
  });

  final int importadas;
  final List<FalhaDaImportacaoDoExport> falhas;
}

final RegExp _tomValido = RegExp(r'^[A-Ga-g][#b]?(?:m|min)?$');
final RegExp _urlNoTexto = RegExp(r'https?://[^\s,;]+');
final RegExp _duracaoValida = RegExp(r'^(\d+):([0-5]\d)(?::([0-5]\d))?$');

String _limpar(String texto) => texto.replaceAll(RegExp(r'\s+'), ' ').trim();

String? _naoVazio(String texto) {
  final limpo = _limpar(texto);
  return limpo.isEmpty ? null : limpo;
}

String? _normalizarTom(String bruto) {
  final texto = _limpar(bruto);
  if (texto.isEmpty) return null;
  if (!_tomValido.hasMatch(texto)) return null;
  final raiz = texto[0].toUpperCase();
  final resto = texto.substring(1).replaceAll('min', 'm');
  return '$raiz$resto';
}

double? _lerBpm(String bruto) {
  final texto = _limpar(bruto).replaceAll(',', '.');
  if (texto.isEmpty) return null;
  final valor = double.tryParse(texto);
  if (valor == null || !valor.isFinite || valor <= 0) return null;
  return valor;
}

String _formatarBpm(double valor) {
  if (valor == valor.roundToDouble()) return valor.round().toString();
  return valor.toString();
}

/// `true` quando a duração tem segundos úteis (não é vazia, inválida nem
/// `0:00`).
bool _duracaoUtil(String bruto) {
  final texto = _limpar(bruto);
  final m = _duracaoValida.firstMatch(texto);
  if (m == null) return false;
  final h = m.group(1) != null && m.group(3) != null
      ? int.parse(m.group(1)!)
      : 0;
  final min = m.group(1) != null && m.group(3) != null
      ? int.parse(m.group(2)!)
      : int.parse(m.group(1)!);
  final seg = m.group(1) != null && m.group(3) != null
      ? int.parse(m.group(3)!)
      : int.parse(m.group(2)!);
  return h > 0 || min > 0 || seg > 0;
}

/// A obra pela chave de comparação: o título **sem marca de versão** (`(Ao
/// Vivo)`, `(Live)`, `- Part. X`; E-007 A2) e o artista.
String _chaveDeObra(String titulo, String artista) =>
    '${chaveDeTitulo(titulo)}|${slugDeCifra(artista)}';

/// Classifica um link pelo **host**, não pelo rótulo da coluna.
///
/// Devolve `youtube`, `deezer`, `spotify` ou `null` (domínio não suportado).
String? plataformaDoLink(String url) {
  final uri = Uri.tryParse(url);
  if (uri == null || !uri.hasScheme) return null;
  final host = (uri.host).toLowerCase().replaceFirst(RegExp(r'^www\.'), '');
  if (host == 'youtu.be' ||
      host == 'youtube.com' ||
      host.endsWith('.youtube.com')) {
    return 'youtube';
  }
  if (host == 'deezer.com' ||
      host.endsWith('.deezer.com') ||
      host == 'deezer.page.link') {
    return 'deezer';
  }
  if (host == 'spotify.com' ||
      host.endsWith('.spotify.com') ||
      host == 'spotify.link') {
    return 'spotify';
  }
  return null;
}

String _limparUrl(String url) => url.replaceAll(RegExp(r'[.,;:!?)\]}]+$'), '');

/// Planeja a importação de uma planilha lida contra as obras que já existem.
///
/// Não grava nada. A prévia resultante alimenta a confirmação; só depois a
/// tela chama [executarImportacaoDoExport].
PlanoDeImportacaoDoExport planejarImportacaoDoExport({
  required PlanilhaLida planilha,
  required Iterable<SongSummary> obrasExistentes,
}) {
  final cabecalhos = <String, int>{};
  for (var i = 0; i < planilha.cabecalhos.length; i++) {
    final nome = planilha.cabecalhos[i].trim().toLowerCase();
    if (nome.isNotEmpty) cabecalhos.putIfAbsent(nome, () => i);
  }
  if (!cabecalhos.containsKey('song name')) {
    throw const PlanilhaInvalida('planilha sem a coluna "Song name"');
  }

  String valor(List<String> linha, String coluna) {
    final indice = cabecalhos[coluna];
    if (indice == null || indice >= linha.length) return '';
    return linha[indice];
  }

  final jaNaBiblioteca = <String>{};
  final idsUsados = <String>{};
  for (final obra in obrasExistentes) {
    idsUsados.add(obra.id);
    final titulo = obra.titulo.isNotEmpty ? obra.titulo : obra.title;
    jaNaBiblioteca.add(_chaveDeObra(titulo, obra.artist ?? ''));
  }

  final vistosNoArquivo = <String>{};
  final novas = <ObraDoExport>[];
  var existentes = 0;
  var duplicadas = 0;
  var invalidas = 0;
  var bpmIgnorados = 0;
  var duracoesIgnoradas = 0;
  var tonsIgnorados = 0;
  var linksYoutube = 0;
  var linksDeezer = 0;
  var linksSpotify = 0;
  var linksIgnorados = 0;

  for (final linha in planilha.linhas) {
    final titulo = _limpar(valor(linha, 'song name'));
    if (titulo.isEmpty) {
      invalidas++;
      continue;
    }
    final artista = _limpar(valor(linha, 'artist'));
    final chave = _chaveDeObra(titulo, artista);
    if (!vistosNoArquivo.add(chave)) {
      duplicadas++;
      continue;
    }
    if (jaNaBiblioteca.contains(chave)) {
      existentes++;
      continue;
    }

    final album = _naoVazio(valor(linha, 'album'));
    final versaoNome = _naoVazio(valor(linha, 'version name'));
    final versaoNotas = _naoVazio(valor(linha, 'version notes'));
    final obraNotas = _naoVazio(valor(linha, 'song notes'));

    final tomBruto = _limpar(valor(linha, 'key'));
    final tom = _normalizarTom(tomBruto);
    if (tomBruto.isNotEmpty && tom == null) tonsIgnorados++;

    final bpmBruto = _limpar(valor(linha, 'bpm'));
    final bpm = _lerBpm(bpmBruto);
    if (bpmBruto.isNotEmpty && bpm == null) bpmIgnorados++;

    final duracaoBruta = _limpar(valor(linha, 'duration'));
    final duracao = _duracaoUtil(duracaoBruta) ? duracaoBruta : null;
    if (duracaoBruta.isNotEmpty && duracao == null) duracoesIgnoradas++;

    final linksDaAbrangencia = <String>[];
    for (final celula in linha) {
      linksDaAbrangencia.addAll(
        _urlNoTexto.allMatches(celula).map((m) => _limparUrl(m.group(0)!)),
      );
    }
    String? youtube;
    String? deezer;
    String? spotify;
    for (final url in linksDaAbrangencia) {
      final plataforma = plataformaDoLink(url);
      if (plataforma == 'youtube' && youtube == null) {
        youtube = url;
        linksYoutube++;
      } else if (plataforma == 'deezer' && deezer == null) {
        deezer = url;
        linksDeezer++;
      } else if (plataforma == 'spotify' && spotify == null) {
        spotify = url;
        linksSpotify++;
      } else {
        linksIgnorados++;
      }
    }

    final base = slugDeCifra(titulo);
    final id = idUnicoDeCifra(base.isEmpty ? 'musica' : base, idsUsados);
    idsUsados.add(id);

    final meta = <String, String>{
      'title': titulo,
      if (artista.isNotEmpty) 'artist': artista,
      if (album != null) 'album': album,
      if (versaoNome != null) 'version_name': versaoNome,
      if (versaoNotas != null) 'version_notes': versaoNotas,
      if (obraNotas != null) 'song_notes': obraNotas,
      if (tom != null) 'key': tom,
      if (bpm != null) 'tempo': _formatarBpm(bpm),
      if (duracao != null) 'duration': duracao,
      if (youtube != null) 'audio_youtube': youtube,
      if (deezer != null) 'audio_deezer': deezer,
      if (spotify != null) 'audio_spotify': spotify,
    };
    final chaves = meta.keys.toList()..sort();
    final chordpro = StringBuffer();
    for (final chave in chaves) {
      chordpro.writeln('{$chave: ${meta[chave]}}');
    }

    novas.add(
      ObraDoExport(
        id: id,
        titulo: titulo,
        artista: artista,
        album: album,
        tom: tom,
        bpm: bpm,
        youtube: youtube,
        deezer: deezer,
        spotify: spotify,
        chordpro: chordpro.toString(),
      ),
    );
  }

  return PlanoDeImportacaoDoExport(
    linhasLidas: planilha.linhas.length,
    novas: novas,
    existentes: existentes,
    duplicadas: duplicadas,
    invalidas: invalidas,
    bpmIgnorados: bpmIgnorados,
    duracoesIgnoradas: duracoesIgnoradas,
    tonsIgnorados: tonsIgnorados,
    linksYoutube: linksYoutube,
    linksDeezer: linksDeezer,
    linksSpotify: linksSpotify,
    linksIgnorados: linksIgnorados,
  );
}

/// Grava as obras planejadas na Biblioteca local, **sem tocar** nas existentes.
///
/// Cada obra usa [`salvarNaBiblioteca`] com o ChordPro de metadados; o id já foi
/// tornado único no planejamento. Uma falha individual não interrompe as
/// demais: fica no relatório de [`falhas`].
Future<ResultadoDaImportacaoDoExport> executarImportacaoDoExport({
  required PlanoDeImportacaoDoExport plano,
  required String baseDir,
  Future<ResultadoDaCifra> Function({
        required String baseDir,
        required String id,
        required String chordpro,
        OrigemDaCifra? origem,
      })
      salvarCifra =
      salvarNaBiblioteca,
  void Function(int feitas, int total)? aoProgredir,
}) async {
  var importadas = 0;
  final falhas = <FalhaDaImportacaoDoExport>[];
  final total = plano.novas.length;
  for (var i = 0; i < total; i++) {
    final obra = plano.novas[i];
    try {
      await salvarCifra(
        baseDir: baseDir,
        id: obra.id,
        chordpro: obra.chordpro,
        origem: OrigemDaCifra.arquivo,
      );
      importadas++;
    } on Object catch (erro) {
      falhas.add(FalhaDaImportacaoDoExport(titulo: obra.titulo, erro: '$erro'));
    }
    aoProgredir?.call(i + 1, total);
  }
  return ResultadoDaImportacaoDoExport(importadas: importadas, falhas: falhas);
}
