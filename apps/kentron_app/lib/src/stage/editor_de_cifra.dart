import 'dart:async';

import 'package:core_l10n/core_l10n.dart';
import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:kentron_app/src/design/kentron_widgets.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/rust/revisoes.dart';
import 'package:kentron_app/src/stage/biblioteca_dir.dart';
import 'package:kentron_app/src/stage/cifra_editavel.dart';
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

enum _ModoDoEditor { toque, json, chordpro }

class _EscolhaDeAcorde {
  const _EscolhaDeAcorde.aplicar(this.acorde) : remover = false;
  const _EscolhaDeAcorde.remover() : acorde = null, remover = true;

  final String? acorde;
  final bool remover;
}

class _EditorDeCifraPageState extends State<EditorDeCifraPage> {
  final TextEditingController _texto = TextEditingController();
  final TextEditingController _json = TextEditingController();
  final FocusNode _foco = FocusNode();
  final FocusNode _focoJson = FocusNode();
  String _original = '';
  bool _carregando = true;
  String? _erroCarga;
  SongDetail? _detalhe;
  CifraEditavel? _modelo;
  String? _erroSintaxe;
  String? _erroJson;
  bool _validando = false;
  bool _salvando = false;
  bool _ignorarJson = false;
  _ModoDoEditor _modo = _ModoDoEditor.toque;
  SistemaDeNotacao _sistema = SistemaDeNotacao.common;
  Timer? _timer;
  int _geracaoValidacao = 0;

  bool get _sujo =>
      !_carregando &&
      _erroCarga == null &&
      (_texto.text != _original || _erroJson != null);

  bool get _podeSalvar =>
      !_carregando &&
      _erroCarga == null &&
      !_salvando &&
      _sujo &&
      _detalhe != null &&
      _erroSintaxe == null &&
      _erroJson == null &&
      !_validando;

  @override
  void initState() {
    super.initState();
    _texto.addListener(_aoDigitar);
    _json.addListener(_aoDigitarJson);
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
      _aplicarTextoCarregado(inicial);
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
    _json
      ..removeListener(_aoDigitarJson)
      ..dispose();
    _foco.dispose();
    _focoJson.dispose();
    super.dispose();
  }

  String get _baseDir => widget.baseDir ?? bibliotecaDir();

  CifraEditavel? _tentarModelo(String chordpro) {
    try {
      return CifraEditavel.parse(chordpro);
    } on Object {
      return null;
    }
  }

