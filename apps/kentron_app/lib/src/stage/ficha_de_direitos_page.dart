import 'dart:async';

import 'package:core_l10n/core_l10n.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/services.dart';
import 'package:kentron_app/src/design/kentron_widgets.dart';
import 'package:kentron_app/src/rust/ficha_direitos.dart';
import 'package:kentron_app/src/stage/agenda_editor_page.dart' show agora;
import 'package:kentron_app/src/stage/biblioteca_dir.dart';
import 'package:kentron_app/src/stage/erro_do_nucleo.dart';
import 'package:kentron_app/src/stage/sair_sem_salvar.dart';
import 'package:material_ui/material_ui.dart';

/// Lê a ficha de direitos da música pelo núcleo. Função de topo para a tela
/// receber a operação por injeção (dublê nos testes, ponte no app real).
Future<FichaDeDireitos> carregarFichaDeDireitosDoNucleo({
  required String baseDir,
  required String id,
  required int anoCorrente,
}) => lerFichaDeDireitos(baseDir: baseDir, id: id, anoCorrente: anoCorrente);

/// Grava a ficha de direitos da música pelo núcleo.
Future<FichaDeDireitos> salvarFichaDeDireitosNoNucleo({
  required String baseDir,
  required String id,
  required DadosDaFichaDeDireitos dados,
  required int anoCorrente,
}) => salvarFichaDeDireitos(
  baseDir: baseDir,
  id: id,
  dados: dados,
  anoCorrente: anoCorrente,
);

/// Ficha de direitos de uma música (ADR-0012, E-016): autor, ano da obra,
/// falecimento, fonte e, opcionalmente, tradução/adaptação.
///
/// O campo visual é curto de propósito: os dados principais ficam à vista e a
/// adaptação fica recolhida. O resultado do veredito é do motor — a tela não
/// decide licença nem afirma domínio público por conta própria.
class FichaDeDireitosPage extends StatefulWidget {
  const FichaDeDireitosPage({
    super.key,
    required this.titulo,
    required this.id,
    this.diretorioBase,
    this.carregar = carregarFichaDeDireitosDoNucleo,
    this.salvar = salvarFichaDeDireitosNoNucleo,
    this.relogio = agora,
  });

  final String titulo;
  final String id;
  final String? diretorioBase;

  final Future<FichaDeDireitos> Function({
    required String baseDir,
    required String id,
    required int anoCorrente,
  })
  carregar;

  final Future<FichaDeDireitos> Function({
    required String baseDir,
    required String id,
    required DadosDaFichaDeDireitos dados,
    required int anoCorrente,
  })
  salvar;

  final DateTime Function() relogio;

  @override
  State<FichaDeDireitosPage> createState() => _FichaDeDireitosPageState();
}

class _FichaDeDireitosPageState extends State<FichaDeDireitosPage> {
  late final _autor = _controle();
  late final _anoObra = _controle();
  late final _autorMorte = _controle();
  late final _base = _controle();
  late final _adaptador = _controle();
  late final _adaptadorMorte = _controle();
  late final _obraOriginal = _controle();

  late final List<TextEditingController> _todos = <TextEditingController>[
    _autor,
    _anoObra,
    _autorMorte,
    _base,
    _adaptador,
    _adaptadorMorte,
    _obraOriginal,
  ];

  final _rolagem = ScrollController();
  List<String> _aoAbrir = const <String>[];
  FichaDeDireitos? _ficha;
  bool _carregando = true;
  bool _salvando = false;
  String? _erroCarga;
  String? _erroSalvar;

  String get _diretorio => widget.diretorioBase ?? bibliotecaDir();

  TextEditingController _controle([String? texto]) =>
      TextEditingController(text: texto ?? '')..addListener(_mudouTexto);

  void _mudouTexto() {
    if (mounted) setState(() {});
  }

  List<String> _textos() => <String>[for (final c in _todos) c.text.trim()];

  bool get _mudou => !listEquals(_textos(), _aoAbrir);

