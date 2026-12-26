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

/// “Editar dados”: título, artista e tom preferido em cima; o que se usa pouco fica
/// recolhido em “Mais dados” (F2.12).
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

  /// Com gravação, o nome do arquivo pode preencher os campos vazios.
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

  /// O que o nome do arquivo diz da música; `null` sem gravação.
  late final PartesDaGravacao? _doArquivo = switch (widget.caminhoDaGravacao) {
    final caminho? => partesDaGravacao(
      metadados: const <String, String>{},
      caminho: caminho,
    ),
    null => null,
  };

  /// Os campos que o último “Completar” preencheu, para a tela dizer.
  List<String> _completados = const <String>[];

  /// Os campos **vazios** que o arquivo sabe preencher. O que a pessoa digitou não
  /// entra aqui: nada escrito é trocado sem ela pedir (DAD-2).
  List<({String nome, TextEditingController campo, String valor})>
  _paraCompletar(CoreL10n l10n) {
    final partes = _doArquivo;
    if (partes == null) return const [];
    return [
      for (final (nome, campo, valor)
          in <(String, TextEditingController, String?)>[
            (l10n.obraTitulo, _titulo, partes.titulo),
            (l10n.obraCampoArtista, _artista, partes.artista),
            (l10n.obraCampoAlbum, _album, partes.album),
            (l10n.obraCampoAno, _ano, partes.ano?.toString()),
            (l10n.obraCampoFaixa, _faixa, partes.faixa?.toString()),
          ])
        if (campo.text.trim().isEmpty && valor != null && valor.isNotEmpty)
          (nome: nome, campo: campo, valor: valor),
    ];
  }

  void _completar(CoreL10n l10n) {
    final vazios = _paraCompletar(l10n);
    for (final v in vazios) {
      v.campo.text = v.valor;
    }
    setState(() => _completados = <String>[for (final v in vazios) v.nome]);
  }

  /// O arquivo traz título **e** artista, e os dois campos preenchidos dizem outra
  /// coisa: é o conserto de quem importou com os dois trocados (2026-12-02).
  bool get _arquivoDizOutro {
    final partes = _doArquivo;
    final artista = partes?.artista ?? '';
    if (partes == null || partes.vazia || artista.isEmpty) return false;
    final (atual, atualArtista) = (_titulo.text.trim(), _artista.text.trim());
    return atual.isNotEmpty &&
        atualArtista.isNotEmpty &&
        (atual != partes.titulo || atualArtista != artista);
  }

  void _usarDoArquivo() {
    _titulo.text = _doArquivo!.titulo;
    _artista.text = _doArquivo.artista ?? '';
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
    final completar = _paraCompletar(l10n);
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
                        if (completar.isNotEmpty)
                          _ofertaDoArquivo(
                            titulo: l10n.dadosArquivoTemMais,
                            texto: l10n.dadosSoPreencheVazio(
                              completar.map((c) => c.nome).join(', '),
                            ),
                            acao: l10n.dadosCompletar,
                            aoTocar: () => _completar(l10n),
                          )
                        else if (_completados.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: Text(
                              l10n.dadosCompletei(_completados.join(', ')),
                              key: const Key('dados-completados'),
                            ),
                          ),
                        if (_arquivoDizOutro)
                          _ofertaDoArquivo(
                            titulo: l10n.dadosArquivoDizOutro,
                            texto: l10n.dadosArquivoDiz(
                              _doArquivo!.titulo,
                              _doArquivo.artista!,
                            ),
                            acao: l10n.dadosUsarDoArquivo,
                            aoTocar: _usarDoArquivo,
                          ),
                        _maisDados(l10n),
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

  Widget _ofertaDoArquivo({
    required String titulo,
    required String texto,
    required String acao,
    required VoidCallback aoTocar,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: KentronCard(
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(titulo, style: Theme.of(context).textTheme.titleSmall),
                const SizedBox(height: 2),
                Text(texto),
              ],
            ),
          ),
          const SizedBox(width: 8),
          TextButton(onPressed: aoTocar, child: Text(acao)),
        ],
      ),
    ),
  );

  /// O que se usa pouco, recolhido. Fechado, mostra o que já está preenchido; sem
  /// nada, diz o que há ali dentro (DAD-3).
  Widget _maisDados(CoreL10n l10n) {
    final preenchidos = <String>[
      for (final c in <TextEditingController>[
        _album,
        _ano,
        _faixa,
        _idioma,
        _adaptador,
        _obraOriginal,
      ])
        if (c.text.trim().isNotEmpty) c.text.trim(),
    ];
    return ExpansionTile(
      key: const Key('dados-mais'),
      tilePadding: EdgeInsets.zero,
      childrenPadding: const EdgeInsets.only(top: 8),
      shape: const Border(),
      title: Text(l10n.dadosMais),
      subtitle: Text(
        preenchidos.isNotEmpty
            ? preenchidos.join(' · ')
            : <String>[
                l10n.obraCampoAlbum,
                l10n.obraCampoAno,
                l10n.obraCampoFaixa,
                l10n.obraCampoIdioma,
                l10n.obraCampoAdaptador,
                l10n.obraCampoObraOriginal,
              ].join(', '),
      ),
      children: <Widget>[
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
    );
  }
}
