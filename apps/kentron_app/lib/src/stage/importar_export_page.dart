import 'package:core_l10n/core_l10n.dart';
import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:kentron_app/src/design/kentron_widgets.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/rust/revisoes.dart';
import 'package:kentron_app/src/stage/biblioteca_dir.dart';
import 'package:kentron_app/src/stage/export_xlsx.dart';
import 'package:kentron_app/src/stage/importar_export.dart';
import 'package:material_ui/material_ui.dart';

/// **Importar planilha `.xlsx`** do app atual para a Biblioteca local.
///
/// A tela é um *dry-run*: lê o arquivo, mostra a prévia (o que será criado, o
/// que já existe, duplicatas, inválidas e campos/links ignorados) e só grava
/// depois da confirmação. Obras existentes nunca são sobrescritas.
class ImportarExportPage extends StatefulWidget {
  const ImportarExportPage({
    super.key,
    this.diretorioBase,
    this.escolherArquivo = escolherExportParaImportar,
    this.lerArquivo = lerExportDoArquivo,
    this.listar = listarBiblioteca,
    this.salvarCifra = salvarNaBiblioteca,
  });

  /// Diretório da biblioteca; `null` usa `bibliotecaDir()`.
  final String? diretorioBase;
  final Future<ArquivoDeExport?> Function() escolherArquivo;
  final Future<List<int>> Function(String caminho) lerArquivo;
  final Future<List<SongSummary>> Function({required String baseDir}) listar;
  final Future<ResultadoDaCifra> Function({
    required String baseDir,
    required String id,
    required String chordpro,
    OrigemDaCifra? origem,
  })
  salvarCifra;

  @override
  State<ImportarExportPage> createState() => _ImportarExportPageState();
}

class _ImportarExportPageState extends State<ImportarExportPage> {
  String? _nomeDoArquivo;
  PlanoDeImportacaoDoExport? _plano;
  ResultadoDaImportacaoDoExport? _resultado;
  String? _erro;
  bool _ocupado = false;
  int _feitas = 0;
  int _total = 0;

  String get _baseDir => widget.diretorioBase ?? bibliotecaDir();

  Future<void> _escolher() async {
    if (_ocupado) return;
    final l10n = CoreL10n.of(context);
    final mensageiro = ScaffoldMessenger.of(context);
    setState(() {
      _erro = null;
      _resultado = null;
      _plano = null;
      _feitas = 0;
      _total = 0;
    });
    try {
      final arquivo = await widget.escolherArquivo();
      if (arquivo == null || !mounted) return;
      final bytes = await widget.lerArquivo(arquivo.caminho);
      final planilha = lerPlanilhaXlsx(bytes);
      final existentes = await widget.listar(baseDir: _baseDir);
      final plano = planejarImportacaoDoExport(
        planilha: planilha,
        obrasExistentes: existentes,
      );
      if (!mounted) return;
      setState(() {
        _nomeDoArquivo = arquivo.nome;
        _plano = plano;
      });
    } on Object catch (erro) {
      if (!mounted) return;
      setState(() => _erro = '$erro');
      mensageiro.showSnackBar(
        SnackBar(content: Text('${l10n.exportImportarFalhou}: $erro')),
      );
    }
  }

