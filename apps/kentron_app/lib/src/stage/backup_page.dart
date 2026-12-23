import 'dart:async';
import 'dart:io';

import 'package:core_l10n/core_l10n.dart';
import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:kentron_app/src/design/kentron_widgets.dart';
import 'package:kentron_app/src/rust/bridge.dart';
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
/// sobrescreve o anterior). A restauração lista essa pasta: num aparelho novo, o
/// usuário copia o `.zip` para cá e toca em **Conferir** — a prévia mostra o que
/// entra, o que já é igual e o que conflita **antes** de escrever.
class BackupPage extends StatefulWidget {
  const BackupPage({
    super.key,
    this.selecionar = backupSelecionar,
    this.criar = backupCriar,
    this.conferir = backupConferir,
    this.aplicar = backupAplicar,
    this.excluir = excluirStem,
    this.dirDaBiblioteca,
    this.pastaDeBackups,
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
    required List<String> substituir,
  })
  aplicar;

  /// Apaga um stem guardado pelo caminho relativo do catálogo (`stems/<hash>`).
  final Future<bool> Function({
    required String baseDir,
    required String caminho,
  })
  excluir;

  /// Fixos no teste; no app vêm do diretório real.
  final String? dirDaBiblioteca;
  final String? pastaDeBackups;

  @override
  State<BackupPage> createState() => _BackupPageState();
}

class _BackupPageState extends State<BackupPage> {
  bool _carregando = true;
  String? _erroAoListar;
  List<ItemDeBackupVisto> _itens = <ItemDeBackupVisto>[];
  final Set<String> _marcados = <String>{};
  bool _gerando = false;
  final Set<String> _excluindo = <String>{};

  List<File> _arquivos = <File>[];
  String? _arquivoEscolhido;
  PreviaDaRestauracaoVista? _previa;
  final Set<String> _substituir = <String>{};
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
    try {
      Directory(_pastaDeBackups).createSync(recursive: true);
      final destino = '$_pastaDeBackups/${nomeDoBackup(DateTime.now())}';
      await widget.criar(
        baseDir: _dirDaBiblioteca,
        destino: destino,
        marcados: _marcados.toList(),
      );
      mensageiro.showSnackBar(
        SnackBar(
          content: Text(
            l10n.backupGerado(destino.split(Platform.pathSeparator).last),
          ),
        ),
      );
      await _listarArquivos();
      if (mounted) setState(() {});
    } on Object catch (erro) {
      if (!mounted) return;
      mensageiro.showSnackBar(
        SnackBar(
          content: Text('${l10n.backupFalhou} $erro'),
          backgroundColor: KentronColors.errorContainer,
        ),
      );
    } finally {
      if (mounted) setState(() => _gerando = false);
    }
  }

  /// Rola até o cartão da prévia quando ele aparece — no aparelho o cartão
  /// nasce depois da lista de backups e sem isto o toque parecia não ter efeito.
  void _revelarPrevia() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final ctx = _chavePrevia.currentContext;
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
      });
      _revelarPrevia();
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
        !previa.podeAplicar) {
      return;
    }
    final l10n = CoreL10n.of(context);
    final mensageiro = ScaffoldMessenger.of(context);
    setState(() => _aplicando = true);
    try {
      final r = await widget.aplicar(
        baseDir: _dirDaBiblioteca,
        arquivo: arquivo,
        substituir: _substituir.toList(),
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

  @override
  Widget build(BuildContext context) {
    final l10n = CoreL10n.of(context);
    return Scaffold(
      appBar: KentronAppBar(
        subtitle: l10n.navBackup,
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
                if (_erroAoListar != null)
                  AreaDeErro(
                    mensagem: l10n.backupFalhou,
                    detalheTecnico: _erroAoListar,
                    onTentarNovamente: _carregar,
                  )
                else ...<Widget>[
                  KentronSectionTitle(l10n.backupIncluir),
                  if (_itens.isEmpty)
                    KentronCard(
                      child: Text(
                        l10n.backupSemItens,
                        style: KentronType.bodyMd,
                      ),
                    )
                  else
                    ..._grupos(l10n),
                  const SizedBox(height: 16),
                  _rodapeDoBackup(l10n),
                ],
                const SizedBox(height: 28),
                KentronSectionTitle(l10n.backupRestaurar),
                Text(
                  l10n.backupRestaurarAjuda,
                  style: KentronType.bodyMd.copyWith(
                    color: KentronColors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 8),
                if (_arquivos.isEmpty)
                  KentronCard(
                    child: Text(
                      l10n.backupSemArquivos,
                      style: KentronType.bodyMd,
                    ),
                  )
                else
                  KentronCard(
                    padding: EdgeInsets.zero,
                    child: Material(
                      type: MaterialType.transparency,
                      child: Column(
                        children: <Widget>[
                          for (final arquivo in _arquivos)
                            ListTile(
                              dense: true,
                              leading: const Icon(
                                Icons.archive_outlined,
                                size: 20,
                                color: KentronColors.primary,
                              ),
                              title: Text(
                                arquivo.path.split(Platform.pathSeparator).last,
                                style: KentronType.notationMd,
                              ),
                              subtitle: Text(
                                _conferindo &&
                                        _conferindoArquivo == arquivo.path
                                    ? l10n.backupConferindo
                                    : formatarBytes(
                                        BigInt.from(arquivo.lengthSync()),
                                      ),
                              ),
                              trailing:
                                  _conferindo &&
                                      _conferindoArquivo == arquivo.path
                                  ? const SizedBox(
                                      width: 22,
                                      height: 22,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : TextButton(
                                      onPressed: _conferindo || _aplicando
                                          ? null
                                          : () => _conferir(arquivo),
                                      child: Text(l10n.backupConferir),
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
              ],
            ),
    );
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
            const SizedBox(height: 8),
            Text(
              l10n.backupPrevResumo(
                previa.novos.length,
                previa.iguais.length,
                previa.conflitos.length,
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
            if (previa.obrasRecusadas.isNotEmpty) ...<Widget>[
              const SizedBox(height: 8),
              Text(
                l10n.backupObrasRecusadas(
                  previa.obrasRecusadas.map((o) => o.obra).join(', '),
                ),
                style: KentronType.bodyMd.copyWith(color: KentronColors.error),
              ),
            ],
            if (previa.conflitos.isNotEmpty) ...<Widget>[
              const SizedBox(height: 12),
              Material(
                type: MaterialType.transparency,
                child: Column(
                  children: <Widget>[
                    for (final conflito in previa.conflitos)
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
                          conflito.caminho,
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
                onPressed: _aplicando || !previa.podeAplicar ? null : _aplicar,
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
        categoriaStem => l10n.backupCategoriaStem,
        categoriaAudio => l10n.backupCategoriaAudio,
        _ => categoria,
      };
}
