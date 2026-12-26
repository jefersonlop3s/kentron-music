import 'dart:async';

import 'package:core_l10n/core_l10n.dart';
import 'package:flutter/foundation.dart';
import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:kentron_app/src/design/kentron_widgets.dart';
import 'package:kentron_app/src/rust/banda.dart';
import 'package:kentron_app/src/rust/comunidade.dart';
import 'package:kentron_app/src/stage/banda_scope.dart';
import 'package:kentron_app/src/stage/erro_do_nucleo.dart';
import 'package:kentron_app/src/stage/sair_sem_salvar.dart';
import 'package:material_ui/material_ui.dart';

/// Uma pessoa: o nome basta. O que toca são etiquetas; telefone, e-mail e
/// permissões ficam em “Mais”.
class PessoaPage extends StatefulWidget {
  const PessoaPage({
    super.key,
    required this.diretorioBase,
    this.pessoa,
    this.funcoesDaBanda = const <String>{},
    this.aparelhos = const <VinculoDispositivo>[],
  });

  final String diretorioBase;

  /// `null` cria uma pessoa.
  final Pessoa? pessoa;

  /// O que os outros já tocam, para virar etiqueta aqui também.
  final Set<String> funcoesDaBanda;

  /// Os aparelhos já ligados a alguém.
  final List<VinculoDispositivo> aparelhos;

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
  late final List<String> _funcoes = <String>[...?_p?.funcoes];
  late String? _principal = _p?.principal;
  late bool _lider = _p?.lider ?? false;
  late bool _admin = _p?.administrador ?? false;
  late List<VinculoDispositivo> _aparelhos = widget.aparelhos;
  final List<String> _outras = <String>[];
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
  ];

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
      await salvarPessoa(
        baseDir: widget.diretorioBase,
        id: _p?.id,
        nome: _nome.text,
        telefones: _linhas(_telefones),
        emails: _linhas(_emails),
        funcoes: _funcoes,
        principal: _funcoes.contains(_principal) ? _principal : null,
        lider: _lider,
        administrador: _admin,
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
    final nova = await showDialog<String>(
      context: context,
      builder: (_) => const _DialogoDeFuncao(),
    );
    if (nova == null || !mounted) return;
    final existente = _etiquetas(
      CoreL10n.of(context),
    ).where((f) => f.toLowerCase() == nova.toLowerCase()).firstOrNull;
    setState(() {
      if (existente == null) _outras.add(nova);
      final escolhida = existente ?? nova;
      if (!_funcoes.contains(escolhida)) _funcoes.add(escolhida);
    });
  }

  Set<String> _etiquetas(CoreL10n l10n) => <String>{
    ...l10n.pessoaFuncoesSugeridas.split(',').map((f) => f.trim()),
    ...widget.funcoesDaBanda,
    ..._funcoes,
    ..._outras,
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
                    for (final funcao in _etiquetas(l10n))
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
      if (_funcoes.length > 1) ...<Widget>[
        const SizedBox(height: 16),
        Align(
          alignment: Alignment.centerLeft,
          child: Text(l10n.comunidadePrincipal, style: KentronType.bodyMd),
        ),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerLeft,
          child: Wrap(
            spacing: 8,
            runSpacing: 4,
            children: <Widget>[
              for (final funcao in _funcoes)
                ChoiceChip(
                  key: Key('pessoa-principal-$funcao'),
                  materialTapTargetSize: MaterialTapTargetSize.padded,
                  label: Text(funcao),
                  selected: _principal == funcao,
                  onSelected: (sim) =>
                      setState(() => _principal = sim ? funcao : null),
                ),
            ],
          ),
        ),
      ],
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

class _DialogoDeFuncao extends StatefulWidget {
  const _DialogoDeFuncao();

  @override
  State<_DialogoDeFuncao> createState() => _DialogoDeFuncaoState();
}

class _DialogoDeFuncaoState extends State<_DialogoDeFuncao> {
  final _texto = TextEditingController();

  @override
  void dispose() {
    _texto.dispose();
    super.dispose();
  }

  void _pronto() {
    final funcao = _texto.text.trim();
    if (funcao.isNotEmpty) Navigator.of(context).pop(funcao);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = CoreL10n.of(context);
    return AlertDialog(
      title: Text(l10n.pessoaOQueToca),
      content: TextField(
        key: const Key('pessoa-funcao-nova'),
        controller: _texto,
        autofocus: true,
        decoration: InputDecoration(hintText: l10n.pessoaFuncaoExemplo),
        onSubmitted: (_) => _pronto(),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.comumCancelar),
        ),
        FilledButton(onPressed: _pronto, child: Text(l10n.pessoaAdicionar)),
      ],
    );
  }
}
