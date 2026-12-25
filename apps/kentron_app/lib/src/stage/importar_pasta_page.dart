import 'package:core_l10n/core_l10n.dart';
import 'package:file_selector/file_selector.dart';
import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:kentron_app/src/design/kentron_widgets.dart';
import 'package:kentron_app/src/rust/acervo.dart';
import 'package:kentron_app/src/stage/biblioteca_dir.dart';
import 'package:material_ui/material_ui.dart';

/// Abre o seletor de pasta de músicas. Injetável nos testes.
Future<String?> escolherPastaDeMusicas() => getDirectoryPath();

/// Caminho padrão de import/export do app (`<raiz>/acervo`). Injetável.
Future<String> pastaPadraoDoAcervoNoNucleo({required String baseDir}) =>
    pastaPadraoDoAcervo(baseDir: baseDir);

/// Importa a pasta de músicas pelo núcleo (`acervo.rs`). Injetável.
Future<ResumoDaImportacao> importarPastaNoAcervo({
  required String baseDir,
  required String origem,
  required ModoDeImportacao modo,
}) => importarPastaDeAudios(baseDir: baseDir, origem: origem, modo: modo);

/// **Importar pasta de músicas** com a pasta padrão de import/export do app e
/// deduplicação por conteúdo (hash).
///
/// O usuário escolhe a pasta de origem e o modo:
/// - **Manter onde está** (recomendado): copia só os metadados para a biblioteca;
/// - **Copiar**: duplica os arquivos no acervo padrão — avisa e confirma;
/// - **Mover**: tira os arquivos do lugar e avisa que outros players podem
///   deixar de encontrá-los — confirma antes.
///
/// O núcleo (`acervo.rs`) deduplica por sha256: conteúdo já presente não é
/// copiado/movido nem indexado de novo. A tela só mostra o resumo e os erros.
class ImportarPastaPage extends StatefulWidget {
  const ImportarPastaPage({
    super.key,
    this.diretorioBase,
    this.escolherPasta = escolherPastaDeMusicas,
    this.pastaPadrao = pastaPadraoDoAcervoNoNucleo,
    this.importar = importarPastaNoAcervo,
  });

  /// Diretório da biblioteca; `null` usa `bibliotecaDir()`.
  final String? diretorioBase;
  final Future<String?> Function() escolherPasta;
  final Future<String> Function({required String baseDir}) pastaPadrao;
  final Future<ResumoDaImportacao> Function({
    required String baseDir,
    required String origem,
    required ModoDeImportacao modo,
  })
  importar;

  @override
  State<ImportarPastaPage> createState() => _ImportarPastaPageState();
}

class _ImportarPastaPageState extends State<ImportarPastaPage> {
  String? _origem;
  String? _pastaPadrao;
  String? _erro;
  ModoDeImportacao _modo = ModoDeImportacao.manter;
  bool _importando = false;
  ResumoDaImportacao? _resumo;

  String get _baseDir => widget.diretorioBase ?? bibliotecaDir();

  @override
  void initState() {
    super.initState();
    widget
        .pastaPadrao(baseDir: _baseDir)
        .then(
          (p) {
            if (mounted) setState(() => _pastaPadrao = p);
          },
          onError: (Object e) {
            if (mounted) setState(() => _erro = '$e');
          },
        );
  }

  Future<void> _escolher() async {
    final pasta = await widget.escolherPasta();
    if (pasta == null || !mounted) return;
    setState(() {
      _origem = pasta;
      _resumo = null;
      _erro = null;
    });
  }