  void _aplicarTextoCarregado(String texto) {
    _original = texto;
    _texto.text = texto;
    _modelo = _tentarModelo(texto);
    _carregando = false;
    _ignorarJson = true;
    _json.text = _modelo?.jsonBonito() ?? '';
    _ignorarJson = false;
    _agendarValidacao(Duration.zero);
  }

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
      setState(() => _aplicarTextoCarregado(lido));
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
    setState(() => _modelo = _tentarModelo(_texto.text));
    _agendarValidacao(widget.atrasoDaValidacao);
  }

  void _aoDigitarJson() {
    if (_ignorarJson || !mounted) return;
    CifraEditavel? modelo;
    String? erro;
    try {
      modelo = CifraEditavel.deJson(_json.text);
    } on Object catch (e) {
      erro = '$e';
    }
    if (modelo == null) {
      setState(() => _erroJson = erro ?? 'JSON inválido');
      return;
    }
    final chordpro = modelo.paraChordPro();
    setState(() {
      _erroJson = null;
      _modelo = modelo;
    });
    if (chordpro != _texto.text) {
      _texto.text = chordpro;
    }
  }

  Future<void> _mudarModo(_ModoDoEditor novo) async {
    if (novo == _modo) return;
    // JSON inválido não é descartado em silêncio ao trocar de aba: fica no
    // campo com o erro até o músico corrigir.
    if (_modo == _ModoDoEditor.json && _erroJson != null) return;
    if (novo == _ModoDoEditor.json) {
      final modelo = _modelo ?? _tentarModelo(_texto.text);
      _ignorarJson = true;
      _json.text = modelo?.jsonBonito() ?? '';
      _ignorarJson = false;
      _erroJson = null;
    }
    if (mounted) setState(() => _modo = novo);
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

  static const List<String> _raizes = <String>[
    'C',
    'C#',
    'D',
    'D#',
    'E',
    'F',
    'F#',
    'G',
    'G#',
    'A',
    'A#',
    'B',
  ];

  static const List<String> _dissonancias = <String>[
    '7',
    'm7',
    'maj7',
    '9',
    'maj9',
    'add9',
    '6',
    'm6',
    'dim',
    'aug',
    'sus2',
    'sus4',
    '5',
    '11',
    '13',
  ];

  static const Map<String, String> _enarmonicos = <String, String>{
    'Db': 'C#',
    'Eb': 'D#',
    'Gb': 'F#',
    'Ab': 'G#',
    'Bb': 'A#',
    'Cb': 'B',
    'Fb': 'E',
    'E#': 'F',
    'B#': 'C',
  };

  String _raizDe(String acorde) {
    final m = RegExp(r'^([A-G][#b]?)').firstMatch(acorde.trim());
    if (m == null) return 'C';
    final bruta = m.group(1)!;
    final normal = _enarmonicos[bruta] ?? bruta;
    return _raizes.contains(normal) ? normal : 'C';
  }

  String _comArticulacao(AcordeEditavel acorde) {
    final prefixo = acorde.articulacao == 'push'
        ? '^'
        : (acorde.articulacao == 'acento' ? '>' : '');
    final sufixo = acorde.articulacao == 'let_ring' ? '<>' : '';
    return '$prefixo${acorde.chord}$sufixo';
  }

  /// Trechos de letra (palavras) com o intervalo de colunas em que caem. Linha
  /// sem letra (só acordes) vira um trecho único para poder editá-la.
  List<({int inicio, int fim, String texto})> _trechosDaLetra(String texto) {
    final achados = RegExp(r'\S+').allMatches(texto).toList();
    if (achados.isEmpty) {
      return <({int inicio, int fim, String texto})>[
        (inicio: 0, fim: 1, texto: ''),
      ];
    }
    return <({int inicio, int fim, String texto})>[
      for (var i = 0; i < achados.length; i++)
        (
          inicio: achados[i].start,
          fim: i == achados.length - 1
              ? achados[i].end + 1
              : achados[i].end,
          texto: achados[i].group(0)!,
        ),
    ];
  }

  void _aplicarMudancaNoModelo(void Function(CifraEditavel) mudar) {
    final atual = CifraEditavel.parse(_texto.text);
    mudar(atual);
    final novo = atual.paraChordPro();
    if (novo == _texto.text) {
      setState(() => _modelo = atual);
    } else {
      _texto.text = novo;
    }
  }

  Future<void> _abrirSeletorDeAcorde(
    int secao,
    int linha,
    ({int inicio, int fim, String texto}) trecho,
    List<AcordeEditavel> atuais,
  ) async {
    if (_salvando) return;
    final l10n = CoreL10n.of(context);
    final escolha = await showModalBottomSheet<_EscolhaDeAcorde>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _EscolherAcordeSheet(
        trecho: trecho.texto,
        atuais: <String>[for (final a in atuais) _comArticulacao(a)],
        inicial: _raizDe(atuais.isNotEmpty ? atuais.first.chord : 'C'),
        l10n: l10n,
      ),
    );
    if (!mounted || escolha == null) return;
    final posicao = atuais.isNotEmpty ? atuais.first.position : trecho.inicio;
    _aplicarMudancaNoModelo((modelo) {
      final linhaAlvo = modelo.sections[secao].lines[linha];
      linhaAlvo.chords.removeWhere(
        (a) => a.position >= trecho.inicio && a.position < trecho.fim,
      );
      if (!escolha.remover && escolha.acorde != null) {
        linhaAlvo.chords.add(
          AcordeEditavel(position: posicao, chord: escolha.acorde!),
        );
      }
    });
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
          title: NomeDaTela(widget.titulo, detalhe: l10n.cifraEditar),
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
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: <Widget>[
              ChoiceChip(
                key: const Key('editor-modo-toque'),
                label: Text(l10n.editorModoToque),
                selected: _modo == _ModoDoEditor.toque,
                onSelected: (_) => _mudarModo(_ModoDoEditor.toque),
              ),
              ChoiceChip(
                key: const Key('editor-modo-json'),
                label: Text(l10n.editorModoJson),
                selected: _modo == _ModoDoEditor.json,
                onSelected: (_) => _mudarModo(_ModoDoEditor.json),
              ),
              ChoiceChip(
                key: const Key('editor-modo-chordpro'),
                label: Text(l10n.editorModoChordPro),
                selected: _modo == _ModoDoEditor.chordpro,
                onSelected: (_) => _mudarModo(_ModoDoEditor.chordpro),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ...switch (_modo) {
            _ModoDoEditor.toque => _corpoToque(l10n, cores),
            _ModoDoEditor.json => _corpoJson(l10n, cores),
            _ModoDoEditor.chordpro => _corpoChordPro(l10n, cores),
          },
        ],
      ),
    );
  }

  List<Widget> _corpoToque(CoreL10n l10n, ColorScheme cores) {
    final modelo = _modelo;
    final filhos = <Widget>[
      Text(
        l10n.editorToqueDica,
        style: KentronType.bodyMd.copyWith(
          fontSize: 13,
          color: KentronColors.onSurfaceVariant,
        ),
      ),
      if (modelo == null)
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Text(
            l10n.comumErro('cifra não reconhecida'),
            style: TextStyle(color: cores.error),
          ),
        ),
      if (_erroSintaxe != null && modelo != null)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(
            l10n.comumErro(_erroSintaxe!),
            style: TextStyle(color: cores.error, fontSize: 13),
          ),
        ),
    ];
    if (modelo == null) return filhos;
    for (var si = 0; si < modelo.sections.length; si++) {
      final secao = modelo.sections[si];
      if (secao.name != null) {
        filhos.add(
          Padding(
            padding: const EdgeInsets.only(top: 12, bottom: 4),
            child: Text(
              secao.name!,
              style: Theme.of(
                context,
              ).textTheme.labelLarge?.copyWith(color: cores.primary),
            ),
          ),
        );
      }
      for (var li = 0; li < secao.lines.length; li++) {
        final linha = secao.lines[li];
        final trechos = _trechosDaLetra(linha.text);
        final tiles = <Widget>[];
        for (var ti = 0; ti < trechos.length; ti++) {
          final trecho = trechos[ti];
          final noTrecho = <AcordeEditavel>[
            for (final acorde in linha.chords)
              if (acorde.position >= trecho.inicio &&
                  acorde.position < trecho.fim)
                acorde,
          ];
          tiles.add(
            InkWell(
              key: Key('editor-trecho-$si-$li-$ti'),
              onTap: () =>
                  _abrirSeletorDeAcorde(si, li, trecho, noTrecho),
              borderRadius: BorderRadius.circular(6),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 6,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: noTrecho.isEmpty
                      ? KentronColors.surfaceContainerLow
                      : KentronColors.primaryContainer.withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                    color: noTrecho.isEmpty
                        ? KentronColors.borderSubtle
                        : cores.primary.withValues(alpha: 0.45),
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      noTrecho.isEmpty
                          ? '—'
                          : noTrecho.map(_comArticulacao).join(' '),
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: noTrecho.isEmpty
                            ? cores.onSurfaceVariant
                            : cores.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      trecho.texto.isEmpty ? '—' : trecho.texto,
                      style: KentronType.bodyMd.copyWith(fontSize: 15),
                    ),
                  ],
                ),
              ),
            ),
          );
        }
        filhos.add(
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Wrap(spacing: 4, runSpacing: 6, children: tiles),
          ),
        );
      }
    }
    return filhos;
  }

  List<Widget> _corpoJson(CoreL10n l10n, ColorScheme cores) => <Widget>[
    Text(
      l10n.editorJsonDica,
      style: KentronType.bodyMd.copyWith(
        fontSize: 13,
        color: KentronColors.onSurfaceVariant,
      ),
    ),
    const SizedBox(height: 10),
    TextField(
      key: const Key('editor-json-texto'),
      controller: _json,
      focusNode: _focoJson,
      enabled: !_salvando,
      maxLines: null,
      minLines: 12,
      keyboardType: TextInputType.multiline,
      style: const TextStyle(fontFamily: KentronType.mono, fontSize: 12),
      decoration: const InputDecoration(border: OutlineInputBorder()),
    ),
    if (_erroJson != null)
      Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Text(
          l10n.editorJsonInvalido(_erroJson!),
          key: const Key('editor-erro-json'),
          style: TextStyle(color: cores.error, fontSize: 13),
        ),
      ),
    if (_validando)
      const Padding(
        padding: EdgeInsets.only(top: 8),
        child: LinearProgressIndicator(),
      ),
  ];

  List<Widget> _corpoChordPro(CoreL10n l10n, ColorScheme cores) => <Widget>[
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
      style: const TextStyle(fontFamily: KentronType.mono, fontSize: 14),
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
  ];
}

