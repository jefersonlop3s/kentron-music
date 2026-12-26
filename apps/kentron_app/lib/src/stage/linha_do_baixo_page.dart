import 'dart:async';

import 'package:core_l10n/core_l10n.dart';
import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:kentron_app/src/design/kentron_widgets.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/erro_do_nucleo.dart';
import 'package:kentron_app/src/stage/player_engine.dart';
import 'package:kentron_app/src/stage/score_page.dart';
import 'package:kentron_app/src/stage/tocador_da_gravacao.dart';
import 'package:material_ui/material_ui.dart';

/// O que se vê num tempo do compasso: as notas que começam nele, a que vem
/// soando de antes, ou silêncio.
class TempoDoBaixo {
  const TempoDoBaixo({
    required this.inicioS,
    required this.fimS,
    this.notas = const <String>[],
    this.segue = false,
  });

  final double inicioS;
  final double fimS;
  final List<String> notas;

  /// Nenhuma nota começa aqui, mas a anterior ainda soa.
  final bool segue;
}

/// Um compasso da linha do baixo, com os acordes por cima.
class CompassoDoBaixo {
  const CompassoDoBaixo({
    required this.numero,
    required this.acordes,
    required this.tempos,
    this.parte,
  });

  final int numero;
  final List<String> acordes;
  final List<TempoDoBaixo> tempos;

  /// A parte da música que começa neste compasso (“A”, “B”).
  final String? parte;
}

/// Põe cada nota no seu compasso e no seu tempo, pela barra que o motor mediu.
///
/// Vazio quando o motor não tem certeza do compasso: a tela mostra então as notas
/// em ordem, e não inventa ritmo.
List<CompassoDoBaixo> compassosDoBaixo(ResumoAnalise resumo) {
  final CompassoResumo(:confiavel, :compassoS, :inicioS, :batidas) =
      resumo.compasso;
  if (!confiavel || compassoS <= 0 || batidas < 2 || resumo.linhaBaixo.isEmpty) {
    return const <CompassoDoBaixo>[];
  }
  final tempo = compassoS / batidas;
  // O ouvido põe no tempo a nota que chega um pouco antes ou depois: o motor
  // também arredonda para a semicolcheia.
  final folga = tempo / 8;
  final ultima = resumo.linhaBaixo.last.fimS;
  final total = ((ultima - inicioS - folga) / compassoS).ceil();
  String? anterior;
  return <CompassoDoBaixo>[
    for (var c = 0; c < total; c++)
      () {
        final comeco = inicioS + c * compassoS;
        final fim = comeco + compassoS;
        final acordes = <String>[
          for (final a in resumo.acordes)
            if (a.inicioS < fim - folga && a.fimS > comeco + folga) a.acorde,
        ];
        final parte = resumo.secoes
            .where((s) => s.inicioS < fim - folga && s.fimS > comeco + folga)
            .firstOrNull
            ?.rotulo;
        final nova = parte != null && parte != anterior;
        anterior = parte ?? anterior;
        return CompassoDoBaixo(
          numero: c + 1,
          parte: nova ? parte : null,
          acordes: <String>[
            for (final (i, a) in acordes.indexed)
              if (i == 0 || a != acordes[i - 1]) a,
          ],
          tempos: <TempoDoBaixo>[
            for (var t = 0; t < batidas; t++)
              () {
                final de = comeco + t * tempo;
                final ate = de + tempo;
                final notas = <String>[
                  for (final n in resumo.linhaBaixo)
                    if (n.inicioS >= de - folga && n.inicioS < ate - folga)
                      n.nota,
                ];
                return TempoDoBaixo(
                  inicioS: de,
                  fimS: ate,
                  notas: notas,
                  segue:
                      notas.isEmpty &&
                      resumo.linhaBaixo.any(
                        (n) => n.inicioS < de && n.fimS > de + tempo / 2,
                      ),
                );
              }(),
          ],
        );
      }(),
  ];
}

/// A **linha do baixo com ritmo**: cada compasso com o acorde em cima e uma casa
/// por tempo, e a gravação tocando junto (E-016 F5.2). O desenho em pauta e em
/// tablatura fica na [ScorePage], a um toque.
class LinhaDoBaixoPage extends StatefulWidget {
  const LinhaDoBaixoPage({
    super.key,
    required this.resumo,
    this.caminho,
    this.titulo = '',
    this.criarEngine = criarEngineScore,
    this.raiz,
  });

