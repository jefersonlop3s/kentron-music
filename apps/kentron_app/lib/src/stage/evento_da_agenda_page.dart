import 'dart:async';

import 'package:core_l10n/core_l10n.dart';
import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:kentron_app/src/design/kentron_widgets.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/agenda_editor_page.dart' show agora;
import 'package:kentron_app/src/stage/agenda_page.dart'
    show
        AbrirSetlist,
        abrirEditorDoNucleo,
        abrirEventoNoPalco,
        abrirSetlistNoPalco;
import 'package:kentron_app/src/stage/agenda_pacote_arquivo.dart';
import 'package:kentron_app/src/stage/biblioteca_dir.dart';
import 'package:kentron_app/src/stage/data_do_evento.dart';
import 'package:kentron_app/src/stage/erro_do_nucleo.dart';
import 'package:kentron_app/src/stage/escala_da_agenda.dart';
import 'package:kentron_app/src/stage/gravacao_da_obra.dart';
import 'package:kentron_app/src/stage/horario_da_agenda.dart';
import 'package:kentron_app/src/stage/integracao_do_aparelho.dart';
import 'package:kentron_app/src/stage/links_de_audio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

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
}) => agendaPacoteCriar(baseDir: baseDir, eventoId: eventoId, destino: destino);

/// Remove o evento da agenda (o arquivo `setlists/<id>.json` do aparelho).
typedef ExcluirEventoDaAgenda =
    Future<void> Function({required String baseDir, required String eventoId});

