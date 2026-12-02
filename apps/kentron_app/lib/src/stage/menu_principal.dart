import 'package:core_l10n/core_l10n.dart';
import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:kentron_app/src/preview/preview_root.dart';
import 'package:kentron_app/src/stage/agenda_page.dart';
import 'package:kentron_app/src/stage/ajustes_page.dart';
import 'package:kentron_app/src/stage/audio_import_page.dart';
import 'package:kentron_app/src/stage/home_page.dart';
import 'package:kentron_app/src/stage/library_page.dart';
import 'package:material_ui/material_ui.dart';

/// Os destinos de **topo** do app — a navegação que mora no [MenuPrincipal].
enum TelaPrincipal {
  inicio,
  biblioteca,
  importar,
  agenda,
  ajustes,
}

/// O menu principal, no canto superior esquerdo de toda tela de topo.
///
/// O dono pediu (2026-12-01) que Biblioteca, Importar áudio, Agenda e a Prévia
/// de telas saíssem da tela inicial e fossem para um **menu hambúrguer**. Isso
/// também resolve o beco sem saída: a tela inicial só aparece com o acervo
/// **vazio** (com dado, o app abre na biblioteca), então sem o menu a navegação
/// sumiria justamente quando o usuário tem música.
///
/// A troca de destino é `pushReplacement`: as telas de topo são irmãs, não uma
/// pilha — o histórico do sistema não vira uma escada de menus. A Prévia é a
/// exceção (é ferramenta, não destino): entra por cima e sai com o voltar.
class MenuPrincipal extends StatelessWidget {
  const MenuPrincipal({super.key, required this.telaAtual});

  /// Onde o usuário está agora (marca o item no menu).
  final TelaPrincipal telaAtual;

  void _irPara(BuildContext context, TelaPrincipal destino) {
    final navigator = Navigator.of(context);
    navigator.pop();
    if (destino == telaAtual) return;
    navigator.pushReplacement(
      MaterialPageRoute<void>(builder: (_) => _telaDe(destino)),
    );
  }

  void _abrirPrevia(BuildContext context) {
    final navigator = Navigator.of(context);
    navigator.pop();
    navigator.push(
      MaterialPageRoute<void>(
        builder: (_) => Theme(
          data: KentronTheme.dark(),
          child: const PreviewRoot(),
        ),
      ),
    );
  }

  static Widget _telaDe(TelaPrincipal destino) => switch (destino) {
    TelaPrincipal.inicio => const HomePage(),
    TelaPrincipal.biblioteca => const LibraryPage(),
    TelaPrincipal.importar => const AudioImportPage(),
    TelaPrincipal.agenda => const AgendaPage(),
    TelaPrincipal.ajustes => const AjustesPage(),
  };

  @override
  Widget build(BuildContext context) {
    final CoreL10n l10n = CoreL10n.of(context);
    final cores = Theme.of(context).colorScheme;
    return Drawer(
      child: SafeArea(
        child: ListView(
          padding: EdgeInsets.zero,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 12),
              child: Row(
                children: <Widget>[
                  Icon(Icons.graphic_eq, color: cores.primary, size: 28),
                  const SizedBox(width: 12),
                  Text(
                    'Kentron',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ],
              ),
            ),
            Divider(color: cores.outlineVariant),
            _ItemDoMenu(
              icone: Icons.home_outlined,
              rotulo: l10n.navHome,
              selecionado: telaAtual == TelaPrincipal.inicio,
              aoTocar: () => _irPara(context, TelaPrincipal.inicio),
            ),
            _ItemDoMenu(
              icone: Icons.library_music_outlined,
              rotulo: l10n.navLibrary,
              selecionado: telaAtual == TelaPrincipal.biblioteca,
              aoTocar: () => _irPara(context, TelaPrincipal.biblioteca),
            ),
            _ItemDoMenu(
              icone: Icons.audio_file_outlined,
              rotulo: l10n.audioImportTitle,
              selecionado: telaAtual == TelaPrincipal.importar,
              aoTocar: () => _irPara(context, TelaPrincipal.importar),
            ),
            _ItemDoMenu(
              icone: Icons.event_note_outlined,
              rotulo: l10n.navAgenda,
              selecionado: telaAtual == TelaPrincipal.agenda,
              aoTocar: () => _irPara(context, TelaPrincipal.agenda),
            ),
            Divider(color: cores.outlineVariant),
            _ItemDoMenu(
              icone: Icons.settings_outlined,
              rotulo: l10n.navSettings,
              selecionado: telaAtual == TelaPrincipal.ajustes,
              aoTocar: () => _irPara(context, TelaPrincipal.ajustes),
            ),
            _ItemDoMenu(
              icone: Icons.science_outlined,
              rotulo: l10n.settingsPreviewEntry,
              selecionado: false,
              aoTocar: () => _abrirPrevia(context),
            ),
          ],
        ),
      ),
    );
  }
}

class _ItemDoMenu extends StatelessWidget {
  const _ItemDoMenu({
    required this.icone,
    required this.rotulo,
    required this.selecionado,
    required this.aoTocar,
  });

  final IconData icone;
  final String rotulo;
  final bool selecionado;
  final VoidCallback aoTocar;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icone),
      title: Text(rotulo),
      selected: selecionado,
      onTap: aoTocar,
    );
  }
}
