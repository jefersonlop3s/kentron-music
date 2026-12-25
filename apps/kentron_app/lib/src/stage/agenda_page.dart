import 'dart:io' show File;

import 'package:core_l10n/core_l10n.dart';
import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:kentron_app/src/design/kentron_widgets.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/agenda_editor_page.dart';
import 'package:kentron_app/src/stage/agenda_ics_export.dart';
import 'package:kentron_app/src/stage/agenda_pacote_arquivo.dart';
import 'package:kentron_app/src/stage/ensaio_page.dart';
import 'package:kentron_app/src/stage/erro_do_nucleo.dart';
import 'package:kentron_app/src/stage/evento_da_agenda_page.dart';
import 'package:kentron_app/src/stage/horario_da_agenda.dart';
import 'package:kentron_app/src/stage/lista_paginada.dart';
import 'package:kentron_app/src/stage/importar_agenda_page.dart';
import 'package:kentron_app/src/stage/integracao_do_aparelho.dart';
import 'package:kentron_app/src/stage/menu_principal.dart';
import 'package:kentron_app/src/stage/library_page.dart';
import 'package:kentron_app/src/stage/ordem_da_agenda.dart';
import 'package:kentron_app/src/stage/repetir_evento.dart';
import 'package:kentron_app/src/stage/sessao_de_palco.dart';
import 'package:kentron_app/src/stage/song_reader_page.dart';
import 'package:kentron_app/src/stage/uso_page.dart';
import 'package:material_ui/material_ui.dart';

/// Lê a agenda pelo núcleo. Função de topo porque a tela a recebe por injeção:
/// dublê nos testes herméticos, ponte no app real (mesmo padrão do leitor).
Future<List<EventoAgenda>> lerAgendaDoNucleo(String baseDir) =>
    listarAgenda(baseDir: baseDir);

/// Gera o `.ics` pelo núcleo. Função de topo pela mesma razão das demais.
Future<String> gerarIcsDoNucleo(String baseDir) => agendaIcs(baseDir: baseDir);

/// Gera o `.ics` com a opção opt-in de incluir os contatos locais.
Future<String> gerarIcsComOpcoesDoNucleo(
  String baseDir, {
  required bool incluirContatos,
}) => agendaIcsComOpcoes(baseDir: baseDir, incluirContatos: incluirContatos);

/// Assinatura de quem repete um evento em outra data: ponte no app, dublê no teste.
typedef RepetirEvento =
    Future<EventoAgenda> Function({
      required String baseDir,
      required String origemId,
      required String novoId,
      required String nome,
      required String data,
    });

/// Como o setlist abre no Modo Palco: os ids na ordem da agenda, o diretório
/// da biblioteca e, **na mesma ordem dos ids**, o tom que o evento declarou
/// para cada música (`null` quando não declarou; lista vazia no ensaio avulso).
typedef AbrirSetlist =
    Widget Function(
      List<String> ids,
      String diretorio,
      List<String?> tons, {
      List<int?>? capos,
      List<int?>? bpms,
      List<String?>? compassos,
    });

/// O tom que o evento declarou para cada execução, na ordem da agenda.
///
/// É por **posição**, não por id: a mesma música pode aparecer duas vezes no
/// mesmo evento, cada vez num tom.
List<String?> tonsDasExecucoes(Iterable<ExecucaoAgenda> execucoes) => <String?>[
  for (final ExecucaoAgenda execucao in execucoes) execucao.tom,
];

/// O capo que o evento declarou para cada execução, na ordem da agenda.
List<int?> caposDasExecucoes(Iterable<ExecucaoAgenda> execucoes) => <int?>[
  for (final ExecucaoAgenda execucao in execucoes) execucao.capo,
];

/// O BPM que o evento declarou para cada execução, na ordem da agenda.
List<int?> bpmsDasExecucoes(Iterable<ExecucaoAgenda> execucoes) => <int?>[
  for (final ExecucaoAgenda execucao in execucoes) execucao.bpm,
];

