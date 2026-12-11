import 'package:core_l10n/core_l10n.dart';
import 'package:material_ui/material_ui.dart';

import '../mock_data.dart';
import '../models.dart';
import '../../design/kentron_theme.dart';

/// Logo textual da prévia (a marca em mono + serif, como no brief).
class KentronLogo extends StatelessWidget {
  const KentronLogo({super.key, this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            color: KentronColors.primaryContainer,
            borderRadius: BorderRadius.circular(6),
          ),
          alignment: Alignment.center,
          child: const Icon(
            Icons.graphic_eq,
            size: 18,
            color: KentronColors.primary,
          ),
        ),
        if (!compact) ...<Widget>[
          const SizedBox(width: 8),
          Text(
            'Kentron',
            style: KentronType.titleMd.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(width: 6),
          Text(
            'music hub',
            style: KentronType.labelSm.copyWith(letterSpacing: 2),
          ),
        ],
      ],
    );
  }
}

/// Barra superior da prévia: marca, chatos de estado e avatar (brief, todas as telas).
class PreviewTopBar extends StatelessWidget {
  const PreviewTopBar({
    super.key,
    this.subtitle,
    this.palco = false,
    this.onGallery,
    this.onSettings,
    this.onClose,
    this.onMenu,
  });

  final String? subtitle;

  /// `true` no modo palco — o chip muda de cor e de rótulo (F7: o texto vem do
  /// ARB, a **decisão** não depende de comparar string).
  final bool palco;
  final VoidCallback? onGallery;
  final VoidCallback? onSettings;

  /// Sai da prévia. Só é passado quando há para onde voltar (a prévia aberta por
  /// cima do app) — como fonte do OBS não existe "voltar".
  final VoidCallback? onClose;

  /// Abre o menu — só em tela estreita, onde a barra inferior não cabe
  /// (revisão do dono, 2026-12-11).
  final VoidCallback? onMenu;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: KentronColors.surfaceAlt,
      padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
      child: SafeArea(
        bottom: false,
        child: Row(
          children: <Widget>[
            if (onMenu != null)
              IconButton(
                tooltip: CoreL10n.of(context).menuTitle,
                visualDensity: VisualDensity.compact,
                onPressed: onMenu,
                icon: const Icon(Icons.menu, size: 20),
              ),
            const KentronLogo(),
            if (subtitle != null) ...<Widget>[
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '/ $subtitle',
                  style: KentronType.labelSm,
                  overflow: TextOverflow.ellipsis,
                  softWrap: false,
                ),
              ),
            ] else
              const Spacer(),
            const _ChipStatus(
              label: 'P2P MESH',
              color: KentronColors.primary,
              dot: true,
            ),
            const SizedBox(width: 6),
            _ChipStatus(
              label: palco
                  ? CoreL10n.of(context).modeStage
                  : CoreL10n.of(context).modeStudio,
              color: palco ? KentronColors.secondary : KentronColors.primary,
            ),
            if (onGallery != null)
              IconButton(
                tooltip: CoreL10n.of(context).screensIndex,
                onPressed: onGallery,
                icon: const Icon(
                  Icons.grid_view,
                  size: 20,
                  color: KentronColors.onSurfaceVariant,
                ),
              ),
            if (onClose != null)
              IconButton(
                tooltip: CoreL10n.of(context).acaoCancelar,
                onPressed: onClose,
                icon: const Icon(
                  Icons.close,
                  size: 20,
                  color: KentronColors.onSurfaceVariant,
                ),
              ),
            if (onSettings != null)
              IconButton(
                tooltip: CoreL10n.of(context).diagnosticsSettings,
                onPressed: onSettings,
                icon: const Icon(
                  Icons.tune,
                  size: 20,
                  color: KentronColors.onSurfaceVariant,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ChipStatus extends StatelessWidget {
  const _ChipStatus({
    required this.label,
    required this.color,
    this.dot = false,
  });

  final String label;
  final Color color;
  final bool dot;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: KentronColors.surface,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: KentronColors.borderSubtle),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (dot) ...<Widget>[
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 5),
          ],
          Text(
            label,
            style: KentronType.labelSm.copyWith(color: color, letterSpacing: 1),
          ),
        ],
      ),
    );
  }
}

/// Barra inferior de 5 abas (brief: Biblioteca · Estudo · Banda · Agenda · Palco).
class PreviewNav extends StatelessWidget {
  const PreviewNav({super.key, required this.index, required this.onSelect});

  final int index;
  final ValueChanged<int> onSelect;

  static const List<IconData> _icones = <IconData>[
    Icons.library_music_outlined,
    Icons.headphones_outlined,
    Icons.hub_outlined,
    Icons.event_note_outlined,
    Icons.waving_hand_outlined,
  ];

