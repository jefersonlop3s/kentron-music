import 'package:core_l10n/core_l10n.dart';
import 'package:material_ui/material_ui.dart';

import '../rust/bridge.dart';

/// Os **cinco stems** do produto (ADR-0033): bateria, baixo, voz, teclado e
/// cordas.
///
/// Bateria, baixo e voz vêm **como o separador os entrega** — não se tocam.
/// `teclado` é a soma `piano + other` (órgão, piano, pads, strings) e `cordas`
/// é a guitarra/violão. Quando o stem de cordas contém teclado, a tela **avisa**:
/// piano e guitarra são cordofones, e um piano brilhante cai no stem de guitarra
/// (medido: `ig_Clm`, centroide 957 Hz × 922 Hz da guitarra).
class GruposDeStems extends StatelessWidget {
  const GruposDeStems({super.key, required this.grupos});

  final Grupos grupos;

  @override
  Widget build(BuildContext context) {
    final l10n = CoreL10n.of(context);
    final linhas = <(String, String)>[
      (l10n.stemsBateria, grupos.drums),
      (l10n.stemsBaixo, grupos.baixo),
      (l10n.stemsVoz, grupos.voz),
      (l10n.stemsTeclado, grupos.teclado),
      (l10n.stemsCordas, grupos.cordas),
    ];
    final tema = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(l10n.stemsCincoTitulo, style: tema.textTheme.titleMedium),
        const SizedBox(height: 4),
        for (final (rotulo, caminho) in linhas)
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            title: Text(rotulo),
            subtitle: Text(
              caminho,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        if (grupos.avisoCordas != null)
          Container(
            width: double.infinity,
            margin: const EdgeInsets.only(top: 8),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: tema.colorScheme.errorContainer,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.warning_amber_rounded, color: tema.colorScheme.onErrorContainer),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    l10n.stemsAvisoCordas,
                    style: TextStyle(color: tema.colorScheme.onErrorContainer),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
