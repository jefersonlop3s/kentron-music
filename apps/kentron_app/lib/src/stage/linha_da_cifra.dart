import 'dart:math' as math;
import 'dart:ui' as ui show BoxHeightStyle;

import 'package:flutter/rendering.dart';
import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/sistemas_de_notacao.dart';
import 'package:material_ui/material_ui.dart';

/// O texto do acorde como o músico lê, com a marca de articulação anotada
/// (`^` push, `>` acento, `<>` let ring) — a mesma notação do ChordPro.
String textoDoAcorde(String acorde, String? articulacao) =>
    switch (articulacao) {
      'push' => '^$acorde',
      'acento' => '>$acorde',
      'let_ring' => '$acorde<>',
      _ => acorde,
    };

/// Tamanho e cores da cifra. As fontes não se escolhem: letra em IBM Plex Sans e
/// acorde em JetBrains Mono, as duas do pacote do app, para a cifra sair igual em
/// todo aparelho (ADR-0023, emenda 1).
@immutable
class EstiloDaCifra {
  const EstiloDaCifra({
    required this.tamanho,
    required this.corDaLetra,
    required this.corDoAcorde,
    this.corDoAtivo,
    this.fundoDoAtivo,
  });

  /// O tamanho da letra. O acorde acompanha, um pouco menor.
  final double tamanho;
  final Color corDaLetra;
  final Color corDoAcorde;

  /// As cores do acorde que está soando.
  final Color? corDoAtivo;
  final Color? fundoDoAtivo;

  TextStyle get letra => TextStyle(
    inherit: false,
    fontFamily: KentronType.sans,
    fontSize: tamanho,
    height: 1.2,
    color: corDaLetra,
    textBaseline: TextBaseline.alphabetic,
  );

  TextStyle get acorde => TextStyle(
    inherit: false,
    fontFamily: KentronType.mono,
    fontSize: tamanho * 0.9,
    fontWeight: FontWeight.w600,
    height: 1.15,
    color: corDoAcorde,
    textBaseline: TextBaseline.alphabetic,
  );

  /// Texto que depende da coluna (ver [LinhasDaCifra]): só a mono o mantém de pé.
  TextStyle get colunas => acorde.copyWith(
    fontWeight: FontWeight.w400,
    height: 1.35,
    color: corDaLetra,
  );

  TextStyle get acordeAtivo => acorde.copyWith(
    fontWeight: FontWeight.w700,
    color: corDoAtivo,
    backgroundColor: fundoDoAtivo,
  );
}

/// As linhas de uma seção, uma embaixo da outra. É o que o Palco, o Estudo, o
/// editor e a importação usam.
///
/// Tablatura e acorde digitado em cima da letra chegam do núcleo como texto comum,
/// sem acorde marcado. Esses trechos dependem da coluna: vão na mono, sem quebrar, e
/// rolam de lado quando não cabem.
class LinhasDaCifra extends StatelessWidget {
  const LinhasDaCifra({
    super.key,
    required this.linhas,
    required this.estilo,
    this.sistema = SistemaDeNotacao.common,
    this.tom,
    this.acordeAtivo,
    this.chaves,
  });

  final List<SongLine> linhas;
  final EstiloDaCifra estilo;

  /// O sistema de notação escolhido em Ajustes. Só troca o nome exibido.
  final SistemaDeNotacao sistema;
  final String? tom;

  /// Qual acorde está soando, contado desde o começo da seção.
  final int? acordeAtivo;

  /// Uma chave por linha: é por ela que o Estudo rola até o acorde que soa.
  final List<GlobalKey>? chaves;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 6,
    children: blocosDaCifra(
      linhas: linhas,
      estilo: estilo,
      sistema: sistema,
      tom: tom,
      acordeAtivo: acordeAtivo,
      chaves: chaves,
    ),
  );
}

final _colunas = RegExp(r'-{3}|(?:^|\S) {3,}\S', multiLine: true);

