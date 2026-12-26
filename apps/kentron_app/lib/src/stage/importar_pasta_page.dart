import 'dart:async';

import 'package:core_l10n/core_l10n.dart';
import 'package:file_selector/file_selector.dart';
import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:kentron_app/src/design/kentron_widgets.dart';
import 'package:kentron_app/src/rust/acervo.dart';
import 'package:kentron_app/src/stage/biblioteca_dir.dart';
import 'package:kentron_app/src/stage/erro_do_nucleo.dart';
import 'package:kentron_app/src/stage/resultado_da_importacao.dart';
import 'package:material_ui/material_ui.dart';

/// Abre o seletor de pasta de músicas. Injetável nos testes.
Future<String?> escolherPastaDeMusicas() => getDirectoryPath();

/// Quantos áudios a pasta tem (`acervo.rs`). Injetável.
Future<int> contarAudiosNoNucleo({required String origem}) =>
    contarAudiosDaPasta(origem: origem);

/// Importa a pasta pelo núcleo (`acervo.rs`), arquivo por arquivo. Injetável.
Stream<ProgressoDaImportacao> importarPastaNoAcervo({
  required String baseDir,
  required String origem,
  required ModoDeImportacao modo,
  required String pedido,
}) => importarPastaComProgresso(
  baseDir: baseDir,
  origem: origem,
  modo: modo,
  pedido: pedido,
);

/// Pede ao núcleo para parar depois do arquivo em curso. Injetável.
Future<void> pararImportacaoNoNucleo({required String pedido}) =>
    pararImportacaoDaPasta(pedido: pedido);

/// **Importar pasta de músicas** (E-016 F4.5). A pessoa escolhe a pasta, vê
/// quantos áudios há nela e importa; “Parar” mantém o que já entrou.
///
/// Os arquivos ficam onde estão, que é o recomendado. Copiar ou mover para o app
/// está em “Mudar”, avisa e confirma antes. O núcleo não traz de novo o áudio
/// que já está na biblioteca.
class ImportarPastaPage extends StatefulWidget {
  const ImportarPastaPage({
    super.key,
    this.diretorioBase,
    this.escolherPasta = escolherPastaDeMusicas,
    this.contar = contarAudiosNoNucleo,
    this.importar = importarPastaNoAcervo,
    this.parar = pararImportacaoNoNucleo,
  });

  /// Diretório da biblioteca; `null` usa `bibliotecaDir()`.
  final String? diretorioBase;
  final Future<String?> Function() escolherPasta;
  final Future<int> Function({required String origem}) contar;
  final Stream<ProgressoDaImportacao> Function({
    required String baseDir,
    required String origem,
    required ModoDeImportacao modo,
    required String pedido,
  })
  importar;
  final Future<void> Function({required String pedido}) parar;

  @override
  State<ImportarPastaPage> createState() => _ImportarPastaPageState();
}

class _ImportarPastaPageState extends State<ImportarPastaPage> {
  String? _origem;
  int? _audios;
  String? _erro;
  ModoDeImportacao _modo = ModoDeImportacao.manter;
  ProgressoDaImportacao? _andamento;
  ResumoDaImportacao? _resumo;

  /// O pedido em curso; `null` quando nada está sendo importado.
  String? _pedido;
  bool _parando = false;

  bool get _importando => _pedido != null;

  Future<void> _escolher() async {
    final pasta = await widget.escolherPasta();
    if (pasta == null || !mounted) return;
    setState(() {
      _origem = pasta;
      _audios = null;
      _resumo = null;
      _erro = null;
    });
    try {
      final audios = await widget.contar(origem: pasta);
      if (mounted && _origem == pasta) setState(() => _audios = audios);
    } on Object catch (erro) {
      if (mounted && _origem == pasta) setState(() => _erro = '$erro');
    }
  }

