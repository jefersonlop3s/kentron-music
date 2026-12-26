import 'dart:async';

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

  void avancar() => _virar(1);

  void voltar() => _virar(-1);

  void _virar(int sentido) {
    if (!_rolagem.hasClients) return;
    final posicao = _rolagem.position;
    final destino =
        ((_destino ?? posicao.pixels) + sentido * posicao.viewportDimension / 2)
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
        child: SingleChildScrollView(
          key: const Key('leitura-janela'),
          controller: _rolagem,
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: widget.secoes.map(_secao).toList(),
          ),
        ),
      ),
    );
  }

  /// O nome da parte e as linhas, com o acorde sobre a letra.
  Widget _secao(SongSection secao) {
    final nome = secao.name;
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          if (nome != null && nome.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(
                nome,
                style: TextStyle(
                  fontFamily: KentronType.mono,
                  color: widget.estilo.corDoAcorde,
                  fontSize: widget.estilo.tamanho * .9,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          LinhasDaCifra(
            linhas: secao.lines,
            estilo: widget.estilo,
            sistema: widget.sistema,
            tom: widget.tom,
          ),
        ],
      ),
    );
  }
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
      Focus(autofocus: true, onKeyEvent: _tecla, child: child);
}
