import 'package:material_ui/material_ui.dart';

import 'screens/onboarding_screen.dart';
import 'shell.dart';

/// Raiz da prévia: primeira execução abre o onboarding; depois, a barra de
/// 5 abas. Sem `MaterialApp` próprio — quem chama decide o tema (a entrada
/// `main_preview.dart` e o botão da `HomeScreen`).
class PreviewRoot extends StatefulWidget {
  const PreviewRoot({super.key});

  @override
  State<PreviewRoot> createState() => _PreviewRootState();
}

class _PreviewRootState extends State<PreviewRoot> {
  bool _mostrandoOnboarding = true;

  @override
  Widget build(BuildContext context) {
    if (_mostrandoOnboarding) {
      return OnboardingScreen(
        onDone: () => setState(() => _mostrandoOnboarding = false),
      );
    }
    return const PreviewShell();
  }
}
