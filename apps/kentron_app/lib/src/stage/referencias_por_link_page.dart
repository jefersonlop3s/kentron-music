import 'dart:async';

import 'package:core_l10n/core_l10n.dart';
import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:kentron_app/src/design/kentron_widgets.dart';
import 'package:kentron_app/src/stage/erro_do_nucleo.dart';
import 'package:kentron_app/src/stage/identidade_do_link.dart';
import 'package:kentron_app/src/stage/links_de_audio.dart'
    show AbrirUrl, abrirUrlExterna;
import 'package:kentron_app/src/stage/referencias_de_musica.dart';
import 'package:material_ui/material_ui.dart';

/// **Referências por link** (E-007 B1, ADR-0013): cola um link de vídeo do
/// YouTube, a API oficial resolve a identidade (título, artista, duração e
/// versão) e a referência entra na playlist local. Nada de áudio é baixado.
class ReferenciasPorLinkPage extends StatefulWidget {
  const ReferenciasPorLinkPage({
    super.key,
    this.raiz,
    this.resolver = resolverIdentidadeDoLink,
    this.abrir = abrirUrlExterna,
    this.carregar = carregarReferencias,
    this.salvar = salvarReferencias,
  });

  /// Raiz de dados do app; `null` usa `raizDoApp()`. Injetável nos testes.
  final String? raiz;

  /// Resolvedor da identidade pela API oficial; injetável nos testes.
  final Future<IdentidadeDaObraPorLink> Function(String entrada) resolver;

  /// Abre o link fora do app; injetável nos testes.
  final AbrirUrl abrir;

  /// Persistência da playlist; injetável nos testes.
  final Future<List<ReferenciaDeMusica>> Function({String? raiz}) carregar;
  final Future<void> Function(
    List<ReferenciaDeMusica> referencias, {
    String? raiz,
  })
  salvar;

  @override
  State<ReferenciasPorLinkPage> createState() =>
      _ReferenciasPorLinkPageState();
}

class _ReferenciasPorLinkPageState extends State<ReferenciasPorLinkPage> {
  final TextEditingController _controleLink = TextEditingController();
  List<ReferenciaDeMusica> _referencias = <ReferenciaDeMusica>[];
  bool _carregando = true;
  bool _ocupado = false;
  String? _erroCarga;
  String? _erroAcao;

  @override
  void initState() {
    super.initState();
    _controleLink.addListener(() {
      if (mounted) setState(() {});
    });
    _carregar();
  }

  @override
  void dispose() {
    _controleLink.dispose();
    super.dispose();
  }

  Future<void> _carregar() async {
    setState(() {
      _carregando = true;
      _erroCarga = null;
    });
    try {
      final lista = await widget.carregar(raiz: widget.raiz);
      if (!mounted) return;
      setState(() {
        _referencias = lista;
        _carregando = false;
      });
    } on Object catch (erro) {
      if (!mounted) return;
      setState(() {
        _erroCarga = '$erro';
        _carregando = false;
      });
    }
  }