  Future<void> _iniciar() async {
    final plano = _plano;
    if (plano == null ||
        plano.novas.isEmpty ||
        _ocupado ||
        _resultado != null) {
      return;
    }
    final l10n = CoreL10n.of(context);
    final confirmado = await showDialog<bool>(
      context: context,
      builder: (dialogo) => AlertDialog(
        title: Text(l10n.exportImportarConfirmarTitulo),
        content: Text(l10n.exportImportarConfirmarCorpo(plano.paraImportar)),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogo).pop(false),
            child: Text(l10n.acaoCancelar),
          ),
          FilledButton(
            key: const Key('export-importar-confirmar'),
            onPressed: () => Navigator.of(dialogo).pop(true),
            child: Text(l10n.exportImportarConfirmarAcao),
          ),
        ],
      ),
    );
    if (confirmado != true || !mounted) return;
    final mensageiro = ScaffoldMessenger.of(context);
    setState(() {
      _ocupado = true;
      _feitas = 0;
      _total = plano.paraImportar;
    });
    try {
      final resultado = await executarImportacaoDoExport(
        plano: plano,
        baseDir: _baseDir,
        salvarCifra: widget.salvarCifra,
        aoProgredir: (feitas, total) {
          if (mounted) {
            setState(() {
              _feitas = feitas;
              _total = total;
            });
          }
        },
      );
      if (!mounted) return;
      setState(() {
        _resultado = resultado;
        _ocupado = false;
      });
    } on Object catch (erro) {
      if (!mounted) return;
      setState(() {
        _ocupado = false;
        _erro = '$erro';
      });
      mensageiro.showSnackBar(
        SnackBar(content: Text('${l10n.exportImportarFalhou}: $erro')),
      );
    }
  }

  Widget _cabecalho(BuildContext context, CoreL10n l10n) {
    final plano = _plano;
    final resultado = _resultado;
    final partes = <Widget>[
      Text(
        l10n.exportImportarAjuda,
        style: KentronType.bodyMd.copyWith(
          color: KentronColors.onSurfaceVariant,
        ),
      ),
      const SizedBox(height: 16),
      KentronCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              _nomeDoArquivo ?? l10n.exportImportarNenhuma,
              key: const Key('export-importar-arquivo'),
              style: KentronType.titleMd,
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              key: const Key('export-importar-escolher'),
              onPressed: _ocupado ? null : _escolher,
              icon: const Icon(Icons.table_chart_outlined, size: 18),
              label: Text(l10n.exportImportarEscolher),
            ),
          ],
        ),
      ),
    ];
    if (_erro != null) {
      partes.addAll(<Widget>[
        const SizedBox(height: 12),
        KentronCard(
          key: const Key('export-importar-erro'),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Icon(Icons.error_outline, color: KentronColors.error),
              const SizedBox(width: 8),
              Expanded(child: Text(_erro!)),
            ],
          ),
        ),
      ]);
    }
    if (plano != null) {
      partes.addAll(<Widget>[
        const SizedBox(height: 16),
        KentronCard(
          key: const Key('export-importar-resumo'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                l10n.exportImportarLidas(plano.linhasLidas),
                style: KentronType.labelSm,
              ),
              const SizedBox(height: 6),
              Text(
                l10n.exportImportarNovas(plano.paraImportar),
                style: KentronType.titleMd,
              ),
              const SizedBox(height: 6),
              Text(l10n.exportImportarExistentes(plano.existentes)),
              Text(l10n.exportImportarDuplicadas(plano.duplicadas)),
              Text(l10n.exportImportarInvalidas(plano.invalidas)),
              const Divider(height: 20),
              Text(
                l10n.exportImportarIgnorados(
                  plano.bpmIgnorados,
                  plano.duracoesIgnoradas,
                  plano.tonsIgnorados,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                l10n.exportImportarLinks(
                  plano.linksYoutube,
                  plano.linksDeezer,
                  plano.linksSpotify,
                  plano.linksIgnorados,
                ),
              ),
            ],
          ),
        ),
      ]);
      if (resultado != null) {
        partes.addAll(<Widget>[
          const SizedBox(height: 12),
          KentronCard(
            key: const Key('export-importar-resultado'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  l10n.exportImportarResumo(
                    resultado.importadas,
                    resultado.falhas.length,
                  ),
                  style: KentronType.titleMd,
                ),
                if (resultado.falhas.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 8),
                  Text(l10n.exportImportarErros, style: KentronType.labelSm),
                  for (final falha in resultado.falhas)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text('${falha.titulo}: ${falha.erro}'),
                    ),
                ],
              ],
            ),
          ),
        ]);
      }
      if (plano.novas.isEmpty && resultado == null) {
        partes.addAll(<Widget>[
          const SizedBox(height: 12),
          Text(
            l10n.exportImportarSemNovas,
            key: const Key('export-importar-sem-novas'),
          ),
        ]);
      } else {
        partes.addAll(<Widget>[
          const SizedBox(height: 16),
          KentronSectionTitle(l10n.exportImportarPrevia),
        ]);
      }
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: partes,
      ),
    );
  }

  Widget _linhaDaObra(BuildContext context, CoreL10n l10n, ObraDoExport obra) {
    final bpm = obra.bpm;
    final detalhes = <String>[
      if (obra.artista.isNotEmpty) obra.artista,
      if (obra.album != null) obra.album!,
      if (obra.tom != null) obra.tom!,
      if (bpm != null)
        l10n.exportImportarBpm(
          bpm == bpm.roundToDouble()
              ? bpm.round().toString()
              : bpm.toStringAsFixed(1).replaceAll('.', ','),
        ),
    ];
    return ListTile(
      key: ValueKey<String>('export-obra-${obra.id}'),
      dense: true,
      title: Text(obra.titulo, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: detalhes.isEmpty
          ? null
          : Text(
              detalhes.join(' · '),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = CoreL10n.of(context);
    final plano = _plano;
    final novas = plano?.novas ?? const <ObraDoExport>[];
    return Scaffold(
      appBar: AppBar(title: NomeDaTela(l10n.exportImportarTitulo)),
      body: ListView.builder(
        itemCount: 1 + novas.length,
        itemBuilder: (context, indice) {
          if (indice == 0) return _cabecalho(context, l10n);
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: _linhaDaObra(context, l10n, novas[indice - 1]),
          );
        },
      ),
      bottomNavigationBar: plano == null
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    if (_ocupado) ...<Widget>[
                      LinearProgressIndicator(
                        value: _total == 0 ? null : _feitas / _total,
                      ),
                      const SizedBox(height: 8),
                    ],
                    FilledButton.icon(
                      key: const Key('export-importar-iniciar'),
                      onPressed:
                          _ocupado || plano.novas.isEmpty || _resultado != null
                          ? null
                          : _iniciar,
                      icon: const Icon(Icons.download_done, size: 18),
                      label: Text(
                        _ocupado
                            ? l10n.exportImportarImportando
                            : l10n.exportImportarAcao(plano.paraImportar),
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}