/// Os pedaços de uma seção que não se partem: uma linha com os acordes dela, ou um
/// trecho que depende da coluna. O [LinhasDaCifra] os empilha; no Palco largo eles
/// se dividem em colunas, e aí o trecho sai em pedaços de até [maxJuntas] linhas.
List<Widget> blocosDaCifra({
  required List<SongLine> linhas,
  required EstiloDaCifra estilo,
  SistemaDeNotacao sistema = SistemaDeNotacao.common,
  String? tom,
  int? acordeAtivo,
  List<GlobalKey>? chaves,
  int? maxJuntas,
}) {
  final filhos = <Widget>[];
  var ativo = acordeAtivo ?? -1;
  for (var i = 0; i < linhas.length;) {
    var fim = i;
    while (fim < linhas.length && linhas[fim].chords.isEmpty) {
      fim++;
    }
    final soTexto = linhas.sublist(i, fim).map((l) => l.text).join('\n');
    if (_colunas.hasMatch(soTexto)) {
      final passo = maxJuntas ?? fim - i;
      for (var j = i; j < fim; j += passo) {
        filhos.add(
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Text(
              linhas
                  .sublist(j, math.min(j + passo, fim))
                  .map((l) => l.text)
                  .join('\n'),
              softWrap: false,
              style: estilo.colunas,
            ),
          ),
        );
      }
      i = fim;
      continue;
    }
    for (fim = math.max(fim, i + 1); i < fim; i++) {
      final linha = linhas[i];
      filhos.add(
        LinhaDaCifra(
          key: chaves?.elementAtOrNull(i),
          linha: linha,
          estilo: estilo,
          sistema: sistema,
          tom: tom,
          acordeAtivo: ativo >= 0 && ativo < linha.chords.length ? ativo : null,
        ),
      );
      ativo -= linha.chords.length;
    }
  }
  return filhos;
}

/// Uma linha da cifra: **cada acorde começa onde começa a sílaba dele**.
///
/// A letra é um texto só e quebra sozinha, entre palavras. O acorde não entra na
/// quebra: é posto depois, em cima da sílaba, no lugar em que ela caiu. Por isso
/// não há largura de tela nem tamanho de letra que o solte (E-016, F0.1). Antes
/// eram dois textos, um para os acordes e um para a letra, e cada um quebrava no
/// seu ponto.
///
/// A letra só abre espaço quando dois acordes se encostariam, e abre entre palavras
/// sempre que há um espaço entre os dois.
class LinhaDaCifra extends StatefulWidget {
  const LinhaDaCifra({
    super.key,
    required this.linha,
    required this.estilo,
    this.sistema = SistemaDeNotacao.common,
    this.tom,
    this.acordeAtivo,
  });

  final SongLine linha;
  final EstiloDaCifra estilo;
  final SistemaDeNotacao sistema;
  final String? tom;

  /// Qual acorde desta linha está soando, na ordem de `linha.chords`.
  final int? acordeAtivo;

  @override
  State<LinhaDaCifra> createState() => _LinhaDaCifraState();
}

class _LinhaDaCifraState extends State<LinhaDaCifra> {
  Object? _chaveDoPlano;
  _Plano? _plano;

  @override
  Widget build(BuildContext context) {
    final linha = widget.linha;
    final estilo = widget.estilo;
    final nomes = <String>[
      for (final a in linha.chords)
        textoDoAcorde(
          nomeDoAcorde(a.chord, widget.sistema, tom: widget.tom),
          a.articulacao,
        ),
    ];
    // O núcleo entrega na ordem da letra; a ordem aqui não depende disso.
    final ordem = <int>[for (var i = 0; i < nomes.length; i++) i]
      ..sort((a, b) {
        final p = linha.chords[a].position.compareTo(linha.chords[b].position);
        return p != 0 ? p : a.compareTo(b);
      });
    final acordes = <Widget>[
      for (final i in ordem)
        Text(
          nomes[i],
          softWrap: false,
          style: i == widget.acordeAtivo ? estilo.acordeAtivo : estilo.acorde,
        ),
    ];
    final Widget corpo;
    if (linha.text.trim().isEmpty) {
      // Trecho só tocado: não há sílaba, os acordes vão em fila.
      corpo = Wrap(
        spacing: estilo.tamanho,
        runSpacing: estilo.tamanho * 0.25,
        children: acordes,
      );
    } else {
      final escala = MediaQuery.textScalerOf(context);
      final negrito = MediaQuery.boldTextOf(context);
      corpo = LayoutBuilder(
        builder: (context, limites) {
          final chave = (
            linha,
            widget.sistema,
            widget.tom,
            estilo.tamanho,
            escala,
            negrito,
            limites.maxWidth,
          );
          if (_chaveDoPlano != chave) {
            _chaveDoPlano = chave;
            _plano = _Plano.montar(
              letra: linha.text,
              posicoes: <int>[for (final i in ordem) linha.chords[i].position],
              nomes: <String>[for (final i in ordem) nomes[i]],
              estilo: estilo,
              escala: escala,
              negrito: negrito,
              largura: limites.maxWidth,
            );
          }
          final plano = _plano!;
          return _AcordesSobreALetra(
            apoios: plano.apoios,
            vao: plano.vao,
            letra: Text.rich(
              plano.letra,
              style: estilo.letra,
              softWrap: true,
              overflow: TextOverflow.visible,
              textAlign: TextAlign.left,
              textDirection: TextDirection.ltr,
              textWidthBasis: TextWidthBasis.parent,
              // O espaço do acorde é aberto em cima da letra, não dos dois lados.
              textHeightBehavior: const TextHeightBehavior(),
              textScaler: escala,
            ),
            acordes: acordes,
          );
        },
      );
    }
    // Um nó só para o leitor de tela, com o acorde antes da palavra dele.
    return Semantics(
      label: _emVoz(linha, ordem, nomes),
      excludeSemantics: true,
      child: corpo,
    );
  }