Future<void> excluirEventoDaAgendaNoNucleo({
  required String baseDir,
  required String eventoId,
}) => removerEventoAgenda(baseDir: baseDir, id: eventoId);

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
    this.todosOsEventos = const <EventoAgenda>[],
    this.diretorioBase,
    this.carregarTabela = tabelaDaAgendaDoNucleo,
    this.abrirSetlist = abrirSetlistNoPalco,
    this.abrirEditor = abrirEditorDoNucleo,
    this.gerarPacote = gerarPacoteDaAgendaNoNucleo,
    this.salvarPacote = salvarPacotePadrao,
    this.excluirEvento = excluirEventoDaAgendaNoNucleo,
    this.relogio = agora,
  });

  final EventoAgenda evento;

  /// Todos os eventos da agenda, para calcular o corte automático do fim
  /// (ADR-0066). Vazio no teste que abre a página isolada: calcula sem corte.
  final List<EventoAgenda> todosOsEventos;
  final String? diretorioBase;
  final CarregarTabelaDaAgenda carregarTabela;
  final AbrirSetlist abrirSetlist;
  final Widget Function(EventoAgenda? evento, String diretorio) abrirEditor;
  final GerarPacoteDaAgenda gerarPacote;
  final SalvarPacoteAgenda salvarPacote;
  final ExcluirEventoDaAgenda excluirEvento;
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
  bool _excluindo = false;
  String? _pessoaSelecionada;
  bool _soMinhas = false;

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
    if (_evento.execucoes.isEmpty) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            abrirEventoNoPalco(widget.abrirSetlist, _evento, _diretorio),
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
        texto: l10n.agendaShareImportHint,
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
        SnackBar(content: Text(l10n.agendaShareDone(nomeDoArquivo(caminho)))),
      );
    } on Object catch (erro) {
      if (!mounted) return;
      avisarErro(mensageiro, l10n.agendaShareFailed, erro);
    } finally {
      if (mounted) setState(() => _compartilhando = false);
    }
  }

  Future<void> _excluir() async {
    if (_excluindo) return;
    final l10n = CoreL10n.of(context);
    final mensageiro = ScaffoldMessenger.of(context);
    final confirmado = await showDialog<bool>(
      context: context,
      builder: (dialogo) => AlertDialog(
        title: Text(l10n.agendaDeleteConfirmTitle),
        content: Text(l10n.agendaDeleteConfirmBody),
        actions: <Widget>[
          TextButton(
            key: const Key('agenda-excluir-cancelar'),
            onPressed: () => Navigator.of(dialogo).pop(false),
            child: Text(l10n.comumCancelar),
          ),
          FilledButton(
            key: const Key('agenda-excluir-confirmar'),
            onPressed: () => Navigator.of(dialogo).pop(true),
            child: Text(l10n.comumExcluir),
          ),
        ],
      ),
    );
    if (confirmado != true || !mounted) return;
    setState(() => _excluindo = true);
    try {
      await widget.excluirEvento(baseDir: _diretorio, eventoId: _evento.id);
      if (!mounted) return;
      mensageiro.showSnackBar(SnackBar(content: Text(l10n.agendaDeleted)));
      Navigator.of(context).pop();
    } on Object catch (erro) {
      if (!mounted) return;
      setState(() => _excluindo = false);
      avisarErro(mensageiro, l10n.agendaDeleteFailed, erro);
    }
  }

  String _descricaoParaCalendario() {
    final linhas = <String>[];
    if (_evento.execucoes.isNotEmpty) {
      linhas.add('Repertório:');
      for (var i = 0; i < _evento.execucoes.length; i++) {
        final e = _evento.execucoes[i];
        linhas.add(
          '${i + 1}. ${e.titulo}${e.tom == null ? '' : ' (${e.tom})'}',
        );
      }
    }
    final links = (_evento.linksReuniao ?? '')
        .split('\n')
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty);
    linhas.addAll(links);
    linhas.add('Kentron Music Hub');
    return linhas.join('\n');
  }

  Future<void> _adicionarAoCalendario() async {
    final l10n = CoreL10n.of(context);
    final mensageiro = ScaffoldMessenger.of(context);
    final data = (_evento.data ?? '').trim();
    try {
      final partes = data.split('-');
      if (partes.length != 3) {
        throw StateError(l10n.agendaNoDate);
      }
      final ano = int.parse(partes[0]);
      final mes = int.parse(partes[1]);
      final dia = int.parse(partes[2]);
      final todos = widget.todosOsEventos.isEmpty
          ? <EventoAgenda>[_evento]
          : widget.todosOsEventos;
      final horario = horarioEfetivoDoEvento(_evento, todos);
      final inicio = DateTime(
        ano,
        mes,
        dia,
      ).add(Duration(minutes: horario?.inicio ?? 0));
      final fim = horario == null
          ? DateTime(ano, mes, dia + 1)
          : inicio.add(
              Duration(
                minutes: (horario.fim ?? horario.inicio + 60) - horario.inicio,
              ),
            );
      final ok = await adicionarEventoNoCalendario(
        titulo: _evento.nome,
        descricao: _descricaoParaCalendario(),
        diaInteiro: horario == null,
        inicioMs: inicio.millisecondsSinceEpoch,
        fimMs: fim.millisecondsSinceEpoch,
      );
      if (!ok && mounted) {
        mensageiro.showSnackBar(
          SnackBar(content: Text(l10n.agendaCalendarioFalhou)),
        );
      }
    } on Object catch (erro) {
      if (!mounted) return;
      avisarErro(mensageiro, l10n.agendaCalendarioFalhou, erro);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = CoreL10n.of(context);
    return Scaffold(
      appBar: AppBar(
        title: NomeDaTela(_evento.nome),
        actions: acoesDaBarra(
          context,
          chaveDoMenu: const Key('agenda-mais'),
          <AcaoDaBarra>[
            AcaoDaBarra(
              chave: const Key('agenda-compartilhar'),
              icone: Icons.share_outlined,
              nome: l10n.agendaSharePackage,
              fazer: _compartilhando ? null : _compartilhar,
              fixa: true,
            ),
            AcaoDaBarra(
              chave: const Key('agenda-editar-evento'),
              icone: Icons.edit_outlined,
              nome: l10n.agendaEditEvent,
              fazer: _editar,
            ),
            AcaoDaBarra(
              chave: const Key('agenda-adicionar-calendario'),
              icone: Icons.edit_calendar_outlined,
              nome: l10n.agendaAdicionarCalendario,
              fazer: _adicionarAoCalendario,
            ),
            AcaoDaBarra(
              chave: const Key('agenda-excluir-evento'),
              icone: Icons.delete_outline,
              nome: l10n.agendaDeleteEvent,
              fazer: _excluindo ? null : _excluir,
              separada: true,
            ),
          ],
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: <Widget>[
          _CabecalhoDoEvento(
            evento: _evento,
            todos: widget.todosOsEventos,
            l10n: l10n,
            hoje: widget.relogio(),
          ),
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
          if (_evento.participantes.isNotEmpty) ...<Widget>[
            const SizedBox(height: 16),
            _VoceNoEvento(
              evento: _evento,
              selecionada: _pessoaSelecionada,
              soMinhas: _soMinhas,
              l10n: l10n,
              onPessoa: (String? nome) => setState(() {
                _pessoaSelecionada = nome;
                if (nome == null) _soMinhas = false;
              }),
              onSoMinhas: (bool valor) => setState(() => _soMinhas = valor),
            ),
          ],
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
        detalheTecnico: _erro!,
        onTentarNovamente: _carregar,
      );
    }
    final tabela = _tabela;
    if (tabela == null || tabela.linhas.isEmpty) {
      return KentronCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 8,
          children: <Widget>[
            Text(l10n.agendaNoExecutions),
            FilledButton.icon(
              key: const Key('agenda-montar'),
              onPressed: _editar,
              icon: const Icon(Icons.playlist_add, size: 18),
              label: Text(l10n.agendaMontarEvento),
            ),
          ],
        ),
      );
    }
    var linhas = tabela.linhas;
    final pessoa = _pessoaSelecionada;
    if (_soMinhas && pessoa != null) {
      final papeis = papeisDaPessoaNoEvento(evento: _evento, nome: pessoa);
      linhas = linhas
          .where(
            (LinhaDaTabelaAgenda l) =>
                (papeis[l.songId] ?? const <String>[]).isNotEmpty,
          )
          .toList(growable: false);
    }
    if (linhas.isEmpty) {
      return KentronCard(child: Text(l10n.agendaNoExecutions));
    }
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 620),
        child: _TabelaDoEvento(linhas: linhas, l10n: l10n),
      ),
    );
  }
}

