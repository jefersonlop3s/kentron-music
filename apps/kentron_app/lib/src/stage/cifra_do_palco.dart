import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/linha_da_cifra.dart';
import 'package:kentron_app/src/stage/sistemas_de_notacao.dart';
import 'package:material_ui/material_ui.dart';

/// A cifra do Palco, e como se anda por ela **sem mirar** (E-016, F1.2): tocar na
/// metade de baixo avança meia página, na de cima volta. O mesmo com as setas,
/// Page Up e Page Down e a barra de espaço, que é o que os pedais mandam.
///
/// Meia página, e não uma: a última linha lida continua na tela. No fim não
/// acontece nada; trocar de música é sempre uma escolha.
///
/// Na tela larga a cifra se divide em **colunas** (F1.6), com o menor número delas
/// em que a música cabe inteira. Quando nem assim cabe, anda uma coluna por vez.
class CifraDoPalco extends StatefulWidget {
  const CifraDoPalco({
    super.key,
    required this.musica,
    required this.secoes,
    required this.estilo,
    required this.sistema,
    required this.tom,
  });

  /// Quando muda, a leitura recomeça do alto. Trocar o tom não muda a música.
  final Object musica;
  final List<SongSection> secoes;
  final EstiloDaCifra estilo;
  final SistemaDeNotacao sistema;
  final String? tom;

  @override
  State<CifraDoPalco> createState() => CifraDoPalcoState();
}

class CifraDoPalcoState extends State<CifraDoPalco> {
  final ScrollController _rolagem = ScrollController(keepScrollOffset: false);

  /// Para onde a cifra está indo: dois toques seguidos somam.
  double? _destino;

  static const _margem = EdgeInsets.fromLTRB(16, 8, 16, 16);

  /// O espaço entre uma coluna e outra.
  static const _vao = 32.0;

  /// Abaixo disto uma coluna mostra poucas linhas, e ler em zigue-zague cansa
  /// mais do que rolar. É o caso do celular deitado.
  static const _alturaMinima = 360.0;

  /// A largura, em letras, que uma coluna precisa ter para a frase não quebrar
  /// em pedacinhos.
  static const _larguraEmLetras = 20.0;

  @override
  void didUpdateWidget(CifraDoPalco oldWidget) {
    super.didUpdateWidget(oldWidget);
    // A área que rola nasce de novo, no alto (ver a chave dela no `build`).
    if (oldWidget.musica != widget.musica) _destino = null;
  }

  @override
  void dispose() {
    _rolagem.dispose();
    super.dispose();
  }

  /// Uma coluna com o vão dela; `null` quando a cifra rola para baixo.
  double? _passo;

  void avancar() => _virar(1);

  void voltar() => _virar(-1);

