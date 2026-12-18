import 'dart:async';

import 'package:core_l10n/core_l10n.dart';
import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:kentron_app/src/design/kentron_widgets.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/rust/revisoes.dart';
import 'package:kentron_app/src/stage/biblioteca_dir.dart';
import 'package:kentron_app/src/stage/cifra_renderizada.dart';
import 'package:kentron_app/src/stage/sistemas_de_notacao.dart';
import 'package:material_ui/material_ui.dart';

/// O que o editor de cifra devolve ao fechar depois de **salvar** (ADR-0057).
///
/// `resultado` é o que o escritor da ponte devolveu — é ele que diz se a revisão
/// nova virou a em uso e qual é a anterior para o "Voltar" (ADR-0040);
/// `texto` é o ChordPro que o músico salvou, para quem chamou já atualizar a
/// pré-visualização sem reler o disco.
class CifraEditada {
  const CifraEditada({required this.resultado, required this.texto});

  final ResultadoDaCifra resultado;
  final String texto;
}

/// Abre o editor da cifra de uma obra (ADR-0057). Injetável nas telas para o
/// teste ser hermético: o padrão empilha [EditorDeCifraPage] com os padrões da
/// ponte; os testes passam um dublê que devolve um [CifraEditada].
typedef AbrirEditorDeCifra =
    Future<CifraEditada?> Function(
      BuildContext context, {
      required String id,
      required String titulo,
      String? textoInicial,
      Future<ResultadoDaCifra> Function(String chordpro)? salvar,
    });

/// Abre o editor nativo da cifra de [id] e devolve o que foi salvo (ou `null` se
/// o músico cancelou/descartou).
Future<CifraEditada?> abrirEditorDaCifra(
  BuildContext context, {
  required String id,
  required String titulo,
  String? textoInicial,
  Future<ResultadoDaCifra> Function(String chordpro)? salvar,
}) {
  return Navigator.of(context).push<CifraEditada>(
    MaterialPageRoute<CifraEditada>(
      builder: (_) => EditorDeCifraPage(
        id: id,
        titulo: titulo,
        textoInicial: textoInicial,
        salvar: salvar,
      ),
    ),
  );
}

/// O **editor nativo de cifras** (ADR-0057): edita o ChordPro canônico da obra
/// em campo monoespaçado, com pré-visualização desenhada e validação pelo mesmo
/// parser do núcleo (`read_song`).
///
/// A escrita **não** inventa caminho: `Salvar` chama `salvar_cifra_texto`
/// (origem `digitada`) e é a operação única da ADR-0040 que cria a revisão,
/// move a atual e guarda a anterior. O editor só devolve [CifraEditada]; quem
/// abriu (Biblioteca, Leitor, Estudo, Importação) recarrega e mostra o aviso.
class EditorDeCifraPage extends StatefulWidget {
  const EditorDeCifraPage({
    super.key,
    required this.id,
    required this.titulo,
    this.baseDir,
    this.textoInicial,
    this.carregar,
    this.validar,
    this.salvar,
    this.sistema,
    this.atrasoDaValidacao = const Duration(milliseconds: 300),
  });

  /// A obra editada.
  final String id;

  /// Título exibido na barra (dado da obra; não é texto de interface).
  final String titulo;

  /// Diretório da biblioteca; `null` usa `bibliotecaDir()`. Injetável nos testes.
  final String? baseDir;

  /// Quando a tela já tem o texto (a cifra gerada na importação), não é preciso
  /// reler do disco. `null` carrega pelo núcleo.
  final String? textoInicial;

  /// Leitura do texto canônico. Default: `carregar_da_biblioteca`.
  final Future<String> Function()? carregar;

  /// Validação/pré-visualização. Default: `read_song` do núcleo.
  final Future<SongDetail> Function(String chordpro)? validar;

  /// Gravação. Default: `salvar_cifra_texto` com origem `digitada`.
  final Future<ResultadoDaCifra> Function(String chordpro)? salvar;

  /// Sistema de notação da prévia. `null` lê o `ajustes.json` (o mesmo do
  /// Ajustes); os testes passam um valor fixo para serem herméticos.
  final SistemaDeNotacao? sistema;

  /// Espera antes de validar o que foi digitado (cada tecla não chama o parser).
  final Duration atrasoDaValidacao;

  @override
  State<EditorDeCifraPage> createState() => _EditorDeCifraPageState();
}

class _EditorDeCifraPageState extends State<EditorDeCifraPage> {
  final TextEditingController _texto = TextEditingController();
  final FocusNode _foco = FocusNode();
  String _original = '';
  bool _carregando = true;
  String? _erroCarga;
  SongDetail? _detalhe;
  String? _erroSintaxe;
  bool _validando = false;
  bool _salvando = false;
  SistemaDeNotacao _sistema = SistemaDeNotacao.common;
  Timer? _timer;
  int _geracaoValidacao = 0;

  bool get _sujo =>
      !_carregando && _erroCarga == null && _texto.text != _original;

  bool get _podeSalvar =>
      !_carregando &&
      _erroCarga == null &&
      !_salvando &&
      _sujo &&
      _detalhe != null &&
      _erroSintaxe == null &&
      !_validando;

