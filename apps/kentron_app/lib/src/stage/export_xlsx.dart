/// Leitor mínimo e hermético de planilhas `.xlsx` (OOXML em ZIP).
///
/// O importador do export do app atual roda no aparelho, sem pacote externo e
/// sem Python: lê os bytes do `.xlsx`, descomprime as entradas do ZIP com o
/// `ZLibDecoder` do Dart (deflate cru) e interpreta o XML da primeira planilha
/// (valores inline/shared strings e números). Não é um leitor completo de OOXML:
/// ignora fórmulas, estilos, datas e abas além da primeira; o que importa é a
/// tabela de células como o Excel a escreve.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

/// A tabela de células de uma planilha: a primeira linha é o cabeçalho.
class PlanilhaLida {
  const PlanilhaLida({
    required this.cabecalhos,
    required this.linhas,
    this.numeros = const <int>[],
  });

  /// Cabeçalhos na ordem das colunas (texto da primeira linha não vazia).
  final List<String> cabecalhos;

  /// Linhas de dados (sem o cabeçalho), já acolchoadas ao número de colunas.
  final List<List<String>> linhas;

  /// O número de cada linha de [linhas] como a planilha o mostra; vazio quando
  /// não se sabe, e então vale a posição.
  final List<int> numeros;

  /// O número da linha de dados [indice], contando o cabeçalho.
  int numeroDaLinha(int indice) =>
      indice < numeros.length ? numeros[indice] : indice + 2;
}

/// Planilha que não pôde ser lida (não é um `.xlsx`, sem aba, formato inválido).
class PlanilhaInvalida implements Exception {
  const PlanilhaInvalida(this.motivo);
  final String motivo;

  @override
  String toString() => motivo;
}

/// Lê um `.xlsx` de [bytes] e devolve a primeira planilha.
///
/// # Errors
///
/// Lança [PlanilhaInvalida] quando o arquivo não é um ZIP/OOXML legível ou não
/// tem planilha.
PlanilhaLida lerPlanilhaXlsx(List<int> bytes) {
  final zip = _ZipLido(bytes);
  final caminho = zip.caminhoDaPrimeiraPlanilha();
  final xml = zip.texto(caminho);
  final shared = zip.tem('xl/sharedStrings.xml')
      ? _lerSharedStrings(zip.texto('xl/sharedStrings.xml'))
      : const <String>[];
  final linhas = _lerLinhasDaPlanilha(xml, shared);
  bool vazia(List<String> celulas) => celulas.every((v) => v.trim().isEmpty);
  final cabecalho = linhas.indexWhere((l) => !vazia(l.celulas));
  if (cabecalho >= 0) {
    final dados = <_LinhaLida>[
      for (final linha in linhas.skip(cabecalho + 1))
        if (!vazia(linha.celulas)) linha,
    ];
    return PlanilhaLida(
      cabecalhos: linhas[cabecalho].celulas
          .map((v) => v.trim())
          .toList(growable: false),
      linhas: <List<String>>[for (final l in dados) List<String>.of(l.celulas)],
      numeros: <int>[for (final l in dados) l.numero],
    );
  }
  throw const PlanilhaInvalida('planilha vazia: nenhum cabeçalho');
}

class _ZipLido {
  _ZipLido(this._bytes) {
    _lerDiretorio();
  }

  final List<int> _bytes;
  final Map<String, _EntradaZip> _entradas = <String, _EntradaZip>{};
  final Map<String, Uint8List> _descompactadas = <String, Uint8List>{};

  bool tem(String nome) => _entradas.containsKey(nome);

  String texto(String nome) {
    final dados = _extrair(nome);
    return utf8.decode(dados, allowMalformed: true);
  }

