import 'dart:async';

import 'package:core_l10n/core_l10n.dart';
import 'package:flutter/services.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/tela_acesa.dart';
import 'package:material_ui/material_ui.dart';

/// Tokens do DESIGN.md usados na projeção.
const _slateInk = Color(0xFF0B0F14);
const _paperWhite = Color(0xFFF2F5F7);
const _vibrantGold = Color(0xFFE0B341);

/// Número máximo de linhas de letra visíveis por página de projeção.
/// Acima disso, a seção é dividida em sub-páginas.
const _linhasPorPagina = 6;

/// Sem toque nem cursor por este tempo, só a letra fica na tela (E-016 F2.10).
const kTempoDosControles = Duration(seconds: 3);

/// Altura da faixa dos botões de baixo: com eles escondidos, um toque ali só os
/// traz de volta, sem virar a letra na frente de quem assiste.
const _faixaDosControles = 72.0;

/// Projeção manual: uma seção por vez, letra grande, sem acorde.
///
/// "Manual" é literal: o operador avança e volta. Não há rolagem automática
/// nem cronômetro — quem projeta decide o ritmo. A letra é o que a congregação
/// lê; o acorde fica no Modo Palco, com a banda.
///
/// Seções com mais de [_linhasPorPagina] linhas são automaticamente divididas
/// em sub-páginas para caber na tela sem scroll.
///
/// O avanço tem três caminhos: toque na metade direita/esquerda da tela,
/// setas do teclado e os botões do rodapé. Todos chamam o mesmo par de métodos,
/// então não há caminho que pule estado.
///
/// Os botões somem depois de [kTempoDosControles] e voltam ao tocar ou mover o
/// cursor. As setas do teclado viram a letra sem trazê-los de volta: quem
/// assiste não vê o app. Com leitor de tela eles ficam sempre.
class ProjectionPage extends StatefulWidget {
  const ProjectionPage({
    super.key,
    required this.song,
    this.initialSection = 0,
    this.initialSubPage = 0,
  });

  /// A cifra já lida pelo núcleo — a projeção não relê o texto.
  final SongDetail song;

  /// Seção inicial; é limitada ao intervalo válido.
  final int initialSection;

  /// Sub-página inicial dentro da seção (para seções longas).
  final int initialSubPage;

  @override
  State<ProjectionPage> createState() => _ProjectionPageState();
}

