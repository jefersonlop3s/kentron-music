/// O glossário musical do projeto (`docs/glossario-musical.md`) lido no app:
/// parser das entradas, busca e normalização.
///
/// As entradas são as linhas `* **Termo:** definição` (ou `* **Termo**: …`),
/// sob as seções `##` e subseções `###`. O texto da definição é preservado como
/// está no documento — a tela não reescreve o conteúdo do dono.
library;

/// Uma entrada do glossário.
class TermoDeGlossario {
  const TermoDeGlossario({
    required this.secao,
    required this.subsecao,
    required this.termo,
    required this.definicao,
  });

  final String secao;
  final String subsecao;
  final String termo;
  final String definicao;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TermoDeGlossario &&
          secao == other.secao &&
          subsecao == other.subsecao &&
          termo == other.termo &&
          definicao == other.definicao;

  @override
  int get hashCode =>
      secao.hashCode ^ subsecao.hashCode ^ termo.hashCode ^ definicao.hashCode;
}

/// O texto partido no que é normal e no que o documento pôs entre asteriscos,
/// que se lê em itálico.
List<({String texto, bool italico})> trechosDoGlossario(String texto) {
  final partes = texto.split('*');
  return <({String texto, bool italico})>[
    for (final (i, parte) in partes.indexed)
      if (parte.isNotEmpty) (texto: parte, italico: i.isOdd),
  ];
}

final RegExp _linhaDeTermo = RegExp(r'^\*\s+\*\*(.+?)(?::\*\*|\*\*:)\s*(.*)$');
final RegExp _numeracaoDeTitulo = RegExp(r'^\d+(?:\.\d+)*\.\s*');

String _semNumeracao(String titulo) =>
    titulo.replaceFirst(_numeracaoDeTitulo, '').trim();

/// Lê o Markdown do glossário nas entradas estruturadas. Linhas fora do formato
/// (introdução, próximas seções) são ignoradas — nunca viram termo inventado.
List<TermoDeGlossario> analisarGlossario(String markdown) {
  var secao = '';
  var subsecao = '';
  final termos = <TermoDeGlossario>[];
  for (final bruta in markdown.replaceAll('\r\n', '\n').split('\n')) {
    final linha = bruta.trim();
    if (linha.startsWith('## ')) {
      secao = _semNumeracao(linha.substring(3));
      subsecao = '';
    } else if (linha.startsWith('### ')) {
      subsecao = _semNumeracao(linha.substring(4));
    } else if (linha.startsWith('* ')) {
      final achado = _linhaDeTermo.firstMatch(linha);
      if (achado == null) continue;
      final termo = achado.group(1)!.trim();
      final definicao = achado.group(2)!.trim();
      if (termo.isEmpty || definicao.isEmpty) continue;
      termos.add(
        TermoDeGlossario(
          secao: secao,
          subsecao: subsecao,
          termo: termo,
          definicao: definicao,
        ),
      );
    }
  }
  return termos;
}

const Map<String, String> _dobradas = <String, String>{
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
  'ý': 'y',
  'ÿ': 'y',
};

/// Minúsculas e sem acento: buscar `sincope` encontra `Síncope`.
String normalizarBuscaDeGlossario(String texto) {
  final baixo = texto.toLowerCase();
  final saida = StringBuffer();
  for (final rune in baixo.runes) {
    final caractere = String.fromCharCode(rune);
    saida.write(_dobradas[caractere] ?? caractere);
  }
  return saida.toString();
}

/// Filtra as entradas: cada palavra da consulta precisa aparecer no termo, na
/// definição ou no título da seção/subseção (sem acento, sem caixa). Consulta
/// vazia devolve tudo, na ordem do documento.
List<TermoDeGlossario> buscarNoGlossario(
  List<TermoDeGlossario> termos,
  String consulta,
) {
  final palavras = normalizarBuscaDeGlossario(
    consulta,
  ).split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList(growable: false);
  if (palavras.isEmpty) return termos;
  return <TermoDeGlossario>[
    for (final termo in termos)
      if (palavras.every(
        (palavra) => normalizarBuscaDeGlossario(
          '${termo.termo} ${termo.definicao} ${termo.secao} ${termo.subsecao}',
        ).contains(palavra),
      ))
        termo,
  ];
}