  void _lerDiretorio() {
    final b = _bytes;
    final minimo = b.length - 22 - 65535;
    var inicio = minimo < 0 ? 0 : minimo;
    var eocd = -1;
    for (var i = b.length - 22; i >= inicio; i--) {
      if (_u32(b, i) == 0x06054b50) {
        eocd = i;
        break;
      }
    }
    if (eocd < 0) {
      throw const PlanilhaInvalida(
        'arquivo não é um .xlsx (ZIP sem diretório)',
      );
    }
    final total = _u16(b, eocd + 10);
    final offset = _u32(b, eocd + 16);
    if (total == 0xffff || offset == 0xffffffff) {
      throw const PlanilhaInvalida('ZIP64 não suportado neste importador');
    }
    var p = offset;
    for (var n = 0; n < total; n++) {
      if (p + 46 > b.length || _u32(b, p) != 0x02014b50) {
        throw const PlanilhaInvalida('diretório ZIP corrompido');
      }
      final metodo = _u16(b, p + 10);
      final comprimido = _u32(b, p + 20);
      final tamanho = _u32(b, p + 24);
      final nlen = _u16(b, p + 28);
      final elen = _u16(b, p + 30);
      final clen = _u16(b, p + 32);
      final local = _u32(b, p + 42);
      if (p + 46 + nlen + elen + clen > b.length) {
        throw const PlanilhaInvalida('entrada ZIP truncada');
      }
      final nome = utf8.decode(
        b.sublist(p + 46, p + 46 + nlen),
        allowMalformed: true,
      );
      _entradas[nome] = _EntradaZip(
        nome: nome,
        metodo: metodo,
        comprimido: comprimido,
        tamanho: tamanho,
        local: local,
      );
      p += 46 + nlen + elen + clen;
    }
  }

  Uint8List _extrair(String nome) {
    final cache = _descompactadas[nome];
    if (cache != null) return cache;
    final e = _entradas[nome];
    if (e == null) throw PlanilhaInvalida('planilha sem a parte $nome');
    final b = _bytes;
    if (e.local + 30 > b.length || _u32(b, e.local) != 0x04034b50) {
      throw PlanilhaInvalida('cabeçalho ZIP inválido em $nome');
    }
    final nlen = _u16(b, e.local + 26);
    final elen = _u16(b, e.local + 28);
    final inicio = e.local + 30 + nlen + elen;
    final fim = inicio + e.comprimido;
    if (fim > b.length) throw PlanilhaInvalida('dados ZIP truncados em $nome');
    final crus = b.sublist(inicio, fim);
    final List<int> saida;
    if (e.metodo == 0) {
      saida = crus;
    } else if (e.metodo == 8) {
      try {
        saida = ZLibDecoder(raw: true).convert(crus);
      } on Object catch (erro) {
        throw PlanilhaInvalida('falha ao descomprimir $nome: $erro');
      }
    } else {
      throw PlanilhaInvalida(
        'método de compressão ZIP ${e.metodo} não suportado em $nome',
      );
    }
    if (saida.length != e.tamanho) {
      throw PlanilhaInvalida(
        'tamanho inconsistente em $nome: ${saida.length} != ${e.tamanho}',
      );
    }
    final u = Uint8List.fromList(saida);
    _descompactadas[nome] = u;
    return u;
  }

  String caminhoDaPrimeiraPlanilha() {
    final workbook = _entradas['xl/workbook.xml'];
    if (workbook != null) {
      final xml = texto('xl/workbook.xml');
      final sheet = RegExp(r'<sheet\b[^>]*>').firstMatch(xml)?.group(0);
      final relId = sheet == null
          ? null
          : RegExp(r'\br:id="([^"]+)"').firstMatch(sheet)?.group(1);
      if (relId != null && tem('xl/_rels/workbook.xml.rels')) {
        final rels = texto('xl/_rels/workbook.xml.rels');
        for (final m in RegExp(r'<Relationship\b[^>]*>').allMatches(rels)) {
          final attrs = m.group(0)!;
          if (_atributo(attrs, 'Id') != relId) continue;
          final target = _atributo(attrs, 'Target');
          if (target == null) break;
          final caminho = _resolverTarget(target);
          if (tem(caminho)) return caminho;
        }
      }
    }
    const padrao = 'xl/worksheets/sheet1.xml';
    if (tem(padrao)) return padrao;
    final abas =
        _entradas.keys
            .where((n) => RegExp(r'^xl/worksheets/sheet\d+\.xml$').hasMatch(n))
            .toList()
          ..sort();
    if (abas.isNotEmpty) return abas.first;
    throw const PlanilhaInvalida('planilha sem aba de dados');
  }

  String _resolverTarget(String target) {
    var t = target.replaceAll('\\', '/').trim();
    if (t.startsWith('/')) return t.substring(1);
    while (t.startsWith('../')) {
      t = t.substring(3);
    }
    if (t.startsWith('xl/')) return t;
    return 'xl/$t';
  }
}

class _EntradaZip {
  const _EntradaZip({
    required this.nome,
    required this.metodo,
    required this.comprimido,
    required this.tamanho,
    required this.local,
  });
  final String nome;
  final int metodo;
  final int comprimido;
  final int tamanho;
  final int local;
}

int _u16(List<int> b, int o) => b[o] | (b[o + 1] << 8);

int _u32(List<int> b, int o) =>
    b[o] | (b[o + 1] << 8) | (b[o + 2] << 16) | (b[o + 3] << 24);

