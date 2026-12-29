import 'package:core_l10n/core_l10n.dart';
import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:kentron_app/src/design/kentron_widgets.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/agenda_editor_page.dart';
import 'package:kentron_app/src/stage/biblioteca_dir.dart';
import 'package:kentron_app/src/stage/convite_da_banda.dart';
import 'package:kentron_app/src/stage/erro_do_nucleo.dart';
import 'package:kentron_app/src/stage/ficha_de_direitos_page.dart';
import 'package:kentron_app/src/stage/ordem_da_agenda.dart';
import 'package:kentron_app/src/stage/uso_dos_stems.dart' show diasDesde;
import 'package:material_ui/material_ui.dart';

/// Carrega o relatório de uso pelo núcleo (`mir_engine::uso`). Função de topo
/// porque a tela a recebe por injeção: dublê nos testes herméticos, ponte no
/// app real.
Future<RelatorioDeUso> carregarRelatorioDeUso(
  String baseDir,
  int anoCorrente,
) => relatorioDeUso(baseDir: baseDir, anoCorrente: anoCorrente);

/// Assinatura de quem monta o relatório: ponte no app, dublê no teste.
typedef CarregarRelatorio =
    Future<RelatorioDeUso> Function(String baseDir, int anoCorrente);

/// De quanto tempo para cá o relatório conta.
enum PeriodoDeUso { trintaDias, tresMeses, tudo }

/// Abre a ficha de direitos de uma música; `null` usa a tela real.
typedef AbrirFichaDeDireitos =
    Widget Function({
      required String baseDir,
      required String id,
      required String titulo,
    });

/// Uma música no período: quantas vezes a banda tocou e quando foi a última.
typedef MusicaTocada = ({
  ObraDoRelatorio obra,
  int vezes,

  /// A última vez até ontem, em qualquer período. `null` só com evento sem data.
  DateTime? ultima,
});

/// As músicas que a banda já tocou no [periodo], da mais tocada à menos.
///
/// Conta a partir do dia seguinte ao do evento: a agenda diz o que se planeja, e
/// o de hoje pode ainda não ter acontecido. O de sem data só entra em “Tudo”.
List<MusicaTocada> musicasTocadas(
  RelatorioDeUso relatorio,
  PeriodoDeUso periodo,
  DateTime hoje,
) {
  final inicioDeHoje = DateTime(hoje.year, hoje.month, hoje.day);
  final desde = switch (periodo) {
    PeriodoDeUso.trintaDias => DateTime(hoje.year, hoje.month, hoje.day - 30),
    PeriodoDeUso.tresMeses => DateTime(hoje.year, hoje.month - 3, hoje.day),
    PeriodoDeUso.tudo => null,
  };
  final lista = <MusicaTocada>[];
  for (final obra in relatorio.obras) {
    final dias = <DateTime>[
      for (final data in obra.datas)
        if (diaDoTexto(data) case final dia? when dia.isBefore(inicioDeHoje))
          dia,
    ];
    final vezes = desde == null
        ? dias.length + obra.execucoes - obra.datas.length
        : dias.where((dia) => !dia.isBefore(desde)).length;
    if (vezes > 0) {
      lista.add((obra: obra, vezes: vezes, ultima: dias.lastOrNull));
    }
  }
  return lista..sort((a, b) {
    final porVezes = b.vezes.compareTo(a.vezes);
    return porVezes != 0 ? porVezes : a.obra.titulo.compareTo(b.obra.titulo);
  });
}

/// O que a banda tocou, contado da agenda: as mais tocadas, as que ficaram para
/// trás e as que ainda não têm ficha de direitos.
///
/// A classificação por ficha (ADR-0012) continua sendo do motor: a tela não
/// decide licença, mostra o veredito quando se toca na música.
///
/// Estados: carregando, erro do núcleo visível (fail-loud — nunca vira relatório
/// vazio) e vazio, que significa, e só significa, agenda sem evento passado.
class UsoPage extends StatefulWidget {
  const UsoPage({
    super.key,
    this.diretorioBase,
    this.carregar = carregarRelatorioDeUso,
    this.carregarAgenda = listarAgenda,
    this.carregarBiblioteca = listarObrasDaBiblioteca,
    this.compartilhar = enviarPeloSistema,
    this.relogio = DateTime.now,
    this.fichaPagina,
  });

  /// Diretório base da biblioteca e da agenda. Default: o do app.
  final String? diretorioBase;

  /// De onde vem o relatório. Default: núcleo Rust.
  final CarregarRelatorio carregar;

