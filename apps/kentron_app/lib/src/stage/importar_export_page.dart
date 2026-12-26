import 'dart:async';

import 'package:core_l10n/core_l10n.dart';
import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:kentron_app/src/design/kentron_widgets.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/rust/revisoes.dart';
import 'package:kentron_app/src/stage/biblioteca_dir.dart';
import 'package:kentron_app/src/stage/erro_do_nucleo.dart';
import 'package:kentron_app/src/stage/export_xlsx.dart';
import 'package:kentron_app/src/stage/importar_export.dart';
import 'package:kentron_app/src/stage/modelo_de_planilha.dart';
import 'package:kentron_app/src/stage/resultado_da_importacao.dart';
import 'package:material_ui/material_ui.dart';

/// **Importar planilha `.xlsx`** para a Biblioteca local (E-016 F4.5).
///
/// Mostra antes de gravar: quantas músicas entram, o que entendeu de cada coluna
/// (e deixa trocar) e o que não serviu, com o número da linha. Só o botão com a
/// contagem grava. Música que já existe nunca é sobrescrita.
class ImportarExportPage extends StatefulWidget {
  const ImportarExportPage({
    super.key,
    this.diretorioBase,
    this.escolherArquivo = escolherExportParaImportar,
    this.lerArquivo = lerExportDoArquivo,
    this.listar = listarBiblioteca,
    this.salvarCifra = salvarNaBiblioteca,
    this.salvarModelo = salvarModeloDePlanilha,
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

  /// Entrega o modelo de planilha; devolve onde ficou, ou `null` se desistiram.
  final Future<String?> Function(CoreL10n l10n) salvarModelo;

  @override
  State<ImportarExportPage> createState() => _ImportarExportPageState();
}

/// O nome de cada campo na língua da pessoa.
String nomeDoCampo(CoreL10n l10n, CampoDaPlanilha campo) => switch (campo) {
  CampoDaPlanilha.musica => l10n.planilhaCampoMusica,
  CampoDaPlanilha.artista => l10n.planilhaCampoArtista,
  CampoDaPlanilha.album => l10n.planilhaCampoAlbum,
  CampoDaPlanilha.versao => l10n.planilhaCampoVersao,
  CampoDaPlanilha.tom => l10n.planilhaCampoTom,
  CampoDaPlanilha.andamento => l10n.planilhaCampoAndamento,
  CampoDaPlanilha.duracao => l10n.planilhaCampoDuracao,
  CampoDaPlanilha.notas => l10n.planilhaCampoNotas,
  CampoDaPlanilha.notasDaVersao => l10n.planilhaCampoNotasDaVersao,
};

class _ImportarExportPageState extends State<ImportarExportPage> {
  String? _nomeDoArquivo;
  PlanilhaLida? _planilha;
  List<SongSummary> _existentes = const <SongSummary>[];
  Map<CampoDaPlanilha, int> _colunas = const <CampoDaPlanilha, int>{};

  /// `null` com a planilha aberta: falta dizer qual coluna tem o nome da música.
  PlanoDeImportacaoDoExport? _plano;
  ResultadoDaImportacaoDoExport? _resultado;
  String? _erro;
  bool _ocupado = false;
  bool _parando = false;
  int _feitas = 0;
  int _total = 0;

  String get _baseDir => widget.diretorioBase ?? bibliotecaDir();

  Future<void> _escolher() async {
    if (_ocupado) return;
    try {
      final arquivo = await widget.escolherArquivo();
      if (arquivo == null || !mounted) return;
      setState(() {
        _nomeDoArquivo = arquivo.nome;
        _erro = null;
        _resultado = null;
        _planilha = null;
        _plano = null;
      });
      final planilha = lerPlanilhaXlsx(
        await widget.lerArquivo(arquivo.caminho),
      );
      final existentes = await widget.listar(baseDir: _baseDir);
      if (!mounted) return;
      _planilha = planilha;
      _existentes = existentes;
      _usarColunas(reconhecerColunas(planilha.cabecalhos));
    } on Object catch (erro) {
      if (mounted) setState(() => _erro = '$erro');
    }
  }

  void _usarColunas(Map<CampoDaPlanilha, int> colunas) => setState(() {
    _colunas = colunas;
    _plano = colunas.containsKey(CampoDaPlanilha.musica)
        ? planejarImportacaoDoExport(
            planilha: _planilha!,
            obrasExistentes: _existentes,
            colunas: colunas,
          )
        : null;
  });

  Future<void> _trocarCampo(int coluna) async {
    final l10n = CoreL10n.of(context);
    final atual = _campoDa(coluna);
    final escolha = await showModalBottomSheet<(CampoDaPlanilha?,)>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (folha) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(folha).height * 0.7,
          ),
          child: ListView(
            shrinkWrap: true,
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Text(
                  l10n.planilhaOQueE(_planilha!.cabecalhos[coluna]),
                  style: KentronType.titleMd,
                ),
              ),
              for (final campo in <CampoDaPlanilha?>[
                ...CampoDaPlanilha.values,
                null,
              ])
                ListTile(
                  key: Key('planilha-campo-${campo?.name ?? 'nenhum'}'),
                  selected: campo == atual,
                  trailing: campo == atual ? const Icon(Icons.check) : null,
                  title: Text(
                    campo == null
                        ? l10n.planilhaNaoEntra
                        : nomeDoCampo(l10n, campo),
                  ),
                  onTap: () => Navigator.of(folha).pop((campo,)),
                ),
            ],
          ),
        ),
      ),
    );
    if (escolha == null || !mounted) return;
    final colunas = Map<CampoDaPlanilha, int>.of(_colunas)
      ..removeWhere((_, indice) => indice == coluna);
    if (escolha.$1 case final campo?) colunas[campo] = coluna;
    _usarColunas(colunas);
  }

  CampoDaPlanilha? _campoDa(int coluna) => _colunas.entries
      .where((e) => e.value == coluna)
      .map((e) => e.key)
      .firstOrNull;

  Future<void> _iniciar() async {
    final plano = _plano;
    if (plano == null || plano.novas.isEmpty || _ocupado) return;
    setState(() {
      _ocupado = true;
      _parando = false;
      _erro = null;
      _feitas = 0;
      _total = plano.paraImportar;
    });
    try {
      final resultado = await executarImportacaoDoExport(
        plano: plano,
        baseDir: _baseDir,
        salvarCifra: widget.salvarCifra,
        parar: () => _parando || !mounted,
        aoProgredir: (feitas, total) {
          if (mounted) setState(() => _feitas = feitas);
        },
      );
      if (mounted) setState(() => _resultado = resultado);
    } on Object catch (erro) {
      if (mounted) setState(() => _erro = '$erro');
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  Future<void> _salvarModelo() async {
    final l10n = CoreL10n.of(context);
    final mensageiro = ScaffoldMessenger.of(context);
    try {
      final onde = await widget.salvarModelo(l10n);
      if (onde == null || !mounted) return;
      mensageiro.showSnackBar(
        SnackBar(content: Text(l10n.planilhaModeloPronto(nomeDoArquivo(onde)))),
      );
    } on Object catch (erro) {
      if (mounted) avisarErro(mensageiro, l10n.comumNaoDeuCerto, erro);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = CoreL10n.of(context);
    final novas = _resultado == null
        ? _plano?.novas ?? const <ObraDoExport>[]
        : const <ObraDoExport>[];
    return Scaffold(
      appBar: AppBar(title: NomeDaTela(l10n.exportImportarTitulo)),
      body: ListView.builder(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
        itemCount: 1 + novas.length,
        itemBuilder: (context, indice) => indice == 0
            ? _cabecalho(l10n)
            : _linhaDaObra(l10n, novas[indice - 1]),
      ),
      bottomNavigationBar: KentronRodape(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            if (_ocupado) _progresso(l10n),
            SizedBox(width: double.infinity, child: _botao(l10n)),
          ],
        ),
      ),
    );
  }

  Widget _botao(CoreL10n l10n) {
    if (_planilha == null) {
      return FilledButton.icon(
        key: const Key('export-importar-escolher'),
        onPressed: _escolher,
        icon: const Icon(Icons.table_chart_outlined, size: 20),
        label: Text(l10n.exportImportarEscolher),
      );
    }
    if (_resultado != null) {
      return FilledButton(
        key: const Key('export-importar-concluir'),
        onPressed: () => Navigator.of(context).maybePop(),
        child: Text(l10n.importarConcluir),
      );
    }
    final n = _plano?.paraImportar ?? 0;
    return FilledButton(
      key: const Key('export-importar-iniciar'),
      onPressed: _ocupado || n == 0 ? null : _iniciar,
      child: Text(
        _ocupado ? l10n.pastaImportarTrazendo : l10n.exportImportarAcao(n),
      ),
    );
  }

  Widget _progresso(CoreL10n l10n) => Column(
    children: <Widget>[
      Row(
        children: <Widget>[
          Expanded(
            child: Text(
              l10n.importarNDeN(_feitas, _total),
              style: KentronType.bodyMd,
            ),
          ),
          TextButton(
            key: const Key('export-importar-parar'),
            onPressed: _parando
                ? null
                : () => setState(() => _parando = true),
            child: Text(_parando ? l10n.importarParando : l10n.importarParar),
          ),
        ],
      ),
      LinearProgressIndicator(value: _total == 0 ? null : _feitas / _total),
      const SizedBox(height: 8),
    ],
  );

  Widget _cabecalho(CoreL10n l10n) {
    final planilha = _planilha;
    final plano = _plano;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (planilha == null)
          Text(
            l10n.exportImportarAjuda,
            style: KentronType.bodyMd.copyWith(
              color: KentronColors.onSurfaceVariant,
            ),
          )
        else
          CartaoDaOrigem(
            key: const Key('export-importar-arquivo'),
            icone: Icons.table_chart_outlined,
            nome: _nomeDoArquivo ?? '',
            detalhe: l10n.planilhaLinhas(planilha.linhas.length),
            chaveDoBotao: const Key('export-importar-escolher'),
            aoTrocar: _ocupado ? null : _escolher,
          ),
        if (_erro case final erro?) ...<Widget>[
          const SizedBox(height: 12),
          FraseDeErro(
            l10n.exportImportarFalhou,
            key: const Key('export-importar-erro'),
            detalhe: erro,
          ),
        ],
        const SizedBox(height: 8),
        if (_resultado case final resultado?)
          ..._linhasDoResultado(l10n, resultado)
        else if (plano != null)
          ..._linhasDaPrevia(l10n, plano),
        if (planilha != null && _resultado == null)
          ..._secaoDasColunas(l10n, planilha),
        if (_resultado == null)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              key: const Key('export-importar-modelo'),
              onPressed: _ocupado ? null : _salvarModelo,
              icon: const Icon(Icons.download_outlined, size: 20),
              label: Text(l10n.planilhaModelo),
            ),
          ),
        if (plano != null && plano.novas.isNotEmpty && _resultado == null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: KentronSectionTitle(l10n.exportImportarPrevia),
          ),
      ],
    );
  }

  List<Widget> _linhasDaPrevia(
    CoreL10n l10n,
    PlanoDeImportacaoDoExport plano,
  ) => <Widget>[
    LinhaDoResultado.entrou(
      key: const Key('export-importar-resumo'),
      titulo: l10n.importarResNovas(plano.paraImportar),
      detalhe: plano.novas.isEmpty
          ? l10n.exportImportarSemNovas
          : l10n.planilhaVaoEntrar,
    ),
    if (plano.existentes > 0)
      LinhaDoResultado(
        icone: Icons.content_copy,
        titulo: l10n.importarResRepetidas(plano.existentes),
        detalhe: l10n.planilhaNaoMudam,
      ),
    if (plano.duplicadas > 0)
      LinhaDoResultado(
        icone: Icons.content_copy,
        titulo: l10n.exportImportarDuplicadas(plano.duplicadas),
        detalhe: l10n.planilhaValeAPrimeira,
      ),
    if (plano.recusados.isNotEmpty)
      LinhaDoResultado(
        key: const Key('export-importar-recusados'),
        icone: Icons.error_outline,
        cor: KentronColors.error,
        titulo: l10n.planilhaParaConferir(
          plano.recusados.map((r) => r.linha).toSet().length,
        ),
        detalhe: _fraseDoRecusado(l10n, plano.recusados.first),
        aoTocar: () => unawaited(
          mostrarListaDaImportacao(
            context,
            l10n.planilhaParaConferir(
              plano.recusados.map((r) => r.linha).toSet().length,
            ),
            <Widget>[
              for (final r in plano.recusados)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(
                    _fraseDoRecusado(l10n, r),
                    style: KentronType.bodyMd,
                  ),
                ),
            ],
          ),
        ),
      ),
  ];

  String _fraseDoRecusado(CoreL10n l10n, ValorRecusado r) => switch (r.campo) {
    CampoDaPlanilha.tom => l10n.planilhaTomRecusado(r.linha, r.valor),
    CampoDaPlanilha.andamento => l10n.planilhaBpmRecusado(r.linha, r.valor),
    CampoDaPlanilha.duracao => l10n.planilhaDuracaoRecusada(r.linha, r.valor),
    _ => l10n.planilhaSemNome(r.linha),
  };

  List<Widget> _linhasDoResultado(
    CoreL10n l10n,
    ResultadoDaImportacaoDoExport resultado,
  ) => <Widget>[
    LinhaDoResultado.entrou(
      key: const Key('export-importar-resultado'),
      titulo: l10n.importarResNovas(resultado.importadas),
      detalhe: resultado.importadas == 0 ? null : l10n.importarResNovasDetalhe,
    ),
    if (resultado.falhas.isNotEmpty)
      LinhaDoResultado(
        key: const Key('export-importar-falhas'),
        icone: Icons.error_outline,
        cor: KentronColors.error,
        titulo: l10n.importarResFalhas(resultado.falhas.length),
        detalhe: primeirosNomes(resultado.falhas.map((f) => f.titulo)),
        aoTocar: () => unawaited(
          mostrarListaDaImportacao(
            context,
            l10n.importarResFalhas(resultado.falhas.length),
            <Widget>[
              for (final f in resultado.falhas)
                FraseDeErro(f.titulo, detalhe: f.erro),
            ],
          ),
        ),
      ),
    if (resultado.parada)
      LinhaDoResultado(
        key: const Key('export-importar-parou'),
        icone: Icons.pause_circle_outline,
        titulo: l10n.importarResParou(_feitas, _total),
        detalhe: l10n.importarResParouDetalhe,
      ),
  ];

  /// “Tom → Tom”: o que está escrito na planilha e o que vira no app.
  List<Widget> _secaoDasColunas(CoreL10n l10n, PlanilhaLida planilha) =>
      <Widget>[
        const SizedBox(height: 8),
        KentronSectionTitle(l10n.planilhaColunas),
        if (_plano == null)
          Padding(
            key: const Key('planilha-falta-musica'),
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(l10n.planilhaFaltaMusica, style: KentronType.bodyLg),
          ),
        for (final (indice, cabecalho) in planilha.cabecalhos.indexed)
          if (cabecalho.isNotEmpty)
            _linhaDaColuna(l10n, planilha, indice, cabecalho),
      ];

  Widget _linhaDaColuna(
    CoreL10n l10n,
    PlanilhaLida planilha,
    int indice,
    String cabecalho,
  ) {
    final campo = _campoDa(indice);
    final entra = campo != null || colunaTemLink(planilha, indice);
    return InkWell(
      key: Key('planilha-coluna-$indice'),
      onTap: _ocupado ? null : () => _trocarCampo(indice),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Row(
          children: <Widget>[
            Expanded(child: Text(cabecalho, style: KentronType.bodyMd)),
            const Icon(
              Icons.arrow_forward,
              size: 16,
              color: KentronColors.onSurfaceVariant,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                campo != null
                    ? nomeDoCampo(l10n, campo)
                    : entra
                    ? l10n.planilhaCampoLinks
                    : l10n.planilhaNaoEntra,
                style: KentronType.bodyLg.copyWith(
                  color: entra ? null : KentronColors.onSurfaceVariant,
                ),
              ),
            ),
            const Icon(
              Icons.expand_more,
              color: KentronColors.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }

  Widget _linhaDaObra(CoreL10n l10n, ObraDoExport obra) {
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
      contentPadding: EdgeInsets.zero,
      dense: true,
      title: Text(obra.titulo, style: KentronType.bodyLg),
      subtitle: detalhes.isEmpty
          ? null
          : Text(
              detalhes.join(' · '),
              style: KentronType.bodyMd.copyWith(
                color: KentronColors.onSurfaceVariant,
              ),
            ),
    );
  }
}