const _entidades = <String, String>{
  'amp': '&',
  'lt': '<',
  'gt': '>',
  'quot': '"',
  'apos': "'",
};

String _desescaparXml(String texto) {
  if (!texto.contains('&')) return texto;
  return texto.replaceAllMapped(
    RegExp(r'&(#x[0-9a-fA-F]+|#\d+|amp|lt|gt|quot|apos);'),
    (m) {
      final corpo = m.group(1)!;
      if (corpo.startsWith('#x')) {
        return String.fromCharCode(int.parse(corpo.substring(2), radix: 16));
      }
      if (corpo.startsWith('#')) {
        return String.fromCharCode(int.parse(corpo.substring(1)));
      }
      return _entidades[corpo] ?? m.group(0)!;
    },
  );
}

String? _atributo(String tag, String nome) =>
    RegExp('\\b$nome="([^"]*)"').firstMatch(tag)?.group(1);

String _textosDasTagsT(String xml) {
  final semFonetica = xml.replaceAll(
    RegExp(r'<rPh\b.*?</rPh>', dotAll: true),
    '',
  );
  final buffer = StringBuffer();
  for (final m in RegExp(
    r'<t\b[^>]*>(.*?)</t>',
    dotAll: true,
  ).allMatches(semFonetica)) {
    buffer.write(_desescaparXml(m.group(1)!));
  }
  return buffer.toString();
}

List<String> _lerSharedStrings(String xml) {
  final saida = <String>[];
  for (final m in RegExp(
    r'<si\b[^>]*>(.*?)</si>',
    dotAll: true,
  ).allMatches(xml)) {
    saida.add(_textosDasTagsT(m.group(1)!));
  }
  return saida;
}

typedef _LinhaLida = ({int numero, List<String> celulas});

List<_LinhaLida> _lerLinhasDaPlanilha(String xml, List<String> shared) {
  final linhas = <_LinhaLida>[];
  for (final rm in RegExp(
    // O `(?<!/)` pula a linha vazia (`<row r="3"/>`): sem ele, ela engolia a
    // seguinte e o número saía errado.
    r'<row\b([^>]*)(?<!/)>(.*?)</row>',
    dotAll: true,
  ).allMatches(xml)) {
    final corpo = rm.group(2)!;
    final numero =
        int.tryParse(_atributo(rm.group(1)!, 'r') ?? '') ??
        (linhas.lastOrNull?.numero ?? 0) + 1;
    final porColuna = <int, String>{};
    var maior = -1;
    for (final cm in RegExp(
      r'<c\b([^>]*?)(?:/>|>(.*?)</c>)',
      dotAll: true,
    ).allMatches(corpo)) {
      final attrs = cm.group(1)!;
      final body = cm.group(2) ?? '';
      final ref = _atributo(attrs, 'r');
      if (ref == null) continue;
      final col = _colunaDeRef(ref);
      if (col == null) continue;
      final t = _atributo(attrs, 't');
      String valor;
      if (t == 'inlineStr') {
        valor = _textosDasTagsT(body);
      } else {
        final v = RegExp(
          r'<v\b[^>]*>(.*?)</v>',
          dotAll: true,
        ).firstMatch(body)?.group(1);
        if (t == 's') {
          final idx = int.tryParse(v ?? '');
          if (idx != null && idx >= 0 && idx < shared.length) {
            valor = shared[idx];
          } else {
            valor = '';
          }
        } else if (t == 'b') {
          valor = v == '1' ? 'TRUE' : 'FALSE';
        } else {
          valor = _desescaparXml(v ?? '');
        }
      }
      porColuna[col] = valor;
      if (col > maior) maior = col;
    }
    if (maior < 0) {
      linhas.add((numero: numero, celulas: const <String>[]));
      continue;
    }
    final linha = List<String>.filled(maior + 1, '');
    porColuna.forEach((i, v) => linha[i] = v);
    linhas.add((numero: numero, celulas: linha));
  }
  return linhas;
}

int? _colunaDeRef(String ref) {
  var col = 0;
  var viuLetra = false;
  for (var i = 0; i < ref.length; i++) {
    final c = ref.codeUnitAt(i);
    if (c >= 0x41 && c <= 0x5a) {
      col = col * 26 + (c - 0x40);
      viuLetra = true;
    } else if (c >= 0x61 && c <= 0x7a) {
      col = col * 26 + (c - 0x60);
      viuLetra = true;
    } else {
      break;
    }
  }
  return viuLetra ? col - 1 : null;
}
