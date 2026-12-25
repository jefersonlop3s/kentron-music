import 'dart:async';

import 'package:core_l10n/core_l10n.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/services.dart';
import 'package:kentron_app/src/design/kentron_widgets.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/erro_do_nucleo.dart';
import 'package:kentron_app/src/stage/sair_sem_salvar.dart';
import 'package:kentron_app/src/stage/titulo_da_gravacao.dart';
import 'package:material_ui/material_ui.dart';

/// “Editar dados”: título, artista e tom preferido em cima, o resto embaixo.
///
/// Era uma janela de altura fixa, e no celular os campos de baixo saíam da tela
/// (E-016 F0.13, DAD-1). Aqui a página rola e o Salvar fica à vista, com o
/// teclado aberto também. Devolve `true` quando gravou.
class DadosDaMusicaPage extends StatefulWidget {
  const DadosDaMusicaPage({
    required this.dados,
    required this.salvar,
    this.caminhoDaGravacao,
    super.key,
  });

  final DadosDaObra dados;
  final Future<void> Function(DadosDaObra dados) salvar;

  /// Com gravação, o nome do arquivo pode preencher os campos: é o conserto de
  /// quem importou com título e artista trocados (2026-12-02).
  final String? caminhoDaGravacao;

  @override
  State<DadosDaMusicaPage> createState() => _DadosDaMusicaPageState();
}

class _DadosDaMusicaPageState extends State<DadosDaMusicaPage> {
  late final _titulo = _controle(widget.dados.titulo);
  late final _artista = _controle(widget.dados.artista);
  late final _tomPreferido = _controle(widget.dados.tomPreferido);
  late final _album = _controle(widget.dados.album);
  late final _ano = _controle(widget.dados.ano?.toString());
  late final _faixa = _controle(widget.dados.faixa?.toString());
  late final _idioma = _controle(widget.dados.idioma);
  late final _adaptador = _controle(widget.dados.adaptador);
  late final _obraOriginal = _controle(widget.dados.obraOriginal);

  late final List<TextEditingController> _todos = <TextEditingController>[
    _titulo,
    _artista,
    _tomPreferido,
    _album,
    _ano,
    _faixa,
    _idioma,
    _adaptador,
    _obraOriginal,
  ];
  late final List<String> _aoAbrir = _textos();
  final _rolagem = ScrollController();
  bool _salvando = false;
  String? _erro;

  TextEditingController _controle(String? texto) =>
      TextEditingController(text: texto ?? '')..addListener(_mudouTexto);

  void _mudouTexto() => setState(() {});

  List<String> _textos() => <String>[for (final c in _todos) c.text.trim()];

  bool get _mudou => !listEquals(_textos(), _aoAbrir);

  bool get _semTitulo => _titulo.text.trim().isEmpty;

  @override
  void initState() {
    super.initState();
    // Fotografa os campos antes de a pessoa tocar em qualquer um.
    _aoAbrir;
  }

  @override
  void dispose() {
    for (final c in _todos) {
      c.dispose();
    }
    _rolagem.dispose();
    super.dispose();
  }

  void _sugerirDoArquivo(String caminho) {
    final partes = partesDaGravacao(
      metadados: const <String, String>{},
      caminho: caminho,
    );
    _titulo.text = partes.titulo;
    _artista.text = partes.artista ?? '';
    _album.text = partes.album ?? '';
    _ano.text = partes.ano?.toString() ?? '';
    _faixa.text = partes.faixa?.toString() ?? '';
  }

