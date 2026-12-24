import 'package:core_l10n/core_l10n.dart';
import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:kentron_app/src/design/kentron_widgets.dart';
import 'package:kentron_app/src/rust/banda.dart';
import 'package:kentron_app/src/rust/comunidade.dart';
import 'package:kentron_app/src/stage/banda_scope.dart';
import 'package:kentron_app/src/stage/bandas_no_app.dart';
import 'package:kentron_app/src/stage/biblioteca_dir.dart';
import 'package:kentron_app/src/stage/erro_do_nucleo.dart';
import 'package:kentron_app/src/stage/integracao_do_aparelho.dart';
import 'package:material_ui/material_ui.dart';

/// Pessoas/integrantes, contatos, dispositivos e formações (ADR-0067), tudo
/// local/offline. O contato escolhido no picker do aparelho é copiado só para
/// a comunidade local; nada é enviado à rede.
class ComunidadePage extends StatefulWidget {
  const ComunidadePage({
    super.key,
    this.diretorioBase,
    this.escolherContato = escolherContatoDoAparelho,
  });

  final String? diretorioBase;
  final Future<ContatoDoAparelho?> Function() escolherContato;

  @override
  State<ComunidadePage> createState() => _ComunidadePageState();
}

class _ComunidadePageState extends State<ComunidadePage> {
  ComunidadeVista? _vista;
  bool _carregando = true;
  String? _erro;

  String get _dir => widget.diretorioBase ?? bibliotecaDir();

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  Future<void> _carregar() async {
    setState(() {
      _carregando = true;
      _erro = null;
    });
    try {
      final vista = await listarComunidade(baseDir: _dir);
      if (!mounted) return;
      setState(() {
        _vista = vista;
        _carregando = false;
      });
    } on Object catch (erro) {
      if (!mounted) return;
      setState(() {
        _erro = '$erro';
        _carregando = false;
      });
    }
  }

