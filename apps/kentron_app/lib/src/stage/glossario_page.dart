import 'dart:convert' show utf8;

import 'package:core_l10n/core_l10n.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:kentron_app/src/design/kentron_widgets.dart';
import 'package:kentron_app/src/stage/erro_do_nucleo.dart';
import 'package:kentron_app/src/stage/glossario.dart';
import 'package:material_ui/material_ui.dart';

/// Lê o glossário musical empacotado no app. Função de topo para os testes
/// injetarem o texto sem tocar no asset.
///
/// Decodifica os bytes direto em vez de usar `loadString`: acima de 50 KB o
/// `loadString` joga a decodificação para um isolate (`compute`), que não
/// avança na zona de teste do widget; o arquivo é pequeno e decodifica em
/// microssegundos na thread principal.
Future<String> carregarGlossarioDoAsset() async {
  final dados = await rootBundle.load('assets/glossario-musical.md');
  return utf8.decode(
    dados.buffer.asUint8List(dados.offsetInBytes, dados.lengthInBytes),
  );
}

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

  /// A seção escolhida nos botões; `null` mostra todas.
  String? _secao;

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
    final termos = _termos;
    final daSecao = termos
        ?.where((termo) => _secao == null || termo.secao == _secao)
        .toList();
    final achados = daSecao == null
        ? null
        : buscarNoGlossario(daSecao, _busca.text);
    return Scaffold(
      appBar: KentronAppBar(
        titulo: l10n.glossarioTitulo,
        detalhe: achados == null
            ? null
            : l10n.glossarioResultados(achados.length),
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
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
              if (termos != null) _categorias(l10n, termos),
              Expanded(child: _corpo(l10n, achados)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _categorias(CoreL10n l10n, List<TermoDeGlossario> termos) {
    final secoes = <String>{for (final termo in termos) termo.secao};
    Widget botao(String chave, String nome, String? secao) => Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        key: Key(chave),
        label: Text(nome),
        labelStyle: KentronType.bodyMd.copyWith(
          color: KentronColors.textPrimary,
        ),
        showCheckmark: false,
        materialTapTargetSize: MaterialTapTargetSize.padded,
        selectedColor: KentronColors.primaryContainer,
        selected: _secao == secao,
        onSelected: (_) => setState(() => _secao = secao),
      ),
    );
    return SingleChildScrollView(
      key: const Key('glossario-categorias'),
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: <Widget>[
          botao('glossario-categoria-todas', l10n.glossarioTodos, null),
          for (final (i, secao) in secoes.indexed)
            botao(
              'glossario-categoria-${i + 1}',
              // O nome curto é o da ordem do documento; seção nova, sem nome
              // curto ainda, aparece com o título dela.
              switch (l10n.glossarioCategoria('c${i + 1}')) {
                final curto when curto != 'c${i + 1}' => curto,
                _ => secao,
              },
              secao,
            ),
        ],
      ),
    );
  }

  Widget _corpo(CoreL10n l10n, List<TermoDeGlossario>? achados) {
    if (_erro != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: FraseDeErro(
            l10n.glossarioErro,
            key: const Key('glossario-erro'),
            detalhe: _erro!,
          ),
        ),
      );
    }
    if (achados == null) {
      return const Center(child: CircularProgressIndicator());
    }
    if (achados.isEmpty) {
      return Center(
        child: SingleChildScrollView(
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
              if (_secao != null)
                TextButton(
                  key: const Key('glossario-em-todos'),
                  onPressed: () => setState(() => _secao = null),
                  child: Text(l10n.glossarioEmTodos),
                ),
            ],
          ),
        ),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      itemCount: achados.length,
      separatorBuilder: (_, _) => const Divider(height: 1),
      itemBuilder: (context, indice) {
        final termo = achados[indice];
        return Padding(
          key: ValueKey<String>('glossario-termo-${termo.termo}'),
          padding: const EdgeInsets.symmetric(vertical: 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              _texto(termo.termo, KentronType.titleMd),
              const SizedBox(height: 4),
              _texto(
                termo.definicao,
                KentronType.bodyMd.copyWith(
                  fontSize: 15,
                  height: 1.45,
                  color: KentronColors.onSurfaceVariant,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  static Widget _texto(String texto, TextStyle estilo) => Text.rich(
    TextSpan(
      children: <TextSpan>[
        for (final trecho in trechosDoGlossario(texto))
          TextSpan(
            text: trecho.texto,
            style: trecho.italico
                ? const TextStyle(fontStyle: FontStyle.italic)
                : null,
          ),
      ],
    ),
    style: estilo,
  );
}