  /// Ano digitado: vazio é permitido (ficha parcial), mas zero ou inválido
  /// aparece no campo e segura o Salvar.
  bool _anoInvalido(TextEditingController campo) {
    final texto = campo.text.trim();
    if (texto.isEmpty) return false;
    final ano = int.tryParse(texto);
    return ano == null || ano < 1 || ano > 9999;
  }

  bool get _temAnoInvalido =>
      _anoInvalido(_anoObra) ||
      _anoInvalido(_autorMorte) ||
      _anoInvalido(_adaptadorMorte);

  int? _ano(TextEditingController campo) {
    final texto = campo.text.trim();
    return texto.isEmpty ? null : int.tryParse(texto);
  }

  String? _preenchido(TextEditingController campo) {
    final texto = campo.text.trim();
    return texto.isEmpty ? null : texto;
  }

  @override
  void initState() {
    super.initState();
    unawaited(_carregar());
  }

  @override
  void dispose() {
    for (final c in _todos) {
      c.dispose();
    }
    _rolagem.dispose();
    super.dispose();
  }

  Future<void> _carregar() async {
    setState(() {
      _carregando = true;
      _erroCarga = null;
    });
    try {
      final ficha = await widget.carregar(
        baseDir: _diretorio,
        id: widget.id,
        anoCorrente: widget.relogio().year,
      );
      if (!mounted) return;
      _autor.text = ficha.autor ?? '';
      _anoObra.text = ficha.anoObra?.toString() ?? '';
      _autorMorte.text = ficha.autorMorte?.toString() ?? '';
      _base.text = ficha.base ?? '';
      _adaptador.text = ficha.adaptador ?? '';
      _adaptadorMorte.text = ficha.adaptadorMorte?.toString() ?? '';
      _obraOriginal.text = ficha.obraOriginal ?? '';
      setState(() {
        _ficha = ficha;
        _aoAbrir = _textos();
        _carregando = false;
      });
    } on Object catch (erro) {
      if (!mounted) return;
      setState(() {
        _carregando = false;
        _erroCarga = '$erro';
      });
    }
  }

  Future<void> _salvar() async {
    if (_salvando || _temAnoInvalido || !_mudou) return;
    setState(() {
      _salvando = true;
      _erroSalvar = null;
    });
    try {
      await widget.salvar(
        baseDir: _diretorio,
        id: widget.id,
        dados: DadosDaFichaDeDireitos(
          autor: _preenchido(_autor),
          anoObra: _ano(_anoObra),
          autorMorte: _ano(_autorMorte),
          adaptador: _preenchido(_adaptador),
          adaptadorMorte: _ano(_adaptadorMorte),
          obraOriginal: _preenchido(_obraOriginal),
          base: _preenchido(_base),
        ),
        anoCorrente: widget.relogio().year,
      );
      if (mounted) Navigator.of(context).pop(true);
    } on Object catch (erro) {
      if (!mounted) return;
      FocusManager.instance.primaryFocus?.unfocus();
      setState(() {
        _salvando = false;
        _erroSalvar = '$erro';
      });
      _rolagem.jumpTo(0);
    }
  }

  Future<void> _tentarSair() async {
    if (_salvando) return;
    final l10n = CoreL10n.of(context);
    final saida = await perguntarAntesDeSair(
      context,
      titulo: l10n.direitosSairTitulo,
      salvar: l10n.direitosSalvar,
    );
    if (!mounted || saida == null) return;
    if (saida == Saida.descartar) {
      Navigator.of(context).pop();
      return;
    }
    if (_temAnoInvalido) return _rolagem.jumpTo(0);
    await _salvar();
  }

