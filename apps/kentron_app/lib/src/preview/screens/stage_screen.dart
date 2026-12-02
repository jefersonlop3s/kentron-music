import 'package:core_l10n/core_l10n.dart';
import 'package:material_ui/material_ui.dart';

import '../mock_data.dart';
import '../../design/kentron_theme.dart';
import '../widgets/common.dart';
import 'workstation_screen.dart';

/// Palco ao vivo (mobile) da prévia — cue ativo, HUD de acorde, grade
/// harmônica, banda em execução e cues rápidos (brief: `palco_ao_vivo_*`).
class StageScreen extends StatefulWidget {
  const StageScreen({super.key, this.cenarioInicial = 0});

  final int cenarioInicial;

  @override
  State<StageScreen> createState() => _StageScreenState();
}

class _StageScreenState extends State<StageScreen> {
  late int _cenario = widget.cenarioInicial;

  /// Banda em execução do cenário (detalhe por instrumento, como no brief).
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

  @override
  Widget build(BuildContext context) {
    final cenario = kStageScenarios[_cenario];
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: <Widget>[
        SizedBox(
          height: 36,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: kStageScenarios.length,
            separatorBuilder: (_, index) => const SizedBox(width: 6),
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
        ),
        const SizedBox(height: 4),
        Row(
          children: <Widget>[
            PreviewNotice(text: CoreL10n.of(context).stageDemoNote),
          ],
        ),
        const SizedBox(height: 10),
        CueBanner(cue: cenario.cue),
        const SizedBox(height: 12),
        PreviewCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  const Pill(
                    'Faixa 01/05 · Bondade de Deus',
                    color: KentronColors.primary,
                  ),
                  const Spacer(),
                  TextButton.icon(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const WorkstationScreen(),
                      ),
                    ),
                    icon: const Icon(
                      Icons.open_in_full,
                      size: 14,
                      color: KentronColors.onSurfaceVariant,
                    ),
                    label: Text(
                      'Workstation',
                      style: KentronType.labelSm.copyWith(fontSize: 10),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          '${cenario.bpm.toStringAsFixed(0)} BPM · ${cenario.timeSignature} composto',
                          style: KentronType.labelMd.copyWith(fontSize: 13),
                        ),
                        Text(
                          'Relé: Lucas Silveira (mestre) · drift 0.00 ms',
                          style: KentronType.labelSm.copyWith(fontSize: 10),
                        ),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: <Widget>[
                      Text(
                        CoreL10n.of(context).stageMeasureHud(cenario.bar),
                        style: KentronType.labelMd.copyWith(
                          color: KentronColors.secondary,
                          fontSize: 13,
                        ),
                      ),
                      Text(
                        'de ${cenario.totalBars} · ${cenario.dynamicMark}',
                        style: KentronType.labelSm.copyWith(fontSize: 10),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: <Widget>[
                  for (var pulso = 1; pulso <= 6; pulso++) ...<Widget>[
                    Expanded(
                      child: Container(
                        height: 6,
                        margin: const EdgeInsets.only(right: 4),
                        decoration: BoxDecoration(
                          color: pulso == 1
                              ? KentronColors.secondary
                              : KentronColors.primaryContainer.withValues(
                                  alpha: 0.5,
                                ),
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 4),
              Text(
                '1 (downbeat ${cenario.dynamicMark}) · 2 · 3 · 4 · 5 · 6',
                style: KentronType.labelSm.copyWith(fontSize: 9),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        PreviewCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Pill(
                    'Grau IV · tom de ${cenario.keyLabel}',
                    color: KentronColors.secondary,
                  ),
                  const Spacer(),
                  Text(
                    cenario.transposeLabel,
                    style: KentronType.labelSm.copyWith(
                      color: KentronColors.primary,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: <Widget>[
                  Text(
                    'Eb',
                    style: KentronType.notationDisplay.copyWith(
                      fontSize: 52,
                      color: KentronColors.secondary,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Text(
                      'add9',
                      style: KentronType.labelMd.copyWith(
                        color: KentronColors.secondary,
                        fontSize: 16,
                      ),
                    ),
                  ),
                  const Spacer(),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Text(
                      cenario.capo,
                      style: KentronType.labelSm.copyWith(fontSize: 11),
                    ),
                  ),
                ],
              ),
              Text(
                '[ Mi bemol maior · acorde de explosão ]',
                style: KentronType.labelSm.copyWith(
                  color: KentronColors.primary,
                  fontSize: 11,
                  letterSpacing: 0.6,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        PreviewCard(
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
                        CoreL10n.of(context).stageNextMove(cenario.nextMove),
                        style: KentronType.labelSm.copyWith(fontSize: 11),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        SectionTitle(
          CoreL10n.of(context).stageBandTitle,
          trailing: Pill(
            CoreL10n.of(context).stageNodesConnected(5, 5),
            color: KentronColors.primary,
          ),
        ),
        const SizedBox(height: 8),
        PreviewCard(
          padding: const EdgeInsets.all(12),
          child: Column(
            children: <Widget>[
              for (final (nome, instrumento, detalhe, latencia) in _banda)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      const Icon(
                        Icons.graphic_eq,
                        size: 16,
                        color: KentronColors.primary,
                      ),
                      const SizedBox(width: 10),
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
        const SizedBox(height: 12),
        SectionTitle(
          CoreL10n.of(context).stageCuesTitle,
          trailing: const PreviewNotice(text: 'disparo P2P imediato'),
        ),
        const SizedBox(height: 8),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          childAspectRatio: 2.6,
          children: <Widget>[
            for (final (tecla, rotulo, sub) in kCueHotkeys)
              InkWell(
                onTap: () => ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      CoreL10n.of(context).stageCueFired(tecla, rotulo),
                    ),
                  ),
                ),
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: KentronColors.surfaceContainer,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: KentronColors.borderSubtle),
                  ),
                  child: Row(
                    children: <Widget>[
                      Container(
                        width: 26,
                        height: 26,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: KentronColors.secondary.withValues(
                            alpha: 0.16,
                          ),
                          borderRadius: BorderRadius.circular(5),
                        ),
                        child: Text(
                          tecla,
                          style: KentronType.labelSm.copyWith(
                            color: KentronColors.secondary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: <Widget>[
                            Text(
                              rotulo,
                              style: KentronType.labelSm.copyWith(
                                color: KentronColors.textPrimary,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              sub,
                              style: KentronType.labelSm.copyWith(fontSize: 9),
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
        const SizedBox(height: 8),
        Row(
          children: <Widget>[
            _ExtraPill(
              icone: Icons.power_settings_new,
              label: CoreL10n.of(context).stageHoldFermata,
            ),
            const SizedBox(width: 6),
            _ExtraPill(
              icone: Icons.all_inclusive,
              label: CoreL10n.of(context).stageOpenSpontaneous,
            ),
            const SizedBox(width: 6),
            _ExtraPill(
              icone: Icons.content_cut,
              label: CoreL10n.of(context).stageHardCut,
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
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
              CoreL10n.of(context).stageLocalP2p,
              style: KentronType.labelSm.copyWith(fontSize: 10),
            ),
          ],
        ),
      ],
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
          height: 40,
          decoration: BoxDecoration(
            color: KentronColors.surfaceContainer,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: KentronColors.borderSubtle),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Icon(icone, size: 14, color: KentronColors.onSurfaceVariant),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  style: KentronType.labelSm.copyWith(fontSize: 11),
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