/// A folha de escolha de acorde: nota (raiz) e as 12 maiores, 12 menores e as
/// dissonâncias sobre a raiz selecionada. Devolve a escolha e fecha.
class _EscolherAcordeSheet extends StatefulWidget {
  const _EscolherAcordeSheet({
    required this.trecho,
    required this.atuais,
    required this.inicial,
    required this.l10n,
  });

  final String trecho;
  final List<String> atuais;
  final String inicial;
  final CoreL10n l10n;

  @override
  State<_EscolherAcordeSheet> createState() => _EscolherAcordeSheetState();
}

class _EscolherAcordeSheetState extends State<_EscolherAcordeSheet> {
  late String _raiz = widget.inicial;

  void _aplicar(String acorde) =>
      Navigator.of(context).pop(_EscolhaDeAcorde.aplicar(acorde));

  @override
  Widget build(BuildContext context) {
    final l10n = widget.l10n;
    final cores = Theme.of(context).colorScheme;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              l10n.editorEscolherAcorde(
                widget.trecho.isEmpty ? '—' : widget.trecho,
              ),
              key: const Key('editor-escolher-acorde'),
              style: Theme.of(context).textTheme.titleMedium,
            ),
            if (widget.atuais.isNotEmpty) ...<Widget>[
              const SizedBox(height: 4),
              Text(
                widget.atuais.join(' '),
                style: Theme.of(
                  context,
                ).textTheme.labelLarge?.copyWith(color: cores.primary),
              ),
              TextButton.icon(
                key: const Key('editor-remover-acorde'),
                onPressed: () =>
                    Navigator.of(context).pop(const _EscolhaDeAcorde.remover()),
                icon: const Icon(Icons.delete_outline, size: 18),
                label: Text(l10n.editorRemoverAcorde),
              ),
            ],
            const SizedBox(height: 12),
            Text(l10n.editorRaiz, style: Theme.of(context).textTheme.labelMedium),
            const SizedBox(height: 4),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: <Widget>[
                for (final raiz in _EditorDeCifraPageState._raizes)
                  ChoiceChip(
                    key: Key('editor-raiz-$raiz'),
                    label: Text(raiz),
                    selected: _raiz == raiz,
                    onSelected: (_) => setState(() => _raiz = raiz),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              l10n.editorAcordesMaiores,
              style: Theme.of(context).textTheme.labelMedium,
            ),
            const SizedBox(height: 4),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: <Widget>[
                for (final raiz in _EditorDeCifraPageState._raizes)
                  ActionChip(
                    key: Key('editor-acorde-$raiz'),
                    label: Text(raiz),
                    onPressed: () => _aplicar(raiz),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              l10n.editorAcordesMenores,
              style: Theme.of(context).textTheme.labelMedium,
            ),
            const SizedBox(height: 4),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: <Widget>[
                for (final raiz in _EditorDeCifraPageState._raizes)
                  ActionChip(
                    key: Key('editor-acorde-${raiz}m'),
                    label: Text('${raiz}m'),
                    onPressed: () => _aplicar('${raiz}m'),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              l10n.editorAcordesDissonantes(_raiz),
              style: Theme.of(context).textTheme.labelMedium,
            ),
            const SizedBox(height: 4),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: <Widget>[
                for (final sufixo in _EditorDeCifraPageState._dissonancias)
                  ActionChip(
                    key: Key('editor-acorde-$_raiz$sufixo'),
                    label: Text('$_raiz$sufixo'),
                    onPressed: () => _aplicar('$_raiz$sufixo'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
