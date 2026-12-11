import 'package:core_l10n/core_l10n.dart';
import 'package:material_ui/material_ui.dart';

import '../mock_data.dart';
import '../models.dart';
import '../../design/kentron_theme.dart';
import '../widgets/common.dart';

/// Palco ao vivo (mobile) da prévia — a **cifra é o centro**.
///
/// Redesenho de 2026-12-11 (revisão do dono, E-004 F8.1):
/// - cue, compasso, BPM e "o que vem" vivem **num bloco só**, de uma linha;
/// - a contagem mostra os **acordes andando** — o agora e o depois;
/// - uma linha diz o que **o músico** precisa (instrumento, timbre, pressão);
/// - o painel de nós ("Band Performance") sai da tela do músico e vira botão;
/// - os cues do maestro só existem em **tela larga**, em **tela dividida** —
///   nunca abaixo da cifra.
class StageScreen extends StatefulWidget {
  const StageScreen({super.key, this.cenarioInicial = 0});

  final int cenarioInicial;

  @override
  State<StageScreen> createState() => _StageScreenState();
}

class _StageScreenState extends State<StageScreen> {
  late int _cenario = widget.cenarioInicial;

  /// Banda em execução — dado do **maestro**, aberto sob demanda.
  static const List<(String, String, String, String)> _banda =
      <(String, String, String, String)>[
        (
          'Gabriel Santos',
          'Bateria',
          'Bumbo no chão + condução aberta nos pratos',
          '0.0 ms',
        ),
        (
          'Daniel Albuquerque',
          'Baixo',
          'Oitava grave fundamental com overdrive de sustentação',
          'ACK 0.9 ms',
        ),
        (
          'André Prado',
          'Guitarra',
          'Drive high-gain estéreo + dotted 8th delay ativo',
          '0.2 ms',
        ),
        (
          'Mateus Rocha',
          'Teclado',
          'Piano + strings swell + sub pad',
          '0.0 ms',
        ),
        (
          'Renan (FOH/projeção)',
          'AV / luz',
          'Telão em letra cheia · iluminação FF engatilhada',
          'SYNC',
        ),
      ];

  /// A linha do músico: o que **ele** precisa saber agora (instrumento, timbre,
  /// pressão). Varia com o cenário porque o ensaio muda de papel.
  String _notaDoMusico(String id) => switch (id) {
    'solo-guitarra' => 'Guitarra · drive + delay · SPL 94 dB (subindo)',
    'breakdown-teclado' => 'Teclado · pad só · SPL 78 dB (descendo)',
    'modo-aviao' => 'Teclado · pad + strings · SPL 86 dB (estável)',
    _ => 'Teclado · pad + strings · SPL 88 dB (subindo)',
  };

  String _acorde(ChordEvent c) =>
      '${c.root}${c.extension}${c.bass != null ? '/${c.bass}' : ''}';

