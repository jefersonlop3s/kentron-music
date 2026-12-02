import 'package:core_l10n/core_l10n.dart';
import 'package:material_ui/material_ui.dart';

import '../mock_data.dart';
import '../../design/kentron_theme.dart';
import '../widgets/common.dart';

/// Projeção & FOH da prévia — monitor de projeção, bilíngue, túneis de mídia e
/// telemetria das linhas de palco (brief: `proje_o_controle_foh`).
class FohScreen extends StatefulWidget {
  const FohScreen({super.key});

  @override
  State<FohScreen> createState() => _FohScreenState();
}

class _FohScreenState extends State<FohScreen> {
  bool _bilingue = true;
  bool _blackout = false;

  @override
  Widget build(BuildContext context) {
    return PreviewPageScaffold(
      title: 'Projeção & FOH',
      subtitle: CoreL10n.of(context).fohMonitorOpenLyrics,
      actions: <Widget>[
        Padding(
          padding: const EdgeInsets.only(right: 12),
          child: Row(
            children: <Widget>[
              const Icon(Icons.bolt, size: 14, color: KentronColors.primary),
              const SizedBox(width: 4),
              Text(
                'OSC online',
                style: KentronType.labelSm.copyWith(
                  color: KentronColors.primary,
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ),
      ],
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          Row(
            children: <Widget>[
              Pill(
                CoreL10n.of(context).fohProjectionLive,
                color: KentronColors.primary,
              ),
              const Spacer(),
              const PreviewNotice(),
            ],
          ),
          const SizedBox(height: 10),
          PreviewCard(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      const Text(
                        'Bondade de Deus',
                        style: KentronType.headlineSm,
                      ),
                      Text(
                        'Tom E · [ refrão ] · 68 BPM · 4/4 · letra sincronizada (exemplo)',
                        style: KentronType.labelSm.copyWith(fontSize: 11),
                      ),
                    ],
                  ),
                ),
                const Pill('emitindo', color: KentronColors.secondary),
              ],
            ),
          ),
          const SizedBox(height: 12),
          SectionTitle(
            CoreL10n.of(context).fohMonitor,
            trailing: const PreviewNotice(text: 'modo: empilhado · 384/428 px'),
          ),
          const SizedBox(height: 8),
          Row(
            children: <Widget>[
              Expanded(
                child: _SaidaDeVideo(
                  titulo: CoreL10n.of(context).fohMainScreen,
                  detalhe: '4 linhas · 1080p',
                  ativo: true,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _SaidaDeVideo(
                  titulo: CoreL10n.of(context).fohLiveLowerThird,
                  detalhe: '2 linhas · broadcast',
                  ativo: false,
                ),
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: _SaidaDeVideo(
                  titulo: 'Stage return',
                  detalhe: 'confidence full',
                  ativo: false,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (_blackout)
            const PlaceholderBlock(
              height: 160,
              label:
                  'SLIDE PRETO (blackout)\nA saída está em silêncio de imagem.',
            )
          else
            PreviewCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      const Pill(
                        'Transmissão ao vivo',
                        color: KentronColors.secondary,
                      ),
                      const Spacer(),
                      Text(
                        'pt-BR (fonte principal)',
                        style: KentronType.labelSm.copyWith(fontSize: 10),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    kProjectionPrimary,
                    style: KentronType.headlineSm.copyWith(
                      fontSize: 24,
                      height: 1.3,
                    ),
                  ),
                  if (_bilingue) ...<Widget>[
                    const SizedBox(height: 12),
                    Text(
                      'EN-US (overlay traduzido)',
                      style: KentronType.labelSm.copyWith(fontSize: 10),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      kProjectionSecondary,
                      style: KentronType.bodyLg.copyWith(
                        fontSize: 15,
                        fontStyle: FontStyle.italic,
                        color: KentronColors.onSurfaceVariant,
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  Text(
                    'ISWC: exemplo · obra de demonstração · obra #8490 (fixture)',
                    style: KentronType.labelSm.copyWith(fontSize: 10),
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
                    Text(
                      'Projeção bilíngue / acessibilidade',
                      style: KentronType.titleMd.copyWith(fontSize: 14),
                    ),
                    const Spacer(),
                    SegmentedButton<bool>(
                      style: const ButtonStyle(
                        visualDensity: VisualDensity.compact,
                      ),
                      segments: const <ButtonSegment<bool>>[
                        ButtonSegment<bool>(
                          value: true,
                          label: Text('Empilhado'),
                        ),
                        ButtonSegment<bool>(
                          value: false,
                          label: Text('Alternado'),
                        ),
                      ],
                      selected: <bool>{_bilingue},
                      onSelectionChanged: (selecao) =>
                          setState(() => _bilingue = selecao.first),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Row(
                        children: <Widget>[
                          const Icon(
                            Icons.check_circle,
                            size: 14,
                            color: KentronColors.primary,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'Português (pt-BR)',
                            style: KentronType.labelSm.copyWith(
                              color: KentronColors.textPrimary,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: Row(
                        children: <Widget>[
                          Icon(
                            Icons.sync_alt,
                            size: 14,
                            color: _bilingue
                                ? KentronColors.primary
                                : KentronColors.onSurfaceVariant,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'English (en-US)',
                            style: KentronType.labelSm.copyWith(
                              color: KentronColors.textPrimary,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            childAspectRatio: 3.4,
            children: <Widget>[
              _AcaoDeProjecao(
                icone: Icons.visibility_off_outlined,
                label: CoreL10n.of(context).fohBlackout,
                ativo: _blackout,
                onTap: () => setState(() => _blackout = !_blackout),
              ),
              _AcaoDeProjecao(
                icone: Icons.cleaning_services_outlined,
                label: CoreL10n.of(context).fohClearLyrics,
                ativo: false,
                onTap: null,
              ),
              _AcaoDeProjecao(
                icone: Icons.image_outlined,
                label: CoreL10n.of(context).fohBackground,
                ativo: false,
                onTap: null,
              ),
              _AcaoDeProjecao(
                icone: Icons.replay,
                label: CoreL10n.of(context).fohRepeatChorus,
                ativo: true,
                onTap: null,
              ),
            ],
          ),
          const SizedBox(height: 12),
          const SectionTitle('Túneis de mídia ativos'),
          const SizedBox(height: 8),
          PreviewCard(
            child: Column(
              children: <Widget>[
                KeyValueRow(
                  label: CoreL10n.of(context).fohHolyricsLink,
                  value: 'porta 8080 · sync',
                ),
                KeyValueRow(
                  label: CoreL10n.of(context).fohObs,
                  value: '192.168.1.45:9000 · ativo',
                ),
                KeyValueRow(
                  label: CoreL10n.of(context).fohLyricsFormat,
                  value: 'OpenLyrics v0.9',
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          PreviewCard(
            color: KentronColors.secondary.withValues(alpha: 0.1),
            child: Row(
              children: <Widget>[
                const Icon(
                  Icons.record_voice_over,
                  size: 18,
                  color: KentronColors.secondary,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'Comando do ministro (talkback)',
                        style: KentronType.titleMd.copyWith(
                          fontSize: 13,
                          color: KentronColors.secondary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        kProjectionOperatorNote,
                        style: KentronType.bodyMd.copyWith(
                          fontSize: 12,
                          fontStyle: FontStyle.italic,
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
            CoreL10n.of(context).fohTitle,
            trailing: const PreviewNotice(text: 'X32 / M32 OSC'),
          ),
          const SizedBox(height: 8),
          Row(
            children: <Widget>[
              Expanded(
                child: _AcaoDeFoh(
                  label: CoreL10n.of(context).fohMuteFx,
                  icone: Icons.volume_off,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _AcaoDeFoh(
                  label: CoreL10n.of(context).fohSceneLowerFull,
                  icone: Icons.theater_comedy_outlined,
                  ativo: true,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _AcaoDeFoh(
                  label: CoreL10n.of(context).fohSoloVox,
                  icone: Icons.headset,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SectionTitle(
            CoreL10n.of(context).fohStageLines,
            trailing: const PreviewNotice(),
          ),
          const SizedBox(height: 8),
          PreviewCard(
            child: Column(
              children: <Widget>[
                for (final canal in kFohChannels) ...<Widget>[
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      children: <Widget>[
                        SizedBox(
                          width: 34,
                          child: Text(
                            canal.id,
                            style: KentronType.labelSm.copyWith(
                              color: KentronColors.primary,
                              fontSize: 11,
                            ),
                          ),
                        ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                canal.name,
                                style: KentronType.titleMd.copyWith(
                                  fontSize: 13,
                                ),
                              ),
                              Text(
                                canal.detail,
                                style: KentronType.labelSm.copyWith(
                                  fontSize: 10,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (canal.tag != null)
                          Pill(
                            canal.tag!,
                            color: KentronColors.onSurfaceVariant,
                            bg: KentronColors.surfaceContainer,
                          ),
                        const SizedBox(width: 8),
                        Text(
                          canal.lufs,
                          style: KentronType.labelSm.copyWith(
                            color: KentronColors.textPrimary,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                  MeterBar(
                    level: canal.level,
                    color: canal.level > 0.8
                        ? KentronColors.secondary
                        : KentronColors.primary,
                    height: 5,
                  ),
                  const SizedBox(height: 6),
                ],
              ],
            ),
          ),
          const SizedBox(height: 8),
          const Center(child: PreviewNotice()),
        ],
      ),
    );
  }
}

class _SaidaDeVideo extends StatelessWidget {
  const _SaidaDeVideo({
    required this.titulo,
    required this.detalhe,
    required this.ativo,
  });

  final String titulo;
  final String detalhe;
  final bool ativo;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
      decoration: BoxDecoration(
        color: ativo
            ? KentronColors.primaryContainer.withValues(alpha: 0.4)
            : KentronColors.surfaceContainer,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: ativo ? KentronColors.primary : KentronColors.borderSubtle,
        ),
      ),
      child: Column(
        children: <Widget>[
          Text(
            titulo,
            style: KentronType.labelSm.copyWith(
              color: KentronColors.textPrimary,
              fontSize: 11,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 2),
          Text(
            detalhe,
            style: KentronType.labelSm.copyWith(fontSize: 9),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

class _AcaoDeProjecao extends StatelessWidget {
  const _AcaoDeProjecao({
    required this.icone,
    required this.label,
    required this.ativo,
    required this.onTap,
  });

  final IconData icone;
  final String label;
  final bool ativo;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap ?? () {},
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: ativo
              ? KentronColors.secondary.withValues(alpha: 0.15)
              : KentronColors.surfaceContainer,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: ativo ? KentronColors.secondary : KentronColors.borderSubtle,
          ),
        ),
        child: Row(
          children: <Widget>[
            Icon(
              icone,
              size: 16,
              color: ativo
                  ? KentronColors.secondary
                  : KentronColors.onSurfaceVariant,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                label,
                style: KentronType.labelSm.copyWith(
                  color: KentronColors.textPrimary,
                  fontSize: 11,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AcaoDeFoh extends StatelessWidget {
  const _AcaoDeFoh({
    required this.label,
    required this.icone,
    this.ativo = false,
  });

  final String label;
  final IconData icone;
  final bool ativo;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
      decoration: BoxDecoration(
        color: ativo
            ? KentronColors.primaryContainer.withValues(alpha: 0.4)
            : KentronColors.surfaceContainer,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: ativo ? KentronColors.primary : KentronColors.borderSubtle,
        ),
      ),
      child: Column(
        children: <Widget>[
          Icon(
            icone,
            size: 16,
            color: ativo
                ? KentronColors.primary
                : KentronColors.onSurfaceVariant,
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: KentronType.labelSm.copyWith(
              fontSize: 10,
              color: KentronColors.textPrimary,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
