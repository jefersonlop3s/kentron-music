import 'package:core_l10n/core_l10n.dart';
import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:kentron_app/src/design/kentron_widgets.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/agenda_editor_page.dart' show agora;
import 'package:kentron_app/src/stage/agenda_page.dart'
    show
        AbrirSetlist,
        abrirEditorDoNucleo,
        abrirSetlistNoPalco,
        tonsDasExecucoes;
import 'package:kentron_app/src/stage/agenda_pacote_arquivo.dart';
import 'package:kentron_app/src/stage/biblioteca_dir.dart';
import 'package:kentron_app/src/stage/erro_do_nucleo.dart';
import 'package:kentron_app/src/stage/links_de_audio.dart';
import 'package:material_ui/material_ui.dart';

/// Lê a tabela "o que será executado" do evento pelo núcleo. Função de topo
/// porque a tela a recebe por injeção (dublê nos testes, ponte no app real).
typedef CarregarTabelaDaAgenda =
    Future<TabelaDaAgenda> Function({
      required String baseDir,
      required String eventoId,
    });

/// Gera o pacote `.zip` do evento no destino escolhido.
typedef GerarPacoteDaAgenda =
    Future<ResumoDoPacoteAgenda> Function({
      required String baseDir,
      required String eventoId,
      required String destino,
    });

Future<TabelaDaAgenda> tabelaDaAgendaDoNucleo({
  required String baseDir,
  required String eventoId,
}) => tabelaDaAgenda(baseDir: baseDir, eventoId: eventoId);

Future<ResumoDoPacoteAgenda> gerarPacoteDaAgendaNoNucleo({
  required String baseDir,
  required String eventoId,
  required String destino,
}) => agendaPacoteCriar(
  baseDir: baseDir,
  eventoId: eventoId,
  destino: destino,
);

/// A **tabela** de um evento: uma linha por execução, com o tom daquele culto,
/// a cifra, o áudio e o botão "Ouvir".
///
/// É a "playlist do que será executado" (E-012 B2): a ordem do evento, o tom
/// declarado, se a cifra está na biblioteca, se há gravação do acervo ou link da
/// obra e o botão que abre o link exato (ou a busca por título e artista).
/// Ações: abrir no Modo Palco, editar o evento e **compartilhar a agenda** (o
/// pacote `.zip` com o evento, as cifras e os links).
class EventoDaAgendaPage extends StatefulWidget {
  const EventoDaAgendaPage({
    super.key,
    required this.evento,
    this.diretorioBase,
    this.carregarTabela = tabelaDaAgendaDoNucleo,
    this.abrirSetlist = abrirSetlistNoPalco,
    this.abrirEditor = abrirEditorDoNucleo,
    this.gerarPacote = gerarPacoteDaAgendaNoNucleo,
    this.salvarPacote = salvarPacotePadrao,
    this.relogio = agora,
  });

  final EventoAgenda evento;
  final String? diretorioBase;
  final CarregarTabelaDaAgenda carregarTabela;
  final AbrirSetlist abrirSetlist;
  final Widget Function(EventoAgenda? evento, String diretorio) abrirEditor;
  final GerarPacoteDaAgenda gerarPacote;
  final SalvarPacoteAgenda salvarPacote;
  final DateTime Function() relogio;

  @override
  State<EventoDaAgendaPage> createState() => _EventoDaAgendaPageState();
}

class _EventoDaAgendaPageState extends State<EventoDaAgendaPage> {
  late EventoAgenda _evento;
  TabelaDaAgenda? _tabela;
  bool _carregando = true;
  String? _erro;
  bool _compartilhando = false;

  String get _diretorio => widget.diretorioBase ?? bibliotecaDir();

  @override
  void initState() {
    super.initState();
    _evento = widget.evento;
    _carregar();
  }

  Future<void> _carregar() async {
    setState(() {
      _carregando = true;
      _erro = null;
    });
    try {
      final tabela = await widget.carregarTabela(
        baseDir: _diretorio,
        eventoId: _evento.id,
      );
      if (!mounted) return;
      setState(() {
        _tabela = tabela;
        _carregando = false;
      });
    } on Object catch (erro) {
      if (!mounted) return;
      setState(() {
        _tabela = null;
        _erro = '$erro';
        _carregando = false;
      });
    }
  }

