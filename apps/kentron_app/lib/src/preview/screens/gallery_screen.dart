import 'package:core_l10n/core_l10n.dart';
import 'package:material_ui/material_ui.dart';

import '../../design/kentron_theme.dart';
import '../widgets/common.dart';
import 'foh_screen.dart';
import 'onboarding_screen.dart';
import 'settings_screen.dart';
import 'stage_screen.dart';
import 'workstation_screen.dart';

/// Índice de telas da prévia: prova de cobertura das famílias do brief **ainda
/// em mock**, com salto direto para cada tela e cada estado (ADR-0023/ADR-0024).
/// Cada família sai daqui quando o dado real chega (ADR-0024 §4) — a importação
/// de áudio saiu com a E-005 F1.2.
class GalleryScreen extends StatelessWidget {
  const GalleryScreen({
    super.key,
    required this.irParaAba,
    required this.reiniciarOnboarding,
  });

  final void Function(int aba) irParaAba;
  final VoidCallback reiniciarOnboarding;

  @override
  Widget build(BuildContext context) {
    final t = CoreL10n.of(context);
    final familias = _familias(context);
    return PreviewPageScaffold(
      title: t.screensIndex,
      subtitle: t.previewGallerySubtitle(familias.length),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            const Row(
              children: <Widget>[
                Pill('ADR-0024', color: KentronColors.secondary),
                SizedBox(width: 6),
                Pill('brief 2026-11-30', color: KentronColors.primary),
                Spacer(),
                Expanded(child: PreviewNotice()),
              ],
            ),
            const SizedBox(height: 12),
            for (final (titulo, detalhe, atalhos) in familias)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: PreviewCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        titulo,
                        style: KentronType.titleMd.copyWith(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        detalhe,
                        style: KentronType.labelSm.copyWith(fontSize: 11),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: <Widget>[
                          for (final atalho in atalhos)
                            ActionChip(
                              label: Text(
                                atalho.titulo,
                                style: KentronType.labelSm.copyWith(
                                  fontSize: 11,
                                  color: KentronColors.textPrimary,
                                ),
                              ),
                              backgroundColor: KentronColors.surfaceContainer,
                              side: const BorderSide(
                                color: KentronColors.borderSubtle,
                              ),
                              onPressed: () => atalho.abrir(),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 8),
            PreviewCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    t.galleryAlreadyReal,
                    style: KentronType.titleMd.copyWith(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    t.galleryAlreadyRealBody,
                    style: KentronType.labelSm.copyWith(fontSize: 11),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: <Widget>[
                      Pill(t.navLibrary, color: KentronColors.outline),
                      Pill(t.navStudy, color: KentronColors.outline),
                      Pill(
                        t.galleryPillDictionary,
                        color: KentronColors.outline,
                      ),
                      Pill(t.galleryPillAgenda, color: KentronColors.outline),
                      Pill(t.galleryPillReader, color: KentronColors.outline),
                      Pill(
                        t.galleryPillAudioImport,
                        color: KentronColors.outline,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            PreviewNotice(text: t.previewGalleryFooter),
          ],
        ),
      ),
    );
  }

  List<(String, String, List<_AtalhoDeTela>)> _familias(BuildContext context) {
    final t = CoreL10n.of(context);
    void push(Widget tela) {
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => tela));
    }

    void paraAba(int aba) {
      irParaAba(aba);
      Navigator.of(context).pop();
    }

    return <(String, String, List<_AtalhoDeTela>)>[
      (
        '1 · ${t.familyOnboarding}',
        t.familyOnboardingDetail,
        <_AtalhoDeTela>[
          _AtalhoDeTela(t.shortcutOnboardingFlow, () {
            push(OnboardingScreen(onDone: () => Navigator.of(context).pop()));
          }),
        ],
      ),
      (
        '2 · ${t.familyBand}',
        t.familyBandDetail,
        <_AtalhoDeTela>[_AtalhoDeTela(t.shortcutBandTab, () => paraAba(2))],
      ),
      (
        '3 · ${t.familyStage}',
        t.familyStageDetail,
        <_AtalhoDeTela>[
          _AtalhoDeTela(
            t.shortcutStageChorus,
            () => push(const StageScreen(cenarioInicial: 0)),
          ),
          _AtalhoDeTela(
            t.shortcutStageVerse,
            () => push(const StageScreen(cenarioInicial: 1)),
          ),
          _AtalhoDeTela(
            t.shortcutStageSolo,
            () => push(const StageScreen(cenarioInicial: 4)),
          ),
          _AtalhoDeTela(
            t.shortcutStageBreakdown,
            () => push(const StageScreen(cenarioInicial: 6)),
          ),
          _AtalhoDeTela(
            t.shortcutStageFailover,
            () => push(const StageScreen(cenarioInicial: 8)),
          ),
          _AtalhoDeTela(
            t.shortcutStageAirplane,
            () => push(const StageScreen(cenarioInicial: 10)),
          ),
        ],
      ),
      (
        '4 · ${t.familyWorkstation}',
        t.familyWorkstationDetail,
        <_AtalhoDeTela>[
          _AtalhoDeTela(
            t.shortcutWorkstationSplit,
            () => push(const WorkstationScreen()),
          ),
          _AtalhoDeTela(
            t.shortcutWorkstationCue,
            () => push(const WorkstationScreen(cueDisparado: true)),
          ),
          _AtalhoDeTela(
            t.shortcutStandStage,
            () => push(const StandFocusScreen(modo: StandMode.palco)),
          ),
          _AtalhoDeTela(
            t.shortcutStandScore,
            () => push(const StandFocusScreen(modo: StandMode.partitura)),
          ),
        ],
      ),
      (
        '5 · ${t.familyProjection}',
        t.familyProjectionDetail,
        <_AtalhoDeTela>[
          _AtalhoDeTela(t.shortcutProjection, () => push(const FohScreen())),
        ],
      ),
      (
        '6 · ${t.familySettings}',
        t.familySettingsDetail,
        <_AtalhoDeTela>[
          _AtalhoDeTela(
            t.shortcutSettings,
            () => push(
              SettingsScreen(onReiniciarOnboarding: reiniciarOnboarding),
            ),
          ),
        ],
      ),
    ];
  }
}

class _AtalhoDeTela {
  const _AtalhoDeTela(this.titulo, this.abrir);
  final String titulo;
  final VoidCallback abrir;
}