  /// “C Santo, G santo”: a linha como se diz em voz alta.
  static String _emVoz(SongLine linha, List<int> ordem, List<String> nomes) {
    final ditos = StringBuffer();
    var k = 0;
    var coluna = 0;
    void acordesAte(int fim) {
      while (k < ordem.length && linha.chords[ordem[k]].position < fim) {
        ditos.write('${nomes[ordem[k++]]} ');
      }
    }

    for (final palavra in linha.text.split(' ')) {
      final fim = coluna + palavra.runes.length;
      acordesAte(fim);
      if (palavra.isNotEmpty) ditos.write('$palavra ');
      coluna = fim + 1;
    }
    acordesAte(1 << 30);
    return ditos.toString().trimRight();
  }
}

/// Um ponto da letra com acorde em cima: a faixa da sílaba no texto e quantos
/// acordes começam ali.
class _Apoio {
  _Apoio(this.inicio, this.fim, {required this.depois});

  final int inicio;
  final int fim;

  /// Acorde tocado depois da última sílaba: fica à direita dela.
  final bool depois;
  int acordes = 1;
}

/// O que a letra precisa mudar para caber com os acordes: onde abrir espaço, onde
/// a linha fica mais alta e, se um acorde for sair pela direita, onde quebrar.
class _Plano {
  const _Plano(this.letra, this.apoios, this.vao);