  void _abrirNoPalco() {
    final ids = _evento.execucoes
        .map((ExecucaoAgenda execucao) => execucao.songId)
        .toList(growable: false);
    if (ids.isEmpty) return;
    final List<String?> tons = tonsDasExecucoes(_evento.execucoes);
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => widget.abrirSetlist(ids, _diretorio, tons),
      ),
    );
  }

  Future<void> _editar() async {
    final salvo = await Navigator.of(context).push<EventoAgenda>(
      MaterialPageRoute<EventoAgenda>(
        builder: (_) => widget.abrirEditor(_evento, _diretorio),
      ),
    );
    if (salvo == null || !mounted) return;
    setState(() => _evento = salvo);
    await _carregar();
  }

  Future<void> _compartilhar() async {
    if (_compartilhando) return;
    final l10n = CoreL10n.of(context);
    final mensageiro = ScaffoldMessenger.of(context);
    setState(() => _compartilhando = true);
    try {
      final caminho = await widget.salvarPacote(
        nome: nomeDoPacoteAgenda(_evento, widget.relogio()),
        gerar: (String destino) async {
          await widget.gerarPacote(
            baseDir: _diretorio,
            eventoId: _evento.id,
            destino: destino,
          );
        },
      );
      if (caminho == null || !mounted) return;
      mensageiro.showSnackBar(
        SnackBar(content: Text(l10n.agendaShareDone(caminho))),
      );
    } on Object catch (erro) {
      if (!mounted) return;
      mensageiro.showSnackBar(
        SnackBar(
          content: Text('${l10n.agendaShareFailed} $erro'),
          backgroundColor: KentronColors.errorContainer,
        ),
      );
    } finally {
      if (mounted) setState(() => _compartilhando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = CoreL10n.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(_evento.nome, overflow: TextOverflow.ellipsis),
        actions: <Widget>[
          IconButton(
            key: const Key('agenda-compartilhar'),
            tooltip: l10n.agendaSharePackage,
            onPressed: _compartilhando ? null : _compartilhar,
            icon: const Icon(Icons.share_outlined),
          ),
          IconButton(
            key: const Key('agenda-editar-evento'),
            tooltip: l10n.agendaEditEvent,
            onPressed: _editar,
            icon: const Icon(Icons.edit_outlined),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: <Widget>[
          _CabecalhoDoEvento(evento: _evento, l10n: l10n),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton.icon(
              key: const Key('agenda-abrir-palco'),
              onPressed: _evento.execucoes.isEmpty ? null : _abrirNoPalco,
              icon: const Icon(Icons.play_arrow, size: 18),
              label: Text(l10n.agendaOpenInStage),
            ),
          ),
          const SizedBox(height: 20),
          KentronSectionTitle(l10n.agendaTableTitle),
          const SizedBox(height: 8),
          _corpoDaTabela(l10n),
        ],
      ),
    );
  }

  Widget _corpoDaTabela(CoreL10n l10n) {
    if (_carregando) {
      return const Padding(
        padding: EdgeInsets.all(24),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (_erro != null) {
      return AreaDeErro(
        mensagem: l10n.agendaTableLoadFailed,
        erro: _erro!,
        onTentarNovamente: _carregar,
      );
    }
    final tabela = _tabela;
    if (tabela == null || tabela.linhas.isEmpty) {
      return KentronCard(child: Text(l10n.agendaNoExecutions));
    }
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 620),
        child: _TabelaDoEvento(linhas: tabela.linhas, l10n: l10n),
      ),
    );
  }
}

class _CabecalhoDoEvento extends StatelessWidget {
  const _CabecalhoDoEvento({required this.evento, required this.l10n});

