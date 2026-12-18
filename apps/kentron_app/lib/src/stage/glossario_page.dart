import 'package:core_l10n/core_l10n.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:kentron_app/src/design/kentron_widgets.dart';
import 'package:kentron_app/src/stage/glossario.dart';
import 'package:material_ui/material_ui.dart';

/// Lê o glossário musical empacotado no app. Função de topo para os testes
/// injetarem o texto sem tocar no asset.
Future<String> carregarGlossarioDoAsset() =>
    rootBundle.loadString('assets/glossario-musical.md');

/// O **glossário musical** do produto: busca nos termos do documento do dono.
///
/// [termoInicial] permite abrir já filtrado pelo termo do contexto (por
/// exemplo, `Voicing` a partir do dicionário de acordes). A tela não altera o
/// documento nem inventa termos: só lê, busca e mostra.
class GlossarioPage extends StatefulWidget {
  const GlossarioPage({
    super.key,
    this.termoInicial,
    this.carregar = carregarGlossarioDoAsset,
  });

  final String? termoInicial;
  final Future<String> Function() carregar;

  @override
  State<GlossarioPage> createState() => _GlossarioPageState();
}

class _GlossarioPageState extends State<GlossarioPage> {
  late final TextEditingController _busca;
  List<TermoDeGlossario>? _termos;
  String? _erro;

  @override
  void initState() {
    super.initState();
    _busca = TextEditingController(text: widget.termoInicial ?? '');
    _carregar();
  }

  @override
  void dispose() {
    _busca.dispose();
    super.dispose();
  }

  Future<void> _carregar() async {
    try {
      final texto = await widget.carregar();
      if (!mounted) return;
      setState(() => _termos = analisarGlossario(texto));
    } on Object catch (erro) {
      if (!mounted) return;
      setState(() => _erro = '$erro');
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = CoreL10n.of(context);
    return Scaffold(
      appBar: KentronAppBar(subtitle: l10n.glossarioTitulo),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: KentronSectionTitle(l10n.glossarioTitulo),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: TextField(
              key: const Key('glossario-busca'),
              controller: _busca,
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search),
                labelText: l10n.glossarioBusca,
                border: const OutlineInputBorder(),
                isDense: true,
              ),
              onChanged: (_) => setState(() {}),
            ),
          ),
          Expanded(child: _corpo(l10n)),
        ],
      ),
    );
  }

  Widget _corpo(CoreL10n l10n) {
    if (_erro != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            l10n.glossarioErro(_erro!),
            key: const Key('glossario-erro'),
            textAlign: TextAlign.center,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ),
      );
    }
    final termos = _termos;
    if (termos == null) return const Center(child: CircularProgressIndicator());
    final achados = buscarNoGlossario(termos, _busca.text);
    if (achados.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const KentronEmptyMark(icone: Icons.search_off),
              const SizedBox(height: 12),
              Text(
                l10n.glossarioVazio,
                key: const Key('glossario-vazio'),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: Text(
            l10n.glossarioResultados(achados.length),
            key: const Key('glossario-resultados'),
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: KentronColors.onSurfaceVariant,
            ),
          ),
        ),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            itemCount: achados.length,
            itemBuilder: (context, indice) {
              final termo = achados[indice];
              final onde = termo.subsecao.isNotEmpty
                  ? '${termo.secao} · ${termo.subsecao}'
                  : termo.secao;
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: KentronCard(
                  key: ValueKey<String>('glossario-termo-${termo.termo}'),
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(termo.termo, style: KentronType.titleMd),
                      if (onde.isNotEmpty) ...<Widget>[
                        const SizedBox(height: 2),
                        Text(
                          onde,
                          style: KentronType.labelSm.copyWith(
                            fontSize: 10,
                            color: KentronColors.outline,
                          ),
                        ),
                      ],
                      const SizedBox(height: 6),
                      Text(
                        termo.definicao,
                        style: KentronType.bodyMd.copyWith(
                          color: KentronColors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
