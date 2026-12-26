import 'dart:async';

import 'package:core_l10n/core_l10n.dart';
import 'package:flutter/services.dart';
import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/ajuste_da_estrofe.dart';
import 'package:kentron_app/src/stage/tela_acesa.dart';
import 'package:material_ui/material_ui.dart';

/// Tokens do DESIGN.md usados na projeção.
const _slateInk = Color(0xFF0B0F14);
const _paperWhite = Color(0xFFF2F5F7);

/// Sem toque nem cursor por este tempo, só a letra fica na tela (E-016 F2.10).
const kTempoDosControles = Duration(seconds: 3);

/// Altura da faixa dos botões de baixo: com eles escondidos, um toque ali só os
/// traz de volta, sem virar a letra na frente de quem assiste.
const _faixaDosControles = 72.0;

/// O vão entre a borda de cima e a letra. Onde a margem do lado não comporta o
/// botão de fechar, a letra começa embaixo dele.
const _respiro = 24.0;
const _respiroComFechar = 56.0;

/// Projeção manual: uma seção por vez, letra grande, sem acorde.
///
/// "Manual" é literal: o operador avança e volta. Não há rolagem automática
/// nem cronômetro — quem projeta decide o ritmo. A letra é o que a congregação
/// lê; o acorde fica no Modo Palco, com a banda.
///
/// A letra tem o maior tamanho em que a estrofe **inteira** cabe na tela
/// ([ajustarEstrofe], E-016 F4.6). Só a estrofe que não cabe nem na menor letra
/// legível se divide em páginas.
///
/// Quem opera vê o nome da seção de agora e o da que vem, no rodapé: quem
/// assiste só precisa da letra.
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

  /// A área da letra e o lado menor da tela, como o último desenho os achou: a
  /// divisão em páginas depende deles.
  Size _area = Size.zero;
  double _ladoMenor = 0;
  final Map<int, EstrofeAjustada> _ajustes = <int, EstrofeAjustada>{};

  void _medir(Size area, double ladoMenor) {
    if (area == _area && ladoMenor == _ladoMenor) return;
    _area = area;
    _ladoMenor = ladoMenor;
    _ajustes.clear();
  }

  EstrofeAjustada _estrofe(int secao) => _ajustes[secao] ??= ajustarEstrofe(
    <String>[
      for (final linha in widget.song.sections[secao].lines)
        if (linha.text.trim().isNotEmpty) linha.text.trim(),
    ],
    _area,
    ladoMenor: _ladoMenor,
  );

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

  int get _paginas => _estrofe(_indice).paginas.length;

  bool get _temAnterior => _indice > 0 || _subPagina > 0;

  bool get _temProxima =>
      _indice < widget.song.sections.length - 1 || _subPagina < _paginas - 1;

  void _anterior() {
    if (_subPagina > 0) {
      setState(() => _subPagina -= 1);
    } else if (_indice > 0) {
      setState(() {
        _indice -= 1;
        _subPagina = _paginas - 1;
      });
    }
  }

  void _proxima() {
    if (_subPagina < _paginas - 1) {
      setState(() => _subPagina += 1);
    } else if (_indice < widget.song.sections.length - 1) {
      setState(() {
        _indice += 1;
        _subPagina = 0;
      });
    }
  }

  String _nomeDaSecao(int indice) {
    final nome = widget.song.sections[indice].name?.trim() ?? '';
    return nome.isEmpty ? '${indice + 1}' : nome;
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
                    LayoutBuilder(
                      builder: (context, limites) {
                        final tela = limites.biggest;
                        final margem = tela.width * 0.05;
                        final topo = podeSair && margem < _respiroComFechar
                            ? _respiroComFechar
                            : _respiro;
                        _medir(
                          Size(
                            tela.width - 2 * margem,
                            tela.height - _faixaDosControles - topo,
                          ),
                          tela.shortestSide,
                        );
                        // A tela girou e a estrofe passou a caber em menos páginas.
                        _subPagina = _subPagina.clamp(0, _paginas - 1);
                        return Column(
                          children: <Widget>[
                            Expanded(
                              child: Padding(
                                padding: EdgeInsets.fromLTRB(
                                  margem,
                                  topo,
                                  margem,
                                  0,
                                ),
                                child: Center(
                                  child: _Letra(
                                    linhas: _estrofe(_indice)
                                        .paginas[_subPagina],
                                    tamanho: _estrofe(_indice).tamanho,
                                  ),
                                ),
                              ),
                            ),
                            SizedBox(
                              height: _faixaDosControles,
                              child: _SomeSozinho(
                                visivel: visiveis,
                                child: _rodape(l10n),
                              ),
                            ),
                          ],
                        );
                      },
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

  Widget _rodape(CoreL10n l10n) {
    final total = widget.song.sections.length;
    final posicao = '${_indice + 1} / $total';
    return _Rodape(
      l10n: l10n,
      nome: _nomeDaSecao(_indice),
      posicao: _paginas > 1
          ? '$posicao · ${_subPagina + 1} / $_paginas'
          : posicao,
      depois: _subPagina < _paginas - 1
          ? _nomeDaSecao(_indice)
          : _indice < total - 1
          ? _nomeDaSecao(_indice + 1)
          : null,
      onAnterior: _temAnterior
          ? () {
              _anterior();
              _mostrarControles();
            }
          : null,
      onProxima: _temProxima
          ? () {
              _proxima();
              _mostrarControles();
            }
          : null,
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

/// O que a congregação lê: só a letra, sem acorde nem nome de seção.
class _Letra extends StatelessWidget {
  const _Letra({required this.linhas, required this.tamanho});

  final List<String> linhas;
  final double tamanho;

  @override
  Widget build(BuildContext context) => Column(
    key: const Key('projecao-letra'),
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: <Widget>[
      for (final (i, linha) in linhas.indexed)
        Padding(
          padding: EdgeInsets.only(top: i == 0 ? 0 : kEntreVersos * tamanho),
          child: Text(
            linha,
            // A letra já é a maior que cabe: a do aparelho não a aumenta.
            textScaler: TextScaler.noScaling,
            style: estiloDaProjecao(tamanho).copyWith(color: _paperWhite),
          ),
        ),
    ],
  );
}

/// O que só quem opera lê: a seção de agora à esquerda, a que vem à direita.
class _Rodape extends StatelessWidget {
  const _Rodape({
    required this.l10n,
    required this.nome,
    required this.posicao,
    required this.depois,
    required this.onAnterior,
    required this.onProxima,
  });

  final CoreL10n l10n;
  final String nome;
  final String posicao;

  /// O nome da próxima; `null` na última.
  final String? depois;
  final VoidCallback? onAnterior;
  final VoidCallback? onProxima;

  @override
  Widget build(BuildContext context) {
    final forte = KentronType.bodyLg.copyWith(
      color: _paperWhite,
      fontWeight: FontWeight.w600,
    );
    final fraco = KentronType.bodyMd.copyWith(color: _paperWhite);
    Text linha(String texto, TextStyle estilo) =>
        Text(texto, maxLines: 1, overflow: TextOverflow.ellipsis, style: estilo);
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.3,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(
          children: <Widget>[
            IconButton(
              tooltip: l10n.stageProjectPrevious,
              onPressed: onAnterior,
              icon: const Icon(Icons.chevron_left),
              color: _paperWhite,
              iconSize: 32,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[linha(nome, forte), linha(posicao, fraco)],
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                key: const Key('projecao-depois'),
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: <Widget>[
                  if (depois case final proxima?) ...<Widget>[
                    linha(l10n.projecaoDepois, fraco),
                    linha(proxima, forte),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            IconButton(
              tooltip: l10n.stageProjectNext,
              onPressed: onProxima,
              icon: const Icon(Icons.chevron_right),
              color: _paperWhite,
              iconSize: 32,
            ),
          ],
        ),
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
