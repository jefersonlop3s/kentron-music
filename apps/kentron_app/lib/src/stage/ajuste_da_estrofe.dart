import 'dart:math' as math;

import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:material_ui/material_ui.dart';

/// Como uma estrofe se projeta numa área: em quantas páginas e com que letra.
class EstrofeAjustada {
  const EstrofeAjustada({required this.paginas, required this.tamanho});

  /// As linhas de cada página; uma só sempre que a estrofe inteira cabe.
  final List<List<String>> paginas;

  /// O tamanho da letra, igual em todas as páginas da estrofe.
  final double tamanho;
}

/// O espaço entre uma linha da letra e a seguinte, em relação ao tamanho. Maior
/// que o de dentro da linha: quem lê sabe onde o verso quebrou e onde acabou.
const kEntreVersos = 0.18;

/// O estilo da letra projetada. Diz tudo e não herda nada: a medida com
/// `TextPainter` não vê o tema, e o espaço entre letras dele fazia a estrofe
/// medida como inteira passar da tela.
TextStyle estiloDaProjecao(double tamanho) => TextStyle(
  inherit: false,
  fontFamily: KentronType.sans,
  fontSize: tamanho,
  height: 1.24,
  fontWeight: FontWeight.w600,
);

/// O maior tamanho em que [linhas] cabem **inteiras** em [area] (E-016 F4.6,
/// PRO-1), sem rolar e sem partir palavra. Se até 15% a menos deixa cada verso
/// numa linha só, fica esse: um verso com uma palavra embaixo se lê pior.
///
/// [ladoMenor] é o da tela: a letra não passa de 12% dele, para um verso curto
/// não tomar o telão, nem desce de 1/22 dele, para se ler de longe. Só quando nem
/// na menor letra a estrofe cabe ela se divide em páginas parecidas.
EstrofeAjustada ajustarEstrofe(
  List<String> linhas,
  Size area, {
  required double ladoMenor,
}) {
  final maior = math.max(24, (ladoMenor * 0.12).floor());
  final menor = math.min(maior, math.max(22, (ladoMenor / 22).ceil()));
  if (linhas.isEmpty || area.isEmpty) {
    return EstrofeAjustada(
      paginas: <List<String>>[linhas],
      tamanho: maior.toDouble(),
    );
  }
  for (var n = 1; ; n++) {
    final paginas = _dividir(linhas, n);
    final ultima = paginas.length == linhas.length;
    // Um verso só que não cabe nem na menor letra encolhe o que for preciso.
    final tamanho = _maiorQueCabe(paginas, area, ultima ? 8 : menor, maior);
    if (tamanho != null || ultima) {
      return EstrofeAjustada(
        paginas: paginas,
        tamanho: (tamanho ?? 8).toDouble(),
      );
    }
  }
}

List<List<String>> _dividir(List<String> linhas, int paginas) {
  final porPagina = (linhas.length / paginas).ceil();
  return <List<String>>[
    for (var i = 0; i < linhas.length; i += porPagina)
      linhas.sublist(i, math.min(i + porPagina, linhas.length)),
  ];
}

int? _maiorQueCabe(
  List<List<String>> paginas,
  Size area,
  int menor,
  int maior,
) {
  bool cabe(int tamanho) => paginas.every((p) => _cabe(p, area, tamanho));
  if (!cabe(menor)) return null;
  var (baixo, alto) = (menor, maior);
  while (baixo < alto) {
    final meio = (baixo + alto + 1) ~/ 2;
    if (cabe(meio)) {
      baixo = meio;
    } else {
      alto = meio - 1;
    }
  }
  final naMesmaLinha = _semQuebrar(paginas, area.width);
  return naMesmaLinha >= math.max(menor, baixo * 0.85)
      ? math.min(naMesmaLinha, baixo)
      : baixo;
}

/// O maior tamanho em que nenhum verso quebra de linha.
int _semQuebrar(List<List<String>> paginas, double largura) {
  const regua = 100.0;
  var maior = 1.0;
  for (final linha in paginas.expand((p) => p)) {
    final texto = TextPainter(
      text: TextSpan(text: linha, style: estiloDaProjecao(regua)),
      textDirection: TextDirection.ltr,
    )..layout();
    maior = math.max(maior, texto.width);
    texto.dispose();
  }
  // Um ponto de folga: a largura não cresce exatamente com o tamanho.
  return (regua * largura / maior * 0.99).floor();
}

bool _cabe(List<String> linhas, Size area, int tamanho) {
  var altura = (linhas.length - 1) * kEntreVersos * tamanho;
  for (final linha in linhas) {
    final texto = TextPainter(
      text: TextSpan(text: linha, style: estiloDaProjecao(tamanho.toDouble())),
      textDirection: TextDirection.ltr,
    )..layout();
    // Sem limite de largura, `minIntrinsicWidth` é a maior palavra: além da
    // área, ela se partiria.
    final parte = texto.minIntrinsicWidth > area.width;
    texto.layout(maxWidth: area.width);
    altura += texto.height;
    texto.dispose();
    if (parte || altura > area.height) return false;
  }
  return true;
}
