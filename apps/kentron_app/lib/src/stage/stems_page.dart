import 'dart:io';

import 'package:core_l10n/core_l10n.dart';
import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:kentron_app/src/design/kentron_widgets.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/backup_selecao.dart';
import 'package:kentron_app/src/stage/biblioteca_dir.dart';
import 'package:kentron_app/src/stage/erro_do_nucleo.dart';
import 'package:kentron_app/src/stage/uso_dos_stems.dart';
import 'package:material_ui/material_ui.dart';

/// A tela de **Stems guardados** (Ajustes > Acesso rápido).
///
/// Stems são grandes e podem ser separados de novo. Os que ninguém usa há
/// [kDiasDeStemParado] dias saem num botão só; os outros, do maior para o menor,
/// a pessoa marca. Apagar sempre confirma.
/// A listagem vem do mesmo catálogo do Backup (`backupSelecionar`), então o
/// caminho apagado é o mesmo `stems/<hash>` que o Backup mostra e que o núcleo
/// valida antes de remover.
class StemsPage extends StatefulWidget {
  const StemsPage({
    super.key,
    this.selecionar = backupSelecionar,
    this.excluir = excluirStem,
    this.dirDaBiblioteca,
    this.uso,
    this.relogio = DateTime.now,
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

  /// O que o app anotou de uso. Default: o do aparelho.
  final UsoDosStems? uso;
  final DateTime Function() relogio;

  @override
  State<StemsPage> createState() => _StemsPageState();
}

class _StemsPageState extends State<StemsPage> {
  bool _carregando = true;
  String? _erroAoListar;
  List<ItemDeBackupVisto> _stems = <ItemDeBackupVisto>[];
  final Set<String> _marcados = <String>{};
  bool _excluindo = false;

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
        _stems =
            itens.where((item) => item.categoria == categoriaStem).toList()
              ..sort((a, b) => b.bytes.compareTo(a.bytes));
        _marcados.clear();
      });
    } on Object catch (erro) {
      if (!mounted) return;
      setState(() {
        _carregando = false;
        _erroAoListar = '$erro';
      });
    }
  }

  static BigInt _soma(Iterable<ItemDeBackupVisto> itens) =>
      itens.fold(BigInt.zero, (soma, item) => soma + item.bytes);

  static String _hash(ItemDeBackupVisto item) => item.caminho.split('/').last;

  /// A separação foi quando o manifesto dela nasceu.
  DateTime? _separadoEm(ItemDeBackupVisto item) {
    final manifesto = File('$_dirDaBiblioteca/${item.caminho}/manifest.json');
    return manifesto.existsSync() ? manifesto.lastModifiedSync() : null;
  }

  int _diasParado(ItemDeBackupVisto item) =>
      _uso.diasParado(_hash(item), separadoEm: _separadoEm(item));

  UsoDosStems get _uso => widget.uso ?? usoDosStems;

  /// O que o app sabe do uso: a última vez, ou só quando separou.
  String? _quando(CoreL10n l10n, ItemDeBackupVisto item) {
    final parado = _diasParado(item);
    if (parado >= kDiasDeStemParado) return l10n.stemsParados(parado);
    if (_uso.ultimoUso(_hash(item)) != null) return l10n.stemsUsados(parado);
    return switch (_separadoEm(item)) {
      final em? => l10n.stemsSeparados(diasDesde(em, widget.relogio())),
      null => null,
    };
  }

  Future<void> _excluir(List<ItemDeBackupVisto> itens) async {
    final l10n = CoreL10n.of(context);
    final idioma = Localizations.localeOf(context).toString();
    final mensageiro = ScaffoldMessenger.of(context);
    final confirmou = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          itens.length == 1
              ? l10n.stemsGerenciarExcluirTitulo(itens.single.nome)
              : l10n.stemsExcluirVarias(itens.length),
        ),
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
    setState(() => _excluindo = true);
    final sairam = <ItemDeBackupVisto>[];
    Object? falha;
    for (final item in itens) {
      try {
        await widget.excluir(baseDir: _dirDaBiblioteca, caminho: item.caminho);
        sairam.add(item);
      } on Object catch (erro) {
        falha = erro;
      }
    }
    if (!mounted) return;
    setState(() {
      _excluindo = false;
      _stems = _stems.where((stem) => !sairam.contains(stem)).toList();
      _marcados.removeAll(sairam.map((item) => item.caminho));
    });
    if (falha != null) {
      avisarErro(
        mensageiro,
        l10n.stemsExcluirParcial(itens.length - sairam.length),
        falha,
      );
      return;
    }
    mensageiro.showSnackBar(
      SnackBar(
        content: Text(
          l10n.stemsLiberados(formatarBytes(_soma(sairam), idioma)),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = CoreL10n.of(context);
    final marcados = <ItemDeBackupVisto>[
      for (final item in _stems)
        if (_marcados.contains(item.caminho)) item,
    ];
    return Scaffold(
      appBar: KentronAppBar(titulo: l10n.stemsGerenciarTitulo),
      bottomNavigationBar: marcados.isEmpty && !_excluindo
          ? null
          : KentronRodape(child: _rodape(l10n, marcados)),
      body: _carregando
          ? const Center(child: CircularProgressIndicator())
          : Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                  children: _erroAoListar != null
                      ? <Widget>[
                          AreaDeErro(
                            mensagem: l10n.stemsGerenciarFalhou,
                            detalheTecnico: _erroAoListar,
                            onTentarNovamente: _carregar,
                          ),
                        ]
                      : _conteudo(l10n),
                ),
              ),
            ),
    );
  }

  Widget _rodape(CoreL10n l10n, List<ItemDeBackupVisto> marcados) {
    final idioma = Localizations.localeOf(context).toString();
    return Row(
      children: <Widget>[
        Expanded(
          child: Text(
            _excluindo
                ? l10n.stemsGerenciarExcluindo
                : l10n.stemsMarcadas(
                    marcados.length,
                    formatarBytes(_soma(marcados), idioma),
                  ),
            key: const Key('stems-marcadas'),
            style: KentronType.bodyMd.copyWith(fontWeight: FontWeight.w600),
          ),
        ),
        const SizedBox(width: 12),
        if (_excluindo)
          const SizedBox(
            width: 24,
            height: 48,
            child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
          )
        else
          OutlinedButton(
            key: const Key('stems-excluir-marcadas'),
            style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
            onPressed: () => _excluir(marcados),
            child: Text(l10n.stemsExcluir),
          ),
      ],
    );
  }

  List<Widget> _conteudo(CoreL10n l10n) {
    final idioma = Localizations.localeOf(context).toString();
    if (_stems.isEmpty) {
      return <Widget>[
        KentronCard(
          child: Text(l10n.stemsGerenciarVazio, style: KentronType.bodyMd),
        ),
      ];
    }
    final parados = _stems
        .where((item) => _diasParado(item) >= kDiasDeStemParado)
        .toList();
    final todas = _marcados.length == _stems.length;
    return <Widget>[
      KentronCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              l10n.stemsTotalEm(
                formatarBytes(_soma(_stems), idioma),
                _stems.length,
              ),
              style: KentronType.titleLg,
            ),
            const SizedBox(height: 4),
            Text(
              l10n.stemsGerenciarExplicacao,
              style: KentronType.bodyMd.copyWith(
                color: KentronColors.onSurfaceVariant,
              ),
            ),
            if (parados.isNotEmpty) ...<Widget>[
              const SizedBox(height: 12),
              FilledButton(
                key: const Key('stems-liberar'),
                style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
                onPressed: _excluindo ? null : () => _excluir(parados),
                child: Text(
                  l10n.stemsLiberar(
                    formatarBytes(_soma(parados), idioma),
                    kDiasDeStemParado,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
            ],
          ],
        ),
      ),
      const SizedBox(height: 12),
      Row(
        children: <Widget>[
          Expanded(
            child: Text(l10n.stemsPorTamanho, style: KentronType.titleMd),
          ),
          TextButton(
            key: const Key('stems-marcar-todas'),
            style: TextButton.styleFrom(minimumSize: const Size(0, 48)),
            onPressed: _excluindo
                ? null
                : () => setState(() {
                    _marcados.clear();
                    if (!todas) {
                      _marcados.addAll(_stems.map((item) => item.caminho));
                    }
                  }),
            child: Text(
              todas ? l10n.stemsDesmarcarTodas : l10n.stemsMarcarTodas,
            ),
          ),
        ],
      ),
      for (final item in _stems)
        CheckboxListTile(
          key: Key('stems-item-${item.caminho}'),
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          value: _marcados.contains(item.caminho),
          onChanged: _excluindo
              ? null
              : (marcado) => setState(
                  () => marcado ?? false
                      ? _marcados.add(item.caminho)
                      : _marcados.remove(item.caminho),
                ),
          title: Text(item.nome),
          subtitle: switch (_quando(l10n, item)) {
            final quando? => Text(quando),
            null => null,
          },
          secondary: Text(
            formatarBytes(item.bytes, idioma),
            style: KentronType.labelMd.copyWith(
              color: KentronColors.onSurfaceVariant,
            ),
          ),
        ),
    ];
  }
}