  factory _Plano.montar({
    required String letra,
    required List<int> posicoes,
    required List<String> nomes,
    required EstiloDaCifra estilo,
    required TextScaler escala,
    required bool negrito,
    required double largura,
  }) {
    TextStyle comNegrito(TextStyle s) =>
        negrito ? s.copyWith(fontWeight: FontWeight.bold) : s;
    final estiloDaLetra = comNegrito(estilo.letra);
    final estiloDoAcorde = comNegrito(estilo.acorde);
    T medir<T>(
      InlineSpan texto,
      T Function(TextPainter) ler, [
      double limite = double.infinity,
    ]) {
      final p = TextPainter(
        text: texto,
        textDirection: TextDirection.ltr,
        textScaler: escala,
      )..layout(maxWidth: limite);
      final lido = ler(p);
      p.dispose();
      return lido;
    }

    final apoios = _apoios(letra, posicoes);
    if (apoios.isEmpty) {
      return _Plano(TextSpan(text: letra), apoios, 0);
    }
    // Uma medida só para tudo: um acorde por linha e, na última, uma letra na
    // altura que a fonte dela pede.
    final regua = medir(
      TextSpan(
        children: <TextSpan>[
          for (final nome in nomes)
            TextSpan(text: '$nome\n', style: estiloDoAcorde),
          TextSpan(
            text: 'Á',
            style: TextStyle(
              inherit: false,
              fontFamily: estiloDaLetra.fontFamily,
              fontSize: estiloDaLetra.fontSize,
              fontWeight: estiloDaLetra.fontWeight,
              textBaseline: TextBaseline.alphabetic,
            ),
          ),
        ],
      ),
      (p) => p.computeLineMetrics(),
    );
    final vao = escala.scale(estiloDoAcorde.fontSize!) * 0.6;
    final larguras = <double>[];
    var n = 0;
    for (final a in apoios) {
      var soma = vao * (a.acordes - 1);
      for (var j = 0; j < a.acordes; j++) {
        soma += regua[n++].width;
      }
      larguras.add(soma);
    }

    // A linha com acorde cresce só para cima, o tanto que o acorde ocupa.
    final natural = regua.last;
    final alturaDoAcorde = regua.first.ascent + regua.first.descent;
    final comAcorde =
        (alturaDoAcorde + natural.ascent * 0.92) *
        (natural.ascent + natural.descent) /
        natural.ascent /
        escala.scale(estiloDaLetra.fontSize!);

    TextSpan montar(Map<int, double> espacos, Set<int> quebras) {
      final texto = quebras.isEmpty
          ? letra
          : String.fromCharCodes(<int>[
              for (var i = 0; i < letra.length; i++)
                quebras.contains(i) ? 0x0A : letra.codeUnitAt(i),
            ]);
      final fins = <int, int>{
        for (final a in apoios) a.inicio: a.fim,
        for (final i in espacos.keys) i: _grafema(letra, i).fim,
      };
      final altos = <int>{for (final a in apoios) a.inicio};
      final partes = <TextSpan>[];
      var cursor = 0;
      for (final i in fins.keys.toList()..sort()) {
        if (i > cursor) {
          partes.add(TextSpan(text: texto.substring(cursor, i)));
        }
        cursor = fins[i]!;
        partes.add(
          TextSpan(
            text: texto.substring(i, cursor),
            style: TextStyle(
              height: altos.contains(i) ? comAcorde : null,
              letterSpacing: espacos[i],
            ),
          ),
        );
      }
      if (cursor < texto.length) {
        partes.add(TextSpan(text: texto.substring(cursor)));
      }
      return TextSpan(children: partes);
    }

    T dispor<T>(
      Map<int, double> espacos,
      Set<int> quebras,
      double limite,
      T Function(TextPainter) ler,
    ) => medir(
      TextSpan(
        style: estiloDaLetra,
        children: <InlineSpan>[montar(espacos, quebras)],
      ),
      ler,
      limite,
    );
    TextBox caixa(TextPainter p, _Apoio a) => p
        .getBoxesForSelection(
          TextSelection(baseOffset: a.inicio, extentOffset: a.fim),
        )
        .first;

    // 1. Abrir espaço na letra só onde dois acordes se encostariam.
    final soltas = dispor(
      const <int, double>{},
      const <int>{},
      double.infinity,
      (p) => <TextBox>[for (final a in apoios) caixa(p, a)],
    );
    final espacos = <int, double>{};
    for (var i = 0; i < apoios.length; i++) {
      final a = apoios[i];
      final fimDoAnterior = i == 0
          ? double.negativeInfinity
          : soltas[i - 1].left + larguras[i - 1] + vao;
      final int onde;
      final double falta;
      if (a.depois) {
        final fimDaLetra = soltas[i].right;
        onde = a.inicio;
        falta =
            math.max(fimDaLetra + vao, fimDoAnterior) +
            larguras[i] -
            fimDaLetra;
      } else {
        falta = fimDoAnterior - soltas[i].left;
        if (falta <= 0) continue;
        final espaco = letra.lastIndexOf(' ', a.inicio - 1);
        onde = espaco >= apoios[i - 1].inicio
            ? espaco
            : _grafema(letra, a.inicio - 1).inicio;
      }
      espacos[onde] = (espacos[onde] ?? 0) + falta;
    }

    // 2. Acorde que sairia pela direita leva a palavra dele para a linha de baixo.
    final quebras = <int>{};
    if (largura.isFinite) {
      final comAcordeEmCima = <int>{for (final a in apoios) a.inicio};
      int? quebraQueFalta(TextPainter p) {
        for (var i = 0; i < apoios.length; i++) {
          final a = apoios[i];
          final fim = a.depois
              ? caixa(p, a).right
              : caixa(p, a).left + larguras[i];
          if (fim <= largura + 0.5) continue;
          final inicio = p
              .getLineBoundary(TextPosition(offset: a.inicio))
              .start;
          for (var k = a.inicio - 1; k > inicio; k--) {
            if (letra.codeUnitAt(k) == 0x20 && !comAcordeEmCima.contains(k)) {
              return k;
            }
          }
        }
        return null;
      }

      for (
        int? k;
        (k = dispor(espacos, quebras, largura, quebraQueFalta)) != null;
      ) {
        quebras.add(k!);
      }
    }
    return _Plano(montar(espacos, quebras), apoios, vao);
  }