class _CabecalhoDoEvento extends StatelessWidget {
  const _CabecalhoDoEvento({
    required this.evento,
    required this.todos,
    required this.l10n,
    required this.hoje,
  });

  final EventoAgenda evento;
  final List<EventoAgenda> todos;
  final DateTime hoje;
  final CoreL10n l10n;

  @override
  Widget build(BuildContext context) {
    final horario = horarioEfetivoDoEvento(
      evento,
      todos.isEmpty ? <EventoAgenda>[evento] : todos,
    );
    final motivo = horario == null ? null : motivoDoFimEfetivo(l10n, horario);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        if (dataDoEventoPorExtenso(context, evento.data, hoje: hoje)
            case final data?) ...<Widget>[
          Text(
            horario == null ? data : '$data · ${horario.intervalo}',
            key: const Key('agenda-quando'),
            style: KentronType.titleMd,
          ),
          const SizedBox(height: 6),
        ],
        Wrap(
          spacing: 6,
          runSpacing: 4,
          children: <Widget>[
            if (nomeDoTipoDeEvento(l10n, evento.tipo) case final tipo?)
              KentronTag(tipo),
            KentronTag(l10n.setlistSongCount(evento.execucoes.length)),
          ],
        ),
        if (motivo != null) ...<Widget>[
          const SizedBox(height: 6),
          Text(
            motivo,
            style: KentronType.labelSm.copyWith(
              color: KentronColors.onSurfaceVariant,
            ),
          ),
        ],
        if ((evento.linksReuniao ?? '').trim().isNotEmpty) ...<Widget>[
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: <Widget>[
              for (final link
                  in evento.linksReuniao!
                      .split('\n')
                      .map((s) => s.trim())
                      .where((s) => s.isNotEmpty))
                ActionChip(
                  avatar: const Icon(Icons.videocam_outlined, size: 16),
                  label: Text(link),
                  onPressed: () => launchUrl(
                    Uri.parse(link),
                    mode: LaunchMode.externalApplication,
                  ),
                ),
            ],
          ),
        ],
        if ((evento.ancora ?? '').trim().isNotEmpty) ...<Widget>[
          const SizedBox(height: 6),
          Text(
            '${l10n.agendaAncora}: ${evento.ancora}'
            '${(evento.substitutos ?? '').trim().isEmpty ? '' : ' · ${evento.substitutos!.split('\n').map((s) => s.trim()).where((s) => s.isNotEmpty).join(', ')}'}',
            style: KentronType.labelSm.copyWith(
              color: KentronColors.onSurfaceVariant,
            ),
          ),
        ],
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

class _VoceNoEvento extends StatelessWidget {
  const _VoceNoEvento({
    required this.evento,
    required this.selecionada,
    required this.soMinhas,
    required this.l10n,
    required this.onPessoa,
    required this.onSoMinhas,
  });

