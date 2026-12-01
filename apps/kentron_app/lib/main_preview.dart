import 'package:material_ui/material_ui.dart';

import 'src/preview/preview_root.dart';
import 'src/preview/theme/kentron_theme.dart';

/// Entrada da **prévia de telas** (ADR-0024) — o mock navegável do app que o
/// brief desenha.
///
/// Rode com `flutter run -t lib/main_preview.dart`. Esta entrada **não** usa a
/// ponte Rust nem a biblioteca real: os dados são fixture rotulada e o fluxo
/// de primeira execução abre o onboarding.
void main() {
  runApp(const PreviewApp());
}

class PreviewApp extends StatelessWidget {
  const PreviewApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Kentron — Prévia de telas',
      debugShowCheckedModeBanner: false,
      theme: KentronTheme.dark(),
      home: const PreviewRoot(),
    );
  }
}