  final TextSpan letra;
  final List<_Apoio> apoios;
  final double vao;

  /// Da coluna do núcleo, contada em caracteres, para a faixa no texto do Dart.
  /// Acento combinante e emoji contam como a letra a que pertencem.
  static List<_Apoio> _apoios(String letra, List<int> posicoes) {
    final colunas = <int>[0];
    for (final c in letra.runes) {
      colunas.add(colunas.last + (c > 0xFFFF ? 2 : 1));
    }
    final fimVisivel = letra.trimRight().length;
    final apoios = <_Apoio>[];
    for (final p in posicoes) {
      final coluna = p < colunas.length ? colunas[p] : letra.length;
      final depois = coluna >= fimVisivel;
      final g = _grafema(letra, depois ? fimVisivel - 1 : coluna);
      final ultimo = apoios.lastOrNull;
      if (ultimo != null &&
          ultimo.inicio == g.inicio &&
          ultimo.depois == depois) {
        ultimo.acordes++;
      } else {
        apoios.add(_Apoio(g.inicio, g.fim, depois: depois));
      }
    }
    return apoios;
  }

  static ({int inicio, int fim}) _grafema(String texto, int indice) {
    final g = CharacterRange.at(texto, indice, indice + 1);
    final inicio = g.stringBeforeLength;
    return (inicio: inicio, fim: inicio + g.current.length);
  }
}

/// Dispõe a letra e põe cada acorde em cima da sílaba, no lugar em que o texto já
/// disposto diz que ela está.
class _AcordesSobreALetra extends MultiChildRenderObjectWidget {
  _AcordesSobreALetra({
    required this.apoios,
    required this.vao,
    required Widget letra,
    required List<Widget> acordes,
  }) : super(children: <Widget>[letra, ...acordes]);

  final List<_Apoio> apoios;
  final double vao;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderAcordesSobreALetra(apoios, vao);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderAcordesSobreALetra renderObject,
  ) => renderObject.mudar(apoios, vao);
}

class _Lugar extends ContainerBoxParentData<RenderBox> {}

class _RenderAcordesSobreALetra extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _Lugar>,
        RenderBoxContainerDefaultsMixin<RenderBox, _Lugar> {
  _RenderAcordesSobreALetra(this._apoios, this._vao);

  List<_Apoio> _apoios;
  double _vao;

  void mudar(List<_Apoio> apoios, double vao) {
    if (identical(apoios, _apoios) && vao == _vao) return;
    _apoios = apoios;
    _vao = vao;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _Lugar) child.parentData = _Lugar();
  }

  static RenderParagraph _paragrafo(RenderObject raiz) {
    var atual = raiz;
    while (atual is! RenderParagraph) {
      late RenderObject filho;
      atual.visitChildren((f) => filho = f);
      atual = filho;
    }
    return atual;
  }

  @override
  void performLayout() {
    final letra = firstChild!
      ..layout(constraints.loosen(), parentUsesSize: true);
    final texto = _paragrafo(letra);
    var direita = letra.size.width;
    var acorde = childAfter(letra);
    for (final a in _apoios) {
      final grupo = <RenderBox>[];
      var largura = _vao * (a.acordes - 1);
      for (var j = 0; j < a.acordes && acorde != null; j++) {
        acorde.layout(const BoxConstraints(), parentUsesSize: true);
        largura += acorde.size.width;
        grupo.add(acorde);
        acorde = childAfter(acorde);
      }
      final silaba = texto
          .getBoxesForSelection(
            TextSelection(baseOffset: a.inicio, extentOffset: a.fim),
            boxHeightStyle: ui.BoxHeightStyle.max,
          )
          .first;
      var x = a.depois ? silaba.right - largura : silaba.left;
      // Só acontece com uma palavra mais larga que a tela.
      x = math.max(0, math.min(x, constraints.maxWidth - largura));
      for (final c in grupo) {
        (c.parentData! as _Lugar).offset = Offset(x, silaba.top);
        x += c.size.width + _vao;
      }
      direita = math.max(direita, x - _vao);
    }
    size = constraints.constrain(Size(direita, letra.size.height));
  }

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}