  Widget _campo(
    String nome,
    TextEditingController controle, {
    required String chave,
    String? dica,
    String? erro,
    int? digitos,
    bool ultimo = false,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextField(
      key: Key(chave),
      controller: controle,
      keyboardType: digitos == null ? null : TextInputType.number,
      inputFormatters: <TextInputFormatter>[
        if (digitos != null) ...<TextInputFormatter>[
          FilteringTextInputFormatter.digitsOnly,
          LengthLimitingTextInputFormatter(digitos),
        ],
      ],
      textInputAction: ultimo ? TextInputAction.done : TextInputAction.next,
      decoration: InputDecoration(
        labelText: nome,
        hintText: dica,
        errorText: erro,
      ),
    ),
  );

  Widget _corpo(CoreL10n l10n) {
    if (_carregando) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_erroCarga != null) {
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: AreaDeErro(
            mensagem: l10n.direitosCarregarFalhou,
            detalheTecnico: _erroCarga!,
            onTentarNovamente: _carregar,
          ),
        ),
      );
    }
    final veredito = _ficha?.veredito;
    return Column(
      children: <Widget>[
        Expanded(
          child: SingleChildScrollView(
            key: const Key('direitos-campos'),
            controller: _rolagem,
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
            child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Text(
                      l10n.direitosExplica,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                        height: 1.4,
                      ),
                    ),
                    if (veredito != null) ...<Widget>[
                      const SizedBox(height: 12),
                      KentronCard(
                        key: const Key('direitos-resultado'),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              l10n.direitosResultado,
                              style: Theme.of(context).textTheme.titleSmall,
                            ),
                            const SizedBox(height: 4),
                            Text(veredito),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    if (_erroSalvar != null)
                      AreaDeErro(
                        mensagem: l10n.direitosSalvarFalhou,
                        detalheTecnico: _erroSalvar,
                      ),
                    _campo(
                      l10n.direitosCampoAutor,
                      _autor,
                      chave: 'direitos-autor',
                    ),
                    _campo(
                      l10n.direitosCampoAnoObra,
                      _anoObra,
                      chave: 'direitos-ano-obra',
                      digitos: 4,
                      erro: _anoInvalido(_anoObra)
                          ? l10n.direitosAnoInvalido
                          : null,
                    ),
                    _campo(
                      l10n.direitosCampoMorteAutor,
                      _autorMorte,
                      chave: 'direitos-autor-morte',
                      digitos: 4,
                      erro: _anoInvalido(_autorMorte)
                          ? l10n.direitosAnoInvalido
                          : null,
                    ),
                    _campo(
                      l10n.direitosCampoBase,
                      _base,
                      chave: 'direitos-base',
                      dica: l10n.direitosCampoBaseDica,
                    ),
                    ExpansionTile(
                      key: const Key('direitos-adaptacao'),
                      tilePadding: EdgeInsets.zero,
                      childrenPadding: const EdgeInsets.only(top: 8),
                      shape: const Border(),
                      title: Text(l10n.direitosAdaptacao),
                      subtitle: Text(
                        <String>[
                              _adaptador.text.trim(),
                              _adaptadorMorte.text.trim(),
                              _obraOriginal.text.trim(),
                            ]
                            .where((t) => t.isNotEmpty)
                            .join(' · ')
                            .ifEmpty(l10n.direitosAdaptacaoAjuda),
                      ),
                      children: <Widget>[
                        _campo(
                          l10n.direitosCampoAdaptador,
                          _adaptador,
                          chave: 'direitos-adaptador',
                        ),
                        _campo(
                          l10n.direitosCampoMorteAdaptador,
                          _adaptadorMorte,
                          chave: 'direitos-adaptador-morte',
                          digitos: 4,
                          erro: _anoInvalido(_adaptadorMorte)
                              ? l10n.direitosAnoInvalido
                              : null,
                        ),
                        _campo(
                          l10n.direitosCampoObraOriginal,
                          _obraOriginal,
                          chave: 'direitos-obra-original',
                          dica: l10n.direitosCampoObraOriginalDica,
                          ultimo: true,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  key: const Key('direitos-salvar'),
                  onPressed: _mudou && !_temAnoInvalido && !_salvando
                      ? _salvar
                      : null,
                  child: Text(l10n.direitosSalvar),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = CoreL10n.of(context);
    return PopScope(
      canPop: !_mudou && !_salvando,
      onPopInvokedWithResult: (saiu, _) {
        if (!saiu) unawaited(_tentarSair());
      },
      child: Scaffold(
        appBar: AppBar(
          title: NomeDaTela(widget.titulo, detalhe: l10n.direitosTitulo),
        ),
        body: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: _corpo(l10n),
          ),
        ),
      ),
    );
  }
}

extension on String {
  String ifEmpty(String fallback) => isEmpty ? fallback : this;
}