  final EventoAgenda evento;
  final CoreL10n l10n;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Wrap(
          spacing: 6,
          runSpacing: 4,
          children: <Widget>[
            if ((evento.data ?? '').isNotEmpty) KentronTag(evento.data!),
            if ((evento.tipo ?? '').isNotEmpty) KentronTag(evento.tipo!),
            KentronTag(l10n.setlistSongCount(evento.execucoes.length)),
          ],
        ),
        if (evento.participantes.isNotEmpty) ...<Widget>[
          const SizedBox(height: 8),
          Text(l10n.agendaParticipants, style: KentronType.labelMd),
          const SizedBox(height: 4),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: <Widget>[
              for (final ParticipanteAgenda pessoa in evento.participantes)
                KentronTag(
                  pessoa.papeis.isEmpty
                      ? pessoa.nome
                      : '${pessoa.nome} · ${pessoa.papeis.join(', ')}',
                ),
            ],
          ),
        ],
      ],
    );
  }
}

class _TabelaDoEvento extends StatelessWidget {
  const _TabelaDoEvento({required this.linhas, required this.l10n});

  final List<LinhaDaTabelaAgenda> linhas;
  final CoreL10n l10n;

  @override
  Widget build(BuildContext context) {
    return Table(
      defaultVerticalAlignment: TableCellVerticalAlignment.middle,
      columnWidths: const <int, TableColumnWidth>{
        0: FixedColumnWidth(32),
        1: FlexColumnWidth(2.4),
        2: FixedColumnWidth(64),
        3: FixedColumnWidth(64),
        4: FixedColumnWidth(96),
        5: FixedColumnWidth(56),
      },
      children: <TableRow>[
        TableRow(
          children: <Widget>[
            _CelulaDeCabecalho(l10n.agendaColNumero),
            _CelulaDeCabecalho(l10n.agendaColMusica),
            _CelulaDeCabecalho(l10n.agendaColTom, centro: true),
            _CelulaDeCabecalho(l10n.agendaColCifra, centro: true),
            _CelulaDeCabecalho(l10n.agendaColAudio, centro: true),
            _CelulaDeCabecalho(l10n.agendaColOuvir, centro: true),
          ],
        ),
        for (final LinhaDaTabelaAgenda linha in linhas)
          TableRow(children: _celulas(context, linha)),
      ],
    );
  }

  List<Widget> _celulas(BuildContext context, LinhaDaTabelaAgenda linha) {
    final links = resolverLinks(
      titulo: linha.titulo,
      artista: linha.artista,
      metadados: metadadosDosLinks(linha.links),
    );
    final audio = linha.temGravacao
        ? l10n.agendaAudioGravacao
        : links.exato
        ? l10n.agendaAudioLink
        : l10n.agendaAudioNone;
    final tom = linha.tom ?? linha.tomOriginal ?? l10n.agendaAudioNone;
    return <Widget>[
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Text(
          '${linha.indice}',
          style: KentronType.notationMd,
          textAlign: TextAlign.center,
        ),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              linha.titulo.isEmpty ? linha.songId : linha.titulo,
              style: KentronType.bodyMd,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            if ((linha.versao ?? '').isNotEmpty)
              Text(
                linha.versao!,
                style: KentronType.labelSm.copyWith(
                  color: KentronColors.outline,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
          ],
        ),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Text(
          tom,
          style: KentronType.notationMd,
          textAlign: TextAlign.center,
        ),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Tooltip(
          message: linha.temCifra
              ? l10n.agendaCifraPresent
              : l10n.agendaCifraMissing,
          child: Icon(
            linha.temCifra
                ? Icons.check_circle_outline
                : Icons.error_outline,
            size: 18,
            color: linha.temCifra
                ? KentronColors.primary
                : KentronColors.error,
          ),
        ),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Text(
          audio,
          style: KentronType.labelSm,
          textAlign: TextAlign.center,
        ),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: IconButton(
          key: Key('agenda-ouvir-${linha.songId}'),
          tooltip: l10n.ouvirTitulo,
          icon: const Icon(Icons.play_circle_outline, size: 20),
          onPressed: () => escolherOndeOuvir(
            context,
            titulo: linha.titulo,
            artista: linha.artista,
            links: linha.links,
          ),
        ),
      ),
    ];
  }
}

class _CelulaDeCabecalho extends StatelessWidget {
  const _CelulaDeCabecalho(this.texto, {this.centro = false});

  final String texto;
  final bool centro;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
      child: Text(
        texto,
        textAlign: centro ? TextAlign.center : TextAlign.start,
        style: KentronType.labelSm.copyWith(color: KentronColors.outline),
      ),
    );
  }
}
