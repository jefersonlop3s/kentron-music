import 'dart:async';

import 'package:core_l10n/core_l10n.dart';
import 'package:flutter/foundation.dart';
import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:kentron_app/src/design/kentron_widgets.dart';
import 'package:kentron_app/src/rust/comunidade.dart';
import 'package:kentron_app/src/stage/erro_do_nucleo.dart';
import 'package:kentron_app/src/stage/pessoa_page.dart';
import 'package:kentron_app/src/stage/sair_sem_salvar.dart';
import 'package:material_ui/material_ui.dart';

/// Uma formação: o nome e quem faz parte.
class FormacaoPage extends StatefulWidget {
  const FormacaoPage({
    super.key,
    required this.diretorioBase,
    required this.pessoas,
    required this.bandaId,
    this.formacao,
  });

  final String diretorioBase;
  final List<Pessoa> pessoas;

  /// De que banda ela é. Vem de quem abriu a tela: a pessoa não vê o código.
  final String bandaId;

  /// `null` cria uma formação.
  final Formacao? formacao;

  @override
  State<FormacaoPage> createState() => _FormacaoPageState();
}

class _FormacaoPageState extends State<FormacaoPage> {
  late final _nome = TextEditingController(text: widget.formacao?.nome ?? '');
  late final Set<String> _antes = <String>{...?widget.formacao?.integrantes};
  late final Set<String> _integrantes = <String>{..._antes};
  bool _salvando = false;
  Object? _erro;

  bool get _mudou =>
      _nome.text.trim() != (widget.formacao?.nome ?? '') ||
      !setEquals(_antes, _integrantes);

  @override
  void dispose() {
    _nome.dispose();
    super.dispose();
  }

  Future<void> _salvar() async {
    setState(() {
      _salvando = true;
      _erro = null;
    });
    try {
      await salvarFormacao(
        baseDir: widget.diretorioBase,
        id: widget.formacao?.id,
        bandaId: widget.bandaId,
        nome: _nome.text,
        integrantes: _integrantes.toList(growable: false),
      );
      if (mounted) Navigator.of(context).pop();
    } on Object catch (erro) {
      if (!mounted) return;
      setState(() {
        _salvando = false;
        _erro = erro;
      });
    }
  }

  Future<void> _tentarSair() async {
    final l10n = CoreL10n.of(context);
    final saida = await perguntarAntesDeSair(
      context,
      titulo: l10n.formacaoSairTitulo,
      salvar: l10n.comumSalvar,
    );
    if (!mounted || saida == null) return;
    if (saida == Saida.descartar) return Navigator.of(context).pop();
    await _salvar();
  }

  Future<void> _excluir() async {
    final l10n = CoreL10n.of(context);
    final formacao = widget.formacao!;
    if (!await confirmarExclusao(context, formacao.nome) || !mounted) return;
    try {
      await excluirFormacao(baseDir: widget.diretorioBase, id: formacao.id);
      if (mounted) Navigator.of(context).pop();
    } on Object catch (erro) {
      if (!mounted) return;
      avisarErro(
        ScaffoldMessenger.of(context),
        fraseDoNucleo(l10n, erro),
        erro,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = CoreL10n.of(context);
    return PopScope(
      canPop: !_mudou || _salvando,
      onPopInvokedWithResult: (saiu, _) {
        if (!saiu) unawaited(_tentarSair());
      },
      child: Scaffold(
        appBar: KentronAppBar(
          titulo: widget.formacao?.nome ?? l10n.comunidadeNovaFormacao,
        ),
        bottomNavigationBar: KentronRodape(
          child: FilledButton(
            key: const Key('formacao-salvar'),
            onPressed: _salvando || _nome.text.trim().isEmpty ? null : _salvar,
            child: Text(l10n.comumSalvar),
          ),
        ),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
              children: <Widget>[
                TextField(
                  key: const Key('formacao-nome'),
                  controller: _nome,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(
                    labelText: l10n.comunidadeNomeFormacao,
                    hintText: l10n.formacaoNomeExemplo,
                  ),
                  onChanged: (_) => setState(() {}),
                ),
                if (_erro != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: FraseDeErro(
                      fraseDoNucleo(l10n, _erro!),
                      detalhe: '$_erro',
                    ),
                  ),
                const SizedBox(height: 20),
                Text(l10n.formacaoQuemFazParte, style: KentronType.bodyMd),
                if (widget.pessoas.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(l10n.formacaoSemPessoas),
                  ),
                for (final p in widget.pessoas)
                  CheckboxListTile(
                    key: Key('formacao-pessoa-${p.id}'),
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    title: Text(p.nome),
                    subtitle: p.funcoes.isEmpty
                        ? null
                        : Text(p.funcoes.join(' · ')),
                    value: _integrantes.contains(p.id),
                    onChanged: (sim) => setState(
                      () => (sim ?? false)
                          ? _integrantes.add(p.id)
                          : _integrantes.remove(p.id),
                    ),
                  ),
                if (widget.formacao != null)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      key: const Key('formacao-excluir'),
                      style: TextButton.styleFrom(
                        foregroundColor: KentronColors.error,
                      ),
                      onPressed: _excluir,
                      icon: const Icon(Icons.delete_outline),
                      label: Text(l10n.formacaoExcluir),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
