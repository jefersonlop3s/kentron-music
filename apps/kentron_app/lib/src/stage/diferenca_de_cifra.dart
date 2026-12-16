/// O que muda entre duas cifras (ADR-0040, fatia 3): a comparação que a tela do
/// histórico mostra antes de o músico trocar a cifra em uso por outra revisão.
///
/// É texto contra texto, **linha a linha**: as duas revisões são o ChordPro
/// canônico que o núcleo escreve, então uma linha igual é uma linha igual (não há
/// espaço sobrando nem ordem de campos a normalizar aqui).
library;

/// O que aconteceu com uma linha ao ir de uma cifra à outra.
enum TipoDeLinha {
  /// A linha existe nas duas.
  igual,

  /// A linha só existe na cifra de antes: sai.
  saiu,

  /// A linha só existe na cifra de depois: entra.
  entrou,
}

/// Uma linha da comparação.
class LinhaComparada {
  const LinhaComparada(this.tipo, this.texto);

  final TipoDeLinha tipo;
  final String texto;

  @override
  bool operator ==(Object other) =>
      other is LinhaComparada && other.tipo == tipo && other.texto == texto;

  @override
  int get hashCode => Object.hash(tipo, texto);

  @override
  String toString() => '${tipo.name}: $texto';
}

/// Acima deste número de células na tabela do alinhamento, a comparação não
/// alinha: o custo cresce com o produto das linhas, e uma cifra de verdade tem
/// dezenas delas (a de 2 KB das medidas tem ~40). É um teto de defesa, não um uso
/// esperado.
const int tetoDeCelulasDaComparacao = 4000000;

/// As linhas que mudam ao ir de [antes] a [depois], na ordem em que aparecem.
///
/// Dentro de um trecho trocado, o que **sai** vem antes do que **entra**. Quando a
/// tabela do alinhamento passaria de [tetoDeCelulasDaComparacao], devolve tudo o
/// que era de [antes] como `saiu` e tudo o que é de [depois] como `entrou`: a tela
/// segue mostrando as duas, só não diz o que ficou igual.
List<LinhaComparada> compararLinhas(String antes, String depois) {
  final a = _linhas(antes);
  final b = _linhas(depois);

  // O começo e o fim iguais não entram na tabela.
  var inicio = 0;
  while (inicio < a.length && inicio < b.length && a[inicio] == b[inicio]) {
    inicio++;
  }
  var fimA = a.length;
  var fimB = b.length;
  while (fimA > inicio && fimB > inicio && a[fimA - 1] == b[fimB - 1]) {
    fimA--;
    fimB--;
  }

  final resultado = <LinhaComparada>[
    for (var i = 0; i < inicio; i++) LinhaComparada(TipoDeLinha.igual, a[i]),
  ];

  final meioA = a.sublist(inicio, fimA);
  final meioB = b.sublist(inicio, fimB);
  resultado.addAll(_alinhar(meioA, meioB));

  for (var i = fimA; i < a.length; i++) {
    resultado.add(LinhaComparada(TipoDeLinha.igual, a[i]));
  }
  return resultado;
}

/// `true` quando a comparação não tem uma linha que saia ou entre.
bool semDiferenca(List<LinhaComparada> linhas) =>
    linhas.every((LinhaComparada l) => l.tipo == TipoDeLinha.igual);

List<String> _linhas(String texto) {
  if (texto.isEmpty) return const <String>[];
  final linhas = texto.split('\n').map(_semRetorno).toList();
  // O `\n` final não é uma linha a mais.
  if (linhas.isNotEmpty && linhas.last.isEmpty) linhas.removeLast();
  return linhas;
}

String _semRetorno(String linha) =>
    linha.endsWith('\r') ? linha.substring(0, linha.length - 1) : linha;

/// O alinhamento do miolo: a maior subsequência comum, lida do começo.
List<LinhaComparada> _alinhar(List<String> a, List<String> b) {
  if (a.isEmpty && b.isEmpty) return const <LinhaComparada>[];
  if ((a.length + 1) * (b.length + 1) > tetoDeCelulasDaComparacao) {
    return <LinhaComparada>[
      for (final l in a) LinhaComparada(TipoDeLinha.saiu, l),
      for (final l in b) LinhaComparada(TipoDeLinha.entrou, l),
    ];
  }

  // `t[i][j]` é o tamanho da maior subsequência comum de `a[i:]` e `b[j:]`.
  final t = List<List<int>>.generate(
    a.length + 1,
    (_) => List<int>.filled(b.length + 1, 0),
  );
  for (var i = a.length - 1; i >= 0; i--) {
    for (var j = b.length - 1; j >= 0; j--) {
      t[i][j] = a[i] == b[j]
          ? t[i + 1][j + 1] + 1
          : (t[i + 1][j] >= t[i][j + 1] ? t[i + 1][j] : t[i][j + 1]);
    }
  }

  final saida = <LinhaComparada>[];
  var i = 0;
  var j = 0;
  while (i < a.length && j < b.length) {
    if (a[i] == b[j]) {
      saida.add(LinhaComparada(TipoDeLinha.igual, a[i]));
      i++;
      j++;
    } else if (t[i + 1][j] >= t[i][j + 1]) {
      saida.add(LinhaComparada(TipoDeLinha.saiu, a[i]));
      i++;
    } else {
      saida.add(LinhaComparada(TipoDeLinha.entrou, b[j]));
      j++;
    }
  }
  for (; i < a.length; i++) {
    saida.add(LinhaComparada(TipoDeLinha.saiu, a[i]));
  }
  for (; j < b.length; j++) {
    saida.add(LinhaComparada(TipoDeLinha.entrou, b[j]));
  }
  return saida;
}