/// O compasso que o evento declarou para cada execução, na ordem da agenda.
List<String?> compassosDasExecucoes(Iterable<ExecucaoAgenda> execucoes) =>
    <String?>[
      for (final ExecucaoAgenda execucao in execucoes) execucao.compasso,
    ];

/// Abre um setlist no Modo Palco: o leitor carrega cada obra **pelo id** e o
/// diretório base diz de onde; a ordem é a da agenda.
Widget abrirSetlistNoPalco(
  List<String> ids,
  String diretorio,
  List<String?> tons, {
  List<int?>? capos,
  List<int?>? bpms,
  List<String?>? compassos,
}) => SongReaderPage(
  input: '',
  idsBiblioteca: ids,
  tonsDoEvento: tons,
  caposDoEvento: capos ?? const <int?>[],
  bpmsDoEvento: bpms ?? const <int?>[],
  compassosDoEvento: compassos ?? const <String?>[],
  diretorioBase: diretorio,
  // A sessão nasce com a ordem do evento/ensaio; é local até o mesh (E-006).
  sessao: SessaoDePalco(musicas: ids),
  fundoPreto: true,
);

/// Abre as músicas de [evento] com tudo o que ele declarou para cada uma: tom,
/// capotraste, BPM e compasso. É o caminho de toda tela que parte de um evento.
Widget abrirEventoNoPalco(
  AbrirSetlist abrir,
  EventoAgenda evento,
  String diretorio,
) => abrir(
  <String>[
    for (final ExecucaoAgenda execucao in evento.execucoes) execucao.songId,
  ],
  diretorio,
  tonsDasExecucoes(evento.execucoes),
  capos: caposDasExecucoes(evento.execucoes),
  bpms: bpmsDasExecucoes(evento.execucoes),
  compassos: compassosDasExecucoes(evento.execucoes),
);

/// Abre o editor de evento de verdade (o que chama a ponte na montagem para os
/// tons). Injetável para o teste de widget da agenda não depender de FFI.
Widget abrirEditorDoNucleo(EventoAgenda? evento, String diretorio) =>
    AgendaEditorPage(evento: evento, diretorioBase: diretorio);

/// A agenda local: um evento por linha, com data, tipo e o setlist dele.
///
/// O próximo evento vem primeiro ([AgendaEmOrdem]). Toque no evento: o setlist
/// abre no Modo Palco, música por música, na ordem da agenda.
///
/// Estados: carregando, erro do núcleo visível (fail-loud — nunca vira lista
/// vazia) e vazio, que significa, e só significa, biblioteca sem agenda.
class AgendaPage extends StatefulWidget {
  const AgendaPage({
    super.key,
    this.carregarAgenda = lerAgendaDoNucleo,
    this.diretorioBase,
    this.abrirSetlist = abrirSetlistNoPalco,
    this.abrirEditor = abrirEditorDoNucleo,
    this.repetir = repetirEvento,
    this.relogio = agora,
    this.gerarIcs = gerarIcsDoNucleo,
    this.gerarIcsComOpcoes = gerarIcsComOpcoesDoNucleo,
    this.salvarIcs = salvarIcsPadrao,
    this.carregarTabela = tabelaDaAgendaDoNucleo,
    this.gerarPacote = gerarPacoteDaAgendaNoNucleo,
    this.salvarPacote = salvarPacotePadrao,
    this.abrirPacote = abrirPacotePadrao,
    this.icsInicial,
    this.consumirIcsRecebido = consumirIcsRecebidoDoAparelho,
    this.importarIcs = agendaIcsImportar,
    this.conferirPacote = conferirPacoteDaAgendaNoNucleo,
    this.aplicarPacote = aplicarPacoteDaAgendaNoNucleo,
  });

  /// De onde vem a agenda. Default: núcleo Rust.
  final Future<List<EventoAgenda>> Function(String baseDir) carregarAgenda;

  /// Diretório base da biblioteca e da agenda. Default: o do app.
  final String? diretorioBase;

