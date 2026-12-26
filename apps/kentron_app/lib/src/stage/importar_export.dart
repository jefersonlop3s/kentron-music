//! Importador do export `.xlsx` do app atual para a Biblioteca local.
//!
//! O repertório do dono **não** entra no repositório: o importador lê o arquivo
//! local escolhido, planeja o que vai gravar (prévia) e só grava depois da
//! confirmação. As colunas se reconhecem pelo nome em português, inglês ou
//! espanhol ([CampoDaPlanilha]) e a pessoa pode trocá-las. O mapeamento é
//! conservador: `Song name`/`Artist` viram a obra;
//! `Album`/`Version name`/`Version notes` e as notas ficam no metadado; `Key`
//! (válido) e `BPM` (> 0) viram execução; os links são classificados pelo
//! **domínio**, nunca pelo rótulo da coluna (o campo `Video` pode trazer link de
//! letra). O valor que não serve é dito com o número da linha ([ValorRecusado]).
library;

import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/rust/revisoes.dart';
import 'package:kentron_app/src/stage/export_xlsx.dart';
import 'package:kentron_app/src/stage/glossario.dart'
    show normalizarBuscaDeGlossario;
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

/// O que o app sabe tirar de uma coluna da planilha.
enum CampoDaPlanilha {
  musica(<String>{
    'song name', 'song', 'title', 'song title', 'name', //
    'musica', 'nome da musica', 'titulo', 'nome', 'louvor',
    'cancion', 'nombre de la cancion', 'nombre',
  }),
  artista(<String>{
    'artist', 'singer', 'band', 'artista', 'cantor', 'cantora', 'banda', //
    'interprete', 'cantante',
  }),
  album(<String>{'album', 'disco'}),
  versao(<String>{'version name', 'version', 'versao'}),
  tom(<String>{'key', 'tom', 'tono', 'tonalidade', 'tonalidad'}),
  andamento(<String>{'bpm', 'tempo', 'andamento'}),
  duracao(<String>{'duration', 'length', 'duracao', 'duracion'}),
  notas(<String>{
    'song notes', 'notes', 'notas', 'observacoes', 'observacao', 'obs', //
    'observaciones',
  }),
  notasDaVersao(<String>{'version notes', 'notas da versao'});

  const CampoDaPlanilha(this.nomes);

  /// Os cabeçalhos que dizem este campo, já sem acento e em minúsculas.
  final Set<String> nomes;
}

/// Que coluna traz cada campo, pelo cabeçalho. O que vem entre parênteses é
/// explicação (“Andamento (BPM)”) e não conta. A primeira coluna vence.
Map<CampoDaPlanilha, int> reconhecerColunas(List<String> cabecalhos) {
  final colunas = <CampoDaPlanilha, int>{};
  for (final (indice, cabecalho) in cabecalhos.indexed) {
    final nome = _limpar(
      normalizarBuscaDeGlossario(
        cabecalho.replaceAll(RegExp(r'\(.*?\)'), ' '),
      ),
    );
    for (final campo in CampoDaPlanilha.values) {
      if (campo.nomes.contains(nome)) colunas.putIfAbsent(campo, () => indice);
    }
  }
  return colunas;
}

/// `true` quando alguma célula da coluna traz um link que o app sabe usar.
bool colunaTemLink(PlanilhaLida planilha, int coluna) => planilha.linhas.any(
  (linha) =>
      coluna < linha.length &&
      _urlNoTexto
          .allMatches(linha[coluna])
          .any((m) => plataformaDoLink(_limparUrl(m.group(0)!)) != null),
);

/// Um valor que não deu para usar: a linha da planilha, o campo e o que estava
/// escrito. Sem o nome da música a linha não entra; nos outros campos ela entra
/// sem o valor.
class ValorRecusado {
  const ValorRecusado({
    required this.linha,
    required this.campo,
    required this.valor,
  });