  final ResumoAnalise resumo;

  /// A gravação analisada; sem ela não há o que tocar.
  final String? caminho;
  final String titulo;
  final PlayerEngine Function(String caminho) criarEngine;

  /// Raiz do `ajustes.json`; `null` é a pasta do app.
  final String? raiz;

  @override
  State<LinhaDoBaixoPage> createState() => _LinhaDoBaixoPageState();
}

class _LinhaDoBaixoPageState extends State<LinhaDoBaixoPage> {
  late final List<CompassoDoBaixo> _compassos = compassosDoBaixo(widget.resumo);
  late final List<GlobalKey> _chaves = <GlobalKey>[
    for (final _ in _compassos) GlobalKey(),
  ];
  int? _aVista;

  late final TocadorDaGravacao _tocador =
      TocadorDaGravacao(
          criarEngine: widget.criarEngine,
          raiz: widget.raiz,
          aoFalharAoGravar: (erro) {
            if (!mounted) return;
            avisarErro(
              ScaffoldMessenger.of(context),
              CoreL10n.of(context).scorePrefsSaveFailed,
              erro,
            );
          },
        )
        ..acompanhar(
          bpm: widget.resumo.bpm,
          compasso: _nomeDoCompasso,
          inicioS: widget.resumo.compasso.inicioS,
        )
        ..addListener(_seguir);

  String? get _nomeDoCompasso =>
      _compassos.isEmpty ? null : widget.resumo.compasso.nomeSugerido;

  @override
  void initState() {
    super.initState();
    unawaited(_tocador.abrir(widget.caminho ?? ''));
  }

  @override
  void dispose() {
    _tocador.dispose();
    super.dispose();
  }

  int? _compassoQueSoa() {
    final agora = _tocador.segundos;
    final indice = _compassos.indexWhere(
      (c) => agora >= c.tempos.first.inicioS && agora < c.tempos.last.fimS,
    );
    return indice < 0 ? null : indice;
  }

  /// A tela acompanha a música: a linha que soa fica à vista.
  void _seguir() {
    final soa = _compassoQueSoa();
    if (soa == null || soa == _aVista || !_tocador.tocando) return;
    _aVista = soa;
    final alvo = _chaves[soa].currentContext;
    if (alvo == null) return;
    unawaited(
      Scrollable.ensureVisible(
        alvo,
        alignment: .25,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      ),
    );
  }