  /// Como o setlist do evento é aberto. Default: o Modo Palco de verdade, com o
  /// núcleo respondendo. Injetável porque o leitor chama a ponte já na montagem
  /// (tom, tons do seletor) — o teste de widget da agenda não deve depender de FFI.
  final AbrirSetlist abrirSetlist;

  /// Como o editor do evento é aberto. Default: a tela de edição de verdade.
  /// Injetável pelo mesmo motivo do leitor (o editor pede os tons ao núcleo).
  final Widget Function(EventoAgenda? evento, String diretorio) abrirEditor;

  /// Como um evento é repetido. Default: núcleo Rust.
  final RepetirEvento repetir;

  /// A hora de agora: decide a ordem da agenda e o id do evento repetido.
  final DateTime Function() relogio;

  /// Como o `.ics` é gerado (núcleo) e entregue (diálogo/arquivo). Injetáveis
  /// para o teste da tela não tocar em FFI nem abrir diálogo do sistema.
  final Future<String> Function(String baseDir) gerarIcs;
  final Future<String> Function(String baseDir, {required bool incluirContatos})
  gerarIcsComOpcoes;
  final SalvarIcs salvarIcs;

  /// A tabela do evento (E-012 B2), o pacote "Compartilhar agenda" e a
  /// importação de pacote. Injetáveis pelo mesmo motivo do `.ics`.
  final CarregarTabelaDaAgenda carregarTabela;
  final GerarPacoteDaAgenda gerarPacote;
  final SalvarPacoteAgenda salvarPacote;
  final Future<String?> Function() abrirPacote;

  /// `.ics` já lido na abertura do app (cold start via `ACTION_VIEW`/`SEND`):
  /// quando presente, a tela importa este texto em vez de consultar o canal.
  final String? icsInicial;
  final Future<String?> Function() consumirIcsRecebido;
  final Future<ResultadoImportacaoIcs> Function({
    required String baseDir,
    required String texto,
  })
  importarIcs;
  final ConferirPacoteAgenda conferirPacote;
  final AplicarPacoteAgenda aplicarPacote;

  @override
  State<AgendaPage> createState() => _AgendaPageState();
}

class _AgendaPageState extends State<AgendaPage> {
  AgendaEmOrdem _agenda = AgendaEmOrdem(const <EventoAgenda>[], DateTime(0));
  List<EventoAgenda> get _eventos => _agenda.todos;

  /// Página da lista (a partir de zero).
  int _pagina = 0;
  bool _carregando = true;
  bool _icsConsumido = false;
  String? _erro;

  /// Diretório base da agenda e da biblioteca (mesmo caminho do app).
  String get _diretorio => widget.diretorioBase ?? bibliotecaDir();

  @override
  void initState() {
    super.initState();
    _recarregar();
    WidgetsBinding.instance.addPostFrameCallback((_) => _consumirIcsRecebido());
  }

  Future<void> _consumirIcsRecebido() async {
    if (_icsConsumido) return;
    _icsConsumido = true;
    final l10n = CoreL10n.of(context);
    final mensageiro = ScaffoldMessenger.of(context);
    try {
      final texto = widget.icsInicial ?? await widget.consumirIcsRecebido();
      if (texto == null || !mounted) return;
      final r = await widget.importarIcs(baseDir: _diretorio, texto: texto);
      if (!mounted) return;
      await _recarregar();
      if (!mounted) return;
      mensageiro.showSnackBar(
        SnackBar(
          content: Text(
            l10n.agendaImportarIcsOk(
              '${r.eventosImportados.length}',
              '${r.contatosImportados}',
            ),
          ),
        ),
      );
    } on Object catch (erro) {
      if (!mounted) return;
      mensageiro.showSnackBar(
        SnackBar(
          content: Text('${l10n.agendaImportarIcsFalhou} $erro'),
          backgroundColor: KentronColors.errorContainer,
        ),
      );
    }
  }

