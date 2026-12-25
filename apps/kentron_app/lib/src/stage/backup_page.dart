import 'dart:async';
import 'dart:io';

import 'package:core_l10n/core_l10n.dart';
import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:kentron_app/src/design/kentron_widgets.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/backup_arquivo.dart';
import 'package:kentron_app/src/stage/backup_selecao.dart';
import 'package:kentron_app/src/stage/biblioteca_dir.dart';
import 'package:kentron_app/src/stage/erro_do_nucleo.dart';
import 'package:material_ui/material_ui.dart';

/// A tela de **Backup** e **Restaurar** (ADR-0034).
///
/// O nome é o que a ADR exige: só "Backup" e "Restaurar" — nunca "compartilhar"
/// ou "exportar acervo", para a cópia dos dados do próprio usuário não ser lida
/// como redistribuição.
///
/// O arquivo é gerado em `<raiz do app>/backups/`, com data no nome (não
/// sobrescreve o anterior). A restauração lista essa pasta **e** deixa escolher
/// um `.zip` local pelo seletor do sistema; a prévia mostra o que entra, o que
/// já é igual, o que conflita e **quais itens** restaurar (parcial ou todos)
/// **antes** de escrever.
class BackupPage extends StatefulWidget {
  const BackupPage({
    super.key,
    this.selecionar = backupSelecionar,
    this.criar = backupCriar,
    this.conferir = backupConferir,
    this.aplicar = backupAplicar,
    this.excluir = excluirStem,
    this.escolherArquivo = escolherArquivoDeBackupPadrao,
    this.salvarCopia = salvarCopiaDeBackupPadrao,
    this.dirDaBiblioteca,
    this.pastaDeBackups,
    this.focarRestaurar = false,
  });

  /// As quatro operações do núcleo — injetáveis para o teste da tela ser
  /// hermético (o disco e a ponte são provados no `bridge_test`).
  final Future<List<ItemDeBackupVisto>> Function({required String baseDir})
  selecionar;
  final Future<ResumoDoBackupVisto> Function({
    required String baseDir,
    required String destino,
    required List<String> marcados,
  })
  criar;
  final Future<PreviaDaRestauracaoVista> Function({
    required String baseDir,
    required String arquivo,
  })
  conferir;
  final Future<ResultadoDaRestauracaoVisto> Function({
    required String baseDir,
    required String arquivo,
    List<String>? selecionar,
    required List<String> substituir,
  })
  aplicar;

  /// Apaga um stem guardado pelo caminho relativo do catálogo (`stems/<hash>`).
  final Future<bool> Function({
    required String baseDir,
    required String caminho,
  })
  excluir;

  /// Escolha de um `.zip` local (Downloads, Drive, outro aparelho).
  final EscolherArquivoDeBackup escolherArquivo;

  /// Salva uma cópia do backup fora da pasta privada do app.
  final SalvarCopiaDeBackup salvarCopia;

  /// Fixos no teste; no app vêm do diretório real.
  final String? dirDaBiblioteca;
  final String? pastaDeBackups;

  /// Abre a tela já na seção **Restaurar** (entrada própria em Ajustes): a
  /// lista de obras de backup fica abaixo, em vez de esconder a restauração.
  final bool focarRestaurar;

  @override
  State<BackupPage> createState() => _BackupPageState();
}

class _BackupPageState extends State<BackupPage> {
  bool _carregando = true;
  String? _erroAoListar;
  List<ItemDeBackupVisto> _itens = <ItemDeBackupVisto>[];
  final Set<String> _marcados = <String>{};
  bool _gerando = false;

  /// O backup que acabou de ser feito, e para onde a cópia dele foi. Sem
  /// destino, a tela diz que ele está só neste aparelho.
  File? _gerado;
  DestinoDaCopia? _destinoDoGerado;
  bool _salvando = false;
  final GlobalKey _chaveGerado = GlobalKey();
  final Set<String> _excluindo = <String>{};

  List<File> _arquivos = <File>[];
  String? _arquivoEscolhido;
  PreviaDaRestauracaoVista? _previa;
  final Set<String> _substituir = <String>{};
  final Set<String> _itensSelecionados = <String>{};
  bool _aplicando = false;
  bool _conferindo = false;
  String? _conferindoArquivo;
  final GlobalKey _chavePrevia = GlobalKey();

