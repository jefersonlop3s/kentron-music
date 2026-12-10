import 'package:core_l10n/core_l10n.dart';
import 'package:kentron_app/src/design/kentron_widgets.dart';
import 'package:kentron_app/src/stage/grafia.dart';
import 'package:kentron_app/src/stage/idioma.dart';
import 'package:kentron_app/src/stage/menu_principal.dart';
import 'package:material_ui/material_ui.dart';

/// A tela de **Ajustes**: hoje, o idioma da interface.
///
/// O dono pediu (2026-12-01) um seletor de idioma "dentro de configurações". A
/// escolha vale na hora (o `MaterialApp` reconstrói com o locale novo) e é
/// gravada em `<pasta de dados do app>/ajustes.json`, então sobrevive a fechar o
/// app. "Seguir o sistema" é o padrão — e é o que respeita o idioma do aparelho.
class AjustesPage extends StatefulWidget {
  const AjustesPage({super.key});

  @override
  State<AjustesPage> createState() => _AjustesPageState();
}

class _AjustesPageState extends State<AjustesPage> {
  bool _salvando = false;
  Acidentes _acidentes = Acidentes.bemoides;

  @override
  void initState() {
    super.initState();
    carregarAcidentes().then((valor) {
      if (mounted) setState(() => _acidentes = valor);
    });
  }

  Future<void> _escolherAcidentes(Acidentes valor) async {
    final l10n = CoreL10n.of(context);
    final mensageiro = ScaffoldMessenger.of(context);
    final anterior = _acidentes;
    setState(() => _acidentes = valor);
    try {
      await salvarAcidentes(valor);
      mensageiro.showSnackBar(SnackBar(content: Text(l10n.ajustesAcidentesSalvo)));
    } on Object catch (erro) {
      // Fail-loud: diz que não gravou (vale só nesta sessão) e volta o seletor
      setState(() => _acidentes = anterior);
      mensageiro.showSnackBar(
        SnackBar(content: Text('${l10n.ajustesAcidentesFalhou}: $erro')),
      );
    }
  }

  Future<void> _escolher(Locale? idioma) async {
    final controle = IdiomaScope.maybeOf(context);
    if (controle == null || _salvando) return;
    final l10n = CoreL10n.of(context);
    final mensageiro = ScaffoldMessenger.of(context);
    setState(() => _salvando = true);
    try {
      await controle.definir(idioma);
      mensageiro.showSnackBar(SnackBar(content: Text(l10n.idiomaAlterado)));
    } on Object catch (erro) {
      // Fail-loud: a tela diz que a escolha não foi gravada (vale só nesta
      // sessão) em vez de fingir que salvou.
      mensageiro.showSnackBar(
        SnackBar(content: Text('${l10n.idiomaFalhou}: $erro')),
      );
    } finally {
      if (mounted) setState(() => _salvando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final CoreL10n l10n = CoreL10n.of(context);
    final controle = IdiomaScope.maybeOf(context);
    return Scaffold(
      drawer: const MenuPrincipal(telaAtual: TelaPrincipal.ajustes),
      appBar: KentronAppBar(subtitle: l10n.navSettings),
      body: ListView(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
            child: Text(
              l10n.idiomaTitulo,
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          RadioGroup<Locale?>(
            groupValue: controle?.value,
            onChanged: (idioma) {
              // Enquanto grava, o toque não dispara outra troca.
              if (!_salvando) _escolher(idioma);
            },
            child: Column(
              children: <Widget>[
                RadioListTile<Locale?>(
                  value: null,
                  title: Text(l10n.idiomaSistema),
                ),
                RadioListTile<Locale?>(
                  value: const Locale('pt'),
                  title: Text(l10n.idiomaPortugues),
                ),
                RadioListTile<Locale?>(
                  value: const Locale('en'),
                  title: Text(l10n.idiomaIngles),
                ),
                RadioListTile<Locale?>(
                  value: const Locale('es'),
                  title: Text(l10n.idiomaEspanhol),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 24, 16, 4),
            child: Text(
              l10n.ajustesAcidentes,
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              l10n.ajustesAcidentesAjuda,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
          RadioGroup<Acidentes>(
            groupValue: _acidentes,
            onChanged: (valor) {
              if (valor != null) _escolherAcidentes(valor);
            },
            child: Column(
              children: <Widget>[
                RadioListTile<Acidentes>(
                  value: Acidentes.bemoides,
                  title: Text(l10n.ajustesAcidentesBemois),
                ),
                RadioListTile<Acidentes>(
                  value: Acidentes.sustenidos,
                  title: Text(l10n.ajustesAcidentesSustenidos),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