  Future<void> _recarregar() async {
    setState(() {
      _carregando = true;
      _erro = null;
    });
    try {
      final eventos = await widget.carregarAgenda(_diretorio);
      if (!mounted) return;
      setState(() {
        _agenda = AgendaEmOrdem(eventos, widget.relogio());
        _carregando = false;
      });
    } on Object catch (erro) {
      if (!mounted) return;
      // Fail-loud: a falha do núcleo aparece na tela com a mensagem — nunca vira
      // a lista vazia, que significa "biblioteca sem agenda".
      setState(() {
        _agenda = AgendaEmOrdem(const <EventoAgenda>[], widget.relogio());
        _erro = erro.toString();
        _carregando = false;
      });
    }
  }

  /// Abre a **tabela** do evento: a ordem do culto, tom, cifra, áudio e o botão
  /// "Ouvir", com o palco e o "Compartilhar agenda" ali. Ao voltar (edição,
  /// importação), a lista recarrega do núcleo.
  Future<void> _abrirEvento(EventoAgenda evento) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => EventoDaAgendaPage(
          evento: evento,
          todosOsEventos: _eventos,
          diretorioBase: _diretorio,
          carregarTabela: widget.carregarTabela,
          abrirSetlist: widget.abrirSetlist,
          abrirEditor: widget.abrirEditor,
          gerarPacote: widget.gerarPacote,
          salvarPacote: widget.salvarPacote,
          relogio: widget.relogio,
        ),
      ),
    );
    if (mounted) await _recarregar();
  }

  /// Escolhe um pacote `.zip` e abre a conferência/importação. Cancelar o
  /// seletor não é erro; a importação aplicada recarrega a agenda e diz o que
  /// entrou.
  Future<void> _importar() async {
    final l10n = CoreL10n.of(context);
    final mensageiro = ScaffoldMessenger.of(context);
    String? caminho;
    try {
      caminho = await widget.abrirPacote();
    } on Object catch (erro) {
      if (!mounted) return;
      mensageiro.showSnackBar(
        SnackBar(content: Text('${l10n.agendaImportChooseFailed} $erro')),
      );
      return;
    }
    if (caminho == null || !mounted) return;
    if (caminho.toLowerCase().endsWith('.ics')) {
      try {
        final texto = await File(caminho).readAsString();
        final r = await widget.importarIcs(baseDir: _diretorio, texto: texto);
        if (!mounted) return;
        await _recarregar();
        if (!mounted) return;
        mensageiro.showSnackBar(
          SnackBar(
            content: Text(
              l10n.agendaImportarIcsOk(
                '${r.eventosImportados.length}',
                '${r.contatosImportados}',
              ),
            ),
          ),
        );
      } on Object catch (erro) {
        if (!mounted) return;
        mensageiro.showSnackBar(
          SnackBar(
            content: Text('${l10n.agendaImportarIcsFalhou} $erro'),
            backgroundColor: KentronColors.errorContainer,
          ),
        );
      }
      return;
    }
    final resultado = await Navigator.of(context)
        .push<ResultadoDaImportacaoDaAgenda>(
          MaterialPageRoute<ResultadoDaImportacaoDaAgenda>(
            builder: (_) => ImportarAgendaPage(
              arquivo: caminho!,
              diretorioBase: _diretorio,
              conferir: widget.conferirPacote,
              aplicar: widget.aplicarPacote,
            ),
          ),
        );
    if (resultado == null || !mounted) return;
    await _recarregar();
    if (!mounted) return;
    mensageiro.showSnackBar(
      SnackBar(content: Text(mensagemDaImportacao(l10n, resultado))),
    );
  }

  /// Abre o editor: sem evento, cria um; com evento, edita o que já existe.
  ///
  /// O evento salvo volta do editor e a agenda recarrega: a lista passa a mostrar
  /// o que o núcleo gravou, não o que a tela supõe.
  Future<void> _abrirEditor(EventoAgenda? evento) async {
    final CoreL10n l10n = CoreL10n.of(context);
    final EventoAgenda? salvo = await Navigator.of(context).push<EventoAgenda>(
      MaterialPageRoute<EventoAgenda>(
        builder: (_) => widget.abrirEditor(evento, _diretorio),
      ),
    );
    if (salvo == null || !mounted) return;
    await _recarregar();
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(l10n.agendaEventSaved)));
  }

  /// Pergunta qual evento repetir e para quando, e só então cria a cópia.
  ///
  /// Sem evento na lista a tela diz isso, em vez de abrir uma pergunta sem
  /// resposta. A recusa do núcleo aparece com a mensagem dele.
  Future<void> _repetir() async {
    final CoreL10n l10n = CoreL10n.of(context);
    final mensageiro = ScaffoldMessenger.of(context);
    final datas = MaterialLocalizations.of(context);
    if (_eventos.isEmpty) {
      mensageiro.showSnackBar(
        SnackBar(content: Text(l10n.agendaNoPreviousEvent)),
      );
      return;
    }
    final pedido = await perguntarRepeticao(context, _agenda, widget.relogio());
    if (pedido == null || !mounted) return;
    final (:origem, :dia) = pedido;
    final data = dataIso(dia);
    try {
      final novo = await widget.repetir(
        baseDir: _diretorio,
        origemId: origem.id,
        novoId: idDoEvento(origem.nome, data, widget.relogio()),
        nome: origem.nome,
        data: data,
      );
      if (!mounted) return;
      await _recarregar();
      if (!mounted) return;
      mensageiro.showSnackBar(
        SnackBar(
          content: Text(l10n.agendaRepeatDone(datas.formatMediumDate(dia))),
          action: SnackBarAction(
            label: l10n.comumAbrir,
            onPressed: () {
              if (mounted) _abrirEvento(novo);
            },
          ),
        ),
      );
    } on Object catch (erro) {
      if (!mounted) return;
      mensageiro.showSnackBar(
        SnackBar(content: Text('${l10n.agendaRepeatFailed}: $erro')),
      );
    }
  }

  /// Exporta a agenda inteira no formato que o calendário do aparelho importa.
  ///
  /// O texto vem do núcleo (`.ics` de verdade); a tela só escolhe onde gravar.
  /// Cancelar o diálogo não é erro: nada é dito, nada é gravado.
  Future<void> _exportarCalendario() async {
    final l10n = CoreL10n.of(context);
    final mensageiro = ScaffoldMessenger.of(context);
    var incluirContatos = false;
    final confirmou = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialog) => AlertDialog(
          key: const Key('agenda-exportar-dialog'),
          title: Text(l10n.agendaExportCalendar),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              CheckboxListTile(
                key: const Key('agenda-exportar-contatos'),
                contentPadding: EdgeInsets.zero,
                title: Text(l10n.agendaExportarContatos),
                value: incluirContatos,
                onChanged: (v) => setDialog(() => incluirContatos = v ?? false),
              ),
              Text(
                l10n.agendaExportarContatosAviso,
                style: KentronType.labelSm.copyWith(
                  color: KentronColors.onSurfaceVariant,
                ),
              ),
            ],
          ),
          actions: <Widget>[
            TextButton(
              key: const Key('agenda-exportar-cancelar'),
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text(l10n.comumCancelar),
            ),
            FilledButton(
              key: const Key('agenda-exportar-confirmar'),
              onPressed: () => Navigator.of(ctx).pop(true),
              child: Text(l10n.agendaExportar),
            ),
          ],
        ),
      ),
    );
    if (confirmou != true || !mounted) return;
    try {
      final conteudo = incluirContatos
          ? await widget.gerarIcsComOpcoes(_diretorio, incluirContatos: true)
          : await widget.gerarIcs(_diretorio);
      final caminho = await widget.salvarIcs(conteudo);
      if (caminho == null || !mounted) return;
      mensageiro.showSnackBar(
        SnackBar(content: Text(l10n.agendaExportCalendarDone(caminho))),
      );
    } on Object catch (erro) {
      if (!mounted) return;
      mensageiro.showSnackBar(
        SnackBar(content: Text('${l10n.agendaExportCalendarFailed} $erro')),
      );
    }
  }

  void _abrirRelatorio() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => UsoPage(diretorioBase: _diretorio),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = CoreL10n.of(context);
    return Scaffold(
      // Barra em tela larga; menu hambúrguer na estreita (2026-12-11).
      drawer: telaLarga(context)
          ? null
          : const MenuPrincipal(telaAtual: TelaPrincipal.agenda),
      bottomNavigationBar: telaLarga(context)
          ? const BarraPrincipal(telaAtual: TelaPrincipal.agenda)
          : null,
      appBar: KentronAppBar(
        subtitle: l10n.navAgenda,
        actions: <Widget>[
          IconButton(
            key: const Key('agenda-importar'),
            tooltip: l10n.agendaImportPackage,
            onPressed: _importar,
            icon: const Icon(Icons.file_open_outlined, size: 20),
          ),
          IconButton(
            tooltip: l10n.navEnsaio,
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => EnsaioPage(diretorioBase: _diretorio),
              ),
            ),
            icon: const Icon(Icons.groups_outlined, size: 20),
          ),
          IconButton(
            tooltip: l10n.agendaExportCalendar,
            onPressed: _eventos.isEmpty ? null : _exportarCalendario,
            icon: const Icon(Icons.calendar_month_outlined, size: 20),
          ),
          IconButton(
            key: const Key('agenda-repetir'),
            tooltip: l10n.agendaRepeatPrevious,
            onPressed: _repetir,
            icon: const Icon(Icons.copy_all, size: 20),
          ),
          IconButton(
            tooltip: l10n.usoTitle,
            onPressed: _abrirRelatorio,
            icon: const Icon(Icons.insights),
          ),
        ],
      ),
      body: _corpo(l10n),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _abrirEditor(null),
        icon: const Icon(Icons.add),
        label: Text(l10n.agendaNewEvent),
      ),
    );
  }

  Widget _corpo(CoreL10n l10n) {
    if (_carregando) return const Center(child: CircularProgressIndicator());

    if (_erro != null) {
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: AreaDeErro(
            mensagem: l10n.agendaLoadFailed,
            erro: _erro!,
            onTentarNovamente: _recarregar,
          ),
        ),
      );
    }

    if (_eventos.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const Icon(Icons.event_note, size: 64),
              const SizedBox(height: 16),
              Text(l10n.agendaEmpty, textAlign: TextAlign.center),
              const SizedBox(height: 8),
              Text(l10n.agendaEmptyImportHint, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                key: const Key('agenda-importar-visivel'),
                onPressed: _importar,
                icon: const Icon(Icons.file_open_outlined, size: 18),
                label: Text(l10n.agendaImportPackage),
              ),
            ],
          ),
        ),
      );
    }

    final pagina = paginaValida(_pagina, _eventos.length);
    final faixa = faixaDaPagina(pagina, _eventos.length);
    return Column(
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              key: const Key('agenda-importar-visivel'),
              onPressed: _importar,
              icon: const Icon(Icons.file_open_outlined, size: 18),
              label: Text(l10n.agendaImportPackage),
            ),
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: _recarregar,
            child: ListView.builder(
              itemCount: faixa.fim - faixa.inicio + 1,
              itemBuilder: (context, posicao) {
                if (posicao == faixa.fim - faixa.inicio) {
                  return RodapeDePaginas(
                    key: const Key('agenda-paginas'),
                    prefixoDaChave: 'agenda-pagina',
                    pagina: pagina,
                    total: totalDePaginas(_eventos.length),
                    aoMudar: (nova) => setState(() => _pagina = nova),
                  );
                }
                final indice = faixa.inicio + posicao;
                final evento = _eventos[indice];
                final parte = _agenda.parteDe(indice);
                final cartao = _EventoDaAgenda(
                  evento: evento,
                  todos: _eventos,
                  l10n: l10n,
                  onAbrir: _abrirEvento,
                  onEditar: () => _abrirEditor(evento),
                );
                if (posicao > 0 && _agenda.parteDe(indice - 1) == parte) {
                  return cartao;
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Padding(
                      key: Key('agenda-parte-${parte.name}'),
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: KentronSectionTitle(switch (parte) {
                        ParteDaAgenda.proximos => l10n.agendaProximos,
                        ParteDaAgenda.semData => l10n.agendaSemData,
                        ParteDaAgenda.passados => l10n.agendaPassados,
                      }),
                    ),
                    cartao,
                  ],
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}

/// Uma linha da agenda: nome do evento e, abaixo, data, tipo e nº de músicas.
/// Bloco de data: `dd/MM` em mono e o ano embaixo. Sem data, um calendário
/// discreto — nunca um vazio que parece erro.
class _BlocoDeData extends StatelessWidget {
  const _BlocoDeData({required this.data, required this.semData});

  final String? data;
  final String semData;

  @override
  Widget build(BuildContext context) {
    final partes = (data ?? '').split('-');
    final temData = partes.length == 3;
    return Container(
      width: 52,
      padding: const EdgeInsets.symmetric(vertical: 6),
      decoration: BoxDecoration(
        color: KentronColors.surfaceContainer,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: KentronColors.borderSubtle),
      ),
      child: Column(
        children: <Widget>[
          if (temData) ...<Widget>[
            Text(
              '${partes[2]}/${partes[1]}',
              style: KentronType.notationMd.copyWith(fontSize: 15),
            ),
            Text(partes[0], style: KentronType.labelSm.copyWith(fontSize: 9)),
          ] else
            const Icon(
              Icons.event_busy_outlined,
              size: 18,
              color: KentronColors.outline,
            ),
        ],
      ),
    );
  }
}