  /// A agenda, para achar o próximo evento.
  final Future<List<EventoAgenda>> Function({required String baseDir})
  carregarAgenda;
  final ListarObras carregarBiblioteca;
  final EnviarMensagem compartilhar;

  /// Hoje: separa o que passou do que vem, e é o ano do domínio público.
  final DateTime Function() relogio;

  /// Tela da ficha de direitos; `null` usa a tela real.
  final AbrirFichaDeDireitos? fichaPagina;

  @override
  State<UsoPage> createState() => _UsoPageState();
}

class _UsoPageState extends State<UsoPage> {
  /// O que o núcleo escreve quando a agenda não diz a versão.
  static const String _versaoNaoDeclarada = '(versão não declarada)';

  /// Quantas aparecem antes de “Ver as N músicas”.
  static const int _primeiras = 10;

  RelatorioDeUso? _relatorio;
  EventoAgenda? _proximo;
  bool _carregando = true;
  String? _erro;
  PeriodoDeUso _periodo = PeriodoDeUso.tresMeses;
  bool _todas = false;
  bool _semFichaAberta = false;

  /// A música com as versões e os direitos à vista.
  String? _aberta;

  String get _diretorio => widget.diretorioBase ?? bibliotecaDir();

  @override
  void initState() {
    super.initState();
    _recarregar();
  }

  Future<void> _recarregar() async {
    setState(() {
      _carregando = true;
      _erro = null;
    });
    final agora = widget.relogio();
    try {
      final relatorio = await widget.carregar(_diretorio, agora.year);
      EventoAgenda? proximo;
      try {
        final eventos = await widget.carregarAgenda(baseDir: _diretorio);
        proximo = AgendaEmOrdem(eventos, agora).proximos.firstOrNull;
      } on Object {
        // Sem a agenda some o “Pôr na próxima”; o relatório continua.
      }
      if (!mounted) return;
      setState(() {
        _relatorio = relatorio;
        _proximo = proximo;
        _carregando = false;
      });
    } on Object catch (erro) {
      if (!mounted) return;
      // Fail-loud: a falha do núcleo aparece com a mensagem dele. Relatório sem
      // música é agenda sem evento passado — não pode ser o disfarce de um erro.
      setState(() {
        _relatorio = null;
        _erro = erro.toString();
        _carregando = false;
      });
    }
  }

  /// Abre o próximo evento com a música no fim, ainda por salvar.
  Future<void> _porNaProxima(ObraDoRelatorio obra) async {
    final navigator = Navigator.of(context);
    final mensageiro = ScaffoldMessenger.of(context);
    final frase = CoreL10n.of(context).usoPorFalhou;
    try {
      final musicas = await widget.carregarBiblioteca(_diretorio);
      final musica = musicas.firstWhere((musica) => musica.id == obra.id);
      if (!mounted) return;
      final salvo = await navigator.push<EventoAgenda>(
        MaterialPageRoute<EventoAgenda>(
          builder: (_) => AgendaEditorPage(
            evento: _proximo,
            acrescentar: musica,
            diretorioBase: _diretorio,
            carregarBiblioteca: widget.carregarBiblioteca,
            relogio: widget.relogio,
          ),
        ),
      );
      if (salvo != null && mounted) await _recarregar();
    } on Object catch (erro) {
      if (mounted) avisarErro(mensageiro, frase, erro);
    }
  }