  Future<void> _mostrar(String texto) async {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(texto)));
  }

  Future<void> _editarPessoa([Pessoa? pessoa]) async {
    final l10n = CoreL10n.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => _DialogoPessoa(
        baseDir: _dir,
        pessoa: pessoa,
        escolherContato: widget.escolherContato,
      ),
    );
    if (ok == true) {
      await _carregar();
      await _mostrar(l10n.comunidadeSalvo);
    }
  }

  Future<void> _excluirPessoa(Pessoa pessoa) async {
    final l10n = CoreL10n.of(context);
    final confirmou = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.comunidadeExcluirTitulo(pessoa.nome)),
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
    if (confirmou != true) return;
    try {
      await excluirPessoa(baseDir: _dir, id: pessoa.id);
      await _carregar();
    } on Object catch (erro) {
      await _mostrar(l10n.comumErro('$erro'));
    }
  }

  Future<void> _editarFormacao([Formacao? formacao]) async {
    final l10n = CoreL10n.of(context);
    final vista = _vista;
    if (vista == null) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => _DialogoFormacao(
        baseDir: _dir,
        formacao: formacao,
        pessoas: vista.pessoas,
        bandaPadrao: _bandaId(context),
      ),
    );
    if (ok == true) {
      await _carregar();
      await _mostrar(l10n.comunidadeSalvo);
    }
  }

  Future<void> _excluirFormacao(Formacao formacao) async {
    final l10n = CoreL10n.of(context);
    final confirmou = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.comunidadeExcluirTitulo(formacao.nome)),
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
    if (confirmou != true) return;
    try {
      await excluirFormacao(baseDir: _dir, id: formacao.id);
      await _carregar();
    } on Object catch (erro) {
      await _mostrar(l10n.comumErro('$erro'));
    }
  }

  String _bandaId(BuildContext context) {
    final banda = BandaScope.leitura(context);
    final grupos = banda is BandasDaTela ? banda.grupos : null;
    final ativo = grupos?.where((GrupoDaTela g) => g.ativa).firstOrNull;
    return ativo?.bandaId ?? 'local';
  }

  Future<void> _vincularDispositivo() async {
    final l10n = CoreL10n.of(context);
    final vista = _vista;
    final banda = BandaScope.leitura(context);
    final membros = banda?.membros ?? const <MembroVisto>[];
    if (vista == null || membros.isEmpty || vista.pessoas.isEmpty) {
      await _mostrar(
        membros.isEmpty
            ? l10n.comunidadeMembroSemBanda
            : l10n.comunidadeSemPessoas,
      );
      return;
    }
    final vinculos = <String, String>{
      for (final v in vista.dispositivos) v.chaveAparelho: v.pessoaId,
    };
    final livres = membros
        .where((MembroVisto m) => !vinculos.containsKey(m.chave))
        .toList();
    if (livres.isEmpty) {
      await _mostrar(l10n.comunidadeSemDispositivos);
      return;
    }
    final escolha = await showDialog<(MembroVisto, Pessoa)?>(
      context: context,
      builder: (ctx) {
        MembroVisto? membro;
        Pessoa? pessoa;
        return StatefulBuilder(
          builder: (ctx, setDialog) => AlertDialog(
            title: Text(l10n.comunidadeVincularDispositivo),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                DropdownButtonFormField<MembroVisto>(
                  decoration: InputDecoration(
                    labelText: l10n.comunidadeDispositivos,
                  ),
                  items: <DropdownMenuItem<MembroVisto>>[
                    for (final m in livres)
                      DropdownMenuItem(
                        value: m,
                        child: Text('${m.nome} · ${m.chave.substring(0, 8)}'),
                      ),
                  ],
                  onChanged: (v) => setDialog(() => membro = v),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<Pessoa>(
                  decoration: InputDecoration(
                    labelText: l10n.comunidadeEscolherPessoa,
                  ),
                  items: <DropdownMenuItem<Pessoa>>[
                    for (final p in vista.pessoas)
                      DropdownMenuItem(value: p, child: Text(p.nome)),
                  ],
                  onChanged: (v) => setDialog(() => pessoa = v),
                ),
              ],
            ),
            actions: <Widget>[
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: Text(l10n.comumCancelar),
              ),
              FilledButton(
                onPressed: membro == null || pessoa == null
                    ? null
                    : () => Navigator.of(ctx).pop((membro!, pessoa!)),
                child: Text(l10n.comunidadeVincularDispositivo),
              ),
            ],
          ),
        );
      },
    );
    if (escolha == null) return;
    try {
      await vincularDispositivo(
        baseDir: _dir,
        chaveAparelho: escolha.$1.chave,
        pessoaId: escolha.$2.id,
        nomeAparelho: escolha.$1.nome,
      );
      await _carregar();
    } on Object catch (erro) {
      await _mostrar(l10n.comumErro('$erro'));
    }
  }

  Future<void> _desvincular(VinculoDispositivo vinculo) async {
    final l10n = CoreL10n.of(context);
    try {
      await desvincularDispositivo(
        baseDir: _dir,
        chaveAparelho: vinculo.chaveAparelho,
      );
      await _carregar();
    } on Object catch (erro) {
      await _mostrar(l10n.comumErro('$erro'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = CoreL10n.of(context);
    return Scaffold(
      appBar: KentronAppBar(
        subtitle: l10n.comunidadeTitulo,
        actions: <Widget>[
          IconButton(
            tooltip: l10n.comumTentarNovamente,
            icon: const Icon(Icons.refresh),
            onPressed: _carregando ? null : _carregar,
          ),
        ],
      ),
      body: _carregando
          ? const Center(child: CircularProgressIndicator())
          : _erro != null
          ? ListView(
              padding: const EdgeInsets.all(16),
              children: <Widget>[
                AreaDeErro(
                  mensagem: l10n.comunidadeTitulo,
                  detalheTecnico: _erro,
                  onTentarNovamente: _carregar,
                ),
              ],
            )
          : _conteudo(l10n),
    );
  }

  Widget _conteudo(CoreL10n l10n) {
    final vista = _vista!;
    final nomes = <String, String>{for (final p in vista.pessoas) p.id: p.nome};
    final doAparelho = <String, List<VinculoDispositivo>>{};
    for (final v in vista.dispositivos) {
      doAparelho.putIfAbsent(v.pessoaId, () => <VinculoDispositivo>[]).add(v);
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: <Widget>[
        KentronSectionTitle(l10n.comunidadePessoas),
        if (vista.pessoas.isEmpty)
          KentronCard(
            child: Text(l10n.comunidadeSemPessoas, style: KentronType.bodyMd),
          )
        else
          KentronCard(
            padding: EdgeInsets.zero,
            child: Material(
              type: MaterialType.transparency,
              child: Column(
                children: <Widget>[
                  for (final pessoa in vista.pessoas)
                    ListTile(
                      key: Key('comunidade-pessoa-${pessoa.id}'),
                      title: Text(pessoa.nome, style: KentronType.bodyMd),
                      subtitle: Text(
                        <String>[
                          if (pessoa.telefones.isNotEmpty)
                            pessoa.telefones.join(' · '),
                          if (pessoa.emails.isNotEmpty)
                            pessoa.emails.join(' · '),
                          if (pessoa.funcoes.isNotEmpty)
                            '${pessoa.funcoes.join(', ')}${pessoa.principal == null ? '' : ' · ${pessoa.principal}'}',
                          if (pessoa.administrador)
                            l10n.comunidadeAdministrador,
                          if (pessoa.lider) l10n.comunidadeLider,
                          for (final v
                              in doAparelho[pessoa.id] ??
                                  const <VinculoDispositivo>[])
                            v.nomeAparelho ?? v.chaveAparelho.substring(0, 8),
                        ].join(' · '),
                        style: KentronType.labelSm,
                      ),
                      onTap: () => _editarPessoa(pessoa),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          IconButton(
                            tooltip: l10n.comunidadeEditarPessoa,
                            icon: const Icon(Icons.edit_outlined, size: 18),
                            onPressed: () => _editarPessoa(pessoa),
                          ),
                          IconButton(
                            tooltip: l10n.comumExcluir,
                            icon: const Icon(Icons.delete_outline, size: 18),
                            onPressed: () => _excluirPessoa(pessoa),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            key: const Key('comunidade-adicionar-pessoa'),
            onPressed: () => _editarPessoa(),
            icon: const Icon(Icons.person_add_alt),
            label: Text(l10n.comunidadeAdicionarPessoa),
          ),
        ),
        const SizedBox(height: 16),
        KentronSectionTitle(l10n.comunidadeFormacoes),
        if (vista.formacoes.isEmpty)
          KentronCard(
            child: Text(l10n.comunidadeSemFormacoes, style: KentronType.bodyMd),
          )
        else
          KentronCard(
            padding: EdgeInsets.zero,
            child: Material(
              type: MaterialType.transparency,
              child: Column(
                children: <Widget>[
                  for (final formacao in vista.formacoes)
                    ListTile(
                      key: Key('comunidade-formacao-${formacao.id}'),
                      title: Text(formacao.nome, style: KentronType.bodyMd),
                      subtitle: Text(
                        formacao.integrantes
                            .map((id) => nomes[id] ?? id)
                            .join(' · '),
                        style: KentronType.labelSm,
                      ),
                      onTap: () => _editarFormacao(formacao),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          IconButton(
                            tooltip: l10n.comunidadeEditarFormacao,
                            icon: const Icon(Icons.edit_outlined, size: 18),
                            onPressed: () => _editarFormacao(formacao),
                          ),
                          IconButton(
                            tooltip: l10n.comumExcluir,
                            icon: const Icon(Icons.delete_outline, size: 18),
                            onPressed: () => _excluirFormacao(formacao),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            key: const Key('comunidade-adicionar-formacao'),
            onPressed: () => _editarFormacao(),
            icon: const Icon(Icons.groups_outlined),
            label: Text(l10n.comunidadeAdicionarFormacao),
          ),
        ),
        const SizedBox(height: 16),
        KentronSectionTitle(l10n.comunidadeDispositivos),
        KentronCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: <Widget>[
              if (vista.dispositivos.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(
                    l10n.comunidadeSemDispositivos,
                    style: KentronType.bodyMd,
                  ),
                )
              else
                for (final vinculo in vista.dispositivos)
                  ListTile(
                    dense: true,
                    title: Text(
                      vinculo.nomeAparelho ??
                          vinculo.chaveAparelho.substring(0, 8),
                      style: KentronType.bodyMd,
                    ),
                    subtitle: Text(
                      nomes[vinculo.pessoaId] ?? vinculo.pessoaId,
                      style: KentronType.labelSm,
                    ),
                    trailing: IconButton(
                      tooltip: l10n.comumExcluir,
                      icon: const Icon(Icons.link_off, size: 18),
                      onPressed: () => _desvincular(vinculo),
                    ),
                  ),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  key: const Key('comunidade-vincular-dispositivo'),
                  onPressed: _vincularDispositivo,
                  icon: const Icon(Icons.link),
                  label: Text(l10n.comunidadeVincularDispositivo),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _DialogoPessoa extends StatefulWidget {
  const _DialogoPessoa({
    required this.baseDir,
    required this.pessoa,
    required this.escolherContato,
  });
  final String baseDir;
  final Pessoa? pessoa;
  final Future<ContatoDoAparelho?> Function() escolherContato;

  @override
  State<_DialogoPessoa> createState() => _DialogoPessoaState();
}

class _DialogoPessoaState extends State<_DialogoPessoa> {
  late final TextEditingController _nome;
  late final TextEditingController _telefones;
  late final TextEditingController _emails;
  late final TextEditingController _funcoes;
  String? _principal;
  late bool _lider;
  late bool _admin;
  bool _salvando = false;
  String? _erro;

  @override
  void initState() {
    super.initState();
    final p = widget.pessoa;
    _nome = TextEditingController(text: p?.nome ?? '');
    _telefones = TextEditingController(
      text: (p?.telefones ?? const <String>[]).join('\n'),
    );
    _emails = TextEditingController(
      text: (p?.emails ?? const <String>[]).join('\n'),
    );
    _funcoes = TextEditingController(
      text: (p?.funcoes ?? const <String>[]).join(', '),
    );
    _principal = p?.principal;
    _lider = p?.lider ?? false;
    _admin = p?.administrador ?? false;
  }

  @override
  void dispose() {
    _nome.dispose();
    _telefones.dispose();
    _emails.dispose();
    _funcoes.dispose();
    super.dispose();
  }

  List<String> _linhas(String texto) => texto
      .split('\n')
      .map((s) => s.trim())
      .where((s) => s.isNotEmpty)
      .toList(growable: false);

  Future<void> _salvar() async {
    final l10n = CoreL10n.of(context);
    final funcoes = _funcoes.text
        .split(',')
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList(growable: false);
    final principal = _principal != null && funcoes.contains(_principal)
        ? _principal
        : null;
    setState(() {
      _salvando = true;
      _erro = null;
    });
    try {
      await salvarPessoa(
        baseDir: widget.baseDir,
        id: widget.pessoa?.id,
        nome: _nome.text,
        telefones: _linhas(_telefones.text),
        emails: _linhas(_emails.text),
        funcoes: funcoes,
        principal: principal,
        lider: _lider,
        administrador: _admin,
      );
      if (mounted) {
        Navigator.of(context).pop(true);
      }
    } on Object catch (erro) {
      if (mounted) {
        setState(() {
          _salvando = false;
          _erro = l10n.comumErro('$erro');
        });
      }
    }
  }

  Future<void> _escolherContato() async {
    final l10n = CoreL10n.of(context);
    try {
      final contato = await widget.escolherContato();
      if (contato == null || !mounted) return;
      setState(() {
        _nome.text = contato.nome;
        if (contato.telefones.isNotEmpty) {
          _telefones.text = contato.telefones.join('\n');
        }
        if (contato.emails.isNotEmpty) {
          _emails.text = contato.emails.join('\n');
        }
      });
    } on Object {
      if (!mounted) return;
      setState(() => _erro = l10n.comunidadeContatoIndisponivel);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = CoreL10n.of(context);
    final funcoes = _funcoes.text
        .split(',')
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toSet()
        .toList(growable: false);
    return AlertDialog(
      title: Text(
        widget.pessoa == null
            ? l10n.comunidadeAdicionarPessoa
            : l10n.comunidadeEditarPessoa,
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            TextField(
              controller: _nome,
              decoration: InputDecoration(labelText: l10n.comunidadeNome),
            ),
            TextField(
              controller: _telefones,
              maxLines: 2,
              decoration: InputDecoration(labelText: l10n.comunidadeTelefones),
            ),
            TextField(
              controller: _emails,
              maxLines: 2,
              decoration: InputDecoration(labelText: l10n.comunidadeEmails),
            ),
            TextField(
              controller: _funcoes,
              decoration: InputDecoration(labelText: l10n.comunidadeFuncoes),
              onChanged: (_) => setState(() {}),
            ),
            DropdownButtonFormField<String>(
              initialValue: funcoes.contains(_principal) ? _principal : null,
              decoration: InputDecoration(labelText: l10n.comunidadePrincipal),
              items: <DropdownMenuItem<String>>[
                for (final f in funcoes)
                  DropdownMenuItem(value: f, child: Text(f)),
              ],
              onChanged: (v) => setState(() => _principal = v),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(l10n.comunidadeLider),
              value: _lider,
              onChanged: (v) => setState(() => _lider = v),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(l10n.comunidadeAdministrador),
              value: _admin,
              onChanged: (v) => setState(() => _admin = v),
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: _salvando ? null : _escolherContato,
                icon: const Icon(Icons.contacts_outlined),
                label: Text(l10n.comunidadeEscolherContato),
              ),
            ),
            if (_erro != null)
              Text(
                _erro!,
                style: KentronType.labelSm.copyWith(color: KentronColors.error),
              ),
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: _salvando ? null : () => Navigator.of(context).pop(false),
          child: Text(l10n.comumCancelar),
        ),
        FilledButton(
          onPressed: _salvando ? null : _salvar,
          child: Text(l10n.comumSalvar),
        ),
      ],
    );
  }
}

class _DialogoFormacao extends StatefulWidget {
  const _DialogoFormacao({
    required this.baseDir,
    required this.formacao,
    required this.pessoas,
    required this.bandaPadrao,
  });
  final String baseDir;
  final Formacao? formacao;
  final List<Pessoa> pessoas;
  final String bandaPadrao;

  @override
  State<_DialogoFormacao> createState() => _DialogoFormacaoState();
}

class _DialogoFormacaoState extends State<_DialogoFormacao> {
  late final TextEditingController _nome;
  late final TextEditingController _banda;
  late final Set<String> _integrantes;
  bool _salvando = false;
  String? _erro;

  @override
  void initState() {
    super.initState();
    _nome = TextEditingController(text: widget.formacao?.nome ?? '');
    _banda = TextEditingController(
      text: widget.formacao?.bandaId ?? widget.bandaPadrao,
    );
    _integrantes = Set<String>.from(
      widget.formacao?.integrantes ?? const <String>[],
    );
  }

  @override
  void dispose() {
    _nome.dispose();
    _banda.dispose();
    super.dispose();
  }

  Future<void> _salvar() async {
    final l10n = CoreL10n.of(context);
    setState(() {
      _salvando = true;
      _erro = null;
    });
    try {
      await salvarFormacao(
        baseDir: widget.baseDir,
        id: widget.formacao?.id,
        bandaId: _banda.text,
        nome: _nome.text,
        integrantes: _integrantes.toList(growable: false),
      );
      if (mounted) {
        Navigator.of(context).pop(true);
      }
    } on Object catch (erro) {
      if (mounted) {
        setState(() {
          _salvando = false;
          _erro = l10n.comumErro('$erro');
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = CoreL10n.of(context);
    return AlertDialog(
      title: Text(
        widget.formacao == null
            ? l10n.comunidadeAdicionarFormacao
            : l10n.comunidadeEditarFormacao,
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            TextField(
              controller: _nome,
              decoration: InputDecoration(
                labelText: l10n.comunidadeNomeFormacao,
              ),
            ),
            TextField(
              controller: _banda,
              decoration: InputDecoration(labelText: l10n.comunidadeBanda),
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                l10n.comunidadeIntegrantes,
                style: KentronType.labelMd,
              ),
            ),
            for (final p in widget.pessoas)
              CheckboxListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                title: Text(p.nome),
                subtitle: p.funcoes.isEmpty ? null : Text(p.funcoes.join(', ')),
                value: _integrantes.contains(p.id),
                onChanged: (v) => setState(() {
                  if (v ?? false) {
                    _integrantes.add(p.id);
                  } else {
                    _integrantes.remove(p.id);
                  }
                }),
              ),
            if (_erro != null)
              Text(
                _erro!,
                style: KentronType.labelSm.copyWith(color: KentronColors.error),
              ),
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: _salvando ? null : () => Navigator.of(context).pop(false),
          child: Text(l10n.comumCancelar),
        ),
        FilledButton(
          onPressed: _salvando ? null : _salvar,
          child: Text(l10n.comumSalvar),
        ),
      ],
    );
  }
}
