import 'dart:async';

import 'package:core_l10n/core_l10n.dart';
import 'package:flutter/foundation.dart';
import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:kentron_app/src/design/kentron_widgets.dart';
import 'package:kentron_app/src/rust/banda.dart';
import 'package:kentron_app/src/rust/comunidade.dart';
import 'package:kentron_app/src/stage/banda_scope.dart';
import 'package:kentron_app/src/stage/erro_do_nucleo.dart';
import 'package:kentron_app/src/stage/funcoes_da_banda.dart';
import 'package:kentron_app/src/stage/quem_sou.dart';
import 'package:kentron_app/src/stage/sair_sem_salvar.dart';
import 'package:material_ui/material_ui.dart';

/// Uma pessoa: o nome basta. O que toca são etiquetas da tabela de funções;
/// telefone, e-mail e permissões ficam em “Mais”. É também o perfil de quem usa o
/// aparelho, com “Sou eu” ligado.
class PessoaPage extends StatefulWidget {
  const PessoaPage({
    super.key,
    required this.diretorioBase,
    this.pessoa,
    this.tabela = const <Funcao>[],
    this.aparelhos = const <VinculoDispositivo>[],
    this.eu,
    this.raiz,
  });

  final String diretorioBase;

  /// `null` cria uma pessoa.
  final Pessoa? pessoa;

  /// A tabela de funções da banda.
  final List<Funcao> tabela;

  /// Os aparelhos já ligados a alguém.
  final List<VinculoDispositivo> aparelhos;

  /// O nome de quem usa este aparelho, quando já disse quem é.
  final String? eu;

  /// Onde fica o `ajustes.json`; `null` usa a pasta do app.
  final String? raiz;

  @override
  State<PessoaPage> createState() => _PessoaPageState();
}

class _PessoaPageState extends State<PessoaPage> {
  late final Pessoa? _p = widget.pessoa;
  late final _nome = TextEditingController(text: _p?.nome ?? '');
  late final _telefones = TextEditingController(
    text: (_p?.telefones ?? const <String>[]).join('\n'),
  );
  late final _emails = TextEditingController(
    text: (_p?.emails ?? const <String>[]).join('\n'),
  );
  late final List<String> _funcoes = <String>[
    for (final nome in _p?.funcoes ?? const <String>[]) _naTabela(nome) ?? nome,
  ];
  late String? _escolhida = switch (_p) {
    final pessoa? => switch (funcaoPadrao(pessoa)) {
      final nome? => _naTabela(nome) ?? nome,
      null => null,
    },
    null => null,
  };
  late bool _souEu = _p != null && _p.nome == widget.eu;
  late bool _lider = _p?.lider ?? false;
  late bool _admin = _p?.administrador ?? false;
  late List<VinculoDispositivo> _aparelhos = widget.aparelhos;
  final List<Funcao> _outras = <Funcao>[];
  late final List<Object?> _comoEstava;
  bool _salvando = false;
  Object? _erro;

  List<Object?> get _campos => <Object?>[
    _nome.text.trim(),
    _telefones.text.trim(),
    _emails.text.trim(),
    _funcoes.join('\n'),
    _principal,
    _lider,
    _admin,
    _souEu,
  ];

  /// A função como está escrita na tabela.
  String? _naTabela(String nome) => widget.tabela
      .where((funcao) => mesmaFuncao(funcao.nome, nome))
      .firstOrNull
      ?.nome;

  /// Quem faz alguma coisa sempre tem uma principal: é ela que a agenda usa.
  String? get _principal =>
      _funcoes.contains(_escolhida) ? _escolhida : _funcoes.firstOrNull;

  bool get _mudou => !listEquals(_campos, _comoEstava);

  @override
  void initState() {
    super.initState();
    _comoEstava = _campos;
  }

  @override
  void dispose() {
    _nome.dispose();
    _telefones.dispose();
    _emails.dispose();
    super.dispose();
  }

  List<String> _linhas(TextEditingController campo) => campo.text
      .split('\n')
      .map((s) => s.trim())
      .where((s) => s.isNotEmpty)
      .toList(growable: false);

  Future<void> _salvar() async {
    setState(() {
      _salvando = true;
      _erro = null;
    });
    try {
      if (_outras.isNotEmpty) {
        await guardarFuncoes(
          baseDir: widget.diretorioBase,
          funcoes: <Funcao>[...widget.tabela, ..._outras],
        );
      }
      await salvarPessoa(
        baseDir: widget.diretorioBase,
        id: _p?.id,
        nome: _nome.text,
        telefones: _linhas(_telefones),
        emails: _linhas(_emails),
        funcoes: _funcoes,
        principal: _principal,
        lider: _lider,
        administrador: _admin,
      );
      _guardarQuemSou();
      if (mounted) Navigator.of(context).pop();
    } on Object catch (erro) {
      if (!mounted) return;
      setState(() {
        _salvando = false;
        _erro = erro;
      });
    }
  }

