import 'dart:async';

import 'package:core_l10n/core_l10n.dart';
import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:kentron_app/src/design/kentron_widgets.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/rust/revisoes.dart';
import 'package:kentron_app/src/stage/biblioteca_dir.dart';
import 'package:kentron_app/src/stage/cifra_editavel.dart';
import 'package:kentron_app/src/stage/cifra_renderizada.dart';
import 'package:kentron_app/src/stage/erro_do_nucleo.dart';
import 'package:kentron_app/src/stage/sistemas_de_notacao.dart';
import 'package:flutter/services.dart';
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

/// O **editor nativo de cifras** (ADR-0057): por baixo é sempre o ChordPro
/// canônico da obra, validado pelo mesmo parser do núcleo (`read_song`).
///
/// O músico corrige **sem escrever código** (E-016, F4.3): toca na palavra para
/// mudar o acorde e abre “Editar letra e partes” para mudar o resto. O texto
/// ChordPro e o JSON ficam em “Mais opções”. Toda mudança se desfaz com ↶.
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

enum _ModoDoEditor { toque, letra, json, chordpro }

/// O que se toca para mudar um acorde: uma palavra, ou um acorde de uma linha
/// sem letra. [inicio] é a coluna em que um acorde novo entra.
class _Trecho {
  const _Trecho(this.texto, this.inicio, this.acordes);

  final String texto;
  final int inicio;
  final List<AcordeEditavel> acordes;
}

/// Uma parte da música enquanto a letra dela é editada. [base] é como a parte
/// estava ao abrir: comparar sempre com ela devolve o acorde ao lugar quando a
/// pessoa apaga uma palavra e escreve outra.
class _ParteEmEdicao {
  _ParteEmEdicao(this.base)
    : nome = TextEditingController(text: base.name ?? ''),
      letra = TextEditingController(text: base.letra);

  final SecaoEditavel base;
  final TextEditingController nome;
  final TextEditingController letra;
  final GlobalKey chave = GlobalKey();

  String get _nome => nome.text.trim();

  bool get nomeServe => CifraEditavel.nomeDeParteServe(_nome);

  SecaoEditavel pronta() => base.comLetra(letra.text)
    ..name = _nome.isEmpty ? null : (nomeServe ? _nome : base.name);

  void dispose() {
    nome.dispose();
    letra.dispose();
  }
}

/// A letra é só letra: o que a cifra leria como acorde, comando ou comentário
/// sai do texto digitado ou colado.
final TextInputFormatter _soLetra = TextInputFormatter.withFunction((_, novo) {
  final limpo = novo.text
      .replaceAll(RegExp(r'\[[^\]\n]*\]|[\[\]{}]'), '')
      .replaceAll(RegExp(r'^[ \t]*#+', multiLine: true), '');
  if (limpo == novo.text) return novo;
  final fim = novo.selection.end - (novo.text.length - limpo.length);
  return TextEditingValue(
    text: limpo,
    selection: TextSelection.collapsed(offset: fim.clamp(0, limpo.length)),
  );
});

class _EscolhaDeAcorde {
  const _EscolhaDeAcorde(this.qual, this.acorde);

  /// Qual dos acordes da palavra muda; a palavra pode ter mais de um.
  final int qual;

  /// O acorde novo; `null` tira o que está lá.
  final String? acorde;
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
  String _jsonVisto = '';
  _ModoDoEditor _modo = _ModoDoEditor.toque;
  SistemaDeNotacao _sistema = SistemaDeNotacao.common;
  Timer? _timer;
  int _geracaoValidacao = 0;

  /// Os textos por onde a cifra passou, para ↶ e ↷. [_agora] é o de agora.
  final List<String> _antes = <String>[];
  final List<String> _depois = <String>[];
  String _agora = '';

  /// O que se digita seguido desfaz de uma vez; a pausa fecha o grupo.
  Timer? _grupo;
  static const Duration _pausaDoGrupo = Duration(milliseconds: 800);

