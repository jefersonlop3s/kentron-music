import 'package:core_l10n/core_l10n.dart';
import 'package:material_ui/material_ui.dart';

/// Destino do toque na pauta: a **partitura** ainda não existe (R1.1).
///
/// A tela existe para o gesto não morrer: o músico toca na clave e chega ao
/// lugar da partitura, que diz o que há hoje (a cifra com grade) e o que falta.
class ScorePage extends StatelessWidget {
  const ScorePage({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = CoreL10n.of(context);
    final cores = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.scoreTitle)),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(Icons.music_note_outlined, size: 56, color: cores.primary),
              const SizedBox(height: 16),
              Text(
                l10n.scoreSoon,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              Text(
                l10n.scoreSoonDetail,
                textAlign: TextAlign.center,
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(color: cores.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
