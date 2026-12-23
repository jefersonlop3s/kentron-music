import 'dart:io';

import 'package:core_l10n/core_l10n.dart';
import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:kentron_app/src/design/kentron_widgets.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/backup_selecao.dart';
import 'package:kentron_app/src/stage/biblioteca_dir.dart';
import 'package:kentron_app/src/stage/erro_do_nucleo.dart';
import 'package:material_ui/material_ui.dart';

/// A tela de **Stems guardados** (Ajustes > Acesso rápido).
///
/// Stems são grandes e podem ser separados de novo; aqui o usuário vê cada
/// cache guardado (nome legível e tamanho) e apaga um a um, com confirmação.
/// A listagem vem do mesmo catálogo do Backup (`backupSelecionar`), então o
/// caminho apagado é o mesmo `stems/<hash>` que o Backup mostra e que o núcleo
/// valida antes de remover.
class StemsPage extends StatefulWidget {
  const StemsPage({
    super.key,
    this.selecionar = backupSelecionar,
    this.excluir = excluirStem,
    this.dirDaBiblioteca,
  });

  /// Lista o catálogo da biblioteca; injetável para o teste ser hermético.
  final Future<List<ItemDeBackupVisto>> Function({required String baseDir})
  selecionar;

  /// Apaga o stem pelo caminho relativo (`stems/<hash>`), limpando também os
  /// mixdowns daquela gravação.
  final Future<bool> Function({
    required String baseDir,
    required String caminho,
  })
  excluir;

  /// Fixo no teste; no app vem do diretório real.
  final String? dirDaBiblioteca;

  @override
  State<StemsPage> createState() => _StemsPageState();
}

class _StemsPageState extends State<StemsPage> {
  bool _carregando = true;
  String? _erroAoListar;
  List<ItemDeBackupVisto> _stems = <ItemDeBackupVisto>[];
  final Set<String> _excluindo = <String>{};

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
    try {
      // Biblioteca que ainda não existe não é erro: é "nenhum stem guardado".
      final itens = Directory(base).existsSync()
          ? await widget.selecionar(baseDir: base)
          : <ItemDeBackupVisto>[];
      if (!mounted) return;
      setState(() {
        _carregando = false;
        _stems = itens
            .where((item) => item.categoria == categoriaStem)
            .toList();
      });
    } on Object catch (erro) {
      if (!mounted) return;
      setState(() {
        _carregando = false;
        _erroAoListar = '$erro';
      });
    }
  }

  Future<void> _excluir(ItemDeBackupVisto item) async {
    if (_excluindo.contains(item.caminho)) return;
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
            key: const Key('stems-confirmar-excluir'),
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
        _stems = _stems.where((stem) => stem.caminho != item.caminho).toList();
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

  @override
  Widget build(BuildContext context) {
    final l10n = CoreL10n.of(context);
    return Scaffold(
      appBar: KentronAppBar(
        subtitle: l10n.stemsGerenciarTitulo,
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
          : _erroAoListar != null
          ? ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              children: <Widget>[
                AreaDeErro(
                  mensagem: l10n.stemsGerenciarFalhou,
                  detalheTecnico: _erroAoListar,
                  onTentarNovamente: _carregar,
                ),
              ],
            )
          : _conteudo(l10n),
    );
  }

  Widget _conteudo(CoreL10n l10n) {
    final total = _stems.fold(BigInt.zero, (soma, item) => soma + item.bytes);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: <Widget>[
        Text(
          l10n.stemsGerenciarExplicacao,
          style: KentronType.bodyMd.copyWith(
            color: KentronColors.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 12),
        if (_stems.isEmpty)
          KentronCard(
            child: Text(l10n.stemsGerenciarVazio, style: KentronType.bodyMd),
          )
        else ...<Widget>[
          Padding(
            padding: const EdgeInsets.only(top: 4, bottom: 6),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    l10n.backupCategoriaStem,
                    style: KentronType.labelMd,
                  ),
                ),
                Text(
                  l10n.stemsGerenciarTotal(formatarBytes(total)),
                  style: KentronType.labelSm.copyWith(
                    color: KentronColors.outline,
                  ),
                ),
              ],
            ),
          ),
          KentronCard(
            padding: EdgeInsets.zero,
            child: Material(
              type: MaterialType.transparency,
              child: Column(
                children: <Widget>[
                  for (final item in _stems)
                    ListTile(
                      key: Key('stems-item-${item.caminho}'),
                      dense: true,
                      leading: const Icon(
                        Icons.graphic_eq,
                        size: 20,
                        color: KentronColors.primary,
                      ),
                      title: Text(item.nome, style: KentronType.bodyMd),
                      subtitle: Text(
                        _excluindo.contains(item.caminho)
                            ? l10n.stemsGerenciarExcluindo
                            : formatarBytes(item.bytes),
                      ),
                      trailing: _excluindo.contains(item.caminho)
                          ? const SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : IconButton(
                              key: Key('stems-excluir-${item.caminho}'),
                              tooltip: l10n.stemsExcluir,
                              icon: const Icon(Icons.delete_outline),
                              onPressed: () => _excluir(item),
                            ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}
