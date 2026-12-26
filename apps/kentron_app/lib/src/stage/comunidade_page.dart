import 'dart:async';

import 'package:core_l10n/core_l10n.dart';
import 'package:flutter/foundation.dart';
import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:kentron_app/src/design/kentron_widgets.dart';
import 'package:kentron_app/src/rust/comunidade.dart';
import 'package:kentron_app/src/stage/banda_scope.dart';
import 'package:kentron_app/src/stage/bandas_no_app.dart';
import 'package:kentron_app/src/stage/biblioteca_dir.dart';
import 'package:kentron_app/src/stage/erro_do_nucleo.dart';
import 'package:kentron_app/src/stage/formacao_page.dart';
import 'package:kentron_app/src/stage/integracao_do_aparelho.dart';
import 'package:kentron_app/src/stage/pessoa_page.dart';
import 'package:material_ui/material_ui.dart';

/// Se o aparelho deixa escolher um contato (Android e iPhone).
bool get temContatosDoAparelho =>
    !kIsWeb &&
    (defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS);

/// Quem toca com a gente e as formações prontas (ADR-0067), só neste aparelho.
///
/// Um contato escolhido vira pessoa na hora; quem digita precisa só do nome.
class ComunidadePage extends StatefulWidget {
  const ComunidadePage({
    super.key,
    this.diretorioBase,
    this.escolherContato = escolherContatoDoAparelho,
    this.contatos,
  });

  final String? diretorioBase;
  final Future<ContatoDoAparelho?> Function() escolherContato;

  /// Se mostra “Trazer dos contatos”; sem dizer, vale o que o aparelho tem.
  final bool? contatos;

  @override
  State<ComunidadePage> createState() => _ComunidadePageState();
}

