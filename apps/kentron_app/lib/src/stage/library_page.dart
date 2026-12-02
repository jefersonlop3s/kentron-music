import 'package:core_l10n/core_l10n.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/agenda_page.dart';
import 'package:kentron_app/src/stage/audio_import_page.dart';
import 'package:kentron_app/src/stage/biblioteca_dir.dart';
import 'package:kentron_app/src/stage/gravacao_da_obra.dart';
import 'package:kentron_app/src/stage/menu_principal.dart';
import 'package:kentron_app/src/stage/song_reader_page.dart';
import 'package:material_ui/material_ui.dart';

// `bibliotecaDir()`/`inicializarBibliotecaDir()` vivem em `biblioteca_dir.dart`;
// o `export` mantém funcionando quem já importava esta tela por causa deles.
export 'package:kentron_app/src/stage/biblioteca_dir.dart';

/// Tela da biblioteca local: lista as cifras salvas e permite abri-las.
class LibraryPage extends StatefulWidget {
  const LibraryPage({super.key});

  @override
  State<LibraryPage> createState() => _LibraryPageState();
}

class _LibraryPageState extends State<LibraryPage> {
  List<SongSummary> _musicas = <SongSummary>[];
  bool _carregando = true;
  String? _erro;

  @override
  void initState() {
    super.initState();
    _recarregar();
  }

  Future<void> _recarregar() async {
    setState(() { _carregando = true; _erro = null; });
    try {
      final musicas = await listarBiblioteca(baseDir: bibliotecaDir());
      if (!mounted) return;
      setState(() { _musicas = musicas; _carregando = false; });
    } on Object catch (e) {
      if (!mounted) return;
      setState(() { _musicas = <SongSummary>[]; _carregando = false; _erro = e.toString(); });
    }
  }