  List<String> _rotulos(CoreL10n t) => <String>[
    t.navLibrary,
    t.navStudy,
    t.navBand,
    t.navAgenda,
    t.navStage,
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: KentronColors.surfaceAlt,
        border: Border(top: BorderSide(color: KentronColors.borderSubtle)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 60,
          child: Row(
            children: <Widget>[
              for (var i = 0; i < _icones.length; i++)
                Expanded(
                  child: InkWell(
                    onTap: () => onSelect(i),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: <Widget>[
                        Icon(
                          _icones[i],
                          size: 22,
                          color: i == index
                              ? KentronColors.primary
                              : KentronColors.onSurfaceVariant,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _rotulos(CoreL10n.of(context))[i],
                          style: KentronType.labelSm.copyWith(
                            color: i == index
                                ? KentronColors.primary
                                : KentronColors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Página empilhada da prévia (com seta de retorno e barra opcional).
class PreviewPageScaffold extends StatelessWidget {
  const PreviewPageScaffold({
    super.key,
    required this.title,
    required this.child,
    this.subtitle,
    this.actions = const <Widget>[],
    this.bottomNav,
  });

  final String title;
  final String? subtitle;
  final Widget child;
  final List<Widget> actions;
  final Widget? bottomNav;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: KentronColors.surface,
      appBar: AppBar(
        backgroundColor: KentronColors.surfaceAlt,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        titleSpacing: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              title,
              style: KentronType.titleMd.copyWith(fontWeight: FontWeight.w600),
            ),
            if (subtitle != null) Text(subtitle!, style: KentronType.labelSm),
          ],
        ),
        actions: actions,
      ),
      body: child,
      bottomNavigationBar: bottomNav,
    );
  }
}

/// Cartão padrão da prévia (superfície alt com borda sutil).
class PreviewCard extends StatelessWidget {
  const PreviewCard({
    super.key,
    required this.child,
    this.padding,
    this.color,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry? padding;
  final Color? color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final content = Container(
      padding: padding ?? const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color ?? KentronColors.surfaceAlt,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: KentronColors.borderSubtle),
      ),
      child: child,
    );
    if (onTap == null) return content;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: content,
    );
  }
}

/// Pílula rotulada (estado, tag, badge).
class Pill extends StatelessWidget {
  const Pill(
    this.text, {
    super.key,
    this.color = KentronColors.primary,
    this.bg,
    this.icon,
  });

  final String text;
  final Color color;
  final Color? bg;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg ?? color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (icon != null) ...<Widget>[
            Icon(icon, size: 12, color: color),
            const SizedBox(width: 4),
          ],
          Text(
            text.toUpperCase(),
            style: KentronType.labelSm.copyWith(
              color: color,
              letterSpacing: 0.6,
            ),
          ),
        ],
      ),
    );
  }
}

/// Título de seção com "trailing" opcional.
class SectionTitle extends StatelessWidget {
  const SectionTitle(this.title, {super.key, this.trailing, this.padding});

  final String title;
  final Widget? trailing;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding ?? const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              title.toUpperCase(),
              style: KentronType.labelSm.copyWith(letterSpacing: 1.4),
            ),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

/// Métrica em cartão (rótulo mono + valor + detalhe).
class MetricTile extends StatelessWidget {
  const MetricTile({
    super.key,
    required this.label,
    required this.value,
    this.detail,
    this.valueColor,
  });

  final String label;
  final String value;
  final String? detail;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: KentronColors.surfaceContainer,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: KentronColors.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            label.toUpperCase(),
            style: KentronType.labelSm.copyWith(
              fontSize: 10,
              letterSpacing: 0.8,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: KentronType.notationMd.copyWith(
              color: valueColor ?? KentronColors.textPrimary,
            ),
          ),
          if (detail != null) ...<Widget>[
            const SizedBox(height: 2),
            Text(detail!, style: KentronType.labelSm.copyWith(fontSize: 10)),
          ],
        ],
      ),
    );
  }
}

/// Fader vertical da prévia (stems, retorno, FOH).
class Fader extends StatelessWidget {
  const Fader({
    super.key,
    required this.level,
    this.color = KentronColors.primary,
    this.height = 96,
    this.width = 8,
  });

  final double level;
  final Color color;
  final double height;
  final double width;

