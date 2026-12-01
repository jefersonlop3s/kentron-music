import 'package:material_ui/material_ui.dart';

import 'screens/agenda_screen.dart';
import 'screens/band_screen.dart';
import 'screens/gallery_screen.dart';
import 'screens/library_screen.dart';
import 'screens/onboarding_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/stage_screen.dart';
import 'screens/study_screen.dart';
import 'theme/kentron_theme.dart';
import 'widgets/common.dart';

/// Shell da prévia: barra de 5 abas (Biblioteca · Estudo · Banda · Agenda ·
/// Palco) + rotas empilhadas (brief/ADR-0023).
class PreviewShell extends StatefulWidget {
  const PreviewShell({super.key});

  @override
  State<PreviewShell> createState() => PreviewShellState();
}

class PreviewShellState extends State<PreviewShell> {
  int _aba = 0;

  static const List<String> _subtitulos = <String>[
    'Biblioteca',
    'Estudo',
    'Banda',
    'Agenda',
    'Palco',
  ];

  void irParaAba(int aba) => setState(() => _aba = aba);

  void reiniciarOnboarding() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            OnboardingScreen(onDone: () => Navigator.of(context).pop()),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: KentronColors.surface,
      body: Column(
        children: <Widget>[
          PreviewTopBar(
            subtitle: _subtitulos[_aba],
            mode: _aba == 4 ? 'PALCO' : 'ESTÚDIO',
            onGallery: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => GalleryScreen(
                  irParaAba: irParaAba,
                  reiniciarOnboarding: reiniciarOnboarding,
                ),
              ),
            ),
            onSettings: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) =>
                    SettingsScreen(onReiniciarOnboarding: reiniciarOnboarding),
              ),
            ),
          ),
          Expanded(
            child: IndexedStack(
              index: _aba,
              children: const <Widget>[
                LibraryScreen(),
                StudyScreen(),
                BandScreen(),
                AgendaScreen(),
                StageScreen(),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: PreviewNav(index: _aba, onSelect: irParaAba),
    );
  }
}
