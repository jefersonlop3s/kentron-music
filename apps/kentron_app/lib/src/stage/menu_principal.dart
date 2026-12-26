import 'package:core_l10n/core_l10n.dart';
import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:kentron_app/src/design/kentron_widgets.dart';
import 'package:kentron_app/src/stage/agenda_page.dart';
import 'package:kentron_app/src/stage/ajustes_page.dart';
import 'package:kentron_app/src/stage/banda_page.dart';
import 'package:kentron_app/src/stage/home_page.dart';
import 'package:kentron_app/src/stage/library_page.dart';
import 'package:kentron_app/src/stage/troca_de_area.dart';
import 'package:material_ui/material_ui.dart';

/// Os destinos de **topo** do app — a navegação que mora no [MenuPrincipal]
/// (tela estreita) e na [BarraPrincipal] (tela larga).
///
/// **Importar** e **Backup** saíram da navegação de topo (decisão do dono,
/// 2026-12-11): são secundários e moram em **Ajustes**. **Banda** entra com a
/// fatia E da ADR-0037, onde o desenho do brief a põe (entre Agenda e Palco).
enum TelaPrincipal { inicio, biblioteca, agenda, banda, ajustes }

/// Largura a partir da qual a navegação de topo vira **barra inferior** — o
/// mesmo corte do desenho da prévia (2026-12-11).
const double larguraDaBarra = 900;

/// `true` quando a tela comporta a barra inferior (tablet/desktop).
bool telaLarga(BuildContext context) =>
    MediaQuery.sizeOf(context).width >= larguraDaBarra;

/// A tela de um destino de topo.
Widget telaPrincipalDe(TelaPrincipal destino) => switch (destino) {
  TelaPrincipal.inicio => const HomePage(),
  TelaPrincipal.biblioteca => const LibraryPage(),
  TelaPrincipal.agenda => const AgendaPage(),
  TelaPrincipal.banda => const BandaPage(),
  TelaPrincipal.ajustes => const AjustesPage(),
};

/// O esqueleto das cinco áreas, com a mesma saída em todas: barra inferior na
/// tela larga (decisão do dono, 2026-12-11) e, na estreita, o que a pessoa
/// escolheu em Ajustes, menu ou barra (ADR-0023, emenda 1).
///
/// **Voltar passa pelo Início** (E-016 F0.11). As áreas trocam por
/// `pushReplacement` e não formam pilha, então o Voltar do Android fechava o app
/// em qualquer uma. Agora leva ao Início, e só de lá sai.
class AreaPrincipal extends StatelessWidget {
  const AreaPrincipal({
    super.key,
    required this.tela,
    required this.appBar,
    required this.body,
    this.floatingActionButton,
  });

  final TelaPrincipal tela;
  final PreferredSizeWidget appBar;
  final Widget body;
  final Widget? floatingActionButton;

  @override
  Widget build(BuildContext context) {
    final barra =
        telaLarga(context) ||
        TrocaDeAreaScope.maybeOf(context)?.value == TrocaDeArea.barra;
    final rota = ModalRoute.of(context);
    // Área aberta por cima de outra volta para ela, como qualquer tela.
    final primeira = rota?.isFirst ?? true;
    return PopScope(
      canPop: tela == TelaPrincipal.inicio || !primeira,
      onPopInvokedWithResult: (saiu, _) {
        if (saiu) return;
        final navigator = Navigator.of(context);
        // O menu aberto fecha antes de qualquer troca de área.
        if (rota?.willHandlePopInternally ?? false) return navigator.pop();
        navigator.pushReplacement(
          MaterialPageRoute<void>(
            builder: (_) => telaPrincipalDe(TelaPrincipal.inicio),
          ),
        );
      },
      child: Scaffold(
        drawer: barra ? null : MenuPrincipal(telaAtual: tela),
        bottomNavigationBar: barra ? BarraPrincipal(telaAtual: tela) : null,
        appBar: appBar,
        body: body,
        floatingActionButton: floatingActionButton,
      ),
    );
  }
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
      MaterialPageRoute<void>(builder: (_) => telaPrincipalDe(destino)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final CoreL10n l10n = CoreL10n.of(context);
    final cores = Theme.of(context).colorScheme;
    return Drawer(
      child: SafeArea(
        child: ListView(
          padding: EdgeInsets.zero,
          children: <Widget>[
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 24, 20, 12),
              child: KentronLogo(),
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
              icone: Icons.event_note_outlined,
              rotulo: l10n.navAgenda,
              selecionado: telaAtual == TelaPrincipal.agenda,
              aoTocar: () => _irPara(context, TelaPrincipal.agenda),
            ),
            _ItemDoMenu(
              icone: Icons.hub_outlined,
              rotulo: l10n.navBand,
              selecionado: telaAtual == TelaPrincipal.banda,
              aoTocar: () => _irPara(context, TelaPrincipal.banda),
            ),
            Divider(color: cores.outlineVariant),
            _ItemDoMenu(
              icone: Icons.settings_outlined,
              rotulo: l10n.navSettings,
              selecionado: telaAtual == TelaPrincipal.ajustes,
              aoTocar: () => _irPara(context, TelaPrincipal.ajustes),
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
      leading: Icon(icone, size: 20),
      title: Text(rotulo, style: KentronType.labelMd),
      selected: selecionado,
      selectedColor: KentronColors.primary,
      textColor: KentronColors.onSurfaceVariant,
      selectedTileColor: KentronColors.surfaceContainer,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
      dense: true,
      onTap: aoTocar,
    );
  }
}

/// A navegação de topo em **barra inferior**, na tela larga (decisão do dono,
/// 2026-12-11) e no celular de quem a escolheu. Os secundários (Importar, Backup) não entram:
/// moram em Ajustes.
class BarraPrincipal extends StatelessWidget {
  const BarraPrincipal({super.key, required this.telaAtual});

  final TelaPrincipal telaAtual;

  static const List<TelaPrincipal> _destinos = <TelaPrincipal>[
    TelaPrincipal.inicio,
    TelaPrincipal.biblioteca,
    TelaPrincipal.agenda,
    TelaPrincipal.banda,
    TelaPrincipal.ajustes,
  ];

  @override
  Widget build(BuildContext context) {
    final l10n = CoreL10n.of(context);
    final indice = _destinos.indexOf(telaAtual);
    return NavigationBar(
      selectedIndex: indice < 0 ? 0 : indice,
      onDestinationSelected: (escolhido) {
        final destino = _destinos[escolhido];
        if (destino == telaAtual) return;
        Navigator.of(context).pushReplacement(
          MaterialPageRoute<void>(builder: (_) => telaPrincipalDe(destino)),
        );
      },
      destinations: <NavigationDestination>[
        NavigationDestination(
          icon: const Icon(Icons.home_outlined),
          selectedIcon: const Icon(Icons.home),
          label: l10n.navHome,
        ),
        NavigationDestination(
          icon: const Icon(Icons.library_music_outlined),
          selectedIcon: const Icon(Icons.library_music),
          label: l10n.navLibrary,
        ),
        NavigationDestination(
          icon: const Icon(Icons.event_note_outlined),
          selectedIcon: const Icon(Icons.event_note),
          label: l10n.navAgenda,
        ),
        NavigationDestination(
          icon: const Icon(Icons.hub_outlined),
          selectedIcon: const Icon(Icons.hub),
          label: l10n.navBand,
        ),
        NavigationDestination(
          icon: const Icon(Icons.settings_outlined),
          selectedIcon: const Icon(Icons.settings),
          label: l10n.navSettings,
        ),
      ],
    );
  }
}