  @override
  void initState() {
    super.initState();
    _texto.addListener(_aoDigitar);
    final sistema = widget.sistema;
    if (sistema != null) {
      _sistema = sistema;
    } else {
      carregarSistema().then((valor) {
        if (mounted) setState(() => _sistema = valor);
      }, onError: (Object _) {});
    }
    final inicial = widget.textoInicial;
    if (inicial != null) {
      _original = inicial;
      _texto.text = inicial;
      _carregando = false;
      _agendarValidacao(Duration.zero);
    } else {
      _carregar();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _texto
      ..removeListener(_aoDigitar)
      ..dispose();
    _foco.dispose();
    super.dispose();
  }

  String get _baseDir => widget.baseDir ?? bibliotecaDir();

  Future<void> _carregar() async {
    setState(() {
      _carregando = true;
      _erroCarga = null;
    });
    try {
      final lido =
          await (widget.carregar ??
              () => carregarDaBiblioteca(baseDir: _baseDir, id: widget.id))();
      if (!mounted) return;
      _original = lido;
      _texto.text = lido;
      setState(() => _carregando = false);
      _agendarValidacao(Duration.zero);
    } on Object catch (erro) {
      if (!mounted) return;
      setState(() {
        _carregando = false;
        _erroCarga = '$erro';
      });
    }
  }

  void _aoDigitar() {
    if (!mounted) return;
    setState(() {});
    _agendarValidacao(widget.atrasoDaValidacao);
  }

  void _agendarValidacao(Duration depois) {
    _timer?.cancel();
    _timer = Timer(depois, _validarAgora);
  }

  Future<void> _validarAgora() async {
    final geracao = ++_geracaoValidacao;
    final texto = _texto.text;
    if (mounted) setState(() => _validando = true);
    try {
      final detalhe = await (widget.validar ?? (t) => readSong(input: t))(
        texto,
      );
      if (!mounted || geracao != _geracaoValidacao) return;
      setState(() {
        _detalhe = detalhe;
        _erroSintaxe = null;
        _validando = false;
      });
    } on Object catch (erro) {
      if (!mounted || geracao != _geracaoValidacao) return;
      setState(() {
        _detalhe = null;
        _erroSintaxe = '$erro';
        _validando = false;
      });
    }
  }

  Future<void> _salvar() async {
    if (!_podeSalvar) return;
    final l10n = CoreL10n.of(context);
    final mensageiro = ScaffoldMessenger.of(context);
    final texto = _texto.text;
    setState(() => _salvando = true);
    try {
      final salvar =
          widget.salvar ??
          (t) => salvarCifraTexto(
            baseDir: _baseDir,
            id: widget.id,
            chordpro: t,
            origem: OrigemDaCifra.digitada,
          );
      final resultado = await salvar(texto);
      if (!mounted) return;
      Navigator.of(
        context,
      ).pop(CifraEditada(resultado: resultado, texto: texto));
    } on Object catch (erro) {
      if (!mounted) return;
      setState(() => _salvando = false);
      mensageiro.showSnackBar(SnackBar(content: Text(l10n.comumErro('$erro'))));
    }
  }

  Future<void> _tentarSair() async {
    if (!_sujo) {
      if (!mounted) return;
      Navigator.of(context).pop();
      return;
    }
    final l10n = CoreL10n.of(context);
    final descartar = await showDialog<bool>(
      context: context,
      builder: (dialogo) => AlertDialog(
        title: Text(l10n.editorSairSemSalvarTitulo),
        content: Text(l10n.editorSairSemSalvarCorpo),
        actions: <Widget>[
          TextButton(
            key: const Key('editor-continuar'),
            onPressed: () => Navigator.of(dialogo).pop(false),
            child: Text(l10n.editorContinuarEditando),
          ),
          TextButton(
            key: const Key('editor-descartar'),
            onPressed: () => Navigator.of(dialogo).pop(true),
            child: Text(l10n.editorDescartar),
          ),
        ],
      ),
    );
    if (descartar == true && mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = CoreL10n.of(context);
    final cores = Theme.of(context).colorScheme;
    return PopScope(
      canPop: !_sujo,
      onPopInvokedWithResult: (didPop, resultado) {
        if (!didPop) unawaited(_tentarSair());
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text('${l10n.cifraEditar} · ${widget.titulo}'),
          actions: <Widget>[
            TextButton(
              key: const Key('editor-salvar'),
              onPressed: _podeSalvar ? _salvar : null,
              child: Text(l10n.editorSalvar),
            ),
          ],
        ),
        body: _corpo(l10n, cores),
      ),
    );
  }

  Widget _corpo(CoreL10n l10n, ColorScheme cores) {
    if (_carregando) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_erroCarga != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                l10n.comumErro(_erroCarga!),
                textAlign: TextAlign.center,
                style: TextStyle(color: cores.error),
              ),
              const SizedBox(height: 12),
              TextButton(
                key: const Key('editor-tentar-novamente'),
                onPressed: _carregar,
                child: Text(l10n.comumTentarNovamente),
              ),
            ],
          ),
        ),
      );
    }
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            l10n.editorDica,
            style: KentronType.bodyMd.copyWith(
              fontSize: 13,
              color: KentronColors.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            key: const Key('editor-cifra-texto'),
            controller: _texto,
            focusNode: _foco,
            enabled: !_salvando,
            maxLines: null,
            minLines: 10,
            keyboardType: TextInputType.multiline,
            style: const TextStyle(fontFamily: 'monospace', fontSize: 14),
            decoration: const InputDecoration(border: OutlineInputBorder()),
          ),
          if (_erroSintaxe != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                l10n.comumErro(_erroSintaxe!),
                key: const Key('editor-erro'),
                style: TextStyle(color: cores.error, fontSize: 13),
              ),
            ),
          if (_validando)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: LinearProgressIndicator(),
            ),
          if (_detalhe != null) ...<Widget>[
            const SizedBox(height: 16),
            KentronSectionTitle(l10n.editorPrevia),
            const SizedBox(height: 8),
            Container(
              key: const Key('editor-previa'),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: KentronColors.surfaceContainerLow,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: KentronColors.borderSubtle),
              ),
              child: CifraRenderizada(cifra: _detalhe!, sistema: _sistema),
            ),
          ],
        ],
      ),
    );
  }
}