  void _guardarQuemSou() {
    final nome = _nome.text.trim();
    final era = widget.eu;
    if (_souEu && nome != era) {
      // Mudou só o nome: os eventos antigos ainda têm o de antes, e ele vale.
      guardarQuemSou(
        nome,
        antes: era == _p?.nome ? null : era,
        raiz: widget.raiz,
      );
    } else if (!_souEu && era != null && era == _p?.nome) {
      esquecerQuemSou(era, raiz: widget.raiz);
    }
  }

  Future<void> _tentarSair() async {
    final l10n = CoreL10n.of(context);
    final saida = await perguntarAntesDeSair(
      context,
      titulo: l10n.pessoaSairTitulo,
      salvar: l10n.comumSalvar,
    );
    if (!mounted || saida == null) return;
    if (saida == Saida.descartar) return Navigator.of(context).pop();
    await _salvar();
  }

  Future<void> _excluir() async {
    final l10n = CoreL10n.of(context);
    if (!await confirmarExclusao(context, _p!.nome) || !mounted) return;
    try {
      await excluirPessoa(baseDir: widget.diretorioBase, id: _p.id);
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

  Future<void> _outraFuncao() async {
    final nova = await showDialog<FuncaoEditada>(
      context: context,
      builder: (_) => const EditarFuncao(),
    );
    if (nova == null || !mounted) return;
    // Quem escreve uma que já existe quer escolhê-la.
    final existente = _etiquetas
        .where((nome) => mesmaFuncao(nome, nova.funcao.nome))
        .firstOrNull;
    final nome = existente ?? nova.funcao.nome;
    setState(() {
      if (existente == null) _outras.add(nova.funcao);
      if (!_funcoes.contains(nome)) _funcoes.add(nome);
    });
  }

  Set<String> get _etiquetas => <String>{
    for (final funcao in widget.tabela) funcao.nome,
    ..._funcoes,
    for (final funcao in _outras) funcao.nome,
  };

  Future<void> _ligarAparelho(MembroVisto aparelho) => _mexerNoAparelho(
    () => vincularDispositivo(
      baseDir: widget.diretorioBase,
      chaveAparelho: aparelho.chave,
      pessoaId: _p!.id,
      nomeAparelho: aparelho.nome,
    ),
  );

  Future<void> _mexerNoAparelho(Future<Object?> Function() mexer) async {
    final l10n = CoreL10n.of(context);
    try {
      await mexer();
      final vista = await listarComunidade(baseDir: widget.diretorioBase);
      if (mounted) setState(() => _aparelhos = vista.dispositivos);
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
        appBar: KentronAppBar(titulo: _p?.nome ?? l10n.comunidadeNovaPessoa),
        bottomNavigationBar: KentronRodape(
          child: FilledButton(
            key: const Key('pessoa-salvar'),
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
                  key: const Key('pessoa-nome'),
                  controller: _nome,
                  autofocus: _p == null,
                  textCapitalization: TextCapitalization.words,
                  decoration: InputDecoration(labelText: l10n.comunidadeNome),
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
                Text(l10n.pessoaOQueToca, style: KentronType.bodyMd),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: <Widget>[
                    for (final funcao in _etiquetas)
                      FilterChip(
                        key: Key('pessoa-funcao-$funcao'),
                        materialTapTargetSize: MaterialTapTargetSize.padded,
                        label: Text(funcao),
                        selected: _funcoes.contains(funcao),
                        onSelected: (sim) => setState(
                          () => sim
                              ? _funcoes.add(funcao)
                              : _funcoes.remove(funcao),
                        ),
                      ),
                    ActionChip(
                      key: const Key('pessoa-outra-funcao'),
                      materialTapTargetSize: MaterialTapTargetSize.padded,
                      avatar: const Icon(Icons.add, size: 18),
                      label: Text(l10n.pessoaOutraFuncao),
                      onPressed: _outraFuncao,
                    ),
                  ],
                ),
                if (_funcoes.length > 1) ..._qualPrincipal(l10n),
                const SizedBox(height: 12),
                if (!kIsWeb)
                  SwitchListTile(
                    key: const Key('pessoa-sou-eu'),
                    contentPadding: EdgeInsets.zero,
                    title: Text(l10n.pessoaSouEu),
                    subtitle: Text(l10n.pessoaSouEuAjuda),
                    value: _souEu,
                    onChanged: (sim) => setState(() => _souEu = sim),
                  ),
                if (_p != null) ..._aparelhosDela(l10n),
                const SizedBox(height: 12),
                _mais(l10n),
                if (_p != null)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      key: const Key('pessoa-excluir'),
                      style: TextButton.styleFrom(
                        foregroundColor: KentronColors.error,
                      ),
                      onPressed: _excluir,
                      icon: const Icon(Icons.delete_outline),
                      label: Text(l10n.pessoaExcluir),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Os aparelhos da pessoa. Sem banda e sem aparelho ligado, nada aparece.
  List<Widget> _aparelhosDela(CoreL10n l10n) {
    final dela = _aparelhos.where((v) => v.pessoaId == _p!.id);
    final ligados = <String>{for (final v in _aparelhos) v.chaveAparelho};
    final livres = (BandaScope.leitura(context)?.membros ?? <MembroVisto>[])
        .where((m) => !ligados.contains(m.chave));
    if (dela.isEmpty && livres.isEmpty) return const <Widget>[];
    return <Widget>[
      const SizedBox(height: 20),
      Text(l10n.pessoaAparelhos, style: KentronType.bodyMd),
      for (final v in dela)
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.smartphone),
          title: Text(
            v.nomeAparelho ?? v.chaveAparelho.substring(0, 8),
            style: KentronType.bodyMd,
          ),
          trailing: TextButton(
            key: Key('pessoa-desligar-${v.chaveAparelho}'),
            onPressed: () => _mexerNoAparelho(
              () => desvincularDispositivo(
                baseDir: widget.diretorioBase,
                chaveAparelho: v.chaveAparelho,
              ),
            ),
            child: Text(l10n.pessoaDesvincular),
          ),
        ),
      if (livres.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Wrap(
            spacing: 8,
            runSpacing: 4,
            children: <Widget>[
              for (final m in livres)
                ActionChip(
                  key: Key('pessoa-ligar-${m.chave}'),
                  materialTapTargetSize: MaterialTapTargetSize.padded,
                  avatar: const Icon(Icons.add_link, size: 18),
                  label: Text(m.nome),
                  onPressed: () => _ligarAparelho(m),
                ),
            ],
          ),
        ),
    ];
  }

  List<Widget> _qualPrincipal(CoreL10n l10n) => <Widget>[
    const SizedBox(height: 20),
    Text(l10n.comunidadePrincipal, style: KentronType.bodyMd),
    Text(l10n.funcaoPrincipalAjuda),
    const SizedBox(height: 8),
    Wrap(
      spacing: 8,
      runSpacing: 4,
      children: <Widget>[
        for (final funcao in _funcoes)
          ChoiceChip(
            key: Key('pessoa-principal-$funcao'),
            materialTapTargetSize: MaterialTapTargetSize.padded,
            label: Text(funcao),
            selected: _principal == funcao,
            onSelected: (_) => setState(() => _escolhida = funcao),
          ),
      ],
    ),
  ];

  Widget _mais(CoreL10n l10n) => ExpansionTile(
    key: const Key('pessoa-mais'),
    tilePadding: EdgeInsets.zero,
    childrenPadding: const EdgeInsets.only(bottom: 12),
    shape: const Border(),
    title: Text(l10n.stageMore, style: KentronType.bodyMd),
    subtitle: Text(l10n.pessoaMaisAjuda),
    children: <Widget>[
      const SizedBox(height: 8),
      TextField(
        key: const Key('pessoa-telefones'),
        controller: _telefones,
        minLines: 1,
        maxLines: 4,
        keyboardType: TextInputType.multiline,
        decoration: InputDecoration(labelText: l10n.comunidadeTelefones),
        onChanged: (_) => setState(() {}),
      ),
      const SizedBox(height: 12),
      TextField(
        key: const Key('pessoa-emails'),
        controller: _emails,
        minLines: 1,
        maxLines: 4,
        keyboardType: TextInputType.multiline,
        decoration: InputDecoration(labelText: l10n.comunidadeEmails),
        onChanged: (_) => setState(() {}),
      ),
      const SizedBox(height: 8),
      SwitchListTile(
        key: const Key('pessoa-lider'),
        contentPadding: EdgeInsets.zero,
        title: Text(l10n.comunidadeLider),
        subtitle: Text(l10n.pessoaLiderAjuda),
        value: _lider,
        onChanged: (v) => setState(() => _lider = v),
      ),
      SwitchListTile(
        key: const Key('pessoa-administrador'),
        contentPadding: EdgeInsets.zero,
        title: Text(l10n.comunidadeAdministrador),
        subtitle: Text(l10n.pessoaAdministradorAjuda),
        value: _admin,
        onChanged: (v) => setState(() => _admin = v),
      ),
    ],
  );
}

/// Pergunta antes de excluir [nome].
Future<bool> confirmarExclusao(BuildContext context, String nome) async {
  final l10n = CoreL10n.of(context);
  final sim = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(l10n.comunidadeExcluirTitulo(nome)),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: Text(l10n.comumCancelar),
        ),
        FilledButton(
          onPressed: () => Navigator.of(ctx).pop(true),
          child: Text(l10n.comumExcluir),
        ),
      ],
    ),
  );
  return sim ?? false;
}