  Future<void> _adicionarCifra() async {
    final chordpro = await _mostrarDialogoDeEntrada();
    if (chordpro == null || chordpro.trim().isEmpty) return;
    try {
      final resumo = await parseSong(input: chordpro);
      final id = resumo.title.isNotEmpty
          ? resumo.title.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-')
          : 'cifra-${DateTime.now().millisecondsSinceEpoch}';
      await salvarNaBiblioteca(baseDir: bibliotecaDir(), id: id, chordpro: chordpro);
      await _recarregar();
    } on Object catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Erro: $e')));
    }
  }

  Future<String?> _mostrarDialogoDeEntrada() {
    final controller = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Adicionar cifra'),
        content: SizedBox(
          width: double.maxFinite,
          child: TextField(
            controller: controller,
            maxLines: 10,
            decoration: const InputDecoration(
              hintText: 'Cole o ChordPro aqui...\n{title: Nome}\n{key: C}\n\n[Verse]\n[C]Letra...',
              border: OutlineInputBorder(),
            ),
          ),
        ),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.of(context).pop(controller.text), child: const Text('Salvar')),
        ],
      ),
    );
  }

  /// Anexa um áudio à versão (o bundle) — ADR-0025. Abre a importação com o
  /// contexto da versão; ao voltar, recarrega para o badge refletir o vínculo.
  Future<void> _anexarAudio(int indice) async {
    if (indice >= _musicas.length) return;
    final id = _musicas[indice].id;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => AudioImportPage(versaoId: id)),
    );
    await _recarregar();
  }

  /// Reabre o **Estudo** de uma obra com gravação — o caminho que faltava para o
  /// import sobreviver a fechar o app.
  Future<void> _abrirEstudo(SongSummary obra) async {
    await abrirEstudoDaObra(context, id: obra.id, titulo: obra.title);
    await _recarregar();
  }

  /// Gera a cifra de uma obra que só tem gravação, usando a análise já salva
  /// (chave = hash da entrada). É o caminho para as obras importadas **antes** de
  /// o import passar a salvar a notação.
  Future<void> _gerarCifra(SongSummary obra) async {
    final l10n = CoreL10n.of(context);
    final mensageiro = ScaffoldMessenger.of(context);
    try {
      final gravacao = await gravacaoDaObra(obra.id);
      if (gravacao == null) {
        mensageiro.showSnackBar(SnackBar(content: Text(l10n.estudoSemGravacao)));
        return;
      }
      final salva = await lerAnalise(
        baseDir: bibliotecaDir(),
        hash: gravacao.hash,
      );
      if (salva == null) {
        mensageiro.showSnackBar(SnackBar(content: Text(l10n.obraSemAnalise)));
        return;
      }
      await salvarCifraDaAnalise(
        baseDir: bibliotecaDir(),
        id: obra.id,
        resumo: salva.resumo,
      );
      await _recarregar();
      mensageiro.showSnackBar(SnackBar(content: Text(l10n.obraCifraGerada)));
    } on Object catch (erro) {
      if (!mounted) return;
      mensageiro.showSnackBar(
        SnackBar(content: Text('${l10n.obraCifraFalhou}: $erro')),
      );
    }
  }

  Future<void> _editarDados(SongSummary obra) async {
    final l10n = CoreL10n.of(context);
    final DadosDaObra dados;
    try {
      dados = await carregarDadosDaObra(obra.id);
    } on Object catch (erro) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('$erro')));
      return;
    }
    if (!mounted) return;
    final titulo = TextEditingController(text: dados.titulo);
    final artista = TextEditingController(text: dados.artista ?? '');
    final album = TextEditingController(text: dados.album ?? '');
    final ano = TextEditingController(text: dados.ano?.toString() ?? '');
    final salvar = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.obraEditarDados),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            TextField(
              controller: titulo,
              autofocus: true,
              decoration: InputDecoration(labelText: l10n.obraTitulo),
            ),
            TextField(
              controller: artista,
              decoration: InputDecoration(labelText: l10n.obraCampoArtista),
            ),
            TextField(
              controller: album,
              decoration: InputDecoration(labelText: l10n.obraCampoAlbum),
            ),
            TextField(
              controller: ano,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(labelText: l10n.obraCampoAno),
            ),
          ],
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.acaoCancelar),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.acaoSalvar),
          ),
        ],
      ),
    );
    if (salvar != true || !mounted) return;
    try {
      await editarDadosDaObra(
        obra.id,
        titulo: titulo.text,
        artista: artista.text,
        album: album.text,
        ano: int.tryParse(ano.text.trim()),
      );
      await _recarregar();
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.obraDadosSalvos)));
    } on Object catch (erro) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('$erro')));
    }
  }

  Future<void> _relocalizar(SongSummary obra) async {
    final l10n = CoreL10n.of(context);
    final caminho = await escolherAudioParaRelocalizar();
    if (caminho == null) return;
    try {
      await relocalizarGravacaoDaObra(obra.id, caminho);
      await _recarregar();
    } on Object catch (erro) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${l10n.estudoRelocalizarFalhou}: $erro')),
      );
    }
  }

  Future<void> _removerCifra(String id) async {
    try {
      await removerDaBiblioteca(baseDir: bibliotecaDir(), id: id);
      await _recarregar();
    } on Object catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Erro: $e')));
    }
  }

  void _abrirModoPalco(int indice) {
    if (indice >= _musicas.length) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SongReaderPage(
          input: '',
          biblioteca: _musicas,
          indiceNaBiblioteca: indice,
          diretorioBase: bibliotecaDir(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final CoreL10n l10n = CoreL10n.of(context);
    return Scaffold(
      drawer: const MenuPrincipal(telaAtual: TelaPrincipal.biblioteca),
      appBar: AppBar(
        title: Text(l10n.navLibrary),
        actions: <Widget>[
          IconButton(
            tooltip: l10n.navAgenda,
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const AgendaPage()),
            ),
            icon: const Icon(Icons.event_note),
          ),
          IconButton(tooltip: 'Adicionar cifra', onPressed: _adicionarCifra, icon: const Icon(Icons.add)),
          IconButton(tooltip: 'Recarregar', onPressed: _recarregar, icon: const Icon(Icons.refresh)),
        ],
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_carregando) return const Center(child: CircularProgressIndicator());

    if (_erro != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const Icon(Icons.error_outline, size: 48),
              const SizedBox(height: 12),
              const Text('Não foi possível carregar a biblioteca.', textAlign: TextAlign.center),
              const SizedBox(height: 8),
              Text(_erro!, style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant), textAlign: TextAlign.center),
              const SizedBox(height: 16),
              FilledButton(onPressed: _recarregar, child: const Text('Tentar novamente')),
            ],
          ),
        ),
      );
    }

    if (_musicas.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const Icon(Icons.library_music, size: 64),
              const SizedBox(height: 16),
              Text('Nenhuma cifra na biblioteca.', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 8),
              const Text('Adicione cifras colando texto ChordPro.', textAlign: TextAlign.center),
              const SizedBox(height: 24),
              FilledButton.icon(onPressed: _adicionarCifra, icon: const Icon(Icons.add), label: const Text('Adicionar cifra')),
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _recarregar,
      child: ListView.builder(
        itemCount: _musicas.length,
        itemBuilder: (context, indice) {
          final musica = _musicas[indice];
          final tom = musica.key ?? '?';
          final l10n = CoreL10n.of(context);
          // Obra **só com gravação** não abre cifra vazia: vai direto ao Estudo.
          final soGravacao = musica.sections == 0 && musica.temGravacao;
          return ListTile(
            onTap: soGravacao
                ? () => _abrirEstudo(musica)
                : () => _abrirModoPalco(indice),
            leading: Icon(musica.temGravacao ? Icons.album : Icons.music_note),
            title: Row(
              children: <Widget>[
                Flexible(
                  child: Text(
                    musica.title.isNotEmpty ? musica.title : '(sem título)',
                  ),
                ),
                // O badge "tem áudio" (ADR-0025): a versão tem uma gravação anexada.
                if (musica.temGravacao) ...<Widget>[
                  const SizedBox(width: 8),
                  Chip(
                    visualDensity: VisualDensity.compact,
                    avatar: const Icon(Icons.graphic_eq, size: 16),
                    label: Text(l10n.libraryHasAudio),
                  ),
                ],
              ],
            ),
            subtitle: Text(
              musica.sections == 0
                  ? '${l10n.obraSemNotacao} · tom $tom'
                  : '${musica.interprete ?? musica.artist ?? 'sem artista'} · tom $tom · ${musica.sections} seção(ões)',
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                IconButton(
                  icon: const Icon(Icons.audio_file_outlined),
                  tooltip: l10n.libraryAttachAudio,
                  onPressed: () => _anexarAudio(indice),
                ),
                PopupMenuButton<String>(
                  tooltip: l10n.navLibrary,
                  onSelected: (acao) {
                    switch (acao) {
                      case 'estudo':
                        _abrirEstudo(musica);
                      case 'palco':
                        _abrirModoPalco(indice);
                      case 'cifra':
                        _gerarCifra(musica);
                      case 'renomear':
                        _editarDados(musica);
                      case 'relocalizar':
                        _relocalizar(musica);
                      case 'remover':
                        _removerCifra(musica.id);
                    }
                  },
                  itemBuilder: (context) => <PopupMenuEntry<String>>[
                    if (musica.temGravacao)
                      PopupMenuItem<String>(
                        value: 'estudo',
                        child: ListTile(
                          leading: const Icon(Icons.graphic_eq),
                          title: Text(l10n.obraAbrirEstudo),
                        ),
                      ),
                    if (musica.temGravacao && musica.sections == 0)
                      PopupMenuItem<String>(
                        value: 'cifra',
                        child: ListTile(
                          leading: const Icon(Icons.auto_awesome_outlined),
                          title: Text(l10n.obraGerarCifra),
                        ),
                      ),
                    if (musica.temGravacao)
                      PopupMenuItem<String>(
                        value: 'relocalizar',
                        child: ListTile(
                          leading: const Icon(Icons.drive_file_move_outline),
                          title: Text(l10n.obraRelocalizar),
                        ),
                      ),
                    if (musica.sections > 0)
                      PopupMenuItem<String>(
                        value: 'palco',
                        child: ListTile(
                          leading: const Icon(Icons.visibility),
                          title: Text(l10n.agendaOpenInStage),
                        ),
                      ),
                    PopupMenuItem<String>(
                      value: 'renomear',
                      child: ListTile(
                        leading: const Icon(Icons.edit_outlined),
                        title: Text(l10n.obraEditarDados),
                      ),
                    ),
                    PopupMenuItem<String>(
                      value: 'remover',
                      child: ListTile(
                        leading: const Icon(Icons.delete_outline),
                        title: Text(l10n.obraRemover),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Lê uma cifra da biblioteca pelo índice na lista.
Future<String> carregarCifraDaBiblioteca({required String baseDir, required String id}) =>
    carregarDaBiblioteca(baseDir: baseDir, id: id);