  final EventoAgenda evento;
  final String? selecionada;
  final bool soMinhas;
  final CoreL10n l10n;
  final ValueChanged<String?> onPessoa;
  final ValueChanged<bool> onSoMinhas;

  @override
  Widget build(BuildContext context) {
    final papeis = selecionada == null
        ? const <String, List<String>>{}
        : papeisDaPessoaNoEvento(evento: evento, nome: selecionada!);
    final titulo = switch ((evento.tipo ?? '').trim().toLowerCase()) {
      'culto' => l10n.agendaYouPlayTitleCulto,
      'ensaio' => l10n.agendaYouPlayTitleEnsaio,
      _ => l10n.agendaYouPlayTitle,
    };
    return KentronCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            titulo,
            key: const Key('agenda-voce-titulo'),
            style: KentronType.titleMd,
          ),
          const SizedBox(height: 6),
          Text(l10n.agendaYouPlayPick, style: KentronType.labelSm),
          const SizedBox(height: 4),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: <Widget>[
              for (final ParticipanteAgenda pessoa in evento.participantes)
                ChoiceChip(
                  key: Key('agenda-voce-${pessoa.nome}'),
                  label: Text(pessoa.nome),
                  selected: selecionada == pessoa.nome,
                  onSelected: (bool marcado) =>
                      onPessoa(marcado ? pessoa.nome : null),
                ),
            ],
          ),
          if (selecionada != null) ...<Widget>[
            const SizedBox(height: 8),
            for (final ExecucaoAgenda execucao in evento.execucoes)
              Padding(
                padding: const EdgeInsets.only(bottom: 2),
                child: Text(
                  '${execucao.titulo.isEmpty ? execucao.songId : execucao.titulo}'
                  ' · ${(papeis[execucao.songId] ?? const <String>[]).isEmpty ? l10n.agendaYouPlayNone : papeis[execucao.songId]!.join(', ')}',
                  key: Key('agenda-voce-musica-${execucao.songId}'),
                  style: KentronType.bodyMd,
                ),
              ),
            const SizedBox(height: 4),
            FilterChip(
              key: const Key('agenda-voce-so-minhas'),
              label: Text(l10n.agendaYouPlayOnlyMine),
              selected: soMinhas,
              onSelected: onSoMinhas,
            ),
          ],
        ],
      ),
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
            linha.temCifra ? Icons.check_circle_outline : Icons.error_outline,
            size: 18,
            color: linha.temCifra ? KentronColors.primary : KentronColors.error,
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
          onPressed: () async {
            final aqui = await temGravacaoNoAparelho(linha.songId);
            if (!context.mounted) return;
            await escolherOndeOuvir(
              context,
              titulo: linha.titulo,
              artista: linha.artista,
              links: linha.links,
              aoOuvirAqui: !aqui
                  ? null
                  : () => unawaited(
                      abrirEstudoDaObra(
                        context,
                        id: linha.songId,
                        titulo: linha.titulo,
                      ),
                    ),
            );
          },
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
