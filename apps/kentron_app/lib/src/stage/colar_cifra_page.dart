import 'dart:async';

import 'package:core_l10n/core_l10n.dart';
import 'package:flutter/services.dart';
import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:kentron_app/src/design/kentron_widgets.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/busca_de_musicas.dart';
import 'package:kentron_app/src/stage/cifra_renderizada.dart';
import 'package:kentron_app/src/stage/erro_do_nucleo.dart';
import 'package:kentron_app/src/stage/glossario.dart'
    show normalizarBuscaDeGlossario;
import 'package:kentron_app/src/stage/sair_sem_salvar.dart';
import 'package:material_ui/material_ui.dart';

/// O que o núcleo sabe fazer com um texto de cifra. Os testes injetam outro.
class LeitorDeCifra {
  const LeitorDeCifra({
    this.reconhecer = reconhecerCifra,
    this.comDados = cifraComDados,
    this.ler = readSong,
  });

  final Future<CifraReconhecida> Function({required String texto}) reconhecer;
  final Future<String> Function({
    required String chordpro,
    required String titulo,
    required String artista,
    required String tom,
  })
  comDados;
  final Future<SongDetail> Function({required String input}) ler;
}

/// A cifra conferida pela pessoa. [trocarA] é o id da música que ganha esta cifra;
/// `null` cria outra música.
typedef CifraConferida = ({String chordpro, String titulo, String? trocarA});

/// Colar uma cifra **do jeito que veio** (E-016 F2.3): o app diz o que entendeu,
/// mostra como vai ficar e só então grava. Devolve uma [CifraConferida].
class ColarCifraPage extends StatefulWidget {
  const ColarCifraPage({
    super.key,
    required this.musicas,
    this.leitor = const LeitorDeCifra(),
  });

  /// O que já está na Biblioteca, para perguntar quando o título se repete.
  final List<SongSummary> musicas;
  final LeitorDeCifra leitor;

  @override
  State<ColarCifraPage> createState() => _ColarCifraPageState();
}

class _ColarCifraPageState extends State<ColarCifraPage> {
  final _texto = TextEditingController();
  final _titulo = TextEditingController();
  final _artista = TextEditingController();
  final _tom = TextEditingController();

  /// O que a pessoa digitou nos campos vale mais que o que o app leu.
  final Set<TextEditingController> _digitados = <TextEditingController>{};
  Timer? _espera;

  /// Cada leitura tem um número: a resposta de um texto antigo não vale.
  int _pedido = 0;
  CifraReconhecida? _lida;
  SongDetail? _previa;
  String? _erro;

  /// `true` troca a cifra da que já existe, `false` cria outra; `null` não disse.
  bool? _mesmaMusica;