  @override
  Widget build(BuildContext context) {
    final clamped = level.clamp(0.0, 1.0);
    return SizedBox(
      height: height,
      width: width + 12,
      child: Stack(
        alignment: Alignment.bottomCenter,
        children: <Widget>[
          Container(
            width: width,
            height: height,
            decoration: BoxDecoration(
              color: KentronColors.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(width),
            ),
          ),
          FractionallySizedBox(
            heightFactor: clamped,
            child: Container(
              width: width,
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(width),
              ),
            ),
          ),
          Positioned(
            bottom: (height - 6) * clamped,
            child: Container(
              width: width + 8,
              height: 4,
              decoration: BoxDecoration(
                color: KentronColors.textPrimary,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Medidor horizontal (nível de linha no FOH / export).
class MeterBar extends StatelessWidget {
  const MeterBar({
    super.key,
    required this.level,
    this.color = KentronColors.primary,
    this.height = 6,
  });

  final double level;
  final Color color;
  final double height;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(height),
      child: Container(
        height: height,
        color: KentronColors.surfaceContainerHighest,
        child: FractionallySizedBox(
          alignment: Alignment.centerLeft,
          widthFactor: level.clamp(0.0, 1.0),
          child: Container(color: color),
        ),
      ),
    );
  }
}

/// Cartão de acorde (Chord Card do DESIGN).
class ChordCard extends StatelessWidget {
  const ChordCard(this.chord, {super.key, this.active = false, this.subtitle});

  final String chord;
  final bool active;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: active
            ? KentronColors.secondary.withValues(alpha: 0.14)
            : KentronColors.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: active ? KentronColors.secondary : KentronColors.borderSubtle,
          width: active ? 1.4 : 1,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            chord,
            style: KentronType.notationMd.copyWith(
              color: active ? KentronColors.secondary : KentronColors.primary,
            ),
          ),
          if (subtitle != null)
            Text(subtitle!, style: KentronType.labelSm.copyWith(fontSize: 10)),
        ],
      ),
    );
  }
}

/// Banner de cue ativo (dourado, urgência de palco).
class CueBanner extends StatelessWidget {
  const CueBanner({super.key, required this.cue, this.compact = false});

  final StageCue cue;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: KentronColors.secondary.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: KentronColors.secondary, width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  CoreL10n.of(context).cueBanner(cue.targetBar, cue.emitter),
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
            ],
          ),
          const SizedBox(height: 6),
          Text(
            cue.title.toUpperCase(),
            style: KentronType.headlineSm.copyWith(
              color: KentronColors.secondary,
            ),
          ),
          if (!compact) ...<Widget>[
            const SizedBox(height: 4),
            Text(
              cue.description,
              style: KentronType.bodyMd.copyWith(fontSize: 13),
            ),
            const SizedBox(height: 6),
            Row(
              children: <Widget>[
                if (cue.dynamicMark != null)
                  Pill(
                    cue.dynamicMark!,
                    color: KentronColors.secondary,
                    bg: KentronColors.secondary.withValues(alpha: 0.18),
                  ),
                const SizedBox(width: 6),
                if (cue.ackLabel != null)
                  Pill(cue.ackLabel!, color: KentronColors.primary),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Linha de cifra: acordes em cima, letra embaixo (a régua do leitor).
class ChordLyricLine extends StatelessWidget {
  const ChordLyricLine(this.line, {super.key, this.highlight = false});

  final ChordLine line;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Wrap(
          spacing: 18,
          children: <Widget>[
            for (final chord in line.chords)
              Text(
                chord.label,
                style: KentronType.labelMd.copyWith(
                  color: highlight
                      ? KentronColors.secondary
                      : KentronColors.primary,
                ),
              ),
          ],
        ),
        const SizedBox(height: 2),
        Text(line.lyrics, style: KentronType.bodyLg.copyWith(fontSize: 17)),
        if (line.beatLabels != null)
          Text(
            line.beatLabels!.join('  ·  '),
            style: KentronType.labelSm.copyWith(fontSize: 10),
          ),
      ],
    );
  }
}

/// Nota de aviso da prévia (dados de exemplo / dívida declarada).
class PreviewNotice extends StatelessWidget {
  const PreviewNotice({super.key, this.text = kPreviewNotice});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        const Icon(
          Icons.science_outlined,
          size: 13,
          color: KentronColors.onSurfaceVariant,
        ),
        const SizedBox(width: 5),
        Flexible(
          child: Text(
            text,
            style: KentronType.labelSm.copyWith(fontSize: 10),
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}

/// Chave/valor em linha (mono).
class KeyValueRow extends StatelessWidget {
  const KeyValueRow({
    super.key,
    required this.label,
    required this.value,
    this.valueColor,
  });

  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: <Widget>[
          Expanded(child: Text(label, style: KentronType.labelSm)),
          Text(
            value,
            style: KentronType.labelMd.copyWith(
              color: valueColor ?? KentronColors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

/// Retângulo vazio rotulado — ocupa o lugar de um recurso ainda não construído.
class PlaceholderBlock extends StatelessWidget {
  const PlaceholderBlock({super.key, required this.label, this.height = 120});

  final String label;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: KentronColors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: KentronColors.borderSubtle,
          style: BorderStyle.solid,
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          const Icon(
            Icons.construction_outlined,
            color: KentronColors.onSurfaceVariant,
            size: 20,
          ),
          const SizedBox(height: 6),
          Text(label, textAlign: TextAlign.center, style: KentronType.labelSm),
        ],
      ),
    );
  }
}