  Future<void> _adicionar() async {
    final entrada = _controleLink.text.trim();
    if (entrada.isEmpty || _ocupado) return;
    setState(() {
      _ocupado = true;
      _erroAcao = null;
    });
    try {
      final identidade = await widget.resolver(entrada);
      final nova = ReferenciaDeMusica.daIdentidade(identidade);
      final resultado = adicionarReferencia(_referencias, nova);
      await widget.salvar(resultado.lista, raiz: widget.raiz);
      if (!mounted) return;
      final l10n = CoreL10n.of(context);
      final mensageiro = ScaffoldMessenger.of(context);
      setState(() {
        _referencias = resultado.lista;
        _ocupado = false;
      });
      _controleLink.clear();
      mensageiro
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            duration: const Duration(seconds: 8),
            content: Text(
              resultado.jaExistia
                  ? l10n.referenciasJaExistia
                  : l10n.referenciasAdicionada(nova.titulo, nova.artista),
            ),
          ),
        );
    } on Object catch (erro) {
      if (!mounted) return;
      setState(() {
        _erroAcao = erro is ErroDeLink ? erro.mensagem : '$erro';
        _ocupado = false;
      });
    }
  }

  Future<void> _persistir(
    List<ReferenciaDeMusica> novaLista, {
    required String? erro,
  }) async {
    setState(() => _ocupado = true);
    try {
      await widget.salvar(novaLista, raiz: widget.raiz);
      if (!mounted) return;
      setState(() {
        _referencias = novaLista;
        _ocupado = false;
        _erroAcao = null;
      });
    } on Object catch (e) {
      if (!mounted) return;
      final l10n = CoreL10n.of(context);
      setState(() => _ocupado = false);
      avisarErro(
        ScaffoldMessenger.of(context),
        erro ?? l10n.referenciasErroSalvar,
        e,
      );
    }
  }

  Future<void> _remover(int indice) async {
    if (_ocupado || indice < 0 || indice >= _referencias.length) return;
    final retirada = _referencias[indice];
    final antes = <ReferenciaDeMusica>[..._referencias];
    final depois = removerReferencia(antes, retirada.chave);
    await _persistir(depois, erro: null);
    if (!mounted || _referencias.length != depois.length) return;
    final l10n = CoreL10n.of(context);
    final mensageiro = ScaffoldMessenger.of(context);
    mensageiro
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 10),
          content: Text(l10n.referenciasRemovida),
          action: SnackBarAction(
            label: l10n.comumDesfazer,
            onPressed: () => unawaited(_reinserir(indice, retirada)),
          ),
        ),
      );
  }

  Future<void> _reinserir(int indice, ReferenciaDeMusica referencia) async {
    if (!mounted || _ocupado) return;
    final antes = <ReferenciaDeMusica>[..._referencias];
    final nova = <ReferenciaDeMusica>[...antes];
    nova.insert(indice.clamp(0, nova.length), referencia);
    await _persistir(nova, erro: null);
  }

  Future<void> _mover(int indice, int passo) async {
    if (_ocupado || indice < 0 || indice >= _referencias.length) return;
    final atual = _referencias[indice];
    final depois = moverReferencia(_referencias, atual.chave, passo);
    if (_mesmaOrdem(depois, _referencias)) return;
    await _persistir(depois, erro: null);
  }

  Future<void> _abrir(ReferenciaDeMusica referencia) async {
    final abriu = await widget.abrir(referencia.urlCanonica);
    if (!abriu && mounted) {
      final l10n = CoreL10n.of(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.ouvirAbrirFalhou)),
      );
    }
  }

  bool _mesmaOrdem(List<ReferenciaDeMusica> a, List<ReferenciaDeMusica> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i].chave != b[i].chave) return false;
    }
    return true;
  }

  String _duracao(int segundos) {
    final h = segundos ~/ 3600;
    final m = (segundos % 3600) ~/ 60;
    final s = segundos % 60;
    final ss = s.toString().padLeft(2, '0');
    if (h > 0) {
      return '$h:${m.toString().padLeft(2, '0')}:$ss';
    }
    return '$m:$ss';
  }

  PopupMenuButton<String> _menuDaReferencia(
    int indice,
    CoreL10n l10n,
  ) {
    final referencia = _referencias[indice];
    return PopupMenuButton<String>(
      key: Key('referencias-menu-${referencia.chave}'),
      tooltip: l10n.libraryColActions,
      enabled: !_ocupado,
      onSelected: (acao) {
        switch (acao) {
          case 'abrir':
            unawaited(_abrir(referencia));
          case 'cima':
            unawaited(_mover(indice, -1));
          case 'baixo':
            unawaited(_mover(indice, 1));
          case 'remover':
            unawaited(_remover(indice));
        }
      },
      itemBuilder: (context) => <PopupMenuEntry<String>>[
        PopupMenuItem<String>(
          value: 'abrir',
          child: ListTile(
            leading: const Icon(Icons.open_in_new),
            title: Text(l10n.referenciasAbrir),
          ),
        ),
        if (indice > 0)
          PopupMenuItem<String>(
            value: 'cima',
            child: ListTile(
              leading: const Icon(Icons.arrow_upward),
              title: Text(l10n.referenciasMoverCima),
            ),
          ),
        if (indice < _referencias.length - 1)
          PopupMenuItem<String>(
            value: 'baixo',
            child: ListTile(
              leading: const Icon(Icons.arrow_downward),
              title: Text(l10n.referenciasMoverBaixo),
            ),
          ),
        PopupMenuItem<String>(
          value: 'remover',
          child: ListTile(
            leading: const Icon(Icons.delete_outline),
            title: Text(l10n.referenciasRemover),
          ),
        ),
      ],
    );
  }

  Widget _itemDaReferencia(int indice, CoreL10n l10n) {
    final referencia = _referencias[indice];
    final detalhes = <String>[
      if (referencia.artista.trim().isNotEmpty) referencia.artista,
      _duracao(referencia.duracaoSegundos),
      if (referencia.versao case final versao?) versao,
    ].join(' · ');
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: KentronCard(
        padding: EdgeInsets.zero,
        child: Material(
          type: MaterialType.transparency,
          child: ListTile(
            key: Key('referencias-item-${referencia.chave}'),
            leading: const Icon(Icons.music_note),
            title: Text(referencia.titulo, style: KentronType.titleMd),
            subtitle: Text(detalhes, style: KentronType.bodyMd),
            onTap: _ocupado ? null : () => unawaited(_abrir(referencia)),
            trailing: _menuDaReferencia(indice, l10n),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = CoreL10n.of(context);
    return Scaffold(
      appBar: AppBar(title: NomeDaTela(l10n.referenciasTitulo)),
      body: _carregando
          ? const Center(child: CircularProgressIndicator())
          : _erroCarga != null
          ? ListView(
              padding: const EdgeInsets.all(16),
              children: <Widget>[
                AreaDeErro(
                  mensagem: l10n.referenciasErroCarregar,
                  detalheTecnico: _erroCarga,
                  onTentarNovamente: _carregar,
                ),
              ],
            )
          : SafeArea(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: <Widget>[
                  Text(l10n.referenciasAjuda, style: KentronType.bodyMd),
                  const SizedBox(height: 12),
                  TextField(
                    key: const Key('referencias-campo'),
                    controller: _controleLink,
                    enabled: !_ocupado,
                    keyboardType: TextInputType.url,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => unawaited(_adicionar()),
                    decoration: InputDecoration(
                      labelText: l10n.referenciasCampo,
                      hintText: l10n.linksDicaYoutube,
                    ),
                  ),
                  const SizedBox(height: 8),
                  FilledButton.icon(
                    key: const Key('referencias-adicionar'),
                    onPressed: _ocupado || _controleLink.text.trim().isEmpty
                        ? null
                        : _adicionar,
                    icon: const Icon(Icons.add_link),
                    label: Text(
                      _ocupado
                          ? l10n.referenciasResolvendo
                          : l10n.referenciasAdicionar,
                    ),
                  ),
                  if (_ocupado) const LinearProgressIndicator(),
                  if (_erroAcao != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: FraseDeErro(
                        l10n.referenciasErroResolver,
                        key: const Key('referencias-erro'),
                        detalhe: _erroAcao!,
                      ),
                    ),
                  const SizedBox(height: 20),
                  if (_referencias.isEmpty)
                    Text(
                      l10n.referenciasVazia,
                      key: const Key('referencias-vazia'),
                      style: KentronType.bodyMd,
                    )
                  else
                    for (var i = 0; i < _referencias.length; i++)
                      _itemDaReferencia(i, l10n),
                ],
              ),
            ),
    );
  }
}