class _ComunidadePageState extends State<ComunidadePage>
    with SingleTickerProviderStateMixin {
  late final TabController _abas = TabController(length: 2, vsync: this)
    ..addListener(() => setState(() {}));
  ComunidadeVista? _vista;
  String? _erro;
  bool _trazendo = false;

  String get _dir => widget.diretorioBase ?? bibliotecaDir();

  @override
  void initState() {
    super.initState();
    unawaited(_carregar());
  }

  @override
  void dispose() {
    _abas.dispose();
    super.dispose();
  }

  Future<void> _carregar() async {
    try {
      final vista = await listarComunidade(baseDir: _dir);
      if (!mounted) return;
      setState(() {
        _vista = vista;
        _erro = null;
      });
    } on Object catch (erro) {
      if (mounted) setState(() => _erro = '$erro');
    }
  }

  void _avisar(String texto) => ScaffoldMessenger.of(
    context,
  ).showSnackBar(SnackBar(content: Text(texto)));

  Future<void> _trazerDosContatos() async {
    final l10n = CoreL10n.of(context);
    setState(() => _trazendo = true);
    try {
      final contato = await widget.escolherContato();
      if (contato == null || !mounted) return;
      final nome = contato.nome.trim();
      final repetido = _vista!.pessoas.any(
        (p) => p.nome.trim().toLowerCase() == nome.toLowerCase(),
      );
      if (repetido) return _avisar(l10n.comunidadeJaEsta(nome));
      final pessoa = await salvarPessoa(
        baseDir: _dir,
        nome: nome,
        telefones: contato.telefones,
        emails: contato.emails,
        funcoes: const <String>[],
        lider: false,
        administrador: false,
      );
      await _carregar();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(l10n.comunidadeEntrou(nome)),
          persist: false,
          action: SnackBarAction(
            label: l10n.comunidadeDizerOQueToca,
            onPressed: () {
              if (mounted) unawaited(_abrirPessoa(pessoa));
            },
          ),
        ),
      );
    } on UnsupportedError {
      if (mounted) _avisar(l10n.comunidadeContatoIndisponivel);
    } on Object catch (erro) {
      if (!mounted) return;
      avisarErro(
        ScaffoldMessenger.of(context),
        fraseDoNucleo(l10n, erro),
        erro,
      );
    } finally {
      if (mounted) setState(() => _trazendo = false);
    }
  }

  Future<void> _abrirPessoa([Pessoa? pessoa]) async {
    final vista = _vista!;
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => PessoaPage(
          diretorioBase: _dir,
          pessoa: pessoa,
          funcoesDaBanda: <String>{for (final p in vista.pessoas) ...p.funcoes},
          aparelhos: vista.dispositivos,
        ),
      ),
    );
    if (mounted) await _carregar();
  }

  Future<void> _abrirFormacao([Formacao? formacao]) async {
    final banda = BandaScope.leitura(context);
    final grupos = banda is BandasDaTela ? banda.grupos : null;
    final ativo = grupos?.where((g) => g.ativa).firstOrNull;
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => FormacaoPage(
          diretorioBase: _dir,
          formacao: formacao,
          pessoas: _vista!.pessoas,
          bandaId: formacao?.bandaId ?? ativo?.bandaId ?? 'local',
        ),
      ),
    );
    if (mounted) await _carregar();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = CoreL10n.of(context);
    final vista = _vista;
    final emPessoas = _abas.index == 0;
    return Scaffold(
      appBar: KentronAppBar(titulo: l10n.comunidadeTitulo),
      floatingActionButton: vista == null
          ? null
          : FloatingActionButton.extended(
              key: Key(
                emPessoas
                    ? 'comunidade-adicionar-pessoa'
                    : 'comunidade-adicionar-formacao',
              ),
              onPressed: () => emPessoas ? _abrirPessoa() : _abrirFormacao(),
              icon: Icon(emPessoas ? Icons.person_add_alt : Icons.group_add),
              label: Text(
                emPessoas
                    ? l10n.comunidadeNovaPessoa
                    : l10n.comunidadeNovaFormacao,
              ),
            ),
      body: vista == null
          ? _erro == null
                ? const Center(child: CircularProgressIndicator())
                : ListView(
                    padding: const EdgeInsets.all(16),
                    children: <Widget>[
                      AreaDeErro(
                        mensagem: fraseDoNucleo(l10n, _erro!),
                        detalheTecnico: _erro,
                        onTentarNovamente: _carregar,
                      ),
                    ],
                  )
          : Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: Column(
                  children: <Widget>[
                    TabBar(
                      controller: _abas,
                      tabs: <Widget>[
                        Tab(
                          text:
                              '${l10n.comunidadePessoas} · ${vista.pessoas.length}',
                        ),
                        Tab(
                          text:
                              '${l10n.comunidadeFormacoes} · ${vista.formacoes.length}',
                        ),
                      ],
                    ),
                    Expanded(
                      child: TabBarView(
                        controller: _abas,
                        children: <Widget>[
                          _pessoas(l10n, vista),
                          _formacoes(l10n, vista),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }

  /// Sobra embaixo para a última linha não ficar atrás do botão.
  static const EdgeInsets _margem = EdgeInsets.fromLTRB(16, 16, 16, 96);

  Widget _pessoas(CoreL10n l10n, ComunidadeVista vista) => ListView(
    padding: _margem,
    children: <Widget>[
      if (widget.contatos ?? temContatosDoAparelho) ...<Widget>[
        OutlinedButton.icon(
          key: const Key('comunidade-trazer-contatos'),
          onPressed: _trazendo ? null : _trazerDosContatos,
          icon: const Icon(Icons.contacts_outlined),
          label: Text(l10n.comunidadeTrazerDosContatos),
        ),
        const SizedBox(height: 16),
      ],
      if (vista.pessoas.isEmpty)
        Text(l10n.comunidadeSemPessoas, style: KentronType.bodyMd)
      else
        _lista(<Widget>[
          for (final pessoa in vista.pessoas)
            ListTile(
              key: Key('comunidade-pessoa-${pessoa.id}'),
              minTileHeight: 60,
              leading: InicialDaPessoa(pessoa.nome),
              title: Text(pessoa.nome, style: KentronType.bodyMd),
              subtitle: _linhaDe(l10n, pessoa),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _abrirPessoa(pessoa),
            ),
        ]),
    ],
  );

  /// O que a pessoa faz; telefone e e-mail ficam dentro dela.
  Widget? _linhaDe(CoreL10n l10n, Pessoa pessoa) {
    final partes = <String>[
      ?pessoa.principal,
      ...pessoa.funcoes.where((f) => f != pessoa.principal),
      if (pessoa.lider) l10n.comunidadeLider,
    ];
    return partes.isEmpty ? null : Text(partes.join(' · '));
  }

  Widget _formacoes(CoreL10n l10n, ComunidadeVista vista) {
    final nomes = <String, String>{for (final p in vista.pessoas) p.id: p.nome};
    return ListView(
      padding: _margem,
      children: <Widget>[
        if (vista.formacoes.isEmpty)
          Text(l10n.comunidadeSemFormacoes, style: KentronType.bodyMd)
        else
          _lista(<Widget>[
            for (final formacao in vista.formacoes)
              ListTile(
                key: Key('comunidade-formacao-${formacao.id}'),
                minTileHeight: 60,
                title: Text(formacao.nome, style: KentronType.bodyMd),
                subtitle: Text(
                  formacao.integrantes
                      .map((id) => nomes[id])
                      .whereType<String>()
                      .join(' · '),
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _abrirFormacao(formacao),
              ),
          ]),
      ],
    );
  }

  Widget _lista(List<Widget> linhas) => KentronCard(
    padding: EdgeInsets.zero,
    child: Material(
      type: MaterialType.transparency,
      child: Column(children: linhas),
    ),
  );
}

/// A inicial do nome num círculo: acha a pessoa na lista sem ler tudo.
class InicialDaPessoa extends StatelessWidget {
  const InicialDaPessoa(this.nome, {super.key});

  final String nome;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CircleAvatar(
      radius: 18,
      backgroundColor: KentronColors.surfaceContainerHigh,
      child: Text(
        nome.trim().isEmpty ? '' : nome.trim().characters.first.toUpperCase(),
        style: KentronType.bodyMd,
      ),
    ),
  );
}