  Future<void> _salvar() async {
    if (_salvando) return;
    String? preenchido(TextEditingController c) {
      final texto = c.text.trim();
      return texto.isEmpty ? null : texto;
    }

    setState(() {
      _salvando = true;
      _erro = null;
    });
    try {
      await widget.salvar(
        DadosDaObra(
          titulo: _titulo.text.trim(),
          artista: preenchido(_artista),
          album: preenchido(_album),
          ano: int.tryParse(_ano.text.trim()),
          faixa: int.tryParse(_faixa.text.trim()),
          tomPreferido: preenchido(_tomPreferido),
          idioma: preenchido(_idioma),
          adaptador: preenchido(_adaptador),
          obraOriginal: preenchido(_obraOriginal),
        ),
      );
      if (mounted) Navigator.of(context).pop(true);
    } on Object catch (erro) {
      if (!mounted) return;
      FocusManager.instance.primaryFocus?.unfocus();
      setState(() {
        _salvando = false;
        _erro = '$erro';
      });
      _rolagem.jumpTo(0);
    }
  }

  Future<void> _tentarSair() async {
    if (_salvando) return;
    final l10n = CoreL10n.of(context);
    final saida = await perguntarAntesDeSair(
      context,
      titulo: l10n.dadosSairTitulo,
      salvar: l10n.acaoSalvar,
    );
    if (!mounted || saida == null) return;
    if (saida == Saida.descartar) return Navigator.of(context).pop();
    // Sem título não há o que gravar: mostra o campo que falta.
    if (_semTitulo) return _rolagem.jumpTo(0);
    await _salvar();
  }

  Widget _campo(
    String nome,
    TextEditingController controle, {
    String? chave,
    String? dica,
    String? erro,
    int? digitos,
    bool ultimo = false,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextField(
      key: chave == null ? null : Key(chave),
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

  @override
  Widget build(BuildContext context) {
    final l10n = CoreL10n.of(context);
    final caminho = widget.caminhoDaGravacao;
    return PopScope(
      canPop: !_mudou && !_salvando,
      onPopInvokedWithResult: (saiu, _) {
        if (!saiu) unawaited(_tentarSair());
      },
      child: Scaffold(
        appBar: AppBar(
          title: NomeDaTela(widget.dados.titulo, detalhe: l10n.obraEditarDados),
        ),
        body: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Column(
              children: <Widget>[
                Expanded(
                  child: SingleChildScrollView(
                    key: const Key('dados-campos'),
                    controller: _rolagem,
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        if (_erro != null)
                          AreaDeErro(
                            mensagem: l10n.dadosSalvarFalhou,
                            detalheTecnico: _erro,
                          ),
                        _campo(
                          l10n.obraTitulo,
                          _titulo,
                          chave: 'obra-campo-titulo',
                          erro: _semTitulo ? l10n.dadosTituloVazio : null,
                        ),
                        _campo(l10n.obraCampoArtista, _artista),
                        _campo(l10n.obraCampoTomPreferido, _tomPreferido),
                        if (caminho != null)
                          Align(
                            alignment: AlignmentDirectional.centerStart,
                            child: Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: TextButton.icon(
                                onPressed: () => _sugerirDoArquivo(caminho),
                                icon: const Icon(Icons.auto_fix_high, size: 18),
                                label: Text(l10n.obraSugerirDoArquivo),
                              ),
                            ),
                          ),
                        _campo(l10n.obraCampoAlbum, _album),
                        _campo(l10n.obraCampoAno, _ano, digitos: 4),
                        _campo(l10n.obraCampoFaixa, _faixa, digitos: 3),
                        _campo(
                          l10n.obraCampoIdioma,
                          _idioma,
                          chave: 'obra-campo-idioma',
                          dica: l10n.obraIdiomaDica,
                        ),
                        _campo(
                          l10n.obraCampoAdaptador,
                          _adaptador,
                          chave: 'obra-campo-adaptador',
                        ),
                        _campo(
                          l10n.obraCampoObraOriginal,
                          _obraOriginal,
                          chave: 'obra-campo-obra-original',
                          ultimo: true,
                        ),
                      ],
                    ),
                  ),
                ),
                SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                    child: SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        key: const Key('dados-salvar'),
                        onPressed: _mudou && !_semTitulo && !_salvando
                            ? _salvar
                            : null,
                        child: Text(l10n.acaoSalvar),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
