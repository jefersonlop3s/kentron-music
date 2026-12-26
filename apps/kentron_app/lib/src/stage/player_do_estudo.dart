import 'package:core_l10n/core_l10n.dart';
import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:kentron_app/src/stage/foco_de_escuta.dart';
import 'package:material_ui/material_ui.dart';

/// Quanto da tela um painel do Estudo pode ocupar, como a folha do Palco.
const double parteDoPainelDoEstudo = .4;

/// A partir desta largura o painel abre ao lado da cifra, e o player cabe numa
/// linha só.
const double larguraDoEstudoLargo = 900;

String minutosESegundos(Duration d) {
  final minutos = d.inMinutes;
  final segundos = d.inSeconds % 60;
  return '$minutos:${segundos.toString().padLeft(2, '0')}';
}

/// O rótulo do foco: o que está na frente na gravação.
String rotuloDoFoco(CoreL10n l10n, FocoDeEscuta foco) => switch (foco) {
  FocoDeEscuta.mixCompleta => l10n.studyFocoMix,
  FocoDeEscuta.bateria => l10n.stemsBateria,
  FocoDeEscuta.baixo => l10n.stemsBaixo,
  FocoDeEscuta.voz => l10n.stemsVoz,
  FocoDeEscuta.violaoGuitarra => l10n.studyFocoCordas,
  FocoDeEscuta.teclado => l10n.stemsTeclado,
  FocoDeEscuta.outros => l10n.studyFocoOutros,
};

/// O player do Estudo, embaixo, para uma mão só (ADR-0044, emenda 1a): o tempo,
/// voltar e avançar 5 segundos, o trecho que repete e o andamento.
class PlayerDoEstudo extends StatelessWidget {
  const PlayerDoEstudo({
    super.key,
    required this.tocando,
    required this.posicao,
    required this.duracao,
    required this.contagem,
    required this.batida,
    required this.bpm,
    required this.bpmPedido,
    required this.inicio,
    required this.fim,
    required this.aoTocar,
    required this.aoBuscar,
    required this.aoMarcarTrecho,
    required this.aoAbrirAndamento,
  });

  final bool tocando;
  final Duration posicao;
  final Duration? duracao;

  /// A contagem antes de retomar; `null` fora dela.
  final int? contagem;

  /// A batida corrente, para o pulso que pisca ao lado do BPM.
  final int? batida;

  /// O andamento da gravação e o pedido. Sem o da gravação, não há o que mudar.
  final double? bpm;
  final double? bpmPedido;

  /// O trecho que repete.
  final Duration? inicio;
  final Duration? fim;

  final VoidCallback aoTocar;
  final ValueChanged<Duration> aoBuscar;
  final VoidCallback aoMarcarTrecho;
  final VoidCallback aoAbrirAndamento;