  String get _pastaDeBackups =>
      widget.pastaDeBackups ?? '${raizDoApp()}/backups';

  String get _dirDaBiblioteca => widget.dirDaBiblioteca ?? bibliotecaDir();

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  Future<void> _carregar() async {
    setState(() {
      _carregando = true;
      _erroAoListar = null;
    });
    final base = _dirDaBiblioteca;
    List<ItemDeBackupVisto> itens;
    try {
      // Biblioteca que ainda não existe não é erro na tela: é "nada para
      // incluir". O núcleo recusa listar diretório ausente de propósito.
      itens = Directory(base).existsSync()
          ? await widget.selecionar(baseDir: base)
          : <ItemDeBackupVisto>[];
    } on Object catch (erro) {
      if (!mounted) return;
      setState(() {
        _carregando = false;
        _erroAoListar = '$erro';
      });
      return;
    }
    if (!mounted) return;
    setState(() {
      _carregando = false;
      _itens = itens;
      _marcados
        ..clear()
        ..addAll(selecaoPadrao(itens));
    });
    await _listarArquivos();
  }

  Future<void> _listarArquivos() async {
    final pasta = Directory(_pastaDeBackups);
    final arquivos = <File>[];
    if (pasta.existsSync()) {
      for (final entidade in pasta.listSync()) {
        if (entidade is File && entidade.path.toLowerCase().endsWith('.zip')) {
          arquivos.add(entidade);
        }
      }
    }
    arquivos.sort((a, b) => b.path.compareTo(a.path));
    if (!mounted) return;
    setState(() => _arquivos = arquivos);
  }

  Future<void> _gerar() async {
    if (_gerando) return;
    final l10n = CoreL10n.of(context);
    final mensageiro = ScaffoldMessenger.of(context);
    setState(() => _gerando = true);
    final destino = '$_pastaDeBackups/${nomeDoBackup(DateTime.now())}';
    try {
      Directory(_pastaDeBackups).createSync(recursive: true);
      await widget.criar(
        baseDir: _dirDaBiblioteca,
        destino: destino,
        marcados: _marcados.toList(),
      );
      await _listarArquivos();
    } on Object catch (erro) {
      if (!mounted) return;
      mensageiro.showSnackBar(
        SnackBar(
          content: Text('${l10n.backupFalhou} $erro'),
          backgroundColor: KentronColors.errorContainer,
        ),
      );
      return;
    } finally {
      if (mounted) setState(() => _gerando = false);
    }
    if (!mounted) return;
    // A pasta de backups é do app: some com o aparelho ou com a desinstalação.
    // Por isso o backup só termina quando a pessoa diz onde guardar.
    setState(() {
      _gerado = File(destino);
      _destinoDoGerado = null;
    });
    _revelar(_chaveGerado);
    await _salvarCopia(File(destino));
  }