  void _virar(int sentido) {
    if (!_rolagem.hasClients) return;
    final posicao = _rolagem.position;
    final destino =
        ((_destino ?? posicao.pixels) +
                sentido * (_passo ?? posicao.viewportDimension / 2))
            .clamp(posicao.minScrollExtent, posicao.maxScrollExtent);
    if (destino == posicao.pixels && _destino == null) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _rolagem.jumpTo(destino);
      return;
    }
    _destino = destino;
    unawaited(
      _rolagem
          .animateTo(
            destino,
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOut,
          )
          .whenComplete(() {
            if (_destino == destino) _destino = null;
          }),
    );
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      // O leitor de tela rola pela própria área; este toque não tem nome.
      excludeFromSemantics: true,
      onTapUp: (toque) => toque.localPosition.dy >= context.size!.height / 2
          ? avancar()
          : voltar(),
      child: KeyedSubtree(
        key: ValueKey<Object>(widget.musica),
        child: LayoutBuilder(
          builder: (context, limites) {
            final letra = MediaQuery.textScalerOf(
              context,
            ).scale(widget.estilo.tamanho);
            final largura = limites.maxWidth - _margem.horizontal;
            final altura = limites.maxHeight - _margem.vertical;
            final colunas =
                ((largura + _vao) / (letra * _larguraEmLetras + _vao))
                    .floor()
                    .clamp(1, 3);
            // Com a letra enorme numa janela baixa, uma frase pode não caber em
            // pé numa coluna: aí rola para baixo.
            final emColunas =
                colunas > 1 && altura >= _alturaMinima && altura >= letra * 10;
            return emColunas
                ? _emColunas(Size(largura, altura), colunas, letra)
                : _rolando();
          },
        ),
      ),
    );
  }

  Widget _rolando() {
    _passo = null;
    return SingleChildScrollView(
      key: const Key('leitura-janela'),
      controller: _rolagem,
      padding: _margem,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          for (final (i, (:pedaco, :antes)) in _pedacos().indexed)
            Padding(
              padding: EdgeInsets.only(top: i == 0 ? 0 : antes),
              child: pedaco,
            ),
        ],
      ),
    );
  }

  Widget _emColunas(Size janela, int maximo, double letra) {
    final pedacos = _pedacos(
      // Uma linha de tablatura ocupa 1,35 × 0,9 da letra.
      maxJuntas: math.max(1, janela.height ~/ (letra * 1.3) - 2),
    );
    final area = Scrollbar(
      controller: _rolagem,
      thumbVisibility: true,
      child: SingleChildScrollView(
        key: const Key('leitura-janela'),
        controller: _rolagem,
        scrollDirection: Axis.horizontal,
        padding: _margem,
        child: _Colunas(
          janela: janela,
          maximo: maximo,
          vao: _vao,
          aoDividir: (largura) => _passo = largura + _vao,
          antes: <double>[for (final p in pedacos) p.antes],
          children: <Widget>[for (final p in pedacos) p.pedaco],
        ),
      ),
    );
    // Quem está acostumado a rolar para baixo continua: arrastar para cima ou
    // girar a roda leva à coluna seguinte.
    return Listener(
      onPointerSignal: (sinal) {
        if (sinal is! PointerScrollEvent || sinal.scrollDelta.dy == 0) return;
        GestureBinding.instance.pointerSignalResolver.register(sinal, (_) {
          _destino = null;
          final posicao = _rolagem.position;
          _rolagem.jumpTo(
            (posicao.pixels + sinal.scrollDelta.dy).clamp(
              posicao.minScrollExtent,
              posicao.maxScrollExtent,
            ),
          );
        });
      },
      child: GestureDetector(
        excludeFromSemantics: true,
        onVerticalDragStart: (_) => _arrasto = 0,
        onVerticalDragUpdate: (d) => _arrasto += d.delta.dy,
        onVerticalDragEnd: (_) {
          if (_arrasto.abs() < 40) return;
          _arrasto < 0 ? avancar() : voltar();
        },
        child: area,
      ),
    );
  }

  double _arrasto = 0;

  /// A cifra em pedaços que não se partem, cada um com o espaço que pede antes de
  /// si. O nome da parte vai junto com a primeira linha dela: nunca fica sozinho no
  /// pé de uma coluna.
  List<({Widget pedaco, double antes})> _pedacos({int? maxJuntas}) {
    final pedacos = <({Widget pedaco, double antes})>[];
    for (final secao in widget.secoes) {
      final blocos = blocosDaCifra(
        linhas: secao.lines,
        estilo: widget.estilo,
        sistema: widget.sistema,
        tom: widget.tom,
        maxJuntas: maxJuntas,
      );
      final nome = secao.name;
      if (nome != null && nome.isNotEmpty) {
        final titulo = Text(
          nome,
          style: TextStyle(
            fontFamily: KentronType.mono,
            color: widget.estilo.corDoAcorde,
            fontSize: widget.estilo.tamanho * .9,
            fontWeight: FontWeight.bold,
          ),
        );
        final primeiro = blocos.isEmpty ? null : blocos.removeAt(0);
        blocos.insert(
          0,
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 6,
            children: <Widget>[titulo, ?primeiro],
          ),
        );
      }
      for (final (i, bloco) in blocos.indexed) {
        pedacos.add((pedaco: bloco, antes: i == 0 ? 20 : 6));
      }
    }
    return pedacos;
  }
}

/// Enche colunas de cima para baixo, com o menor número delas, até [maximo], em que
/// tudo cabe na [janela]. O que sobra vira mais colunas, à direita.
class _Colunas extends MultiChildRenderObjectWidget {
  const _Colunas({
    required this.janela,
    required this.maximo,
    required this.vao,
    required this.antes,
    required this.aoDividir,
    required super.children,
  });

