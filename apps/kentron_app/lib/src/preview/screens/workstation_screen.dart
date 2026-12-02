import 'package:core_l10n/core_l10n.dart';
import 'package:material_ui/material_ui.dart';

import '../mock_data.dart';
import '../models.dart';
import '../../design/kentron_theme.dart';
import '../widgets/common.dart';
import 'foh_screen.dart';
import 'settings_screen.dart';

/// Workstation desktop da prévia — split maestro (40%) + cifra/partitura (60%)
/// (brief: `kentron_workstation_*`).
class WorkstationScreen extends StatefulWidget {
  const WorkstationScreen({super.key, this.cueDisparado = false});

  final bool cueDisparado;

  @override
  State<WorkstationScreen> createState() => _WorkstationScreenState();
}

class _WorkstationScreenState extends State<WorkstationScreen> {
  int _aba = 0; // 0 = cifra, 1 = partitura
  int _cenario = 0;

  @override
  Widget build(BuildContext context) {
    final cenario = kStageScenarios[widget.cueDisparado ? 4 : _cenario];
    return PreviewPageScaffold(
      title: CoreL10n.of(context).wsTitle,
      subtitle: CoreL10n.of(context).wsSplit,
      actions: <Widget>[
        IconButton(
          tooltip: 'Foco stand (palco)',
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => const StandFocusScreen(modo: StandMode.palco),
            ),
          ),
          icon: const Icon(Icons.fullscreen, color: KentronColors.primary),
        ),
        IconButton(
          tooltip: 'Foco stand (partitura)',
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => const StandFocusScreen(modo: StandMode.partitura),
            ),
          ),
          icon: const Icon(
            Icons.sticky_note_2_outlined,
            color: KentronColors.primary,
          ),
        ),
        IconButton(
          tooltip: 'Projeção & FOH',
          onPressed: () => Navigator.of(
            context,
          ).push(MaterialPageRoute<void>(builder: (_) => const FohScreen())),
          icon: const Icon(Icons.tv_outlined, color: KentronColors.primary),
        ),
        IconButton(
          tooltip: CoreL10n.of(context).wsEngineSettings,
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const SettingsScreen()),
          ),
          icon: const Icon(
            Icons.settings_outlined,
            color: KentronColors.onSurfaceVariant,
          ),
        ),
      ],
      child: LayoutBuilder(
        builder: (context, constraints) {
          final largo = constraints.maxWidth >= 900;
          final esquerda = _PainelMaestro(
            cenario: cenario,
            onCenario: (i) => setState(() => _cenario = i),
          );
          final direita = _PainelDaCifra(
            cenario: cenario,
            aba: _aba,
            onAba: (i) => setState(() => _aba = i),
          );
          if (largo) {
            return Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Expanded(
                  flex: 4,
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: esquerda,
                  ),
                ),
                const VerticalDivider(
                  width: 1,
                  color: KentronColors.borderSubtle,
                ),
                Expanded(
                  flex: 6,
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: direita,
                  ),
                ),
              ],
            );
          }
          return SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: <Widget>[direita, const SizedBox(height: 16), esquerda],
            ),
          );
        },
      ),
    );
  }
}

class _PainelMaestro extends StatelessWidget {
  const _PainelMaestro({required this.cenario, required this.onCenario});