  final int linha;
  final CampoDaPlanilha campo;
  final String valor;
}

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
    required this.recusados,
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

  /// O que não deu para usar, na ordem da planilha.
  final List<ValorRecusado> recusados;

  /// Linhas sem o nome da música (não têm como virar obra).
  int get invalidas =>
      recusados.where((r) => r.campo == CampoDaPlanilha.musica).length;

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
    this.parada = false,
  });

  final int importadas;
  final List<FalhaDaImportacaoDoExport> falhas;

  /// A pessoa pediu para parar: o que já entrou fica.
  final bool parada;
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

/// `true` para a célula vazia e para o zero que o app de origem escreve no lugar
/// do vazio (`0`, `0:00`): não há o que conferir ali.
bool _emBranco(String texto) => RegExp(r'^[0:.,-]*$').hasMatch(texto);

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
  Map<CampoDaPlanilha, int>? colunas,
}) {
  final colunaDe = colunas ?? reconhecerColunas(planilha.cabecalhos);
  if (!colunaDe.containsKey(CampoDaPlanilha.musica)) {
    throw const PlanilhaInvalida('planilha sem a coluna com o nome da música');
  }

  String valor(List<String> linha, CampoDaPlanilha campo) {
    final indice = colunaDe[campo];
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
  final recusados = <ValorRecusado>[];
  var linksYoutube = 0;
  var linksDeezer = 0;
  var linksSpotify = 0;
  var linksIgnorados = 0;

  for (final (indice, linha) in planilha.linhas.indexed) {
    void recusar(CampoDaPlanilha campo, String valor) => recusados.add(
      ValorRecusado(
        linha: planilha.numeroDaLinha(indice),
        campo: campo,
        valor: valor,
      ),
    );
    final titulo = _limpar(valor(linha, CampoDaPlanilha.musica));
    if (titulo.isEmpty) {
      recusar(CampoDaPlanilha.musica, '');
      continue;
    }
    final artista = _limpar(valor(linha, CampoDaPlanilha.artista));
    final chave = _chaveDeObra(titulo, artista);
    if (!vistosNoArquivo.add(chave)) {
      duplicadas++;
      continue;
    }
    if (jaNaBiblioteca.contains(chave)) {
      existentes++;
      continue;
    }

    final album = _naoVazio(valor(linha, CampoDaPlanilha.album));
    final versaoNome = _naoVazio(valor(linha, CampoDaPlanilha.versao));
    final versaoNotas = _naoVazio(valor(linha, CampoDaPlanilha.notasDaVersao));
    final obraNotas = _naoVazio(valor(linha, CampoDaPlanilha.notas));

    final tomBruto = _limpar(valor(linha, CampoDaPlanilha.tom));
    final tom = _normalizarTom(tomBruto);
    if (!_emBranco(tomBruto) && tom == null) {
      recusar(CampoDaPlanilha.tom, tomBruto);
    }

    final bpmBruto = _limpar(valor(linha, CampoDaPlanilha.andamento));
    final bpm = _lerBpm(bpmBruto);
    if (!_emBranco(bpmBruto) && bpm == null) {
      recusar(CampoDaPlanilha.andamento, bpmBruto);
    }

    final duracaoBruta = _limpar(valor(linha, CampoDaPlanilha.duracao));
    final duracao = _duracaoUtil(duracaoBruta) ? duracaoBruta : null;
    if (!_emBranco(duracaoBruta) && duracao == null) {
      recusar(CampoDaPlanilha.duracao, duracaoBruta);
    }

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
    recusados: recusados,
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
  bool Function()? parar,
}) async {
  var importadas = 0;
  final falhas = <FalhaDaImportacaoDoExport>[];
  final total = plano.novas.length;
  for (var i = 0; i < total; i++) {
    if (parar?.call() ?? false) {
      return ResultadoDaImportacaoDoExport(
        importadas: importadas,
        falhas: falhas,
        parada: true,
      );
    }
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
