import 'package:core_l10n/core_l10n.dart';
import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:kentron_app/src/design/kentron_widgets.dart';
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
    return Scaffold(
      appBar: const KentronAppBar(),
      // Barra em tela larga; menu hambúrguer na estreita (2026-12-11).
      drawer: telaLarga(context)
          ? null
          : const MenuPrincipal(telaAtual: TelaPrincipal.inicio),
      bottomNavigationBar: telaLarga(context)
          ? const BarraPrincipal(telaAtual: TelaPrincipal.inicio)
          : null,
      body: Center(
        // Rolável: em tela baixa (o teste roda em 800×600) a coluna nova passa
        // e estourava 36 px; o estado vazio não pode depender da altura.
        child: SingleChildScrollView(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  const KentronEmptyMark(icone: Icons.graphic_eq),
                  const SizedBox(height: 20),
                  // A manchete em serifa é a assinatura tipográfica do design; o
                  // texto em mono acima dela é o "kicker" que dá cara de estúdio.
                  Text(l10n.homeWelcome, style: KentronType.displayLgMobile),
                  const SizedBox(height: 10),
                  Text(
                    l10n.homeLead,
                    style: KentronType.bodyMd.copyWith(
                      color: KentronColors.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 24),
                  // O caminho natural do primeiro uso: o áudio é o que enche o
                  // acervo (a cifra e a agenda vêm depois). O cartão de destaque
                  // dá o peso visual que o botão solto não tinha.
                  KentronCard(
                    destaque: true,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        // O que o músico ganha ao importar, em etiquetas: o
                        // motor lê **tom, andamento e compasso** — é a
                        // promessa concreta da tela, não adjetivo.
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: <Widget>[
                            KentronTag(l10n.audioImportBpm),
                            KentronTag(l10n.audioImportKey),
                            KentronTag(l10n.audioImportTime),
                          ],
                        ),
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton(
                            onPressed: () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => const AudioImportPage(),
                              ),
                            ),
                            child: Text(l10n.audioImportTitle),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