  final StageScenario cenario;
  final ValueChanged<int> onCenario;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const SectionTitle('Maestro · relé #1', trailing: PreviewNotice()),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: KentronColors.secondary.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: KentronColors.secondary, width: 1.5),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Pill(
                    'Cue disparado · c.${cenario.cue.targetBar}',
                    color: KentronColors.secondary,
                    bg: KentronColors.secondary.withValues(alpha: 0.2),
                  ),
                  const Spacer(),
                  Text(
                    cenario.cue.countDown,
                    style: KentronType.labelSm.copyWith(
                      color: KentronColors.textPrimary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                cenario.cue.title.toUpperCase(),
                style: KentronType.headlineMd.copyWith(
                  color: KentronColors.secondary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                cenario.cue.description,
                style: KentronType.bodyMd.copyWith(fontSize: 13),
              ),
              const SizedBox(height: 6),
              Row(
                children: <Widget>[
                  if (cenario.cue.dynamicMark != null)
                    Pill(
                      cenario.cue.dynamicMark!,
                      color: KentronColors.secondary,
                    ),
                  const SizedBox(width: 6),
                  Pill(
                    cenario.cue.ackLabel ?? '5/5 ACK',
                    color: KentronColors.primary,
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        const SectionTitle(
          'Teclas de comando rápido',
          trailing: PreviewNotice(text: 'auto-quantize 1/8'),
        ),
        const SizedBox(height: 8),
        GridView.count(
          crossAxisCount: 3,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          childAspectRatio: 1.5,
          children: <Widget>[
            for (final (tecla, rotulo, sub) in kCueHotkeys)
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: KentronColors.surfaceContainer,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: KentronColors.borderSubtle),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      '[$tecla]',
                      style: KentronType.labelSm.copyWith(
                        color: KentronColors.secondary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      rotulo,
                      style: KentronType.labelSm.copyWith(
                        color: KentronColors.textPrimary,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(sub, style: KentronType.labelSm.copyWith(fontSize: 9)),
                  ],
                ),
              ),
          ],
        ),
        const SizedBox(height: 14),
        const SectionTitle(
          'Confirmação P2P',
          trailing: Pill('6/6 confirmados', color: KentronColors.primary),
        ),
        const SizedBox(height: 8),
        PreviewCard(
          padding: const EdgeInsets.all(12),
          child: Wrap(
            spacing: 12,
            runSpacing: 8,
            children: <Widget>[
              for (final node in kMeshNodes.take(6))
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    const Icon(
                      Icons.check_circle,
                      size: 13,
                      color: KentronColors.primary,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '${node.name.split(' ').first} ACK <1ms',
                      style: KentronType.labelSm.copyWith(fontSize: 10),
                    ),
                  ],
                ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        const SectionTitle(
          'Talkback maestro',
          trailing: Pill('auto-gate on', color: KentronColors.secondary),
        ),
        const SizedBox(height: 8),
        PreviewCard(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: <Widget>[
              const Icon(Icons.mic, size: 18, color: KentronColors.secondary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '“Virada com crash duplo no downbeat, sustenta coral fortíssimo!”',
                  style: KentronType.bodyMd.copyWith(
                    fontSize: 12,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        const SectionTitle(
          'Monitor in-ear · aux 1 & 2',
          trailing: PreviewNotice(text: 'estéreo'),
        ),
        const SizedBox(height: 8),
        PreviewCard(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: <Widget>[
              for (final canal in kEarChannels)
                Expanded(child: _FaderInEar(canal: canal)),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: <Widget>[
            Expanded(
              child: MetricTile(
                label: CoreL10n.of(context).wsMasterOut,
                value: '-1.2 dB',
                detail: CoreL10n.of(context).wsHeadroom,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: MetricTile(
                label: CoreL10n.of(context).wsDrift,
                value: '0.00 ms',
                detail: CoreL10n.of(context).wsClockMaster,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        const PreviewNotice(text: 'cenários de demonstração:'),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: <Widget>[
            for (var i = 0; i < kStageScenarios.length; i++)
              ActionChip(
                label: Text(
                  kStageScenarios[i].label,
                  style: KentronType.labelSm.copyWith(
                    fontSize: 10,
                    color: KentronColors.textPrimary,
                  ),
                ),
                backgroundColor: KentronColors.surfaceContainer,
                side: const BorderSide(color: KentronColors.borderSubtle),
                onPressed: () => onCenario(i),
              ),
          ],
        ),
      ],
    );
  }
}

class _FaderInEar extends StatelessWidget {
  const _FaderInEar({required this.canal});

  final EarChannel canal;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        Text(
          canal.name.toUpperCase(),
          style: KentronType.labelSm.copyWith(fontSize: 9),
        ),
        const SizedBox(height: 8),
        Fader(
          level: canal.level,
          color: canal.highlight
              ? KentronColors.secondary
              : KentronColors.primary,
          height: 72,
        ),
        const SizedBox(height: 6),
        Text(
          canal.dbLabel,
          style: KentronType.labelSm.copyWith(
            fontSize: 10,
            color: KentronColors.textPrimary,
          ),
        ),
      ],
    );
  }
}

class _PainelDaCifra extends StatelessWidget {
  const _PainelDaCifra({
    required this.cenario,
    required this.aba,
    required this.onAba,
  });

  final StageScenario cenario;
  final int aba;
  final ValueChanged<int> onAba;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        PreviewCard(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Row(
                children: <Widget>[
                  Pill('Modo palco ativo', color: KentronColors.secondary),
                  SizedBox(width: 8),
                  Expanded(child: PreviewNotice(text: 'F2 live lock')),
                ],
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 14,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: <Widget>[
                  Text(
                    'BPM ${cenario.bpm.toStringAsFixed(0)} · ${cenario.timeSignature}',
                    style: KentronType.labelMd.copyWith(fontSize: 12),
                  ),
                  Text(
                    'c. ${cenario.bar}.1 / ${cenario.totalBars}',
                    style: KentronType.labelMd.copyWith(
                      fontSize: 12,
                      color: KentronColors.secondary,
                    ),
                  ),
                  Text(
                    'tom: ${cenario.keyLabel} · ${cenario.capo}',
                    style: KentronType.labelSm.copyWith(fontSize: 10),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: <Widget>[
                  _AbaTexto(
                    label: CoreL10n.of(context).wsChart,
                    ativo: aba == 0,
                    onTap: () => onAba(0),
                  ),
                  const SizedBox(width: 6),
                  _AbaTexto(
                    label: CoreL10n.of(context).wsScore,
                    ativo: aba == 1,
                    onTap: () => onAba(1),
                  ),
                  const Spacer(),
                  const Pill('auto-scroll sync', color: KentronColors.primary),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: <Widget>[
            Expanded(
              child: PreviewCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        const Pill(
                          'Seção ativa',
                          color: KentronColors.secondary,
                        ),
                        const Spacer(),
                        Text(
                          cenario.dynamicMark,
                          style: KentronType.labelSm.copyWith(
                            color: KentronColors.secondary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(cenario.sectionTitle, style: KentronType.headlineSm),
                    Text(
                      'Harmonia relativa: IV – I/3 – V/7 – vi',
                      style: KentronType.labelSm.copyWith(fontSize: 11),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: <Widget>[
            _SlotDeAcorde(
              rotulo: 'NOW · c.${cenario.bar}',
              acorde: 'Ebadd9',
              grau: 'IV grau',
              ativo: true,
            ),
            const SizedBox(width: 8),
            const _SlotDeAcorde(
              rotulo: 'c.66',
              acorde: 'Bb/D',
              grau: 'I/3 grau',
              ativo: false,
            ),
            const SizedBox(width: 8),
            const _SlotDeAcorde(
              rotulo: 'c.67',
              acorde: 'F/A',
              grau: 'V/7 grau',
              ativo: false,
            ),
            const SizedBox(width: 8),
            const _SlotDeAcorde(
              rotulo: 'c.68',
              acorde: 'Gm7',
              grau: 'vi grau',
              ativo: false,
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (aba == 0) ...<Widget>[
          PreviewCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    const Icon(
                      Icons.graphic_eq,
                      size: 16,
                      color: KentronColors.secondary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '[Entrada de bumbo seco e crash duplo no tempo 1 · sustenta energia máxima]',
                        style: KentronType.labelSm.copyWith(
                          fontSize: 11,
                          color: KentronColors.secondary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                for (final linha in cenario.lyricPhrases) ...<Widget>[
                  ChordLyricLine(linha, highlight: true),
                  const SizedBox(height: 10),
                ],
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: KentronColors.surfaceContainer,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    children: <Widget>[
                      const Icon(
                        Icons.skip_next,
                        size: 16,
                        color: KentronColors.secondary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          cenario.nextMove,
                          style: KentronType.labelSm.copyWith(fontSize: 11),
                        ),
                      ),
                      const Pill(
                        'em 8 compassos',
                        color: KentronColors.secondary,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ] else
          const PreviewCard(
            child: PlaceholderBlock(
              height: 260,
              label:
                  'Pauta vetorial (MusicXML) — renderização real chega com o\n'
                  'visualizador de partitura do R1.1; aqui fica o alvo do layout.',
            ),
          ),
        const SizedBox(height: 12),
        Row(
          children: <Widget>[
            Expanded(
              child: PreviewCard(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Próxima seção na fila',
                      style: KentronType.labelSm.copyWith(fontSize: 10),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Solo de guitarra em 8 compassos',
                      style: KentronType.titleMd.copyWith(fontSize: 14),
                    ),
                    Text(
                      'Execução lead: André Prado (c.73) · tom mantido',
                      style: KentronType.labelSm.copyWith(fontSize: 10),
                    ),
                    const SizedBox(height: 6),
                    OutlinedButton.icon(
                      onPressed: () {},
                      icon: const Icon(
                        Icons.play_arrow,
                        size: 14,
                        color: KentronColors.primary,
                      ),
                      label: Text(
                        'Antecipar entrada',
                        style: KentronType.labelSm.copyWith(
                          color: KentronColors.textPrimary,
                          fontSize: 11,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: PreviewCard(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Mini-inspetor de voicing',
                      style: KentronType.labelSm.copyWith(fontSize: 10),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Eb add9 · capo 3 (shape C)',
                      style: KentronType.titleMd.copyWith(fontSize: 14),
                    ),
                    Text(
                      'Digitação: x 6 8 8 6 6 · notas Eb · G · Bb · F',
                      style: KentronType.labelSm.copyWith(fontSize: 10),
                    ),
                    const SizedBox(height: 6),
                    const PreviewNotice(text: 'piano: Eb1–Eb2 · G3-Bb3-F4'),
                  ],
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _AbaTexto extends StatelessWidget {
  const _AbaTexto({
    required this.label,
    required this.ativo,
    required this.onTap,
  });

  final String label;
  final bool ativo;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: ativo
              ? KentronColors.primaryContainer.withValues(alpha: 0.5)
              : KentronColors.surfaceContainer,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: ativo ? KentronColors.primary : KentronColors.borderSubtle,
          ),
        ),
        child: Text(
          label,
          style: KentronType.labelSm.copyWith(
            color: KentronColors.textPrimary,
            fontSize: 11,
          ),
        ),
      ),
    );
  }
}

class _SlotDeAcorde extends StatelessWidget {
  const _SlotDeAcorde({
    required this.rotulo,
    required this.acorde,
    required this.grau,
    required this.ativo,
  });

  final String rotulo;
  final String acorde;
  final String grau;
  final bool ativo;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: ativo
              ? KentronColors.secondary.withValues(alpha: 0.12)
              : KentronColors.surfaceContainer,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: ativo ? KentronColors.secondary : KentronColors.borderSubtle,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              rotulo,
              style: KentronType.labelSm.copyWith(
                fontSize: 9,
                color: ativo
                    ? KentronColors.secondary
                    : KentronColors.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              acorde,
              style: KentronType.labelMd.copyWith(
                fontSize: 15,
                color: ativo ? KentronColors.secondary : KentronColors.primary,
              ),
            ),
            Text(grau, style: KentronType.labelSm.copyWith(fontSize: 9)),
          ],
        ),
      ),
    );
  }
}

/// Modo do foco stand.
enum StandMode { palco, partitura }

/// Foco stand em tela cheia da prévia (brief: `kentron_workstation_foco_stand_*`).
class StandFocusScreen extends StatefulWidget {
  const StandFocusScreen({super.key, required this.modo});

  final StandMode modo;

  @override
  State<StandFocusScreen> createState() => _StandFocusScreenState();
}

class _StandFocusScreenState extends State<StandFocusScreen> {
  double _zoom = 1.0;

  @override
  Widget build(BuildContext context) {
    final cenario = kStageScenarios[0];
    final palco = widget.modo == StandMode.palco;
    return Scaffold(
      backgroundColor: KentronColors.surfaceContainerLowest,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
              child: Row(
                children: <Widget>[
                  Pill(
                    palco
                        ? 'Foco stand · modo palco'
                        : 'Foco stand · partitura',
                    color: KentronColors.secondary,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      '${cenario.bpm.toStringAsFixed(0)} bpm · ${cenario.timeSignature} · tom ${cenario.keyLabel}',
                      style: KentronType.labelMd.copyWith(fontSize: 12),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  IconButton(
                    tooltip: CoreL10n.of(context).wsZoomOut,
                    onPressed: () => setState(
                      () => _zoom = (_zoom - 0.125).clamp(0.75, 1.5),
                    ),
                    icon: const Icon(
                      Icons.remove,
                      color: KentronColors.onSurfaceVariant,
                    ),
                  ),
                  Text('${(_zoom * 100).round()}%', style: KentronType.labelSm),
                  IconButton(
                    tooltip: CoreL10n.of(context).wsZoomIn,
                    onPressed: () => setState(
                      () => _zoom = (_zoom + 0.125).clamp(0.75, 1.5),
                    ),
                    icon: const Icon(
                      Icons.add,
                      color: KentronColors.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(
                      Icons.keyboard_hide,
                      size: 14,
                      color: KentronColors.onSurfaceVariant,
                    ),
                    label: Text(
                      'Sair [ESC]',
                      style: KentronType.labelSm.copyWith(
                        color: KentronColors.textPrimary,
                        fontSize: 11,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1, color: KentronColors.borderSubtle),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    CueBanner(cue: cenario.cue),
                    const SizedBox(height: 16),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                cenario.sectionTitle,
                                style: KentronType.headlineMd,
                              ),
                              Text(
                                'Compassos ${cenario.bar} – ${cenario.bar + 7} · dinâmica ${cenario.dynamicMark}',
                                style: KentronType.labelSm,
                              ),
                            ],
                          ),
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: <Widget>[
                            Text(
                              'Eb',
                              style: KentronType.notationDisplay.copyWith(
                                fontSize: 40 + 14 * _zoom,
                              ),
                            ),
                            Text(
                              'IV grau · add9 · ${cenario.capo}',
                              style: KentronType.labelSm,
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    if (palco)
                      for (final linha in cenario.lyricPhrases) ...<Widget>[
                        ChordLyricLine(linha, highlight: true),
                        const SizedBox(height: 16),
                      ]
                    else
                      const PlaceholderBlock(
                        height: 320,
                        label:
                            'Pauta vetorial (MusicXML) — OSMD/WASM chega no R1.1.\n'
                            'A régua de compasso e o cursor acompanham o Master Clock.',
                      ),
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: KentronColors.surfaceContainer,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        children: <Widget>[
                          const Icon(
                            Icons.speed,
                            size: 16,
                            color: KentronColors.secondary,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Próxima virada em 8 compassos · passagem automática via pedal',
                              style: KentronType.labelSm.copyWith(fontSize: 11),
                            ),
                          ),
                          Text(
                            cenario.nextMove,
                            style: KentronType.labelSm.copyWith(
                              fontSize: 10,
                              color: KentronColors.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: const BoxDecoration(
                color: KentronColors.surfaceAlt,
                border: Border(
                  top: BorderSide(color: KentronColors.borderSubtle),
                ),
              ),
              child: Row(
                children: <Widget>[
                  for (final canal in kEarChannels) ...<Widget>[
                    Expanded(
                      child: Row(
                        children: <Widget>[
                          Text(
                            canal.name.toUpperCase(),
                            style: KentronType.labelSm.copyWith(fontSize: 9),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: MeterBar(
                              level: canal.level,
                              color: canal.highlight
                                  ? KentronColors.secondary
                                  : KentronColors.primary,
                              height: 5,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            canal.dbLabel,
                            style: KentronType.labelSm.copyWith(fontSize: 9),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 14),
                  ],
                  const Icon(
                    Icons.settings_remote,
                    size: 14,
                    color: KentronColors.primary,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'AirTurn conectado',
                    style: KentronType.labelSm.copyWith(fontSize: 10),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