  @override
  Widget build(BuildContext context) {
    final l10n = CoreL10n.of(context);
    final cores = Theme.of(context).colorScheme;
    final total = duracao ?? Duration.zero;
    void pular(int segundos) {
      final alvo = posicao + Duration(seconds: segundos);
      aoBuscar(
        alvo < Duration.zero
            ? Duration.zero
            : (total > Duration.zero && alvo > total ? total : alvo),
      );
    }

    Widget tempo(Duration quando) =>
        Text(minutosESegundos(quando), style: KentronType.labelSm);
    final barra = Row(
      children: <Widget>[
        tempo(posicao),
        Expanded(
          child: Slider(
            value: posicao.inMilliseconds
                .clamp(0, total.inMilliseconds)
                .toDouble(),
            max: total.inMilliseconds > 0 ? total.inMilliseconds.toDouble() : 1,
            semanticFormatterCallback: (v) =>
                minutosESegundos(Duration(milliseconds: v.round())),
            onChanged: total.inMilliseconds > 0
                ? (v) => aoBuscar(Duration(milliseconds: v.round()))
                : null,
          ),
        ),
        if (duracao != null) tempo(total),
      ],
    );
    final centro = Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 4,
      children: <Widget>[
        IconButton(
          key: const Key('estudo-voltar-5'),
          tooltip: l10n.studyBack5,
          iconSize: 28,
          onPressed: () => pular(-5),
          icon: const Icon(Icons.replay_5),
        ),
        IconButton.filled(
          key: const Key('estudo-tocar'),
          tooltip: tocando ? l10n.studyPause : l10n.studyPlay,
          onPressed: aoTocar,
          style: IconButton.styleFrom(fixedSize: const Size.square(60)),
          iconSize: 32,
          icon: contagem == null
              ? Icon(tocando ? Icons.pause : Icons.play_arrow)
              : Semantics(
                  label: l10n.studyCountIn,
                  child: Text(
                    '$contagem',
                    key: const Key('estudo-contagem'),
                    style: KentronType.notationMd.copyWith(
                      color: cores.onPrimary,
                      fontSize: 26,
                    ),
                  ),
                ),
        ),
        IconButton(
          key: const Key('estudo-avancar-5'),
          tooltip: l10n.studyForward5,
          iconSize: 28,
          onPressed: () => pular(5),
          icon: const Icon(Icons.forward_5),
        ),
      ],
    );
    final marcando = inicio != null && fim == null;
    final trecho = _BotaoDoPlayer(
      key: const Key('estudo-trecho'),
      dica: inicio == null
          ? l10n.studyPassageStart
          : (marcando ? l10n.studyPassageEnd : l10n.studyPassageClear),
      ligado: inicio != null,
      icone: Icon(fim == null ? Icons.repeat : Icons.close, size: 20),
      nome: inicio == null
          ? l10n.studyPassage
          : (marcando
                ? l10n.studyPassageEndShort
                : '${minutosESegundos(inicio!)}–${minutosESegundos(fim!)}'),
      aoTocar: aoMarcarTrecho,
    );
    final Widget andamento;
    if (bpm == null || bpmPedido == null) {
      andamento = const SizedBox.shrink();
    } else {
      final parte = (bpmPedido! / bpm! * 100).round();
      andamento = _BotaoDoPlayer(
        key: const Key('estudo-andamento'),
        dica: l10n.studyTempoTitle,
        ligado: parte != 100,
        icone: parte == 100
            ? _Pulso(batida: batida)
            : Text(
                '$parte%',
                style: KentronType.labelMd.copyWith(color: cores.primary),
              ),
        nome: '${bpmPedido!.round()} BPM',
        aoTocar: aoAbrirAndamento,
      );
    }
    return Material(
      color: KentronColors.surfaceAlt,
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.only(bottom: 6),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: LayoutBuilder(
            builder: (context, limites) => limites.maxWidth >= 700
                ? Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Row(
                      spacing: 8,
                      children: <Widget>[
                        SizedBox(width: 104, child: trecho),
                        centro,
                        Expanded(child: barra),
                        SizedBox(width: 104, child: andamento),
                      ],
                    ),
                  )
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      barra,
                      Row(
                        children: <Widget>[
                          Expanded(child: trecho),
                          centro,
                          Expanded(child: andamento),
                        ],
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

/// Um botão de canto do player: o ícone em cima, o nome embaixo.
class _BotaoDoPlayer extends StatelessWidget {
  const _BotaoDoPlayer({
    super.key,
    required this.dica,
    required this.ligado,
    required this.icone,
    required this.nome,
    required this.aoTocar,
  });

  final String dica;
  final bool ligado;
  final Widget icone;
  final String nome;
  final VoidCallback aoTocar;

  @override
  Widget build(BuildContext context) {
    final cores = Theme.of(context).colorScheme;
    final cor = ligado ? cores.primary : cores.onSurface;
    return Tooltip(
      message: dica,
      child: InkWell(
        onTap: aoTocar,
        borderRadius: BorderRadius.circular(12),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 52),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: IconTheme(
                data: IconThemeData(color: cor),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    SizedBox(height: 22, child: Center(child: icone)),
                    Text(
                      nome,
                      style: KentronType.labelSm.copyWith(
                        fontSize: 13,
                        color: cor,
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

/// Um indicador que pisca a cada batida — "tic-tac" visual, sem compasso.
class _Pulso extends StatelessWidget {
  const _Pulso({required this.batida});

  final int? batida;

  @override
  Widget build(BuildContext context) {
    final cores = Theme.of(context).colorScheme;
    // Sem acento de barra: não sabemos onde começa o compasso.
    final aceso = batida != null && batida!.isEven;
    return Container(
      width: 12,
      height: 12,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: aceso ? cores.primary : cores.outline,
      ),
    );
  }
}

/// Um painel do Estudo: abre entre a cifra e o player, ou ao lado da cifra na tela
/// larga. Não é uma folha por cima: a música segue e o player continua à mão.
class PainelDoEstudo extends StatelessWidget {
  const PainelDoEstudo({
    super.key,
    required this.titulo,
    required this.aoFechar,
    required this.child,
  });

  final String titulo;
  final VoidCallback aoFechar;
  final Widget child;

  @override
  Widget build(BuildContext context) => Material(
    color: KentronColors.surfaceContainer,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.only(left: 16, right: 4),
          child: Row(
            children: <Widget>[
              Expanded(child: Text(titulo, style: KentronType.titleMd)),
              IconButton(
                key: const Key('estudo-painel-fechar'),
                tooltip: CoreL10n.of(context).acaoFechar,
                onPressed: aoFechar,
                icon: const Icon(Icons.close),
              ),
            ],
          ),
        ),
        Flexible(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: child,
          ),
        ),
      ],
    ),
  );
}

/// O painel “O que ouvir”: as sete opções de uma vez. A escolha troca o som na hora
/// e o painel fica aberto, para comparar.
class OQueOuvir extends StatelessWidget {
  const OQueOuvir({
    super.key,
    required this.foco,
    required this.temStems,
    required this.ocupado,
    required this.aoEscolher,
    required this.separar,
  });

  final FocoDeEscuta foco;
  final bool temStems;
  final bool ocupado;
  final ValueChanged<FocoDeEscuta> aoEscolher;

  /// O que aparece quando a gravação ainda não foi separada.
  final Widget separar;

  @override
  Widget build(BuildContext context) {
    final l10n = CoreL10n.of(context);
    final cores = Theme.of(context).colorScheme;
    if (!temStems) return separar;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (foco != FocoDeEscuta.mixCompleta)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(l10n.studyFocoDestaque, style: KentronType.bodyMd),
          ),
        for (var i = 0; i < kFocosDeEscuta.length; i += 2)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              spacing: 8,
              children: <Widget>[
                for (final f in <FocoDeEscuta?>[
                  kFocosDeEscuta[i],
                  if (i + 1 < kFocosDeEscuta.length)
                    kFocosDeEscuta[i + 1]
                  else
                    null,
                ])
                  Expanded(
                    child: f == null
                        ? const SizedBox.shrink()
                        : Semantics(
                            selected: f == foco,
                            child: OutlinedButton(
                              key: ValueKey<String>(
                                'estudo-foco-${idDoFocoDeEscuta(f)}',
                              ),
                              onPressed: ocupado ? null : () => aoEscolher(f),
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size.fromHeight(48),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                backgroundColor: f == foco
                                    ? cores.primaryContainer
                                    : null,
                                foregroundColor: f == foco
                                    ? cores.onPrimaryContainer
                                    : cores.onSurface,
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                spacing: 6,
                                children: <Widget>[
                                  if (f == foco)
                                    const Icon(Icons.check, size: 18),
                                  Flexible(
                                    child: Text(
                                      rotuloDoFoco(l10n, f),
                                      textAlign: TextAlign.center,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

/// O painel “Andamento”: um a um, metade, dobro, voltar ao da gravação e o clique.
class AjusteDoAndamento extends StatelessWidget {
  const AjusteDoAndamento({
    super.key,
    required this.bpm,
    required this.bpmPedido,
    required this.aoMudar,
    this.cliqueLigado = false,
    this.aoLigarClique,
  });

  final double bpm;
  final double bpmPedido;
  final bool cliqueLigado;
  final ValueChanged<double> aoMudar;

  /// `null` onde não há clique para ligar: a chave não aparece.
  final ValueChanged<bool>? aoLigarClique;

  @override
  Widget build(BuildContext context) {
    final l10n = CoreL10n.of(context);
    Widget opcao(Key chave, String nome, double valor) => ActionChip(
      key: chave,
      materialTapTargetSize: MaterialTapTargetSize.padded,
      label: Text(nome),
      onPressed: () => aoMudar(valor),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: 8,
          children: <Widget>[
            IconButton.outlined(
              tooltip: l10n.studyBpmMenos,
              icon: const Icon(Icons.remove),
              onPressed: () => aoMudar((bpmPedido - 1).roundToDouble()),
            ),
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  '${bpmPedido.round()} BPM',
                  key: const Key('estudo-bpm'),
                  style: KentronType.notationMd.copyWith(
                    color: KentronColors.secondary,
                  ),
                ),
              ),
            ),
            IconButton.outlined(
              tooltip: l10n.studyBpmMais,
              icon: const Icon(Icons.add),
              onPressed: () => aoMudar((bpmPedido + 1).roundToDouble()),
            ),
          ],
        ),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          children: <Widget>[
            opcao(
              const Key('estudo-metade'),
              l10n.studyTempoHalf,
              bpmPedido / 2,
            ),
            opcao(const Key('estudo-dobro'), l10n.studyTempoDouble, bpmPedido * 2),
            if (bpmPedido.round() != bpm.round())
              opcao(const Key('estudo-original'), l10n.studyTempoOriginal, bpm),
          ],
        ),
        if (aoLigarClique != null)
          SwitchListTile(
            key: const Key('estudo-clique'),
            contentPadding: EdgeInsets.zero,
            title: Text(l10n.studyClick),
            value: cliqueLigado,
            onChanged: aoLigarClique,
          ),
      ],
    );
  }
}
