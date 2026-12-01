import 'package:core_l10n/core_l10n.dart';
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
  const PreviewApp({super.key, this.locale});

  /// Força o idioma — os testes usam `pt` para conferir o texto e o app segue
  /// o sistema quando é nulo.
  final Locale? locale;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Kentron — Prévia de telas',
      debugShowCheckedModeBanner: false,
      theme: KentronTheme.dark(),
      // A prévia passou a ler o ARB na F7 (E-004): as telas que restam falam os
      // três idiomas; o que ainda não foi extraído continua em pt-BR e está
      // declarado no PENDING.
      localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
        CoreL10n.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      supportedLocales: CoreL10n.supportedLocales,
      locale: locale,
      home: const PreviewRoot(),
    );
  }
}