  Future<void> _mudarModo() async {
    final l10n = CoreL10n.of(context);
    final modo = await showModalBottomSheet<ModoDeImportacao>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (folha) => SafeArea(
        child: SingleChildScrollView(
          child: RadioGroup<ModoDeImportacao>(
            groupValue: _modo,
            onChanged: (valor) => Navigator.of(folha).pop(valor),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                for (final (modo, titulo, detalhe) in _modos(l10n))
                  RadioListTile<ModoDeImportacao>(
                    key: Key('importar-modo-${modo.name}'),
                    value: modo,
                    title: Text(titulo),
                    subtitle: Text(detalhe),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    if (modo != null && mounted) setState(() => _modo = modo);
  }

  List<(ModoDeImportacao, String, String)> _modos(CoreL10n l10n) =>
      <(ModoDeImportacao, String, String)>[
        (
          ModoDeImportacao.manter,
          l10n.pastaImportarModoManter,
          l10n.pastaImportarModoManterDetalhe,
        ),
        (
          ModoDeImportacao.copiar,
          l10n.pastaImportarModoCopiar,
          l10n.pastaImportarModoCopiarDetalhe,
        ),
        (
          ModoDeImportacao.mover,
          l10n.pastaImportarModoMover,
          l10n.pastaImportarModoMoverDetalhe,
        ),
      ];

  Future<bool> _confirmarModo() async {
    if (_modo == ModoDeImportacao.manter) return true;
    final l10n = CoreL10n.of(context);
    final copiar = _modo == ModoDeImportacao.copiar;
    final confirmado = await showDialog<bool>(
      context: context,
      builder: (dialogo) => AlertDialog(
        title: Text(
          copiar
              ? l10n.pastaImportarModoCopiar
              : l10n.pastaImportarModoMover,
        ),
        content: Text(
          copiar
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
            child: Text(
              copiar
                  ? l10n.pastaImportarAcaoCopiar
                  : l10n.pastaImportarAcaoMover,
            ),
          ),
        ],
      ),
    );
    return confirmado ?? false;
  }

  Future<void> _iniciar() async {
    final origem = _origem;
    if (origem == null || _importando) return;
    if (!await _confirmarModo() || !mounted) return;
    final pedido = '${identityHashCode(this)}-${DateTime.now().microsecondsSinceEpoch}';
    setState(() {
      _pedido = pedido;
      _parando = false;
      _andamento = null;
      _erro = null;
      _resumo = null;
    });
    try {
      final passos = widget.importar(
        baseDir: widget.diretorioBase ?? bibliotecaDir(),
        origem: origem,
        modo: _modo,
        pedido: pedido,
      );
      await for (final passo in passos) {
        if (!mounted) return;
        setState(() {
          _andamento = passo;
          _resumo = passo.resumo;
          _erro = passo.erro;
        });
      }
    } on Object catch (erro) {
      if (mounted) setState(() => _erro = '$erro');
    } finally {
      if (mounted) setState(() => _pedido = null);
    }
  }

  void _parar() {
    final pedido = _pedido;
    if (pedido == null || _parando) return;
    setState(() => _parando = true);
    unawaited(widget.parar(pedido: pedido));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = CoreL10n.of(context);
    final origem = _origem;
    return PopScope(
      // Sair no meio para a importação e mostra o que entrou; o segundo Voltar
      // sai da tela.
      canPop: !_importando,
      onPopInvokedWithResult: (saiu, _) {
        if (!saiu) _parar();
      },
      child: Scaffold(
        appBar: AppBar(title: NomeDaTela(l10n.pastaImportarTitulo)),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: <Widget>[
            if (origem == null)
              Text(
                l10n.pastaImportarAjuda,
                style: KentronType.bodyMd.copyWith(
                  color: KentronColors.onSurfaceVariant,
                ),
              )
            else ...<Widget>[
              CartaoDaOrigem(
                key: const Key('importar-pasta-origem'),
                icone: Icons.folder_outlined,
                nome: nomeDoArquivo(origem),
                detalhe: switch (_audios) {
                  final n? => l10n.pastaImportarAudios(n),
                  _ => null,
                },
                chaveDoBotao: const Key('importar-pasta-escolher'),
                aoTrocar: _importando ? null : _escolher,
              ),
              const SizedBox(height: 8),
              if (_resumo case final resumo?)
                _resultado(l10n, resumo)
              else
                LinhaDoResultado(
                  key: const Key('importar-pasta-modo'),
                  icone: Icons.folder_copy_outlined,
                  titulo: switch (_modo) {
                    ModoDeImportacao.manter => l10n.pastaImportarFicam,
                    ModoDeImportacao.copiar => l10n.pastaImportarCopiados,
                    ModoDeImportacao.mover => l10n.pastaImportarMovidos,
                  },
                  detalhe: switch (_modo) {
                    ModoDeImportacao.manter => l10n.pastaImportarFicamDetalhe,
                    ModoDeImportacao.copiar =>
                      l10n.pastaImportarModoCopiarDetalhe,
                    ModoDeImportacao.mover => l10n.pastaImportarModoMoverDetalhe,
                  },
                  acao: l10n.importarMudar,
                  aoTocar: _importando ? null : _mudarModo,
                ),
            ],
            if (_erro case final erro?) ...<Widget>[
              const SizedBox(height: 12),
              FraseDeErro(
                l10n.pastaImportarFalhou,
                key: const Key('importar-pasta-erro'),
                detalhe: erro,
              ),
            ],
          ],
        ),
        bottomNavigationBar: KentronRodape(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (_importando) _progresso(l10n),
              SizedBox(width: double.infinity, child: _botao(l10n)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _botao(CoreL10n l10n) {
    if (_origem == null) {
      return FilledButton.icon(
        key: const Key('importar-pasta-escolher'),
        onPressed: _escolher,
        icon: const Icon(Icons.folder_open, size: 20),
        label: Text(l10n.pastaImportarEscolher),
      );
    }
    if (_resumo != null) {
      return FilledButton(
        key: const Key('importar-pasta-concluir'),
        onPressed: () => Navigator.of(context).maybePop(),
        child: Text(l10n.importarConcluir),
      );
    }
    final audios = _audios ?? 0;
    return FilledButton(
      key: const Key('importar-pasta-iniciar'),
      onPressed: audios == 0 || _importando ? null : _iniciar,
      child: Text(
        _importando
            ? l10n.pastaImportarTrazendo
            : l10n.pastaImportarAcaoN(audios),
      ),
    );
  }

  Widget _progresso(CoreL10n l10n) {
    final passo = _andamento;
    final sabe = passo != null && passo.total > 0;
    return Column(
      key: const Key('importar-pasta-progresso'),
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                sabe
                    ? l10n.pastaImportarAndamento(
                        passo.atual,
                        passo.total,
                        passo.nome,
                      )
                    : l10n.pastaImportarTrazendo,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: KentronType.bodyMd,
              ),
            ),
            TextButton(
              key: const Key('importar-pasta-parar'),
              onPressed: _parando ? null : _parar,
              child: Text(
                _parando ? l10n.importarParando : l10n.importarParar,
              ),
            ),
          ],
        ),
        LinearProgressIndicator(
          value: sabe ? passo.atual / passo.total : null,
        ),
        const SizedBox(height: 8),
      ],
    );
  }

  Widget _resultado(CoreL10n l10n, ResumoDaImportacao resumo) => Column(
    key: const Key('importar-pasta-resumo'),
    children: <Widget>[
      LinhaDoResultado.entrou(
        titulo: l10n.importarResNovas(resumo.importadas),
        detalhe: switch (_modo) {
          _ when resumo.importadas == 0 => null,
          ModoDeImportacao.manter => l10n.importarResNovasDetalhe,
          ModoDeImportacao.copiar => l10n.pastaImportarResCopiadas,
          ModoDeImportacao.mover => l10n.pastaImportarResMovidas,
        },
      ),
      if (resumo.repetidas > 0)
        LinhaDoResultado(
          icone: Icons.content_copy,
          titulo: l10n.importarResRepetidas(resumo.repetidas),
          detalhe: l10n.importarResRepetidasDetalhe,
        ),
      if (resumo.falhas > 0)
        LinhaDoResultado(
          key: const Key('importar-pasta-falhas'),
          icone: Icons.error_outline,
          cor: KentronColors.error,
          titulo: l10n.importarResFalhas(resumo.falhas),
          detalhe: primeirosNomes(resumo.erros.map((e) => e.nome)),
          aoTocar: () => unawaited(
            mostrarArquivosComFalha(
              context,
              l10n.importarResFalhas(resumo.falhas),
              resumo.erros,
            ),
          ),
        ),
      if (resumo.parada)
        LinhaDoResultado(
          key: const Key('importar-pasta-parou'),
          icone: Icons.pause_circle_outline,
          titulo: l10n.importarResParou(
            resumo.importadas + resumo.repetidas + resumo.falhas,
            resumo.total,
          ),
          detalhe: l10n.importarResParouDetalhe,
        ),
    ],
  );
}