  void _abrirTablatura() {
    unawaited(_tocador.parar());
    unawaited(
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ScorePage(
            caminho: widget.caminho,
            titulo: widget.titulo,
            vistaInicial: VistaDaPartitura.tablatura,
            criarEngine: widget.criarEngine,
            raiz: widget.raiz,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = CoreL10n.of(context);
    final nome = widget.titulo.trim();
    return Scaffold(
      key: const Key('linha-do-baixo-page'),
      appBar: AppBar(
        title: NomeDaTela(
          nome.isEmpty ? l10n.linhaDoBaixoTitulo : nome,
          detalhe: nome.isEmpty
              ? _nomeDoCompasso
              : <String>[l10n.linhaDoBaixoTitulo, ?_nomeDoCompasso].join(' · '),
        ),
        actions: <Widget>[
          if ((widget.caminho ?? '').isNotEmpty && _compassos.isNotEmpty)
            TextButton(
              key: const Key('linha-do-baixo-tablatura'),
              onPressed: _abrirTablatura,
              child: Text(l10n.scoreViewTab),
            ),
          const SizedBox(width: 4),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Expanded(
            child: ListenableBuilder(
              listenable: _tocador,
              builder: (context, _) =>
                  _compassos.isEmpty ? _emOrdem(l10n) : _porCompasso(l10n),
            ),
          ),
          PlayerEmbaixo(tocador: _tocador),
        ],
      ),
    );
  }

  Widget _porCompasso(CoreL10n l10n) => LayoutBuilder(
    builder: (context, limites) {
      const margem = 12.0;
      const vao = 8.0;
      final largura = limites.maxWidth - 2 * margem;
      final tempos = widget.resumo.compasso.batidas;
      // Dois compassos por linha no celular em pé, até quatro deitado; um só
      // quando a casa de cada tempo ficaria estreita demais para o nome da nota.
      final porLinha = ((largura + vao) / (tempos * 38 + 12 + vao)).floor().clamp(
        1,
        4,
      );
      final cada = (largura - vao * (porLinha - 1)) / porLinha;
      final soa = _compassoQueSoa();
      final linhas = <Widget>[];
      for (var i = 0; i < _compassos.length;) {
        final parte = _compassos[i].parte;
        if (parte != null) {
          linhas.add(
            Padding(
              padding: EdgeInsets.only(top: i == 0 ? 4 : 12, bottom: 4),
              child: Semantics(
                header: true,
                child: Text(
                  l10n.linhaDoBaixoParte(parte),
                  style: KentronType.titleMd,
                ),
              ),
            ),
          );
        }
        // A parte nova começa sempre numa linha nova.
        var fim = i + 1;
        while (fim < _compassos.length &&
            fim - i < porLinha &&
            _compassos[fim].parte == null) {
          fim++;
        }
        linhas.add(
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: vao,
              children: <Widget>[
                for (var j = i; j < fim; j++)
                  SizedBox(
                    key: _chaves[j],
                    width: cada,
                    child: _Compasso(
                      compasso: _compassos[j],
                      soa: j == soa,
                      agora: _tocador.segundos,
                      aoTocar: () => _tocador.buscar(
                        Duration(
                          microseconds:
                              (_compassos[j].tempos.first.inicioS * 1000000)
                                  .round(),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
        i = fim;
      }
      return SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(margem, 8, margem, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              l10n.linhaDoBaixoLegenda,
              style: KentronType.bodyMd.copyWith(
                color: KentronColors.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
            ...linhas,
          ],
        ),
      );
    },
  );

  /// Sem compasso confiável: as notas na ordem, com a que soa acesa.
  Widget _emOrdem(CoreL10n l10n) {
    final notas = widget.resumo.linhaBaixo;
    final agora = _tocador.segundos;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      children: <Widget>[
        Text(
          notas.isEmpty
              ? l10n.linhaDoBaixoVazia
              : l10n.linhaDoBaixoSemCompasso,
          style: KentronType.bodyMd.copyWith(
            color: KentronColors.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: <Widget>[
            for (final n in notas)
              SizedBox(
                width: 56,
                child: _Casa(
                  notas: <String>[n.nota],
                  soa:
                      _tocador.tocando && agora >= n.inicioS && agora < n.fimS,
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _Compasso extends StatelessWidget {
  const _Compasso({
    required this.compasso,
    required this.soa,
    required this.agora,
    required this.aoTocar,
  });

  final CompassoDoBaixo compasso;
  final bool soa;
  final double agora;
  final VoidCallback aoTocar;

  @override
  Widget build(BuildContext context) => InkWell(
    key: Key('baixo-compasso-${compasso.numero}'),
    onTap: aoTocar,
    borderRadius: const BorderRadius.horizontal(right: Radius.circular(8)),
    child: DecoratedBox(
      decoration: BoxDecoration(
        border: Border(
          left: BorderSide(
            width: 3,
            color: soa ? KentronColors.secondary : KentronColors.outlineVariant,
          ),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.only(left: 7),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            SizedBox(
              height: 26,
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        compasso.acordes.join('  '),
                        style: KentronType.labelLg.copyWith(
                          color: KentronColors.secondary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Text('${compasso.numero}', style: KentronType.labelSm),
                ],
              ),
            ),
            Row(
              spacing: 3,
              children: <Widget>[
                for (final tempo in compasso.tempos)
                  Expanded(
                    child: _Casa(
                      notas: tempo.notas,
                      segue: tempo.segue,
                      soa: soa && agora >= tempo.inicioS && agora < tempo.fimS,
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

/// A casa de um tempo: a nota, um traço quando ela continua, um ponto no
/// silêncio.
class _Casa extends StatelessWidget {
  const _Casa({required this.notas, required this.soa, this.segue = false});

  final List<String> notas;
  final bool soa;
  final bool segue;

  @override
  Widget build(BuildContext context) {
    final cheia = notas.isNotEmpty;
    return Container(
      height: 44,
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 2),
      decoration: BoxDecoration(
        color: soa
            ? KentronColors.secondary
            : cheia
            ? KentronColors.surfaceContainerHigh
            : null,
        borderRadius: BorderRadius.circular(7),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          cheia ? notas.join(' ') : (segue ? '—' : '·'),
          style: KentronType.labelLg.copyWith(
            color: soa
                ? KentronColors.onSecondary
                : cheia
                ? KentronColors.textPrimary
                : KentronColors.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}
