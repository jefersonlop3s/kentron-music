import 'package:core_l10n/core_l10n.dart';
import 'package:material_ui/material_ui.dart';

import 'screens/band_screen.dart';
import 'screens/gallery_screen.dart';
import 'screens/onboarding_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/stage_screen.dart';
import '../design/kentron_theme.dart';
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

  /// A barra inferior é de **tablet/tela larga**; na estreita ela vira menu
  /// (revisão do dono, 2026-12-11). O corte é de desenho, não de plataforma.
  static const double _corteDaBarra = 700;

  final GlobalKey<ScaffoldState> _scaffold = GlobalKey<ScaffoldState>();

  /// Os rótulos vêm do ARB (F7); a ordem é a das 5 abas.
  List<String> _subtitulos(CoreL10n t) => <String>[
    t.navLibrary,
    t.navStudy,
    t.navBand,
    t.navAgenda,
    t.navStage,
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
    final t = CoreL10n.of(context);
    final largo = MediaQuery.sizeOf(context).width >= _corteDaBarra;
    return Scaffold(
      key: _scaffold,
      backgroundColor: KentronColors.surface,
      drawer: largo ? null : _menuDaPrevia(t),
      body: Column(
        children: <Widget>[
          PreviewTopBar(
            subtitle: _subtitulos(CoreL10n.of(context))[_aba],
            onMenu: largo ? null : () => _scaffold.currentState?.openDrawer(),
            // A prévia é ferramenta: aberta por cima do app, precisa de saída.
            onClose: Navigator.of(context).canPop()
                ? () => Navigator.of(context).pop()
                : null,
            palco: _aba == 4,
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
              children: <Widget>[
                TelaNoAppReal(familia: CoreL10n.of(context).navLibrary),
                TelaNoAppReal(familia: CoreL10n.of(context).navStudy),
                const BandScreen(),
                TelaNoAppReal(familia: CoreL10n.of(context).galleryPillAgenda),
                const StageScreen(),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: largo
          ? PreviewNav(index: _aba, onSelect: irParaAba)
          : null,
    );
  }

  /// Menu da tela estreita: os mesmos 5 destinos da barra + Ajustes. Os
  /// secundários (Importar, Backup, Ajustes) moram em **Ajustes/Configurações**,
  /// não na navegação de topo (decisão do dono, 2026-12-11).
  Widget _menuDaPrevia(CoreL10n t) {
    final destinos = <(IconData, String)>[
      (Icons.library_music_outlined, t.navLibrary),
      (Icons.headphones_outlined, t.navStudy),
      (Icons.hub_outlined, t.navBand),
      (Icons.event_note_outlined, t.navAgenda),
      (Icons.slideshow_outlined, t.navStage),
    ];
    return Drawer(
      backgroundColor: KentronColors.surfaceAlt,
      child: SafeArea(
        child: ListView(
          children: <Widget>[
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 20, 20, 12),
              child: KentronLogo(),
            ),
            for (final (indice, (icone, rotulo)) in destinos.indexed)
              ListTile(
                leading: Icon(
                  icone,
                  color: _aba == indice
                      ? KentronColors.primary
                      : KentronColors.onSurfaceVariant,
                ),
                title: Text(
                  rotulo,
                  style: KentronType.labelMd.copyWith(
                    color: _aba == indice
                        ? KentronColors.primary
                        : KentronColors.textPrimary,
                  ),
                ),
                selected: _aba == indice,
                onTap: () {
                  irParaAba(indice);
                  Navigator.of(context).pop();
                },
              ),
            const Divider(),
            ListTile(
              leading: const Icon(
                Icons.settings_outlined,
                color: KentronColors.onSurfaceVariant,
              ),
              title: Text(
                t.settingsTitle,
                style: KentronType.labelMd.copyWith(
                  color: KentronColors.textPrimary,
                ),
              ),
              onTap: () {
                Navigator.of(context).pop();
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => SettingsScreen(
                      onReiniciarOnboarding: reiniciarOnboarding,
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

/// A tela desta aba **saiu da prévia**: ela já existe no app com dado real
/// (ADR-0024 §4 — a prévia é descartável e sai tela a tela). O shell mantém a
/// aba para a barra de 5 abas continuar sendo o desenho (ADR-0023), mas **não
/// finge um mock** de uma tela que já é produto.
class TelaNoAppReal extends StatelessWidget {
  const TelaNoAppReal({super.key, required this.familia});

  final String familia;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const Icon(
              Icons.check_circle_outline,
              size: 40,
              color: KentronColors.primary,
            ),
            const SizedBox(height: 12),
            Text(
              CoreL10n.of(context).previewLeftTitle,
              style: KentronType.titleMd,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 6),
            Text(
              CoreL10n.of(context).previewLeftBody(familia),
              style: KentronType.labelSm,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