class _EventoDaAgenda extends StatelessWidget {
  const _EventoDaAgenda({
    required this.evento,
    required this.todos,
    required this.l10n,
    required this.onAbrir,
    required this.onEditar,
  });

  final EventoAgenda evento;
  final List<EventoAgenda> todos;
  final CoreL10n l10n;
  final void Function(EventoAgenda) onAbrir;
  final VoidCallback onEditar;

  @override
  Widget build(BuildContext context) {
    final total = evento.execucoes.length;
    final horario = horarioEfetivoDoEvento(evento, todos);
    final motivo = horario == null ? null : motivoDoFimEfetivo(l10n, horario);
    // A **data** é o que o músico procura primeiro ("quando é?"), e estava no
    // subtítulo, em quarto lugar. Vira bloco à esquerda, em mono — o mesmo peso
    // que a cifra dá ao compasso.
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      // O cartão **tem de abrir**: a troca de `ListTile` por cartão perdeu o
      // `onTap` e o teste de agenda pegou (2026-12-10).
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () => onAbrir(evento),
        child: KentronCard(
          padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
          child: Row(
            children: <Widget>[
              _BlocoDeData(data: evento.data, semData: l10n.agendaNoDate),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      evento.nome,
                      style: KentronType.titleMd,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: <Widget>[
                        if ((evento.tipo ?? '').isNotEmpty)
                          KentronTag(evento.tipo!),
                        if (horario != null) KentronTag(horario.intervalo),
                        KentronTag(l10n.setlistSongCount(total)),
                      ],
                    ),
                    if (motivo != null) ...<Widget>[
                      const SizedBox(height: 4),
                      Text(
                        motivo,
                        style: KentronType.labelSm.copyWith(
                          fontSize: 10,
                          color: KentronColors.onSurfaceVariant,
                        ),
                      ),
                    ],
                    if (evento.participantes.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 4),
                      Text(
                        evento.participantes
                            .map((ParticipanteAgenda pessoa) => pessoa.nome)
                            .join(' · '),
                        style: KentronType.labelSm.copyWith(fontSize: 10),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ],
                ),
              ),
              IconButton(
                tooltip: l10n.agendaEditEvent,
                onPressed: onEditar,
                icon: const Icon(Icons.edit_outlined, size: 18),
              ),
              Icon(
                Icons.chevron_right,
                size: 18,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
