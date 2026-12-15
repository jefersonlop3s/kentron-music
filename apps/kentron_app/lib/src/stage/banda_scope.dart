import 'package:kentron_app/src/stage/banda_no_app.dart';
import 'package:material_ui/material_ui.dart';

/// Deixa a banda do aparelho visível para as telas (dentro do `MaterialApp`), no
/// mesmo molde do [IdiomaScope]: o `main` cria **uma** banda e o app inteiro a
/// usa, porque o transporte da sessão vive com a banda, não com a tela.
class BandaScope extends InheritedNotifier<BandaDaTela> {
  const BandaScope({
    super.key,
    required BandaDaTela banda,
    required super.child,
  }) : super(notifier: banda);

  /// A banda, ou `null` quando a tela roda fora do app (testes isolados).
  ///
  /// Quem lê aqui se **reconstrói** a cada mudança da banda; para só pegar a
  /// banda sem se inscrever, use [leitura].
  static BandaDaTela? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<BandaScope>()?.notifier;

  /// A banda sem inscrever o widget (para uma ação, não para desenhar).
  static BandaDaTela? leitura(BuildContext context) =>
      context.getInheritedWidgetOfExactType<BandaScope>()?.notifier;
}
