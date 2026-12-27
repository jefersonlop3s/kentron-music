import 'dart:async';

import 'package:core_l10n/core_l10n.dart';
import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:kentron_app/src/design/kentron_widgets.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/rust/comunidade.dart';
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
import 'package:kentron_app/src/stage/ensaio_page.dart';
import 'package:kentron_app/src/stage/erro_do_nucleo.dart';
import 'package:kentron_app/src/stage/escala_da_agenda.dart';
import 'package:kentron_app/src/stage/evento_na_lista.dart' show estiloDaAgenda;
import 'package:kentron_app/src/stage/funcoes_da_banda.dart';
import 'package:kentron_app/src/stage/horario_da_agenda.dart';
import 'package:kentron_app/src/stage/integracao_do_aparelho.dart';
import 'package:kentron_app/src/stage/musica_do_evento.dart';
import 'package:kentron_app/src/stage/quem_sou.dart';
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

/// Um evento: quando é, quem toca e a ordem das músicas, cada uma com o tom, o
/// capotraste, o BPM e o compasso daquele dia (E-012 B2, E-016 F2.6).
///
/// Ações: ensaiar e abrir no Modo Palco, presas embaixo; editar o evento e **compartilhar a agenda** (o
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
    this.raiz,
    this.carregarComunidade = listarComunidade,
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

  /// Onde fica o `ajustes.json`; `null` usa a pasta do app.
  final String? raiz;

  /// De onde vem a função principal de quem está sem função no evento.
  final Future<ComunidadeVista> Function({required String baseDir})
  carregarComunidade;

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
  String? _pessoaAnterior;
  bool _soMinhas = false;
  List<Pessoa> _pessoas = const <Pessoa>[];

  List<ParticipanteAgenda> get _participantes =>
      participantesComPadrao(_evento.participantes, _pessoas);

  String get _diretorio => widget.diretorioBase ?? bibliotecaDir();

  @override
  void initState() {
    super.initState();
    _evento = widget.evento;
    if (_evento.participantes.isNotEmpty) {
      _pessoaSelecionada = quemSouEntre(
        _evento.participantes.map((pessoa) => pessoa.nome),
        raiz: widget.raiz,
      );
    }
    _carregar();
    unawaited(_lerPessoas());
  }

  /// Sem conseguir ler, aparece só o que o evento diz.
  Future<void> _lerPessoas() async {
    try {
      final vista = await widget.carregarComunidade(baseDir: _diretorio);
      if (mounted) setState(() => _pessoas = vista.pessoas);
    } on Object {
      return;
    }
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

  /// Abre o ensaio com este evento em primeiro lugar.
  void _ensaiar() => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => EnsaioPage(
        diretorioBase: _diretorio,
        evento: _evento,
        carregarAgenda: (_) async => <EventoAgenda>[
          _evento,
          ...widget.todosOsEventos.where((outro) => outro.id != _evento.id),
        ],
        abrirSetlist: widget.abrirSetlist,
        relogio: widget.relogio,
      ),
    ),
  );

  void _souEu(String nome) {
    setState(() => _pessoaSelecionada = nome);
    try {
      guardarQuemSou(nome, antes: _pessoaAnterior, raiz: widget.raiz);
      _pessoaAnterior = null;
    } on Object catch (erro) {
      avisarErro(
        ScaffoldMessenger.of(context),
        CoreL10n.of(context).eventoPessoaNaoGuardada,
        erro,
      );
    }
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
      body: Column(
        children: <Widget>[
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              children: <Widget>[
                _CabecalhoDoEvento(
                  evento: _evento,
                  todos: widget.todosOsEventos,
                  l10n: l10n,
                  hoje: widget.relogio(),
                ),
                if (_evento.participantes.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 12),
                  _VoceNoEvento(
                    evento: _evento,
                    participantes: _participantes,
                    selecionada: _pessoaSelecionada,
                    soMinhas: _soMinhas,
                    onPessoa: _souEu,
                    onTrocar: () => setState(() {
                      _pessoaAnterior = _pessoaSelecionada;
                      _pessoaSelecionada = null;
                      _soMinhas = false;
                    }),
                    onSoMinhas: (bool valor) =>
                        setState(() => _soMinhas = valor),
                  ),
                ],
                const SizedBox(height: 16),
                KentronSectionTitle(l10n.agendaTableTitle),
                const SizedBox(height: 4),
                _corpoDaTabela(l10n),
                if (_evento.participantes.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 20),
                  _QuemToca(participantes: _participantes),
                ],
              ],
            ),
          ),
          if (_evento.execucoes.isNotEmpty)
            KentronRodape(
              child: Row(
                children: <Widget>[
                  OutlinedButton(
                    key: const Key('agenda-evento-ensaiar'),
                    onPressed: _ensaiar,
                    child: Text(l10n.agendaEnsaiar),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton.icon(
                      key: const Key('agenda-abrir-palco'),
                      onPressed: _abrirNoPalco,
                      icon: const Icon(Icons.play_arrow, size: 18),
                      label: Text(l10n.agendaOpenInStage),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  /// O que o evento declara para a música daquela linha.
  ExecucaoAgenda? _execucaoDa(LinhaDaTabelaAgenda linha) {
    final execucao = _evento.execucoes.elementAtOrNull(linha.indice - 1);
    return execucao?.songId == linha.songId ? execucao : null;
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
      final papeis = papeisDaPessoaNoEvento(
        evento: _evento,
        nome: pessoa,
        participantes: _participantes,
      );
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
    final papeis = pessoa == null
        ? const <String, List<String>>{}
        : papeisDaPessoaNoEvento(
            evento: _evento,
            nome: pessoa,
            participantes: _participantes,
          );
    return Column(
      children: <Widget>[
        for (final linha in linhas)
          MusicaDoEvento(
            linha: linha,
            execucao: _execucaoDa(linha),
            meusPapeis: papeis[linha.songId] ?? const <String>[],
          ),
      ],
    );
  }
}

/// Quem toca no evento e com que papel.
class _QuemToca extends StatelessWidget {
  const _QuemToca({required this.participantes});

  final List<ParticipanteAgenda> participantes;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 8,
    children: <Widget>[
      KentronSectionTitle(CoreL10n.of(context).agendaParticipants),
      Wrap(
        spacing: 6,
        runSpacing: 6,
        children: <Widget>[
          for (final pessoa in participantes)
            KentronTag(
              pessoa.papeis.isEmpty
                  ? pessoa.nome
                  : '${pessoa.nome} · ${pessoa.papeis.join(', ')}',
            ),
        ],
      ),
    ],
  );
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
        Text(
          <String>[
            ?nomeDoTipoDeEvento(l10n, evento.tipo),
            l10n.setlistSongCount(evento.execucoes.length),
          ].join(' · '),
          style: estiloDaAgenda,
        ),
        if (motivo != null) ...<Widget>[
          const SizedBox(height: 6),
          Text(motivo, style: estiloDaAgenda),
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
            style: estiloDaAgenda,
          ),
        ],
      ],
    );
  }
}