  Future<void> _iniciar() async {
    final origem = _origem;
    if (origem == null || _importando) return;
    if (_modo != ModoDeImportacao.manter) {
      final l10n = CoreL10n.of(context);
      final confirmado = await showDialog<bool>(
        context: context,
        builder: (dialogo) => AlertDialog(
          title: Text(l10n.pastaImportarConfirmarTitulo),
          content: Text(
            _modo == ModoDeImportacao.copiar
                ? l10n.pastaImportarConfirmarCopiar
                : l10n.pastaImportarConfirmarMover,
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogo).pop(false),
              child: Text(l10n.acaoCancelar),
            ),
            TextButton(
              key: const Key('importar-pasta-confirmar'),
              onPressed: () => Navigator.of(dialogo).pop(true),
              child: Text(l10n.pastaImportarAcao),
            ),
          ],
        ),
      );
      if (confirmado != true || !mounted) return;
    }
    final l10n = CoreL10n.of(context);
    final mensageiro = ScaffoldMessenger.of(context);
    setState(() {
      _importando = true;
      _erro = null;
      _resumo = null;
    });
    try {
      final resumo = await widget.importar(
        baseDir: _baseDir,
        origem: origem,
        modo: _modo,
      );
      if (!mounted) return;
      setState(() {
        _resumo = resumo;
        _importando = false;
      });
    } on Object catch (erro) {
      if (!mounted) return;
      setState(() {
        _importando = false;
        _erro = '$erro';
      });
      mensageiro.showSnackBar(
        SnackBar(content: Text('${l10n.pastaImportarFalhou}: $erro')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = CoreL10n.of(context);
    final cores = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: NomeDaTela(l10n.pastaImportarTitulo)),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              l10n.pastaImportarAjuda,
              style: KentronType.bodyMd.copyWith(
                color: KentronColors.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 16),
            KentronSectionTitle(l10n.pastaImportarPastaPadraoRotulo),
            const SizedBox(height: 4),
            Text(
              _pastaPadrao ?? '…',
              key: const Key('importar-pasta-padrao'),
              style: KentronType.labelSm,
            ),
            const SizedBox(height: 16),
            KentronCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    _origem ?? l10n.pastaImportarNenhumaPasta,
                    key: const Key('importar-pasta-origem'),
                    style: KentronType.titleMd,
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    key: const Key('importar-pasta-escolher'),
                    onPressed: _importando ? null : _escolher,
                    icon: const Icon(Icons.folder_open, size: 18),
                    label: Text(l10n.pastaImportarEscolher),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            RadioGroup<ModoDeImportacao>(
              groupValue: _modo,
              onChanged: (valor) {
                if (valor != null) setState(() => _modo = valor);
              },
              child: Column(
                children: <Widget>[
                  RadioListTile<ModoDeImportacao>(
                    key: const Key('importar-modo-manter'),
                    value: ModoDeImportacao.manter,
                    contentPadding: EdgeInsets.zero,
                    title: Text(l10n.pastaImportarModoManter),
                    subtitle: Text(l10n.pastaImportarModoManterDetalhe),
                  ),
                  RadioListTile<ModoDeImportacao>(
                    key: const Key('importar-modo-copiar'),
                    value: ModoDeImportacao.copiar,
                    contentPadding: EdgeInsets.zero,
                    title: Text(l10n.pastaImportarModoCopiar),
                    subtitle: Text(l10n.pastaImportarModoCopiarDetalhe),
                  ),
                  RadioListTile<ModoDeImportacao>(
                    key: const Key('importar-modo-mover'),
                    value: ModoDeImportacao.mover,
                    contentPadding: EdgeInsets.zero,
                    title: Text(l10n.pastaImportarModoMover),
                    subtitle: Text(l10n.pastaImportarModoMoverDetalhe),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Container(
              key: const Key('importar-pasta-aviso'),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: _modo == ModoDeImportacao.manter
                    ? KentronColors.primaryContainer.withValues(alpha: 0.2)
                    : KentronColors.secondary.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                switch (_modo) {
                  ModoDeImportacao.manter => l10n.pastaImportarModoManterAviso,
                  ModoDeImportacao.copiar => l10n.pastaImportarModoCopiarAviso,
                  ModoDeImportacao.mover => l10n.pastaImportarModoMoverAviso,
                },
                style: KentronType.bodyMd.copyWith(
                  fontSize: 13,
                  color: _modo == ModoDeImportacao.manter
                      ? KentronColors.onSurface
                      : KentronColors.secondary,
                ),
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                key: const Key('importar-pasta-iniciar'),
                onPressed: _origem == null || _importando ? null : _iniciar,
                child: _importando
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(l10n.pastaImportarAcao),
              ),
            ),
            if (_erro != null) ...<Widget>[
              const SizedBox(height: 12),
              Text(
                l10n.comumErro(_erro!),
                key: const Key('importar-pasta-erro'),
                style: TextStyle(color: cores.error),
              ),
            ],
            if (_resumo != null) ...<Widget>[
              const SizedBox(height: 16),
              KentronCard(
                child: Column(
                  key: const Key('importar-pasta-resumo'),
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      l10n.pastaImportarResumo(
                        _resumo!.importadas,
                        _resumo!.repetidas,
                        _resumo!.copiadas,
                        _resumo!.movidas,
                        _resumo!.falhas,
                      ),
                      style: KentronType.titleMd,
                    ),
                    if (_resumo!.erros.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 8),
                      Text(l10n.pastaImportarErros, style: KentronType.labelSm),
                      for (final erro in _resumo!.erros.take(10))
                        Text(
                          erro,
                          style: KentronType.bodyMd.copyWith(fontSize: 12),
                        ),
                    ],
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