  final Size janela;
  final int maximo;
  final double vao;

  /// O espaço antes de cada pedaço. No alto de uma coluna ele não entra.
  final List<double> antes;

  /// Diz a largura escolhida para a coluna.
  final ValueChanged<double> aoDividir;

  @override
  _RenderColunas createRenderObject(BuildContext context) =>
      _RenderColunas(this);

  @override
  void updateRenderObject(BuildContext context, _RenderColunas renderObject) =>
      renderObject.desenho = this;
}

class _PedacoNaColuna extends ContainerBoxParentData<RenderBox> {}

class _RenderColunas extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _PedacoNaColuna>,
        RenderBoxContainerDefaultsMixin<RenderBox, _PedacoNaColuna> {
  _RenderColunas(this._desenho);

  _Colunas _desenho;
  set desenho(_Colunas novo) {
    _desenho = novo;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _PedacoNaColuna) {
      child.parentData = _PedacoNaColuna();
    }
  }

  /// Põe cada pedaço no lugar e devolve quantas colunas usou.
  int _dividir(double largura) {
    final altura = _desenho.janela.height;
    var coluna = 0;
    var y = 0.0;
    var i = 0;
    for (var filho = firstChild; filho != null; filho = childAfter(filho)) {
      filho.layout(
        BoxConstraints.tightFor(width: largura),
        parentUsesSize: true,
      );
      final antes = y == 0 ? 0.0 : _desenho.antes[i];
      if (y > 0 && y + antes + filho.size.height > altura + .5) {
        coluna++;
        y = 0;
      } else {
        y += antes;
      }
      (filho.parentData! as _PedacoNaColuna).offset = Offset(
        coluna * (largura + _desenho.vao),
        y,
      );
      y += filho.size.height;
      i++;
    }
    return coluna + 1;
  }

  @override
  void performLayout() {
    final Size(:width, :height) = _desenho.janela;
    var largura = width;
    var usadas = 0;
    for (var n = 1; n <= _desenho.maximo; n++) {
      largura = (width - (n - 1) * _desenho.vao) / n;
      usadas = _dividir(largura);
      if (usadas <= n) break;
    }
    _desenho.aoDividir(largura);
    size = constraints.constrain(
      Size(
        math.max(width, usadas * (largura + _desenho.vao) - _desenho.vao),
        height,
      ),
    );
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);
}

/// As teclas que andam pela cifra, de teclado ou de pedal. Fica em volta da tela
/// inteira: o pedal funciona sem ninguém tocar na cifra antes.
class TeclasDoPalco extends StatelessWidget {
  const TeclasDoPalco({
    super.key,
    required this.avancar,
    required this.voltar,
    required this.child,
  });

  final VoidCallback avancar;
  final VoidCallback voltar;
  final Widget child;

  static final _avancam = <LogicalKeyboardKey>{
    LogicalKeyboardKey.arrowDown,
    LogicalKeyboardKey.arrowRight,
    LogicalKeyboardKey.pageDown,
  };
  static final _voltam = <LogicalKeyboardKey>{
    LogicalKeyboardKey.arrowUp,
    LogicalKeyboardKey.arrowLeft,
    LogicalKeyboardKey.pageUp,
  };

  KeyEventResult _tecla(FocusNode foco, KeyEvent evento) {
    // Quem escreve um recado para a banda move o cursor, não a cifra.
    final emFoco = FocusManager.instance.primaryFocus?.context;
    if (emFoco?.findAncestorStateOfType<EditableTextState>() != null) {
      return KeyEventResult.ignored;
    }
    final tecla = evento.logicalKey;
    // Com um botão em foco, o espaço é dele.
    final espaco = tecla == LogicalKeyboardKey.space && foco.hasPrimaryFocus;
    final avanca = espaco || _avancam.contains(tecla);
    if (!avanca && !_voltam.contains(tecla)) return KeyEventResult.ignored;
    if (evento is KeyDownEvent) avanca ? avancar() : voltar();
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) =>
      // Um escopo, e não um foco só: quando um campo de texto larga o foco, ele
      // volta para cá, e o pedal continua valendo.
      FocusScope(autofocus: true, onKeyEvent: _tecla, child: child);
}