  Future<void> _abrirFicha(ObraDoRelatorio obra) async {
    final abrir = widget.fichaPagina;
    final salvou = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => abrir != null
            ? abrir(baseDir: _diretorio, id: obra.id, titulo: obra.titulo)
            : FichaDeDireitosPage(
                titulo: obra.titulo,
                id: obra.id,
                diretorioBase: _diretorio,
                relogio: widget.relogio,
              ),
      ),
    );
    if (salvou == true && mounted) await _recarregar();
  }

  String _nomeDoPeriodo(CoreL10n l10n, PeriodoDeUso periodo) =>
      switch (periodo) {
        PeriodoDeUso.trintaDias => l10n.uso30Dias,
        PeriodoDeUso.tresMeses => l10n.uso3Meses,
        PeriodoDeUso.tudo => l10n.usoTudo,
      };

  Future<void> _compartilhar(
    BuildContext botao,
    List<MusicaTocada> tocadas,
  ) async {
    final l10n = CoreL10n.of(context);
    final mensageiro = ScaffoldMessenger.of(context);
    final caixa = botao.findRenderObject() as RenderBox?;
    final origem = caixa == null
        ? null
        : caixa.localToGlobal(Offset.zero) & caixa.size;
    try {
      await widget.compartilhar(
        <String>[
          '${l10n.usoTitle} (${_nomeDoPeriodo(l10n, _periodo)})',
          for (final (:obra, :vezes, ultima: _) in tocadas)
            '$vezes× ${obra.titulo}',
        ].join('\n'),
        origem,
      );
    } on Object catch (erro) {
      if (mounted) avisarErro(mensageiro, l10n.comumNaoDeuCerto, erro);
    }
  }

  @override
  Widget build(BuildContext context) {
    final CoreL10n l10n = CoreL10n.of(context);
    final tocadas = switch (_relatorio) {
      final relatorio? => musicasTocadas(relatorio, _periodo, widget.relogio()),
      null => const <MusicaTocada>[],
    };
    return Scaffold(
      appBar: KentronAppBar(
        titulo: l10n.usoTitle,
        actions: <Widget>[
          if (tocadas.isNotEmpty)
            Builder(
              builder: (botao) => IconButton(
                key: const Key('uso-compartilhar'),
                tooltip: l10n.usoCompartilhar,
                icon: const Icon(Icons.ios_share),
                onPressed: () => _compartilhar(botao, tocadas),
              ),
            ),
        ],
      ),
      body: _corpo(l10n, tocadas),
    );
  }

  Widget _corpo(CoreL10n l10n, List<MusicaTocada> tocadas) {
    if (_carregando) return const Center(child: CircularProgressIndicator());

    if (_erro != null) {
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: AreaDeErro(
            mensagem: l10n.usoLoadFailed,
            detalheTecnico: _erro!,
            onTentarNovamente: _recarregar,
          ),
        ),
      );
    }

    final hoje = widget.relogio();
    final sempre = musicasTocadas(_relatorio!, PeriodoDeUso.tudo, hoje);
    if (sempre.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const KentronEmptyMark(icone: Icons.insights),
              const SizedBox(height: 16),
              Text(l10n.usoEmpty, textAlign: TextAlign.center),
            ],
          ),
        ),
      );
    }
    final semFicha = sempre.where((m) => m.obra.veredito == null).toList();
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: RefreshIndicator(
          onRefresh: _recarregar,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            children: <Widget>[
              EscolhaEmLinha<PeriodoDeUso>(
                opcoes: <(PeriodoDeUso, String, String)>[
                  for (final periodo in PeriodoDeUso.values)
                    (
                      periodo,
                      'uso-${periodo.name}',
                      _nomeDoPeriodo(l10n, periodo),
                    ),
                ],
                valor: _periodo,
                aoEscolher: (periodo) => setState(() => _periodo = periodo),
              ),
              const SizedBox(height: 12),
              ..._maisTocadas(l10n, tocadas),
              ..._paradas(l10n, sempre, hoje),
              if (semFicha.isNotEmpty) ...<Widget>[
                const SizedBox(height: 16),
                ..._semFicha(l10n, semFicha),
              ],
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _maisTocadas(CoreL10n l10n, List<MusicaTocada> tocadas) {
    final fraco = KentronType.bodyMd.copyWith(
      color: KentronColors.onSurfaceVariant,
    );
    if (tocadas.isEmpty) {
      return <Widget>[Text(l10n.usoVazioNoPeriodo, style: fraco)];
    }
    final vezes = tocadas.fold(0, (soma, musica) => soma + musica.vezes);
    final resto = tocadas.length > _primeiras && !_todas;
    return <Widget>[
      Text(l10n.usoMaisTocadas, style: KentronType.titleMd),
      Text(
        l10n.usoResumo(tocadas.length, vezes),
        key: const Key('uso-resumo'),
        style: fraco,
      ),
      for (final musica in resto ? tocadas.take(_primeiras) : tocadas)
        _linha(l10n, musica, tocadas.first.vezes),
      if (resto)
        TextButton(
          key: const Key('uso-ver-todas'),
          style: TextButton.styleFrom(minimumSize: const Size(0, 48)),
          onPressed: () => setState(() => _todas = true),
          child: Text(l10n.usoVerTodas(tocadas.length)),
        ),
    ];
  }

  Widget _linha(CoreL10n l10n, MusicaTocada musica, int maximo) {
    final idioma = Localizations.localeOf(context).toString();
    final (:obra, :vezes, :ultima) = musica;
    final aberta = _aberta == obra.id;
    final detalhe = KentronType.bodyMd.copyWith(
      color: KentronColors.onSurfaceVariant,
    );
    return InkWell(
      key: ValueKey<String>('uso-musica-${obra.id}'),
      onTap: () => setState(() => _aberta = aberta ? null : obra.id),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(child: Text(obra.titulo, style: KentronType.bodyLg)),
                const SizedBox(width: 12),
                Text(
                  <String>[
                    '$vezes×',
                    if (ultima != null) diaEMes(ultima, idioma),
                  ].join(' · '),
                  style: KentronType.labelMd,
                ),
              ],
            ),
            const SizedBox(height: 7),
            ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: LinearProgressIndicator(
                value: vezes / maximo,
                minHeight: 6,
                color: KentronColors.primary,
                backgroundColor: KentronColors.surfaceContainerHigh,
              ),
            ),
            if (aberta) ...<Widget>[
              const SizedBox(height: 8),
              for (final versao in obra.versoes)
                if (versao.versao != _versaoNaoDeclarada)
                  Text('${versao.vezes}× ${versao.versao}', style: detalhe),
              Text(obra.veredito ?? l10n.usoSemFicha, style: detalhe),
              if (obra.fichaDoUsuario && obra.naBiblioteca)
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton(
                    key: ValueKey<String>('uso-editar-ficha-${obra.id}'),
                    style: TextButton.styleFrom(minimumSize: const Size(0, 48)),
                    onPressed: () => _abrirFicha(obra),
                    child: Text(l10n.direitosEditar),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }

  /// As que a banda já tocou e não toca há mais de 30 dias, fora as que já estão
  /// no próximo evento.
  List<Widget> _paradas(
    CoreL10n l10n,
    List<MusicaTocada> sempre,
    DateTime hoje,
  ) {
    final marcadas = <String>{
      for (final execucao in _proximo?.execucoes ?? const <ExecucaoAgenda>[])
        execucao.songId,
    };
    final paradas = <MusicaTocada>[
      for (final musica in sempre)
        if (musica.ultima case final ultima?
            when diasDesde(ultima, hoje) > 30 &&
                !marcadas.contains(musica.obra.id))
          musica,
    ]..sort((a, b) => a.ultima!.compareTo(b.ultima!));
    if (paradas.isEmpty) return const <Widget>[];
    final idioma = Localizations.localeOf(context).toString();
    return <Widget>[
      const SizedBox(height: 16),
      Text(l10n.usoParadas, style: KentronType.titleMd),
      for (final (:obra, vezes: _, :ultima) in paradas.take(3))
        ListTile(
          key: ValueKey<String>('uso-parada-${obra.id}'),
          contentPadding: EdgeInsets.zero,
          title: Text(obra.titulo),
          subtitle: Text(
            l10n.usoUltimaVez(
              diaQuePassou(ultima!, idioma, agora: hoje, hoje: '', ontem: ''),
            ),
          ),
          trailing: _proximo == null
              ? null
              : TextButton(
                  key: ValueKey<String>('uso-por-${obra.id}'),
                  style: TextButton.styleFrom(minimumSize: const Size(0, 48)),
                  onPressed: () => _porNaProxima(obra),
                  child: Text(l10n.usoPorNaProxima),
                ),
        ),
    ];
  }

  List<Widget> _semFicha(CoreL10n l10n, List<MusicaTocada> musicas) => <Widget>[
    ListTile(
      key: const Key('uso-sem-ficha'),
      contentPadding: EdgeInsets.zero,
      leading: const Icon(Icons.gavel),
      title: Text(l10n.usoWorksWithoutRecord(musicas.length)),
      trailing: Icon(_semFichaAberta ? Icons.expand_less : Icons.expand_more),
      onTap: () => setState(() => _semFichaAberta = !_semFichaAberta),
    ),
    if (_semFichaAberta) ...<Widget>[
      Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Text(
          l10n.usoSemFichaExplica,
          style: KentronType.bodyMd.copyWith(
            color: KentronColors.onSurfaceVariant,
            height: 1.6,
          ),
        ),
      ),
      Column(
        key: const Key('uso-sem-ficha-lista'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          for (final musica in musicas)
            ListTile(
              key: ValueKey<String>('uso-sem-ficha-${musica.obra.id}'),
              contentPadding: EdgeInsets.zero,
              title: Text(musica.obra.titulo),
              trailing: musica.obra.naBiblioteca
                  ? TextButton(
                      key: ValueKey<String>('uso-completar-${musica.obra.id}'),
                      style: TextButton.styleFrom(
                        minimumSize: const Size(0, 48),
                      ),
                      onPressed: () => _abrirFicha(musica.obra),
                      child: Text(l10n.direitosCompletar),
                    )
                  : Text(
                      l10n.usoRemovidaDaBiblioteca,
                      style: KentronType.bodyMd.copyWith(
                        color: KentronColors.onSurfaceVariant,
                      ),
                    ),
            ),
        ],
      ),
    ],
  ];
}