/// Quem é a pessoa, neste evento. Pergunta uma vez e lembra; “Trocar” pergunta de
/// novo.
class _VoceNoEvento extends StatelessWidget {
  const _VoceNoEvento({
    required this.evento,
    required this.participantes,
    required this.selecionada,
    required this.soMinhas,
    required this.onPessoa,
    required this.onTrocar,
    required this.onSoMinhas,
  });

  final EventoAgenda evento;
  final List<ParticipanteAgenda> participantes;
  final String? selecionada;
  final bool soMinhas;
  final ValueChanged<String> onPessoa;
  final VoidCallback onTrocar;
  final ValueChanged<bool> onSoMinhas;

  @override
  Widget build(BuildContext context) {
    final l10n = CoreL10n.of(context);
    final eu = selecionada;
    if (eu == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 4,
        children: <Widget>[
          Text(l10n.agendaYouPlayPick, style: KentronType.titleMd),
          Wrap(
            spacing: 6,
            children: <Widget>[
              for (final pessoa in evento.participantes)
                ChoiceChip(
                  key: Key('agenda-voce-${pessoa.nome}'),
                  label: Text(pessoa.nome),
                  selected: false,
                  onSelected: (_) => onPessoa(pessoa.nome),
                ),
            ],
          ),
        ],
      );
    }
    final papeis = <String>{
      for (final naMusica in papeisDaPessoaNoEvento(
        evento: evento,
        nome: eu,
        participantes: participantes,
      ).values)
        ...naMusica,
    };
    final titulo = switch ((evento.tipo ?? '').trim().toLowerCase()) {
      'culto' => l10n.agendaYouPlayTitleCulto,
      'ensaio' => l10n.agendaYouPlayTitleEnsaio,
      _ => l10n.agendaYouPlayTitle,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    titulo,
                    key: const Key('agenda-voce-titulo'),
                    style: estiloDaAgenda,
                  ),
                  Text(
                    '$eu · ${papeis.isEmpty ? l10n.agendaYouPlayNone : papeis.join(', ')}',
                    style: KentronType.titleMd,
                  ),
                ],
              ),
            ),
            TextButton(
              key: const Key('agenda-voce-trocar'),
              onPressed: onTrocar,
              child: Text(l10n.eventoTrocarPessoa),
            ),
          ],
        ),
        FilterChip(
          key: const Key('agenda-voce-so-minhas'),
          label: Text(l10n.agendaYouPlayOnlyMine),
          selected: soMinhas,
          onSelected: onSoMinhas,
        ),
      ],
    );
  }
}