  @override
  Widget build(BuildContext context) {
    final t = CoreL10n.of(context);
    final cenario = kStageScenarios[_cenario];
    return LayoutBuilder(
      builder: (context, constraints) {
        final largo = constraints.maxWidth >= 900;
        return Column(
          children: <Widget>[
            _faixaDeCenarios(t),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
              child: _cabecalho(t, cenario),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: _faixaDeAcordes(t, cenario),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: _linhaDoMusico(t, cenario),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Expanded(child: _cifra(t, cenario)),
                    if (largo) ...<Widget>[
                      const SizedBox(width: 12),
                      SizedBox(width: 300, child: _cuesDoMaestro(t)),
                    ],
                  ],
                ),
              ),
            ),
            _rodape(t),
          ],
        );
      },
    );
  }

  /// O seletor de cenários é a ferramenta de revisão — fica fino, no topo.
  Widget _faixaDeCenarios(CoreL10n t) {
    return SizedBox(
      height: 34,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: kStageScenarios.length,
        separatorBuilder: (_, _) => const SizedBox(width: 6),
        itemBuilder: (context, index) => ChoiceChip(
          label: Text(
            kStageScenarios[index].label,
            style: KentronType.labelSm.copyWith(
              color: KentronColors.textPrimary,
              fontSize: 11,
            ),
          ),
          selected: _cenario == index,
          selectedColor: KentronColors.secondary.withValues(alpha: 0.25),
          backgroundColor: KentronColors.surfaceContainer,
          side: const BorderSide(color: KentronColors.borderSubtle),
          onSelected: (_) => setState(() => _cenario = index),
        ),
      ),
    );
  }

  /// Um bloco só: cue + compasso + BPM + o que vem. É o que o músico lê de
  /// relance; o resto do espaço é da cifra.
  Widget _cabecalho(CoreL10n t, StageScenario cenario) {
    final cue = cenario.cue;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
      decoration: BoxDecoration(
        color: KentronColors.secondary.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: KentronColors.secondary, width: 1.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  t.cueBanner(cue.targetBar, cue.emitter),
                  style: KentronType.labelSm.copyWith(
                    color: KentronColors.secondary,
                    letterSpacing: 0.8,
                  ),
                ),
              ),
              Text(
                cue.countDown,
                style: KentronType.labelSm.copyWith(
                  color: KentronColors.textPrimary,
                ),
              ),
              IconButton(
                tooltip: t.stageNodesButton,
                visualDensity: VisualDensity.compact,
                icon: const Icon(
                  Icons.hub_outlined,
                  size: 18,
                  color: KentronColors.primary,
                ),
                onPressed: () => _abrirNos(t),
              ),
            ],
          ),
          Text(
            cue.title.toUpperCase(),
            style: KentronType.headlineSm.copyWith(
              color: KentronColors.secondary,
              fontSize: 18,
            ),
          ),
          const SizedBox(height: 2),
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  '${cenario.bpm.toStringAsFixed(0)} BPM · ${cenario.timeSignature} · '
                  '${t.stageMeasureHud(cenario.bar)} de ${cenario.totalBars} · '
                  '${cenario.dynamicMark}',
                  style: KentronType.labelSm.copyWith(fontSize: 11),
                ),
              ),
              Flexible(
                child: Text(
                  t.stageNextMove(cenario.nextMove),
                  textAlign: TextAlign.right,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: KentronType.labelSm.copyWith(
                    fontSize: 10,
                    color: KentronColors.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// A contagem com os acordes andando: **agora** e **depois**, no mesmo bloco.
  Widget _faixaDeAcordes(CoreL10n t, StageScenario cenario) {
    final atual = cenario.lyricPhrases.isEmpty
        ? null
        : cenario.lyricPhrases.first.chords.firstOrNull;
    final depois = cenario.lyricPhrases.length > 1
        ? cenario.lyricPhrases[1].chords.take(3).toList()
        : (cenario.lyricPhrases.isNotEmpty
              ? cenario.lyricPhrases.first.chords.skip(1).take(3).toList()
              : const <ChordEvent>[]);
    return PreviewCard(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Wrap(
        spacing: 10,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: <Widget>[
          const Pill(
            'Faixa 01/05 · Bondade de Deus',
            color: KentronColors.primary,
          ),
          Text(
            t.stageNow.toUpperCase(),
            style: KentronType.labelSm.copyWith(
              color: KentronColors.outline,
              letterSpacing: 1.0,
              fontSize: 10,
            ),
          ),
          if (atual != null)
            Text(
              _acorde(atual),
              style: KentronType.notationDisplay.copyWith(
                fontSize: 30,
                color: KentronColors.secondary,
              ),
            ),
          const SizedBox(width: 8),
          Text(
            'M${cenario.bar} · ${cenario.transposeLabel}',
            style: KentronType.labelSm.copyWith(fontSize: 10),
          ),
          const Icon(
            Icons.arrow_forward,
            size: 14,
            color: KentronColors.outline,
          ),
          Text(
            t.stageAfter.toUpperCase(),
            style: KentronType.labelSm.copyWith(
              color: KentronColors.outline,
              letterSpacing: 1.0,
              fontSize: 10,
            ),
          ),
          const SizedBox(width: 8),
          for (final acorde in depois)
            Text(
              _acorde(acorde),
              style: KentronType.labelMd.copyWith(
                color: KentronColors.primary,
                fontSize: 13,
              ),
            ),
          Text(
            cenario.capo,
            style: KentronType.labelSm.copyWith(fontSize: 10),
          ),
        ],
      ),
    );
  }

  /// Uma linha: instrumento que entra, timbre e pressão sonora.
  Widget _linhaDoMusico(CoreL10n t, StageScenario cenario) {
    return Row(
      children: <Widget>[
        const Icon(Icons.mic_none, size: 14, color: KentronColors.primary),
        const SizedBox(width: 6),
        Text(
          '${t.stageYou}: ',
          style: KentronType.labelSm.copyWith(
            color: KentronColors.outline,
            fontSize: 10,
          ),
        ),
        Expanded(
          child: Text(
            _notaDoMusico(cenario.id),
            style: KentronType.labelSm.copyWith(fontSize: 11),
          ),
        ),
      ],
    );
  }

  /// A cifra — o centro. Sem moldura pesada; letra grande, acorde na sílaba.
  Widget _cifra(CoreL10n t, StageScenario cenario) {
    return PreviewCard(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Pill(
                  '[ ${cenario.sectionTitle} ]',
                  color: KentronColors.secondary,
                ),
                const Spacer(),
                const PreviewNotice(text: kExampleLyricNotice),
              ],
            ),
            const SizedBox(height: 10),
            for (final linha in cenario.lyricPhrases) ...<Widget>[
              Wrap(
                spacing: 22,
                children: <Widget>[
                  for (final acorde in linha.chords)
                    Text(
                      _acorde(acorde),
                      style: KentronType.labelMd.copyWith(
                        color: KentronColors.secondary,
                        fontSize: 15,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                linha.lyrics,
                style: KentronType.bodyLg.copyWith(fontSize: 21, height: 1.35),
              ),
              if (linha.beatLabels != null)
                Text(
                  linha.beatLabels!.join('  ·  '),
                  style: KentronType.labelSm.copyWith(fontSize: 10),
                ),
              const SizedBox(height: 14),
            ],
          ],
        ),
      ),
    );
  }

  /// Cues do maestro: **tela larga** e **tela dividida**, nunca abaixo da cifra.
  Widget _cuesDoMaestro(CoreL10n t) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                t.stageCuesTitle,
                style: KentronType.labelSm.copyWith(
                  letterSpacing: 1.2,
                  color: KentronColors.outline,
                ),
              ),
            ),
            const PreviewNotice(text: 'P2P'),
          ],
        ),
        const SizedBox(height: 6),
        Expanded(
          child: GridView.count(
            crossAxisCount: 2,
            mainAxisSpacing: 6,
            crossAxisSpacing: 6,
            childAspectRatio: 2.1,
            children: <Widget>[
              for (final (tecla, rotulo, sub) in kCueHotkeys)
                InkWell(
                  onTap: () => ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(t.stageCueFired(tecla, rotulo)),
                    ),
                  ),
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: KentronColors.surfaceContainer,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: KentronColors.borderSubtle),
                    ),
                    child: Row(
                      children: <Widget>[
                        Text(
                          tecla,
                          style: KentronType.labelSm.copyWith(
                            color: KentronColors.secondary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: <Widget>[
                              Text(
                                rotulo,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: KentronType.labelSm.copyWith(
                                  color: KentronColors.textPrimary,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                sub,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: KentronType.labelSm.copyWith(
                                  fontSize: 9,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Row(
          children: <Widget>[
            _ExtraPill(
              icone: Icons.power_settings_new,
              label: t.stageHoldFermata,
            ),
            const SizedBox(width: 6),
            _ExtraPill(
              icone: Icons.all_inclusive,
              label: t.stageOpenSpontaneous,
            ),
            const SizedBox(width: 6),
            _ExtraPill(icone: Icons.content_cut, label: t.stageHardCut),
          ],
        ),
      ],
    );
  }

  void _abrirNos(CoreL10n t) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: KentronColors.surfaceContainerLow,
        title: Text(t.stageBandTitle),
        content: SizedBox(
          width: 420,
          child: ListView(
            shrinkWrap: true,
            children: <Widget>[
              for (final (nome, instrumento, detalhe, latencia) in _banda)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Row(
                              children: <Widget>[
                                Text(
                                  nome,
                                  style: KentronType.titleMd.copyWith(
                                    fontSize: 13,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Pill(
                                  instrumento,
                                  color: KentronColors.onSurfaceVariant,
                                  bg: KentronColors.surfaceContainer,
                                ),
                              ],
                            ),
                            Text(
                              detalhe,
                              style: KentronType.labelSm.copyWith(fontSize: 10),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        latencia,
                        style: KentronType.labelSm.copyWith(
                          fontSize: 10,
                          color: KentronColors.primary,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(t.acaoFechar),
          ),
        ],
      ),
    );
  }

  Widget _rodape(CoreL10n t) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
      child: Row(
        children: <Widget>[
          const Icon(
            Icons.battery_5_bar,
            size: 14,
            color: KentronColors.primary,
          ),
          const SizedBox(width: 6),
          Text(
            'WakeLock ativo · bateria 85%',
            style: KentronType.labelSm.copyWith(fontSize: 10),
          ),
          const Spacer(),
          const Icon(
            Icons.wifi_tethering,
            size: 14,
            color: KentronColors.primary,
          ),
          const SizedBox(width: 6),
          Text(
            t.stageLocalP2p,
            style: KentronType.labelSm.copyWith(fontSize: 10),
          ),
        ],
      ),
    );
  }
}

class _ExtraPill extends StatelessWidget {
  const _ExtraPill({required this.icone, required this.label});

  final IconData icone;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: () {},
        child: Container(
          height: 34,
          decoration: BoxDecoration(
            color: KentronColors.surfaceContainer,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: KentronColors.borderSubtle),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Icon(icone, size: 13, color: KentronColors.onSurfaceVariant),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  label,
                  style: KentronType.labelSm.copyWith(fontSize: 10),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
