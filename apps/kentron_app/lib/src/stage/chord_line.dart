import 'package:kentron_app/src/rust/bridge.dart';

/// Monta a linha de acordes que fica acima da letra.
///
/// O núcleo devolve cada acorde com a coluna onde ele começa na letra, contada
/// em caracteres (`ChordPlacement::position`). Como a cifra é desenhada em
/// fonte monoespaçada, coluna de caractere é coluna de texto — desde que a
/// letra não tenha caracteres fora do BMP (emoji, por exemplo). Nesse caso o
/// alinhamento desloca; limite conhecido, não bug.
///
/// Acorde que invadiria o anterior é empurrado para a direita: acorde e letra
/// nunca se sobrescrevem, porque a letra é o que a banda canta.
String chordLine(List<ChordMark> marks) => montarLinhaDeAcordes(marks).texto;

/// Um acorde dentro da linha montada: a metade aberta `[inicio, fim)` do texto.
class FaixaDeAcorde {
  const FaixaDeAcorde(this.inicio, this.fim);

  final int inicio;
  final int fim;
}

/// A linha de acordes montada, com a faixa de cada marca **na ordem de entrada**.
///
/// O estudo guiado usa as faixas para acender só o acorde que está soando; a
/// linha em si é a mesma de sempre (`chordLine`).
class LinhaDeAcordes {
  const LinhaDeAcordes({required this.texto, required this.faixas});

  final String texto;

  /// Uma faixa por marca de entrada; `null` quando a marca não gerou texto
  /// (não acontece com acorde nomeado, mas o tipo não mente).
  final List<FaixaDeAcorde?> faixas;
}

/// O texto do acorde como o músico lê, com a marca de articulação anotada
/// (`^` push, `>` acento, `<>` let ring) — a mesma notação do ChordPro.
String textoDoAcorde(ChordMark mark) {
  final String? marca = mark.articulacao;
  return switch (marca) {
    'push' => '^${mark.chord}',
    'acento' => '>${mark.chord}',
    'let_ring' => '${mark.chord}<>',
    _ => mark.chord,
  };
}

/// Monta a linha de acordes e devolve também onde cada acorde caiu.
///
/// Acorde que invadiria o anterior é empurrado para a direita (a regra do
/// `chordLine`): a faixa é a posição **final**, já depois desse empurrão.
LinhaDeAcordes montarLinhaDeAcordes(List<ChordMark> marks) {
  final ordenados =
      <({int indice, ChordMark mark})>[
        for (var i = 0; i < marks.length; i++) (indice: i, mark: marks[i]),
      ]..sort((a, b) {
        final porPosicao = a.mark.position.compareTo(b.mark.position);
        return porPosicao != 0 ? porPosicao : a.indice.compareTo(b.indice);
      });
  final faixas = List<FaixaDeAcorde?>.filled(marks.length, null);
  final buffer = StringBuffer();
  var coluna = 0;
  for (final item in ordenados) {
    final mark = item.mark;
    // Acorde que começa na coluna onde o anterior terminou precisa de **um
    // espaço**: `Asus2` + `Em` na coluna 5 viravam `Asus2Em` (visto no aparelho,
    // 2026-12-06). Só há separação quando a letra separa; sem letra, o acorde
    // nunca pode colar no anterior.
    final alvo = (coluna > 0 && mark.position <= coluna)
        ? coluna + 1
        : mark.position;
    if (alvo > coluna) {
      buffer.write(''.padRight(alvo - coluna));
    }
    final inicio = buffer.length;
    final texto = textoDoAcorde(mark);
    buffer.write(texto);
    faixas[item.indice] = FaixaDeAcorde(inicio, buffer.length);
    coluna = alvo + texto.length;
  }
  return LinhaDeAcordes(texto: buffer.toString(), faixas: faixas);
}
