import 'package:kentron_app/src/stage/ajuste_local.dart';
import 'package:material_ui/material_ui.dart';

/// Como a pessoa troca de área no celular (ADR-0023, emenda 1). Na tela larga é
/// sempre a barra.
enum TrocaDeArea { menu, barra }

/// A chave, no `ajustes.json`, da escolha. O valor é o nome.
const String chaveDaTrocaDeArea = 'troca_de_area';

/// O que a pessoa escolheu; quem nunca escolheu fica com o menu.
TrocaDeArea carregarTrocaDeArea({String? raiz}) =>
    TrocaDeArea.values.asNameMap()[lerAjuste(chaveDaTrocaDeArea, raiz: raiz)] ??
    TrocaDeArea.menu;

void salvarTrocaDeArea(TrocaDeArea valor, {String? raiz}) =>
    gravarAjuste(chaveDaTrocaDeArea, valor.name, raiz: raiz);

/// A escolha em uso, lida antes do primeiro quadro. Trocar redesenha a área
/// aberta na hora.
class ControleDaTrocaDeArea extends ValueNotifier<TrocaDeArea> {
  ControleDaTrocaDeArea(super.valor, {this.salvar = salvarTrocaDeArea});

  /// Os testes injetam um dublê para não tocar na pasta real da pessoa.
  final void Function(TrocaDeArea valor) salvar;

  /// Primeiro muda a tela, depois grava. Se a gravação falhar, o erro sobe e a
  /// escolha vale até fechar o app.
  void definir(TrocaDeArea valor) {
    value = valor;
    salvar(valor);
  }
}

/// Deixa a escolha visível para as áreas.
class TrocaDeAreaScope extends InheritedNotifier<ControleDaTrocaDeArea> {
  const TrocaDeAreaScope({
    super.key,
    required ControleDaTrocaDeArea controle,
    required super.child,
  }) : super(notifier: controle);

  /// O controle, ou `null` quando a tela roda fora do app (testes isolados).
  static ControleDaTrocaDeArea? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<TrocaDeAreaScope>()?.notifier;
}