class _ProjectionPageState extends State<ProjectionPage>
    with MantemTelaAcesa<ProjectionPage> {
  late int _indice = _limitarSecao(widget.initialSection);
  late int _subPagina = widget.initialSubPage;

  bool _controles = true;
  Timer? _esconder;

  @override
  void initState() {
    super.initState();
    _contarParaEsconder();
  }

  @override
  void dispose() {
    _esconder?.cancel();
    super.dispose();
  }

  void _contarParaEsconder() {
    _esconder?.cancel();
    _esconder = Timer(kTempoDosControles, () {
      if (mounted) setState(() => _controles = false);
    });
  }

  void _mostrarControles() {
    if (!_controles) setState(() => _controles = true);
    _contarParaEsconder();
  }

  int _limitarSecao(int indice) {
    final total = widget.song.sections.length;
    if (total == 0) return 0;
    return indice.clamp(0, total - 1);
  }

  /// Número de sub-páginas na seção atual.
  int get _totalSubPaginas {
    final linhas = _linhasDaSecaoAtual;
    if (linhas <= _linhasPorPagina) return 1;
    return (linhas + _linhasPorPagina - 1) ~/ _linhasPorPagina;
  }

  /// Linhas de letra (não vazias) da seção atual.
  int get _linhasDaSecaoAtual {
    final secao = widget.song.sections[_indice];
    return secao.lines.where((l) => l.text.isNotEmpty).length;
  }

  bool get _temAnterior =>
      _indice > 0 || (_subPagina > 0 && _totalSubPaginas > 1);

  bool get _temProxima =>
      _indice < widget.song.sections.length - 1 ||
      (_subPagina < _totalSubPaginas - 1 && _totalSubPaginas > 1);

  void _anterior() {
    if (_subPagina > 0 && _totalSubPaginas > 1) {
      setState(() => _subPagina -= 1);
    } else if (_indice > 0) {
      setState(() {
        _indice -= 1;
        _subPagina = _totalSubPaginas - 1;
      });
    }
  }

  void _proxima() {
    if (_subPagina < _totalSubPaginas - 1 && _totalSubPaginas > 1) {
      setState(() => _subPagina += 1);
    } else if (_indice < widget.song.sections.length - 1) {
      setState(() {
        _indice += 1;
        _subPagina = 0;
      });
    }
  }

  void _tocar(Offset posicao, Size tela, {required bool escondidos}) {
    if (escondidos) {
      final noRodape = posicao.dy > tela.height - _faixaDosControles;
      final noFechar =
          posicao.dy < _faixaDosControles &&
          posicao.dx > tela.width - _faixaDosControles;
      if (noRodape || noFechar) return;
    }
    if (posicao.dx < tela.width / 2) {
      _anterior();
    } else {
      _proxima();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = CoreL10n.of(context);
    final secoes = widget.song.sections;
    // A projeção é tela cheia e não tem AppBar: Esc e um botão discreto saem.
    void sair() => Navigator.of(context).maybePop();
    final podeSair = Navigator.of(context).canPop();
    if (secoes.isEmpty) {
      return Scaffold(
        backgroundColor: _slateInk,
        body: Stack(
          children: <Widget>[
            const Center(
              child: Text(
                '—',
                style: TextStyle(color: _paperWhite, fontSize: 64),
              ),
            ),
            if (podeSair)
              Positioned(
                top: 8,
                right: 8,
                child: _BotaoSair(onPressed: sair, l10n: l10n),
              ),
          ],
        ),
      );
    }
    final secao = secoes[_indice];
    final visiveis = _controles || MediaQuery.accessibleNavigationOf(context);
    return Scaffold(
      backgroundColor: _slateInk,
      body: CallbackShortcuts(
        bindings: <ShortcutActivator, VoidCallback>{
          const SingleActivator(LogicalKeyboardKey.arrowRight): _proxima,
          const SingleActivator(LogicalKeyboardKey.arrowLeft): _anterior,
          const SingleActivator(LogicalKeyboardKey.escape): sair,
        },
        child: Focus(
          autofocus: true,
          child: MouseRegion(
            cursor: visiveis ? MouseCursor.defer : SystemMouseCursors.none,
            onHover: (_) => _mostrarControles(),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapUp: (detalhe) {
                _tocar(
                  detalhe.localPosition,
                  MediaQuery.sizeOf(context),
                  escondidos: !visiveis,
                );
                _mostrarControles();
              },
              child: SafeArea(
                child: Stack(
                  children: <Widget>[
                    Column(
                      children: <Widget>[
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 48,
                              vertical: 32,
                            ),
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: _ConteudoDaSecao(
                                secao: secao,
                                subPagina: _subPagina,
                                linhasPorPagina: _linhasPorPagina,
                              ),
                            ),
                          ),
                        ),
                        _SomeSozinho(
                          visivel: visiveis,
                          child: _Rodape(
                            l10n: l10n,
                            indice: _indice,
                            total: secoes.length,
                            subPagina: _totalSubPaginas > 1 ? _subPagina : null,
                            totalSubPaginas: _totalSubPaginas > 1
                                ? _totalSubPaginas
                                : null,
                            temAnterior: _temAnterior,
                            temProxima: _temProxima,
                            onAnterior: () {
                              _anterior();
                              _mostrarControles();
                            },
                            onProxima: () {
                              _proxima();
                              _mostrarControles();
                            },
                          ),
                        ),
                      ],
                    ),
                    if (podeSair)
                      Positioned(
                        top: 8,
                        right: 8,
                        child: _SomeSozinho(
                          visivel: visiveis,
                          child: _BotaoSair(onPressed: sair, l10n: l10n),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Controle que some da projeção sem tirar a letra do lugar.
class _SomeSozinho extends StatelessWidget {
  const _SomeSozinho({required this.visivel, required this.child});

  final bool visivel;
  final Widget child;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    ignoring: !visivel,
    child: AnimatedOpacity(
      opacity: visivel ? 1 : 0,
      duration: const Duration(milliseconds: 200),
      child: child,
    ),
  );
}

/// O que a congregação lê: nome da seção e letra, sem acorde.
///
/// Quando a seção tem mais de [linhasPorPagina] linhas, só as linhas da
/// [subPagina] atual são exibidas. A paginação é automática e transparente
/// para o operador — ele só vê "avançar" e "voltar".
class _ConteudoDaSecao extends StatelessWidget {
  const _ConteudoDaSecao({
    required this.secao,
    required this.subPagina,
    required this.linhasPorPagina,
  });

  final SongSection secao;
  final int subPagina;
  final int linhasPorPagina;

  @override
  Widget build(BuildContext context) {
    final nome = secao.name;
    final linhas = secao.lines
        .where((l) => l.text.isNotEmpty)
        .toList(growable: false);
    final inicio = subPagina * linhasPorPagina;
    final linhasDaPagina = linhas.skip(inicio).take(linhasPorPagina);

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          if (nome != null && nome.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 24),
              child: Text(
                nome,
                style: const TextStyle(
                  color: _vibrantGold,
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1.2,
                ),
              ),
            ),
          for (final linha in linhasDaPagina)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                linha.text,
                style: const TextStyle(
                  color: _paperWhite,
                  fontSize: 44,
                  height: 1.25,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Rodapé discreto: posição, sub-página (quando aplicável) e avanço.
/// Alvos de 48 px, como manda o DESIGN.md.
class _Rodape extends StatelessWidget {
  const _Rodape({
    required this.l10n,
    required this.indice,
    required this.total,
    this.subPagina,
    this.totalSubPaginas,
    required this.temAnterior,
    required this.temProxima,
    required this.onAnterior,
    required this.onProxima,
  });

  final CoreL10n l10n;
  final int indice;
  final int total;
  final int? subPagina;
  final int? totalSubPaginas;
  final bool temAnterior;
  final bool temProxima;
  final VoidCallback onAnterior;
  final VoidCallback onProxima;

  @override
  Widget build(BuildContext context) {
    final posicao = subPagina != null
        ? '${indice + 1} / $total · ${subPagina! + 1} / $totalSubPaginas'
        : '${indice + 1} / $total';

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          IconButton(
            tooltip: l10n.stageProjectPrevious,
            onPressed: temAnterior ? onAnterior : null,
            icon: const Icon(Icons.chevron_left),
            color: _paperWhite,
            iconSize: 32,
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              posicao,
              style: const TextStyle(color: _paperWhite, fontSize: 16),
            ),
          ),
          IconButton(
            tooltip: l10n.stageProjectNext,
            onPressed: temProxima ? onProxima : null,
            icon: const Icon(Icons.chevron_right),
            color: _paperWhite,
            iconSize: 32,
          ),
        ],
      ),
    );
  }
}

/// O botão discreto que sai da projeção — só aparece quando há para onde voltar
/// (como fonte do OBS a projeção é a raiz e o botão não existe).
class _BotaoSair extends StatelessWidget {
  const _BotaoSair({required this.onPressed, required this.l10n});

  final VoidCallback onPressed;
  final CoreL10n l10n;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: l10n.acaoCancelar,
      onPressed: onPressed,
      icon: const Icon(Icons.close, color: _paperWhite, size: 22),
    );
  }
}
