import 'package:core_l10n/core_l10n.dart';
import 'package:kentron_app/src/stage/audio_import_page.dart';
import 'package:kentron_app/src/stage/menu_principal.dart';
import 'package:material_ui/material_ui.dart';

/// A tela inicial: o acervo **vazio** e a ação que o enche.
///
/// Antes ela mostrava uma **cifra de exemplo** ("Exemplo · tom C"), com o botão
/// "Abrir cifra" — demonstração da ponte, não produto. O dono pediu para arrancar
/// fora todo o exemplo (2026-12-01): o que aparece aqui é o estado real do
/// acervo, e a navegação de topo mora no [MenuPrincipal].
///
/// Com música na biblioteca o app abre direto na biblioteca (ver `main.dart`);
/// esta tela é o **primeiro uso**.
class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final CoreL10n l10n = CoreL10n.of(context);
    final cores = Theme.of(context).colorScheme;
    final estilos = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Kentron')),
      drawer: const MenuPrincipal(telaAtual: TelaPrincipal.inicio),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Icon(Icons.graphic_eq, size: 56, color: cores.primary),
                const SizedBox(height: 16),
                Text(
                  l10n.homeWelcome,
                  textAlign: TextAlign.center,
                  style: estilos.titleLarge,
                ),
                const SizedBox(height: 8),
                Text(
                  l10n.homeLead,
                  textAlign: TextAlign.center,
                  style: estilos.bodyMedium?.copyWith(
                    color: cores.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 24),
                // O caminho natural do primeiro uso: o áudio é o que enche o
                // acervo (a cifra e a agenda vêm depois).
                FilledButton.icon(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const AudioImportPage(),
                    ),
                  ),
                  icon: const Icon(Icons.audio_file_outlined, size: 18),
                  label: Text(l10n.audioImportTitle),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