  List<_ParteEmEdicao> _partes = <_ParteEmEdicao>[];

  bool get _podeDesfazer =>
      !_salvando && (_antes.isNotEmpty || _erroJson != null);
  bool get _podeRefazer => !_salvando && _depois.isNotEmpty;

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
      _partes.every((p) => p.nomeServe) &&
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
    _grupo?.cancel();
    _largarPartes();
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
    _agora = texto;
    _texto.text = texto;
    _modelo = _tentarModelo(texto);
    _carregando = false;
    _escreverJson();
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
    // O campo também avisa quando só o cursor anda.
    if (!mounted || _texto.text == _agora) return;
    setState(() {
      if (_grupo == null) _antes.add(_agora);
      _depois.clear();
      _agora = _texto.text;
      _modelo = _tentarModelo(_agora);
    });
    _grupo?.cancel();
    _grupo = Timer(_pausaDoGrupo, _fecharGrupo);
    _agendarValidacao(widget.atrasoDaValidacao);
  }

  void _fecharGrupo() {
    _grupo?.cancel();
    _grupo = null;
  }

  void _desfazer() {
    _fecharGrupo();
    // O JSON que não se lê nem chegou à cifra: desfazer é jogá-lo fora.
    if (_erroJson != null) return _irPara(_agora);
    if (_antes.isEmpty) return;
    _depois.add(_agora);
    _irPara(_antes.removeLast());
  }

  void _refazer() {
    _fecharGrupo();
    if (_depois.isEmpty) return;
    _antes.add(_agora);
    _irPara(_depois.removeLast());
  }

  /// Mostra [texto] em qualquer modo, sem contar como mudança nova.
  void _irPara(String texto) {
    setState(() {
      _agora = texto;
      _texto.text = texto;
      _modelo = _tentarModelo(texto);
      _erroJson = null;
      if (_modo == _ModoDoEditor.json) _escreverJson();
      if (_modo == _ModoDoEditor.letra) _abrirPartes();
    });
    _agendarValidacao(Duration.zero);
  }

  void _escreverJson() {
    _ignorarJson = true;
    _jsonVisto = _modelo?.jsonBonito() ?? '';
    _json.text = _jsonVisto;
    _ignorarJson = false;
  }

  void _largarPartes() {
    for (final parte in _partes) {
      parte.dispose();
    }
    _partes = <_ParteEmEdicao>[];
  }

  void _abrirPartes() {
    final velhas = _partes;
    final secoes = _modelo?.sections ?? <SecaoEditavel>[];
    _partes = <_ParteEmEdicao>[
      for (final secao in secoes) _ParteEmEdicao(secao),
      if (secoes.isEmpty) _ParteEmEdicao(SecaoEditavel(name: null)),
    ];
    _largarDepoisDoQuadro(velhas);
  }

  /// Os campos antigos ainda estão na tela até o próximo quadro.
  void _largarDepoisDoQuadro(List<_ParteEmEdicao> velhas) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      for (final parte in velhas) {
        parte.dispose();
      }
    });
  }

  void _aoMudarPartes() {
    final novo = CifraEditavel(
      metadata: _modelo?.metadata ?? <String, String>{},
      sections: <SecaoEditavel>[for (final p in _partes) p.pronta()],
    ).paraChordPro();
    setState(() {});
    _texto.text = novo;
  }

  /// Mexe nas partes inteiras: cada toque desfaz sozinho.
  void _mudarPartes(void Function(List<_ParteEmEdicao>) mudar) {
    _fecharGrupo();
    mudar(_partes);
    _aoMudarPartes();
    _fecharGrupo();
  }

  Future<void> _editarLetra({int parte = 0}) async {
    await _mudarModo(_ModoDoEditor.letra);
    if (parte == 0) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || parte >= _partes.length) return;
      final alvo = _partes[parte].chave.currentContext;
      if (alvo != null) unawaited(Scrollable.ensureVisible(alvo));
    });
  }

  void _aoDigitarJson() {
    // O campo também avisa quando só o cursor anda.
    if (_ignorarJson || !mounted || _json.text == _jsonVisto) return;
    _jsonVisto = _json.text;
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
    if (!mounted) return;
    _fecharGrupo();
    setState(() {
      if (_modo == _ModoDoEditor.letra) {
        final velhas = _partes;
        _partes = <_ParteEmEdicao>[];
        _largarDepoisDoQuadro(velhas);
      }
      _modo = novo;
      if (novo == _ModoDoEditor.letra) _abrirPartes();
      if (novo == _ModoDoEditor.json) {
        _escreverJson();
        _erroJson = null;
      }
    });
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
      avisarErro(mensageiro, l10n.comumNaoDeuCerto, erro);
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

  /// O maior, o menor e as variações, sobre a nota escolhida.
  static const List<String> _variacoes = <String>[
    '',
    'm',
    '7',
    'm7',
    'maj7',
    '9',
    'maj9',
    'add9',
    '6',
    'm6',
    'dim',
    'm7(b5)',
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

  static String _raizDe(String acorde) {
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

  /// O que se toca em cada linha: as palavras, cada uma com os acordes que caem
  /// nela. Linha sem letra dá um trecho por acorde e um para pôr mais um.
  List<_Trecho> _trechosDaLinha(LinhaEditavel linha) {
    final palavras = palavrasDaLinha(linha.text);
    if (palavras.isEmpty) {
      return <_Trecho>[
        for (final a in linha.chords)
          _Trecho('', a.position, <AcordeEditavel>[a]),
        _Trecho('', linha.text.runes.length, const <AcordeEditavel>[]),
      ];
    }
    return <_Trecho>[
      for (var i = 0; i < palavras.length; i++)
        _Trecho(palavras[i].texto, palavras[i].inicio, <AcordeEditavel>[
          for (final a in linha.chords)
            if ((i == 0 || a.position >= palavras[i].inicio) &&
                (i + 1 == palavras.length ||
                    a.position < palavras[i + 1].inicio))
              a,
        ]),
    ];
  }

  Future<void> _abrirSeletorDeAcorde(int secao, int linha, int ordem) async {
    if (_salvando) return;
    final cifra = CifraEditavel.parse(_texto.text);
    final alvo = cifra.sections[secao].lines[linha];
    final trecho = _trechosDaLinha(alvo)[ordem];
    final escolha = await showModalBottomSheet<_EscolhaDeAcorde>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _EscolherAcordeSheet(
        trecho: trecho.texto,
        atuais: <String>[for (final a in trecho.acordes) _comArticulacao(a)],
        nomes: <String>[for (final a in trecho.acordes) a.chord],
        daMusica: cifra.acordesUsados,
      ),
    );
    if (!mounted || escolha == null) return;
    final novo = escolha.acorde;
    if (trecho.acordes.isEmpty) {
      if (novo == null) return;
      alvo.chords.add(AcordeEditavel(position: trecho.inicio, chord: novo));
    } else if (novo == null) {
      alvo.chords.remove(trecho.acordes[escolha.qual]);
    } else {
      trecho.acordes[escolha.qual].chord = novo;
    }
    _fecharGrupo();
    _texto.text = cifra.paraChordPro();
    _fecharGrupo();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = CoreL10n.of(context);
    final cores = Theme.of(context).colorScheme;
    return PopScope(
      canPop: !_sujo && _modo == _ModoDoEditor.toque,
      onPopInvokedWithResult: (didPop, resultado) {
        if (didPop) return;
        // Voltar volta um passo: da letra ou do texto, para os acordes.
        if (_modo != _ModoDoEditor.toque && _erroJson == null) {
          unawaited(_mudarModo(_ModoDoEditor.toque));
        } else {
          unawaited(_tentarSair());
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: NomeDaTela(widget.titulo, detalhe: l10n.cifraEditar),
          actions: acoesDaBarra(context, <AcaoDaBarra>[
            AcaoDaBarra(
              chave: const Key('editor-texto-avancado'),
              icone: Icons.code,
              nome: l10n.editorTextoAvancado,
              fazer: _carregando || _erroCarga != null
                  ? null
                  : () => _mudarModo(_ModoDoEditor.chordpro),
              recolhida: true,
            ),
          ], chaveDoMenu: const Key('editor-mais')),
        ),
        body: Column(
          children: <Widget>[
            Expanded(child: _corpo(l10n, cores)),
            if (!_carregando && _erroCarga == null)
              KentronRodape(
                child: Center(
                  heightFactor: 1,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 480),
                    // Embaixo, perto do polegar: ↶ e ↷ se usam a toda hora, e a
                    // barra fica para o nome da música.
                    child: Row(
                      children: <Widget>[
                        IconButton(
                          key: const Key('editor-desfazer'),
                          tooltip: l10n.comumDesfazer,
                          onPressed: _podeDesfazer ? _desfazer : null,
                          icon: const Icon(Icons.undo),
                        ),
                        IconButton(
                          key: const Key('editor-refazer'),
                          tooltip: l10n.editorRefazer,
                          onPressed: _podeRefazer ? _refazer : null,
                          icon: const Icon(Icons.redo),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: FilledButton(
                            key: const Key('editor-salvar'),
                            onPressed: _podeSalvar ? _salvar : null,
                            child: Text(l10n.editorSalvar),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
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
              FraseDeErro(l10n.stageLoadFailed, detalhe: _erroCarga!),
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
          if (_modo != _ModoDoEditor.toque)
            TextButton.icon(
              key: const Key('editor-modo-toque'),
              onPressed: () => _mudarModo(_ModoDoEditor.toque),
              icon: const Icon(Icons.arrow_back, size: 18),
              label: Text(l10n.editorVoltarAosAcordes),
            ),
          if (_modo == _ModoDoEditor.json || _modo == _ModoDoEditor.chordpro)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Wrap(
                spacing: 8,
                runSpacing: 4,
                children: <Widget>[
                  ChoiceChip(
                    key: const Key('editor-modo-chordpro'),
                    label: Text(l10n.editorModoChordPro),
                    selected: _modo == _ModoDoEditor.chordpro,
                    onSelected: (_) => _mudarModo(_ModoDoEditor.chordpro),
                  ),
                  ChoiceChip(
                    key: const Key('editor-modo-json'),
                    label: Text(l10n.editorModoJson),
                    selected: _modo == _ModoDoEditor.json,
                    onSelected: (_) => _mudarModo(_ModoDoEditor.json),
                  ),
                ],
              ),
            ),
          ...switch (_modo) {
            _ModoDoEditor.toque => _corpoToque(l10n, cores),
            _ModoDoEditor.letra => _corpoLetra(l10n, cores),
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
      _dica(l10n.editorToqueDica),
      if (modelo != null)
        TextButton.icon(
          key: const Key('editor-editar-letra'),
          onPressed: _editarLetra,
          icon: const Icon(Icons.edit_outlined, size: 18),
          label: Text(l10n.editorEditarLetra),
        ),
      if (modelo == null)
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Text(
            l10n.editorCifraInvalida,
            style: TextStyle(color: cores.error),
          ),
        ),
      if (_erroSintaxe != null && modelo != null)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: FraseDeErro(l10n.editorCifraInvalida, detalhe: _erroSintaxe!),
        ),
    ];
    if (modelo == null) return filhos;
    for (var si = 0; si < modelo.sections.length; si++) {
      final secao = modelo.sections[si];
      if (secao.name != null) {
        filhos.add(
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Row(
              children: <Widget>[
                Flexible(
                  child: Text(
                    secao.name!,
                    style: KentronType.bodyMd.copyWith(
                      color: cores.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                IconButton(
                  key: Key('editor-editar-parte-$si'),
                  tooltip: l10n.editorEditarLetra,
                  onPressed: () => _editarLetra(parte: si),
                  icon: const Icon(Icons.edit_outlined, size: 18),
                ),
              ],
            ),
          ),
        );
      }
      for (var li = 0; li < secao.lines.length; li++) {
        final trechos = _trechosDaLinha(secao.lines[li]);
        filhos.add(
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Wrap(
              children: <Widget>[
                for (var ti = 0; ti < trechos.length; ti++)
                  _trechoParaTocar(
                    Key('editor-trecho-$si-$li-$ti'),
                    trechos[ti],
                    l10n,
                    () => _abrirSeletorDeAcorde(si, li, ti),
                  ),
              ],
            ),
          ),
        );
      }
    }
    return filhos;
  }

  Widget _dica(String texto) => Text(
    texto,
    style: KentronType.bodyMd.copyWith(
      fontSize: 14,
      color: KentronColors.onSurfaceVariant,
    ),
  );

  /// Uma palavra com o acorde em cima. O alvo tem 52 px de altura e 48 de
  /// largura mesmo na palavra de uma letra.
  Widget _trechoParaTocar(
    Key chave,
    _Trecho trecho,
    CoreL10n l10n,
    VoidCallback aoTocar,
  ) {
    final porAcorde = trecho.texto.isEmpty && trecho.acordes.isEmpty;
    return InkWell(
      key: chave,
      onTap: aoTocar,
      borderRadius: BorderRadius.circular(8),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 52, minWidth: 48),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(5, 2, 7, 2),
          child: porAcorde
              ? Icon(
                  Icons.add,
                  size: 20,
                  semanticLabel: l10n.editorPorAcorde,
                  color: KentronColors.onSurfaceVariant,
                )
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      trecho.acordes.map(_comArticulacao).join(' '),
                      style: KentronType.bodyMd.copyWith(
                        fontFamily: KentronType.mono,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: KentronColors.secondary,
                      ),
                    ),
                    if (trecho.texto.isNotEmpty)
                      Text(
                        trecho.texto,
                        style: KentronType.bodyMd.copyWith(fontSize: 18),
                      ),
                  ],
                ),
        ),
      ),
    );
  }

  List<Widget> _corpoLetra(CoreL10n l10n, ColorScheme cores) => <Widget>[
    _dica(l10n.editorLetraDica),
    const SizedBox(height: 12),
    for (var i = 0; i < _partes.length; i++) _parteParaEditar(i, l10n),
    TextButton.icon(
      key: const Key('editor-nova-parte'),
      onPressed: () => _novaParte(_partes.length),
      icon: const Icon(Icons.add, size: 18),
      label: Text(l10n.editorNovaParte),
    ),
  ];

  void _novaParte(int onde) => _mudarPartes(
    (partes) =>
        partes.insert(onde, _ParteEmEdicao(SecaoEditavel(name: null))),
  );

  Widget _parteParaEditar(int i, CoreL10n l10n) {
    final parte = _partes[i];
    final temSoAcordes = parte.base.lines.any(
      (l) => l.text.trim().isEmpty && l.chords.isNotEmpty,
    );
    PopupMenuItem<VoidCallback> item(
      String chave,
      IconData icone,
      String nome,
      VoidCallback fazer,
    ) => PopupMenuItem<VoidCallback>(
      key: Key('editor-parte-$i-$chave'),
      value: fazer,
      child: Row(
        children: <Widget>[
          Icon(icone),
          const SizedBox(width: 12),
          Flexible(child: Text(nome)),
        ],
      ),
    );
    return Padding(
      key: parte.chave,
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: TextField(
                  key: Key('editor-parte-$i-nome'),
                  controller: parte.nome,
                  enabled: !_salvando,
                  onChanged: (_) => _aoMudarPartes(),
                  textCapitalization: TextCapitalization.sentences,
                  inputFormatters: <TextInputFormatter>[_soLetra],
                  decoration: InputDecoration(
                    labelText: l10n.editorNomeDaParte,
                    hintText: l10n.editorNomeDaParteExemplo,
                    errorText: parte.nomeServe
                        ? null
                        : l10n.editorNomePareceAcorde,
                    errorMaxLines: 3,
                    border: const OutlineInputBorder(),
                  ),
                ),
              ),
              PopupMenuButton<VoidCallback>(
                key: Key('editor-parte-$i-mais'),
                tooltip: l10n.stageMore,
                enabled: !_salvando,
                onSelected: (fazer) => fazer(),
                itemBuilder: (_) => <PopupMenuEntry<VoidCallback>>[
                  if (i > 0)
                    item(
                      'subir',
                      Icons.arrow_upward,
                      l10n.editorSubirParte,
                      () => _mudarPartes(
                        (p) => p.insert(i - 1, p.removeAt(i)),
                      ),
                    ),
                  if (i + 1 < _partes.length)
                    item(
                      'descer',
                      Icons.arrow_downward,
                      l10n.editorDescerParte,
                      () => _mudarPartes(
                        (p) => p.insert(i + 1, p.removeAt(i)),
                      ),
                    ),
                  item(
                    'nova',
                    Icons.add,
                    l10n.editorNovaParteDepois,
                    () => _novaParte(i + 1),
                  ),
                  if (_partes.length > 1) ...<PopupMenuEntry<VoidCallback>>[
                    const PopupMenuDivider(),
                    item(
                      'tirar',
                      Icons.delete_outline,
                      l10n.editorTirarParte,
                      () => _mudarPartes((p) {
                        _largarDepoisDoQuadro(<_ParteEmEdicao>[p.removeAt(i)]);
                      }),
                    ),
                  ],
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            key: Key('editor-parte-$i-letra'),
            controller: parte.letra,
            enabled: !_salvando,
            onChanged: (_) => _aoMudarPartes(),
            maxLines: null,
            minLines: 2,
            keyboardType: TextInputType.multiline,
            textCapitalization: TextCapitalization.sentences,
            inputFormatters: <TextInputFormatter>[_soLetra],
            style: KentronType.bodyMd.copyWith(fontSize: 16),
            decoration: InputDecoration(
              labelText: l10n.editorLetraDaParte,
              alignLabelWithHint: true,
              helperText: temSoAcordes ? l10n.editorLinhasSoDeAcordes : null,
              helperMaxLines: 2,
              border: const OutlineInputBorder(),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _corpoJson(CoreL10n l10n, ColorScheme cores) => <Widget>[
    _dica(l10n.editorJsonDica),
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
        child: FraseDeErro(
          l10n.editorJsonInvalido,
          key: const Key('editor-erro-json'),
          detalhe: _erroJson!,
        ),
      ),
    if (_validando)
      const Padding(
        padding: EdgeInsets.only(top: 8),
        child: LinearProgressIndicator(),
      ),
  ];

  List<Widget> _corpoChordPro(CoreL10n l10n, ColorScheme cores) => <Widget>[
    _dica(l10n.editorDica),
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
        child: FraseDeErro(
          l10n.editorCifraInvalida,
          key: const Key('editor-erro'),
          detalhe: _erroSintaxe!,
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

/// A folha de escolha de acorde. Primeiro os que a música já usa; a nota e as
/// variações dela ficam em “Outro acorde”. Devolve a escolha e fecha.
class _EscolherAcordeSheet extends StatefulWidget {
  const _EscolherAcordeSheet({
    required this.trecho,
    required this.atuais,
    required this.nomes,
    required this.daMusica,
  });

  final String trecho;

  /// Os acordes que já estão ali, como a cifra os escreve.
  final List<String> atuais;

  /// Os mesmos, sem a marca de ataque.
  final List<String> nomes;
  final List<String> daMusica;

  @override
  State<_EscolherAcordeSheet> createState() => _EscolherAcordeSheetState();
}

class _EscolherAcordeSheetState extends State<_EscolherAcordeSheet> {
  int _qual = 0;
  late String _raiz = _raizDaAtual();
  late bool _outro = widget.daMusica.isEmpty;

  /// “Outro acorde” abre na nota do acorde que está ali.
  String _raizDaAtual() => widget.nomes.isEmpty
      ? 'C'
      : _EditorDeCifraPageState._raizDe(widget.nomes[_qual]);

  void _fechar(String? acorde) =>
      Navigator.of(context).pop(_EscolhaDeAcorde(_qual, acorde));

  Widget _titulo(String texto) => Padding(
    padding: const EdgeInsets.only(top: 12, bottom: 4),
    child: Text(
      texto,
      style: KentronType.bodyMd.copyWith(
        fontSize: 14,
        color: KentronColors.onSurfaceVariant,
      ),
    ),
  );

  /// Um acorde para tocar: 48 px de altura e 56 de largura.
  Widget _acorde(
    Key chave,
    String nome,
    VoidCallback aoTocar, {
    bool marcado = false,
  }) => ChoiceChip(
    key: chave,
    showCheckmark: false,
    selected: marcado,
    onSelected: (_) => aoTocar(),
    label: ConstrainedBox(
      constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
      child: Center(
        widthFactor: 1,
        heightFactor: 1,
        child: Text(
          nome,
          style: const TextStyle(fontFamily: KentronType.mono, fontSize: 16),
        ),
      ),
    ),
  );

  Widget _fileira(List<Widget> acordes) =>
      Wrap(spacing: 8, runSpacing: 4, children: acordes);

  @override
  Widget build(BuildContext context) {
    final l10n = CoreL10n.of(context);
    final cores = Theme.of(context).colorScheme;
    final atual = widget.nomes.isEmpty ? null : widget.nomes[_qual];
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    widget.trecho.isEmpty
                        ? l10n.editorEscolherAcordeSemLetra
                        : l10n.editorEscolherAcorde(widget.trecho),
                    key: const Key('editor-escolher-acorde'),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                if (atual != null)
                  TextButton.icon(
                    key: const Key('editor-remover-acorde'),
                    style: TextButton.styleFrom(foregroundColor: cores.error),
                    onPressed: () => _fechar(null),
                    icon: const Icon(Icons.delete_outline, size: 18),
                    label: Text(l10n.editorRemoverAcorde),
                  ),
              ],
            ),
            if (widget.atuais.length > 1) ...<Widget>[
              _titulo(l10n.editorQualAcorde),
              _fileira(<Widget>[
                for (var i = 0; i < widget.atuais.length; i++)
                  _acorde(
                    Key('editor-qual-$i'),
                    widget.atuais[i],
                    () => setState(() {
                      _qual = i;
                      _raiz = _raizDaAtual();
                    }),
                    marcado: _qual == i,
                  ),
              ]),
            ],
            if (widget.daMusica.isNotEmpty) ...<Widget>[
              _titulo(l10n.editorNestaMusica),
              _fileira(<Widget>[
                for (final nome in widget.daMusica)
                  _acorde(
                    Key('editor-da-musica-$nome'),
                    nome,
                    () => _fechar(nome),
                    marcado: nome == atual,
                  ),
              ]),
            ],
            if (!_outro)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: TextButton.icon(
                  key: const Key('editor-outro-acorde'),
                  onPressed: () => setState(() => _outro = true),
                  icon: const Icon(Icons.expand_more, size: 18),
                  label: Text(l10n.editorOutroAcorde),
                ),
              )
            else ...<Widget>[
              _titulo(l10n.editorRaiz),
              _fileira(<Widget>[
                for (final raiz in _EditorDeCifraPageState._raizes)
                  _acorde(
                    Key('editor-raiz-$raiz'),
                    raiz,
                    () => setState(() => _raiz = raiz),
                    marcado: _raiz == raiz,
                  ),
              ]),
              _titulo(l10n.editorAcordesDissonantes(_raiz)),
              _fileira(<Widget>[
                for (final sufixo in _EditorDeCifraPageState._variacoes)
                  _acorde(
                    Key('editor-acorde-$_raiz$sufixo'),
                    '$_raiz$sufixo',
                    () => _fechar('$_raiz$sufixo'),
                  ),
              ]),
            ],
          ],
        ),
      ),
    );
  }
}
