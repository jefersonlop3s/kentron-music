import 'package:material_ui/material_ui.dart';

import 'shell.dart';

/// Raiz da prévia: entra direto na barra de 5 abas. O onboarding saiu do mock
/// quando virou tela real (`stage/onboarding_page.dart`, F8.2 da ADR-0024).
/// Sem `MaterialApp` próprio — quem chama decide o tema (a entrada
/// `main_preview.dart` e o botão da `HomeScreen`).
class PreviewRoot extends StatelessWidget {
  const PreviewRoot({super.key});

  @override
  Widget build(BuildContext context) => const PreviewShell();
}