  /// Rola até o cartão que acabou de aparecer — no aparelho ele nasce fora da
  /// parte visível e sem isto o toque parecia não ter efeito.
  void _revelar(GlobalKey chave) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final ctx = chave.currentContext;
      if (ctx == null) return;
      unawaited(
        Scrollable.ensureVisible(
          ctx,
          alignment: 0.05,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        ),
      );
    });
  }

  Future<void> _conferir(File arquivo) async {
    if (_conferindo || _aplicando) return;
    final l10n = CoreL10n.of(context);
    final mensageiro = ScaffoldMessenger.of(context);
    setState(() {
      _conferindo = true;
      _conferindoArquivo = arquivo.path;
      _previa = null;
      _arquivoEscolhido = null;
      _substituir.clear();
      _itensSelecionados.clear();
    });
    try {
      final previa = await widget.conferir(
        baseDir: _dirDaBiblioteca,
        arquivo: arquivo.path,
      );
      if (!mounted) return;
      setState(() {
        _arquivoEscolhido = arquivo.path;
        _previa = previa;
        _substituir.clear();
        _itensSelecionados
          ..clear()
          ..addAll(previa.itens.map((item) => item.chave));
      });
      _revelar(_chavePrevia);
    } on Object catch (erro) {
      if (!mounted) return;
      mensageiro.showSnackBar(
        SnackBar(
          content: Text('${l10n.backupConferirFalhou} $erro'),
          backgroundColor: KentronColors.errorContainer,
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _conferindo = false;
          _conferindoArquivo = null;
        });
      }
    }
  }

  Future<void> _aplicar() async {
    final previa = _previa;
    final arquivo = _arquivoEscolhido;
    if (_aplicando ||
        previa == null ||
        arquivo == null ||
        !previa.podeAplicar ||
        _itensSelecionados.isEmpty) {
      return;
    }
    final l10n = CoreL10n.of(context);
    final mensageiro = ScaffoldMessenger.of(context);
    final selecionar = previa.itens
        .where((item) => _itensSelecionados.contains(item.chave))
        .map((item) => item.chave)
        .toList();
    final caminhosSelecionados = _caminhosSelecionados(previa);
    final substituir = _substituir
        .where(caminhosSelecionados.contains)
        .toList();
    setState(() => _aplicando = true);
    try {
      final r = await widget.aplicar(
        baseDir: _dirDaBiblioteca,
        arquivo: arquivo,
        selecionar: selecionar,
        substituir: substituir,
      );
      final partes = <String>[l10n.backupRestaurado(r.escritos.length)];
      if (r.religados.isNotEmpty) {
        partes.add(l10n.backupReligados(r.religados.length));
      }
      if (r.naoReligados.isNotEmpty) {
        partes.add(l10n.backupNaoReligados(r.naoReligados.length));
      }
      // O que o app não abre fica de fora e é dito: calar aqui seria deixar o
      // músico achar que a obra voltou (ADR-0040, N-22).
      if (r.recusadas.isNotEmpty) {
        partes.add(l10n.backupObrasRecusadasDepois(r.recusadas.length));
      }
      if (r.foraDoIndice.isNotEmpty) {
        partes.add(l10n.backupForaDoIndice(r.foraDoIndice.length));
      }
      final avisoLongo = r.recusadas.isNotEmpty || r.foraDoIndice.isNotEmpty;
      mensageiro.showSnackBar(
        SnackBar(
          content: Text(partes.join(' ')),
          duration: Duration(seconds: avisoLongo ? 15 : 4),
        ),
      );
      if (!mounted) return;
      setState(() {
        _previa = null;
        _arquivoEscolhido = null;
        _substituir.clear();
        _itensSelecionados.clear();
      });
      await _carregar();
    } on Object catch (erro) {
      if (!mounted) return;
      mensageiro.showSnackBar(
        SnackBar(
          content: Text('${l10n.backupRestaurarFalhou} $erro'),
          backgroundColor: KentronColors.errorContainer,
        ),
      );
    } finally {
      if (mounted) setState(() => _aplicando = false);
    }
  }

  /// Todos os caminhos do manifesto cobertos pelos itens marcados na prévia.
  Set<String> _caminhosSelecionados(PreviaDaRestauracaoVista previa) => <String>{
    for (final item in previa.itens)
      if (_itensSelecionados.contains(item.chave)) ...item.caminhos,
  };

  /// Escolhe um `.zip` local fora da lista interna e o confere como qualquer
  /// backup: a prévia é obrigatória antes de restaurar.
  Future<void> _escolherArquivoLocal() async {
    if (_conferindo || _aplicando) return;
    final l10n = CoreL10n.of(context);
    final mensageiro = ScaffoldMessenger.of(context);
    String? caminho;
    try {
      caminho = await widget.escolherArquivo();
    } on Object catch (erro) {
      if (!mounted) return;
      mensageiro.showSnackBar(
        SnackBar(
          content: Text('${l10n.backupConferirFalhou} $erro'),
          backgroundColor: KentronColors.errorContainer,
        ),
      );
      return;
    }
    if (caminho == null || caminho.isEmpty || !mounted) return;
    await _conferir(File(caminho));
  }

  /// Salva uma cópia do backup fora da pasta privada do app (diálogo no
  /// desktop, folha do sistema no celular).
  Future<void> _salvarCopia(File arquivo) async {
    if (_conferindo || _aplicando || _salvando) return;
    final l10n = CoreL10n.of(context);
    final mensageiro = ScaffoldMessenger.of(context);
    final nome = arquivo.path.split(Platform.pathSeparator).last;
    setState(() => _salvando = true);
    try {
      final destino = await widget.salvarCopia(
        arquivo: arquivo.path,
        nome: nome,
      );
      if (!mounted || destino == null) return;
      if (arquivo.path == _gerado?.path) {
        setState(() => _destinoDoGerado = destino);
      } else {
        mensageiro.showSnackBar(
          SnackBar(content: Text(_ondeFicou(l10n, destino))),
        );
      }
    } on Object catch (erro) {
      if (!mounted) return;
      mensageiro.showSnackBar(
        SnackBar(
          content: Text('${l10n.backupSalvarCopiaFalhou} $erro'),
          backgroundColor: KentronColors.errorContainer,
        ),
      );
    } finally {
      if (mounted) setState(() => _salvando = false);
    }
  }

  String _ondeFicou(CoreL10n l10n, DestinoDaCopia destino) =>
      switch (destino.caminho) {
        final caminho? => l10n.backupCopiaSalva(caminho),
        null => l10n.backupCopiaEntregue,
      };

  /// O fim do backup: onde ele está agora e, se ainda não saiu do app, o botão
  /// que o leva para fora.
  Widget _cartaoDoGerado(CoreL10n l10n, File gerado) {
    final destino = _destinoDoGerado;
    final saiu = destino != null;
    return Padding(
      key: _chaveGerado,
      padding: const EdgeInsets.only(top: 12),
      child: Semantics(
        liveRegion: true,
        child: KentronCard(
          key: const Key('backup-gerado'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Icon(
                    saiu
                        ? Icons.check_circle_outline
                        : Icons.warning_amber_rounded,
                    color: saiu ? KentronColors.primary : KentronColors.error,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          saiu ? l10n.backupPronto : l10n.backupSoAqui,
                          style: KentronType.labelMd,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          saiu
                              ? _ondeFicou(l10n, destino)
                              : l10n.backupSoAquiCorpo,
                          style: KentronType.bodyMd.copyWith(
                            color: KentronColors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (!saiu) ...<Widget>[
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    key: const Key('backup-salvar-em'),
                    onPressed: _salvando || _conferindo || _aplicando
                        ? null
                        : () => _salvarCopia(gerado),
                    icon: const Icon(Icons.save_alt, size: 18),
                    label: Text(l10n.backupSalvarEm),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = CoreL10n.of(context);
    return Scaffold(
      appBar: KentronAppBar(
        titulo: widget.focarRestaurar ? l10n.backupRestaurar : l10n.navBackup,
        actions: <Widget>[
          IconButton(
            tooltip: l10n.backupConferir,
            icon: const Icon(Icons.refresh),
            onPressed: _carregando ? null : _carregar,
          ),
        ],
      ),
      body: _carregando
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              children: <Widget>[
                Text(
                  l10n.backupExplicacao,
                  style: KentronType.bodyMd.copyWith(
                    color: KentronColors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 12),
                if (widget.focarRestaurar) ...<Widget>[
                  ..._secaoRestaurar(l10n),
                  const SizedBox(height: 28),
                  ..._secaoIncluir(l10n),
                ] else ...<Widget>[
                  ..._secaoIncluir(l10n),
                  const SizedBox(height: 28),
                  ..._secaoRestaurar(l10n),
                ],
              ],
            ),
    );
  }

  List<Widget> _secaoIncluir(CoreL10n l10n) {
    if (_erroAoListar != null) {
      return <Widget>[
        AreaDeErro(
          mensagem: l10n.backupFalhou,
          detalheTecnico: _erroAoListar,
          onTentarNovamente: _carregar,
        ),
      ];
    }
    return <Widget>[
      KentronSectionTitle(l10n.backupIncluir),
      if (_itens.isEmpty)
        KentronCard(
          child: Text(l10n.backupSemItens, style: KentronType.bodyMd),
        )
      else
        ..._grupos(l10n),
      const SizedBox(height: 16),
      _rodapeDoBackup(l10n),
      if (_gerado case final gerado?) _cartaoDoGerado(l10n, gerado),
    ];
  }

  List<Widget> _secaoRestaurar(CoreL10n l10n) {
    final conferindoForaDaLista =
        _conferindo &&
        _conferindoArquivo != null &&
        !_arquivos.any((arquivo) => arquivo.path == _conferindoArquivo);
    return <Widget>[
      KentronSectionTitle(l10n.backupRestaurar),
      Text(
        l10n.backupRestaurarAjuda,
        style: KentronType.bodyMd.copyWith(
          color: KentronColors.onSurfaceVariant,
        ),
      ),
      const SizedBox(height: 8),
      Align(
        alignment: Alignment.centerLeft,
        child: OutlinedButton.icon(
          key: const Key('backup-escolher-arquivo'),
          onPressed: _conferindo || _aplicando ? null : _escolherArquivoLocal,
          icon: const Icon(Icons.folder_open_outlined, size: 18),
          label: Text(l10n.backupEscolherArquivo),
        ),
      ),
      const SizedBox(height: 8),
      if (conferindoForaDaLista) ...<Widget>[
        Text(
          l10n.backupConferindo,
          style: KentronType.labelSm.copyWith(
            color: KentronColors.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 4),
        const LinearProgressIndicator(),
        const SizedBox(height: 8),
      ],
      if (_arquivos.isEmpty)
        KentronCard(
          child: Text(l10n.backupSemArquivos, style: KentronType.bodyMd),
        )
      else
        KentronCard(
          padding: EdgeInsets.zero,
          child: Material(
            type: MaterialType.transparency,
            child: Column(
              children: <Widget>[
                for (final arquivo in _arquivos)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 8, 6),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            const Padding(
                              padding: EdgeInsets.only(top: 2),
                              child: Icon(
                                Icons.archive_outlined,
                                size: 20,
                                color: KentronColors.primary,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    arquivo.path
                                        .split(Platform.pathSeparator)
                                        .last,
                                    style: KentronType.notationMd,
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    arquivo.path,
                                    style: KentronType.labelSm.copyWith(
                                      color: KentronColors.outline,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    _conferindo &&
                                            _conferindoArquivo ==
                                                arquivo.path
                                        ? l10n.backupConferindo
                                        : formatarBytes(
                                            BigInt.from(arquivo.lengthSync()),
                                          ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Align(
                          alignment: Alignment.centerRight,
                          child:
                              _conferindo &&
                                  _conferindoArquivo == arquivo.path
                              ? const Padding(
                                  padding: EdgeInsets.only(right: 8),
                                  child: SizedBox(
                                    width: 22,
                                    height: 22,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  ),
                                )
                              : Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: <Widget>[
                                    IconButton(
                                      key: Key(
                                        'backup-salvar-${arquivo.path.split(Platform.pathSeparator).last}',
                                      ),
                                      tooltip: l10n.backupSalvarCopia,
                                      icon: const Icon(
                                        Icons.save_alt_outlined,
                                        size: 20,
                                      ),
                                      onPressed:
                                          _conferindo ||
                                              _aplicando ||
                                              _salvando
                                          ? null
                                          : () => _salvarCopia(arquivo),
                                    ),
                                    TextButton(
                                      onPressed: _conferindo || _aplicando
                                          ? null
                                          : () => _conferir(arquivo),
                                      child: Text(l10n.backupConferir),
                                    ),
                                  ],
                                ),
                        ),
                      ],
                    ),
                  ),
                if (_conferindo)
                  const Padding(
                    padding: EdgeInsets.fromLTRB(12, 0, 12, 10),
                    child: LinearProgressIndicator(),
                  ),
              ],
            ),
          ),
        ),
      if (_previa != null) ..._cartaoDaPrevia(l10n),
    ];
  }

  List<Widget> _grupos(CoreL10n l10n) {
    final widgets = <Widget>[];
    for (final categoria in categoriasDoBackup) {
      final itens = _itens
          .where((item) => item.categoria == categoria)
          .toList();
      if (itens.isEmpty) continue;
      final total = itens.fold(BigInt.zero, (soma, i) => soma + i.bytes);
      widgets.add(
        Padding(
          padding: const EdgeInsets.only(top: 12, bottom: 4),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  _rotuloDaCategoria(l10n, categoria),
                  style: KentronType.labelMd,
                ),
              ),
              Text(
                formatarBytes(total),
                style: KentronType.labelSm.copyWith(
                  color: KentronColors.outline,
                ),
              ),
            ],
          ),
        ),
      );
      widgets.add(
        KentronCard(
          padding: EdgeInsets.zero,
          child: Material(
            type: MaterialType.transparency,
            child: Column(
              children: <Widget>[
                for (final item in itens)
                  CheckboxListTile(
                    dense: true,
                    controlAffinity: ListTileControlAffinity.leading,
                    value: _marcados.contains(item.caminho),
                    onChanged: (marcado) {
                      setState(() {
                        if (marcado ?? false) {
                          _marcados.add(item.caminho);
                        } else {
                          _marcados.remove(item.caminho);
                        }
                      });
                    },
                    title: Text(item.nome, style: KentronType.bodyMd),
                    subtitle: Text(
                      _excluindo.contains(item.caminho)
                          ? l10n.stemsGerenciarExcluindo
                          : formatarBytes(item.bytes),
                    ),
                    // A lixeira mora só nos stems: são grandes e podem ser
                    // refeitos; obras e áudio original não se apagam daqui.
                    secondary: item.categoria != categoriaStem
                        ? null
                        : _excluindo.contains(item.caminho)
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : IconButton(
                            key: Key('backup-excluir-${item.caminho}'),
                            tooltip: l10n.stemsExcluir,
                            icon: const Icon(Icons.delete_outline),
                            onPressed: () => _excluirStem(item),
                          ),
                  ),
              ],
            ),
          ),
        ),
      );
    }
    return widgets;
  }

  /// Apaga um stem guardado diretamente da seção de Stems, com confirmação.
  /// Só o cache daquela gravação sai; a mix, a análise e a cifra continuam.
  Future<void> _excluirStem(ItemDeBackupVisto item) async {
    if (_excluindo.contains(item.caminho) || _gerando || _aplicando) return;
    final l10n = CoreL10n.of(context);
    final mensageiro = ScaffoldMessenger.of(context);
    final confirmou = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.stemsGerenciarExcluirTitulo(item.nome)),
        content: Text(l10n.stemsGerenciarExcluirMensagem),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(l10n.comumCancelar),
          ),
          FilledButton(
            key: const Key('backup-confirmar-excluir'),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(l10n.comumExcluir),
          ),
        ],
      ),
    );
    if (confirmou != true || !mounted) return;
    setState(() => _excluindo.add(item.caminho));
    try {
      await widget.excluir(baseDir: _dirDaBiblioteca, caminho: item.caminho);
      if (!mounted) return;
      setState(() {
        _excluindo.remove(item.caminho);
        _itens = _itens
            .where((outro) => outro.caminho != item.caminho)
            .toList();
        _marcados.remove(item.caminho);
      });
      mensageiro.showSnackBar(
        SnackBar(content: Text(l10n.stemsGerenciarExcluido(item.nome))),
      );
    } on Object catch (erro) {
      if (!mounted) return;
      setState(() => _excluindo.remove(item.caminho));
      mensageiro.showSnackBar(
        SnackBar(
          content: Text('${l10n.stemsGerenciarExcluirFalhou} $erro'),
          backgroundColor: KentronColors.errorContainer,
        ),
      );
    }
  }

  Widget _rodapeDoBackup(CoreL10n l10n) {
    final total = totalMarcado(_itens, _marcados);
    return Row(
      children: <Widget>[
        Expanded(
          child: Text(
            l10n.backupTotal(formatarBytes(total)),
            style: KentronType.notationMd.copyWith(
              color: KentronColors.onSurfaceVariant,
            ),
          ),
        ),
        const SizedBox(width: 12),
        FilledButton.icon(
          onPressed: _gerando || _marcados.isEmpty ? null : _gerar,
          icon: const Icon(Icons.save_alt, size: 18),
          label: Text(_gerando ? l10n.backupGerando : l10n.backupGerar),
        ),
      ],
    );
  }

  List<Widget> _cartaoDaPrevia(CoreL10n l10n) {
    final previa = _previa!;
    final caminhosSelecionados = _caminhosSelecionados(previa);
    final novos = previa.novos.where(caminhosSelecionados.contains).length;
    final iguais = previa.iguais.where(caminhosSelecionados.contains).length;
    final conflitosVisiveis = previa.conflitos
        .where((conflito) => caminhosSelecionados.contains(conflito.caminho))
        .toList();
    final chavesDosItens = previa.itens.map((item) => item.chave).toSet();
    final recusadasVisiveis = previa.obrasRecusadas
        .where((obra) {
          final chave = 'obra:${obra.obra}';
          return !chavesDosItens.contains(chave) ||
              _itensSelecionados.contains(chave);
        })
        .toList();
    final temSelecao = _itensSelecionados.isNotEmpty;
    final widgets = <Widget>[
      const SizedBox(height: 16),
      KentronCard(
        key: _chavePrevia,
        destaque: previa.podeAplicar,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              _arquivoEscolhido?.split(Platform.pathSeparator).last ?? '',
              style: KentronType.notationMd,
            ),
            if ((_arquivoEscolhido ?? '').isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  _arquivoEscolhido!,
                  style: KentronType.labelSm.copyWith(
                    color: KentronColors.outline,
                  ),
                ),
              ),
            if (previa.itens.isNotEmpty) ...<Widget>[
              const SizedBox(height: 8),
              Text(l10n.backupRestaurarSelecao, style: KentronType.labelMd),
              Material(
                type: MaterialType.transparency,
                child: Column(
                  children: <Widget>[
                    for (final item in previa.itens)
                      CheckboxListTile(
                        key: Key('backup-restaurar-item-${item.chave}'),
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        controlAffinity: ListTileControlAffinity.leading,
                        value: _itensSelecionados.contains(item.chave),
                        onChanged: (marcado) {
                          setState(() {
                            if (marcado ?? false) {
                              _itensSelecionados.add(item.chave);
                            } else {
                              _itensSelecionados.remove(item.chave);
                              final caminhos = item.caminhos.toSet();
                              _substituir.removeWhere(caminhos.contains);
                            }
                          });
                        },
                        title: Text(item.nome, style: KentronType.bodyMd),
                        subtitle: Text(
                          '${_rotuloDaCategoria(l10n, item.categoria)} · ${formatarBytes(item.bytes)}',
                          style: KentronType.labelSm.copyWith(
                            color: KentronColors.outline,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              if (!temSelecao) ...<Widget>[
                Text(
                  l10n.backupRestaurarSemSelecao,
                  style: KentronType.bodyMd.copyWith(
                    color: KentronColors.error,
                  ),
                ),
                const SizedBox(height: 8),
              ],
            ],
            const SizedBox(height: 8),
            Text(
              l10n.backupPrevResumo(
                novos,
                iguais,
                conflitosVisiveis.length,
              ),
              style: KentronType.bodyMd,
            ),
            if (previa.corrompidos.isNotEmpty) ...<Widget>[
              const SizedBox(height: 8),
              Text(
                l10n.backupCorrompido(previa.corrompidos.length),
                style: KentronType.bodyMd.copyWith(color: KentronColors.error),
              ),
            ],
            if (recusadasVisiveis.isNotEmpty) ...<Widget>[
              const SizedBox(height: 8),
              Text(
                l10n.backupObrasRecusadas(
                  recusadasVisiveis.map((o) => o.obra).join(', '),
                ),
                style: KentronType.bodyMd.copyWith(color: KentronColors.error),
              ),
            ],
            if (conflitosVisiveis.isNotEmpty) ...<Widget>[
              const SizedBox(height: 12),
              Material(
                type: MaterialType.transparency,
                child: Column(
                  children: <Widget>[
                    for (final conflito in conflitosVisiveis)
                      SwitchListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        value: _substituir.contains(conflito.caminho),
                        onChanged: (substituir) {
                          setState(() {
                            if (substituir) {
                              _substituir.add(conflito.caminho);
                            } else {
                              _substituir.remove(conflito.caminho);
                            }
                          });
                        },
                        title: Text(
                          conflito.caminho == arquivoDasPessoas
                              ? l10n.backupCategoriaPessoas
                              : conflito.caminho,
                          style: KentronType.notationMd,
                        ),
                        subtitle: Text(
                          _substituir.contains(conflito.caminho)
                              ? l10n.backupConflitoSubstituir
                              : l10n.backupConflitoManter,
                        ),
                      ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton.icon(
                onPressed:
                    _aplicando ||
                        _conferindo ||
                        !previa.podeAplicar ||
                        !temSelecao
                    ? null
                    : _aplicar,
                icon: const Icon(Icons.restore, size: 18),
                label: Text(l10n.backupAplicar),
              ),
            ),
          ],
        ),
      ),
    ];
    return widgets;
  }

  String _rotuloDaCategoria(CoreL10n l10n, String categoria) =>
      switch (categoria) {
        categoriaTexto => l10n.backupCategoriaTexto,
        categoriaAgenda => l10n.backupCategoriaAgenda,
        categoriaPessoas => l10n.backupCategoriaPessoas,
        categoriaStem => l10n.backupCategoriaStem,
        categoriaAudio => l10n.backupCategoriaAudio,
        _ => categoria,
      };
}