  @override
  void dispose() {
    _espera?.cancel();
    for (final c in <TextEditingController>[_texto, _titulo, _artista, _tom]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _colar() async {
    final dados = await Clipboard.getData(Clipboard.kTextPlain);
    final texto = dados?.text;
    if (!mounted || texto == null || texto.trim().isEmpty) return;
    _texto.text = texto;
    await _reler();
  }

  void _mudouOTexto(String _) {
    _espera?.cancel();
    _espera = Timer(const Duration(milliseconds: 300), _reler);
  }

  Future<void> _reler() async {
    final pedido = ++_pedido;
    final texto = _texto.text;
    if (texto.trim().isEmpty) {
      setState(() {
        _lida = null;
        _previa = null;
        _erro = null;
      });
      return;
    }
    try {
      final lida = await widget.leitor.reconhecer(texto: texto);
      final previa = await widget.leitor.ler(input: lida.chordpro);
      if (!mounted || pedido != _pedido) return;
      setState(() {
        _lida = lida;
        _previa = previa;
        _erro = null;
        void sugerir(TextEditingController campo, String? valor) {
          if (!_digitados.contains(campo)) campo.text = valor ?? '';
        }

        sugerir(_titulo, lida.titulo);
        sugerir(_artista, lida.artista);
        sugerir(_tom, lida.tom);
      });
    } on Object catch (erro) {
      if (!mounted || pedido != _pedido) return;
      setState(() {
        _lida = null;
        _previa = null;
        _erro = '$erro';
      });
    }
  }

  /// A música da Biblioteca com este nome (e este artista, quando os dois dizem).
  SongSummary? get _repetida {
    String normal(String? texto) =>
        normalizarBuscaDeGlossario((texto ?? '').trim());
    final titulo = normal(_titulo.text);
    if (titulo.isEmpty) return null;
    final artista = normal(_artista.text);
    SongSummary? soPeloNome;
    for (final musica in widget.musicas) {
      if (normal(nomeDaMusica(musica)) != titulo) continue;
      if (artista.isNotEmpty && normal(musica.artist) == artista) return musica;
      soPeloNome ??= musica;
    }
    return soPeloNome;
  }

  bool get _pronta =>
      _lida != null &&
      _titulo.text.trim().isNotEmpty &&
      (_repetida == null || _mesmaMusica != null);

  Future<void> _salvar() async {
    final lida = _lida;
    if (lida == null || !_pronta) return;
    final titulo = _titulo.text.trim();
    final trocarA = _mesmaMusica ?? false ? _repetida?.id : null;
    final pronta = await widget.leitor.comDados(
      chordpro: lida.chordpro,
      titulo: titulo,
      artista: _artista.text.trim(),
      tom: _tom.text.trim(),
    );
    if (!mounted) return;
    Navigator.of(
      context,
    ).pop<CifraConferida>((chordpro: pronta, titulo: titulo, trocarA: trocarA));
  }

  Future<void> _tentarSair() async {
    final l10n = CoreL10n.of(context);
    final saida = await perguntarAntesDeSair(
      context,
      titulo: l10n.colarSairTitulo,
      salvar: l10n.comumSalvar,
    );
    if (!mounted || saida == null) return;
    if (saida == Saida.descartar) return Navigator.of(context).pop();
    await _salvar();
  }

  Widget _campo(String chave, String nome, TextEditingController controle) =>
      TextField(
        key: Key(chave),
        controller: controle,
        onChanged: (_) => setState(() => _digitados.add(controle)),
        textInputAction: TextInputAction.next,
        decoration: InputDecoration(labelText: nome),
      );

  @override
  Widget build(BuildContext context) {
    final l10n = CoreL10n.of(context);
    final lida = _lida;
    final repetida = lida == null ? null : _repetida;
    final falta = lida == null
        ? null
        : _titulo.text.trim().isEmpty
        ? l10n.dadosTituloVazio
        : _pronta
        ? null
        : l10n.colarFaltaEscolher;
    return PopScope(
      canPop: _texto.text.trim().isEmpty,
      onPopInvokedWithResult: (saiu, _) {
        if (!saiu) unawaited(_tentarSair());
      },
      child: Scaffold(
        appBar: AppBar(
          title: NomeDaTela(l10n.colarTitulo),
          actions: <Widget>[
            TextButton.icon(
              key: const Key('colar-area'),
              onPressed: _colar,
              icon: const Icon(Icons.content_paste),
              label: Text(l10n.colarAcao),
            ),
            const SizedBox(width: 8),
          ],
        ),
        body: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Column(
              children: <Widget>[
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: <Widget>[
                      TextField(
                        key: const Key('colar-texto'),
                        controller: _texto,
                        onChanged: _mudouOTexto,
                        minLines: 5,
                        maxLines: 8,
                        autocorrect: false,
                        enableSuggestions: false,
                        style: KentronType.labelMd,
                        decoration: InputDecoration(
                          labelText: l10n.colarCampo,
                          alignLabelWithHint: true,
                          border: const OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 12),
                      if (_erro != null)
                        FraseDeErro(l10n.colarFalhou, detalhe: _erro!),
                      if (lida != null) ...<Widget>[
                        _oQueReconheci(l10n, lida),
                        const SizedBox(height: 16),
                        _campo('colar-titulo', l10n.obraTitulo, _titulo),
                        const SizedBox(height: 12),
                        Row(
                          children: <Widget>[
                            Expanded(
                              child: _campo(
                                'colar-artista',
                                l10n.obraCampoArtista,
                                _artista,
                              ),
                            ),
                            const SizedBox(width: 12),
                            SizedBox(
                              width: 96,
                              child: _campo(
                                'colar-tom',
                                l10n.bibliotecaFiltroTom,
                                _tom,
                              ),
                            ),
                          ],
                        ),
                        if (repetida != null) _pergunta(l10n, repetida),
                        const SizedBox(height: 20),
                        KentronSectionTitle(l10n.colarPrevia),
                        const SizedBox(height: 8),
                        if (_previa case final previa?)
                          CifraRenderizada(cifra: previa, comTitulo: false),
                      ],
                    ],
                  ),
                ),
                if (lida != null)
                  KentronRodape(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        if (falta != null)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Text(falta, style: KentronType.bodyMd),
                          ),
                        FilledButton(
                          key: const Key('colar-salvar'),
                          onPressed: _pronta ? _salvar : null,
                          child: Text(l10n.colarSalvar),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _oQueReconheci(CoreL10n l10n, CifraReconhecida lida) {
    final achou = lida.acordes > 0;
    final acordes = l10n.colarReconheci(lida.acordes);
    final cor = achou ? KentronColors.primary : KentronColors.secondary;
    return Row(
      key: const Key('colar-reconheci'),
      children: <Widget>[
        Icon(achou ? Icons.check_circle : Icons.info_outline, color: cor),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            !achou
                ? l10n.colarSemAcordes
                : lida.tom == null
                ? acordes
                : lida.tomDeduzido
                ? l10n.colarReconheciTomProvavel(acordes, lida.tom!)
                : l10n.colarReconheciTom(acordes, lida.tom!),
            style: KentronType.titleMd.copyWith(color: cor),
          ),
        ),
      ],
    );
  }

  Widget _pergunta(CoreL10n l10n, SongSummary repetida) => Padding(
    padding: const EdgeInsets.only(top: 16),
    child: KentronCard(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Material(
        type: MaterialType.transparency,
        child: RadioGroup<bool>(
          groupValue: _mesmaMusica,
          onChanged: (valor) => setState(() => _mesmaMusica = valor),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: Text(
                  l10n.colarJaTem(nomeDaMusica(repetida)),
                  style: KentronType.titleMd,
                ),
              ),
              RadioListTile<bool>(
                key: const Key('colar-mesma'),
                value: true,
                title: Text(l10n.colarNovaVersao),
                subtitle: Text(l10n.colarNovaVersaoAjuda),
              ),
              RadioListTile<bool>(
                key: const Key('colar-outra'),
                value: false,
                title: Text(l10n.colarOutraMusica),
                subtitle: Text(l10n.colarOutraMusicaAjuda),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
