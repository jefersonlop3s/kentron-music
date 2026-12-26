import 'dart:async';

import 'package:core_l10n/core_l10n.dart';
import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:kentron_app/src/design/kentron_widgets.dart';
import 'package:kentron_app/src/rust/banda.dart' show PedidoVisto;
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/agenda_editor_page.dart' show agora;
import 'package:kentron_app/src/stage/agenda_page.dart';
import 'package:kentron_app/src/stage/audio_import_page.dart';
import 'package:kentron_app/src/stage/backup_page.dart';
import 'package:kentron_app/src/stage/banda_page.dart';
import 'package:kentron_app/src/stage/banda_scope.dart';
import 'package:kentron_app/src/stage/erro_do_nucleo.dart';
import 'package:kentron_app/src/stage/ensaio_page.dart';
import 'package:kentron_app/src/stage/evento_da_agenda_page.dart';
import 'package:kentron_app/src/stage/evento_na_lista.dart';
import 'package:kentron_app/src/stage/gravacao_da_obra.dart';
import 'package:kentron_app/src/stage/library_page.dart';
import 'package:kentron_app/src/stage/menu_principal.dart';
import 'package:kentron_app/src/stage/ordem_da_agenda.dart';
import 'package:kentron_app/src/stage/song_reader_page.dart';
import 'package:kentron_app/src/stage/player_do_estudo.dart'
    show minutosESegundos;
import 'package:kentron_app/src/stage/ultimas_abertas.dart';
import 'package:kentron_app/src/stage/ultimo_backup.dart';
import 'package:material_ui/material_ui.dart';

/// Abre a Biblioteca a partir da Início. Função de topo para os testes
/// injetarem uma tela vazia sem tocar na ponte.
Widget abrirBibliotecaPadrao() => const LibraryPage();

/// Abre a Agenda a partir da Início.
Widget abrirAgendaPadrao() => const AgendaPage();

/// Abre a Importação a partir da Início.
Widget abrirImportacaoPadrao() => const AudioImportPage();

/// Abre o Backup a partir da Início.
Widget abrirBackupPadrao() => const BackupPage();

/// Abre a Banda a partir da Início, onde se aprova quem pediu para entrar.
Widget abrirBandaPadrao() => const BandaPage();

/// Abre a cifra [id] a partir da Início; virar de música segue pela biblioteca.
Widget abrirCifraPadrao(
  List<SongSummary> musicas,
  String id,
  String diretorio,
) => SongReaderPage(
  input: '',
  biblioteca: musicas,
  indiceNaBiblioteca: musicas.indexWhere((musica) => musica.id == id),
  diretorioBase: diretorio,
);

/// Sem backup há tantos dias, ele passa a esperar pela pessoa.
const int diasParaCobrarBackup = 14;

/// O Início responde “o que eu faço agora?” (ADR-0056, emenda 1): o próximo
/// evento, o que espera pela pessoa e as últimas músicas que ela abriu. Cada
/// toque abre exatamente o que foi tocado.
///
/// Sem música nem evento, é a saudação e a ação de importar.
///
/// A leitura é injetável: os testes passam dublês; o app usa o núcleo. Falha de
/// leitura aparece na tela com “Tentar novamente” e não finge acervo vazio.
class HomePage extends StatefulWidget {
  const HomePage({
    super.key,
    this.diretorioBase,
    this.carregarBiblioteca = listarBiblioteca,
    this.carregarAgenda = listarAgenda,
    this.abrirBiblioteca = abrirBibliotecaPadrao,
    this.abrirAgenda = abrirAgendaPadrao,
    this.abrirImportar = abrirImportacaoPadrao,
    this.abrirBackup = abrirBackupPadrao,
    this.abrirBanda = abrirBandaPadrao,
    this.abrirCifra = abrirCifraPadrao,
    this.abrirEstudo = abrirEstudoDaObra,
    this.carregarTabela = tabelaDaAgendaDoNucleo,
    this.abertas,
    this.abrirSetlist = abrirSetlistNoPalco,
    this.relogio = agora,
  });

  final String? diretorioBase;

  /// A hora de agora: decide qual é o próximo evento.
  final DateTime Function() relogio;
  final Future<List<SongSummary>> Function({required String baseDir})
  carregarBiblioteca;
  final Future<List<EventoAgenda>> Function({required String baseDir})
  carregarAgenda;
  final Widget Function() abrirBiblioteca;
  final Widget Function() abrirAgenda;
  final Widget Function() abrirImportar;
  final Widget Function() abrirBackup;
  final Widget Function() abrirBanda;
  final Widget Function(List<SongSummary> musicas, String id, String diretorio)
  abrirCifra;

  /// Abre o Estudo de onde a pessoa parou.
  final Future<void> Function(
    BuildContext context, {
    required String id,
    required String titulo,
    Duration comecarEm,
  })
  abrirEstudo;

  /// O que há de cada música do evento; dela sai quantas estão sem cifra.
  final CarregarTabelaDaAgenda carregarTabela;

  /// As últimas músicas abertas; `null` usa as do app.
  final UltimasAbertas? abertas;

  /// Abre as músicas do próximo evento no Palco.
  final AbrirSetlist abrirSetlist;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  List<SongSummary> _musicas = const <SongSummary>[];
  List<EventoAgenda> _eventos = const <EventoAgenda>[];
  String? _erroBiblioteca;

  /// Antes da primeira leitura a tela não diz nada: “Bem-vindo” apareceria por um
  /// instante para quem já tem músicas.
  bool _leu = false;
  String? _erroAgenda;

  /// Músicas do próximo evento que ainda não têm cifra.
  int _semCifra = 0;

  String get _diretorio => widget.diretorioBase ?? bibliotecaDir();

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  Future<void> _carregar() async {
    final diretorio = _diretorio;
    await Future.wait(<Future<void>>[
      _carregarBiblioteca(diretorio),
      _carregarAgenda(diretorio),
    ]);
    if (mounted) setState(() => _leu = true);
  }

  Future<void> _carregarBiblioteca(String diretorio) async {
    try {
      final musicas = await widget.carregarBiblioteca(baseDir: diretorio);
      if (!mounted) return;
      setState(() {
        _musicas = musicas;
        _erroBiblioteca = null;
      });
    } on Object catch (erro) {
      if (!mounted) return;
      setState(() => _erroBiblioteca = '$erro');
    }
  }

  Future<void> _carregarAgenda(String diretorio) async {
    try {
      final eventos = await widget.carregarAgenda(baseDir: diretorio);
      if (!mounted) return;
      setState(() {
        _eventos = eventos;
        _erroAgenda = null;
      });
      unawaited(_contarSemCifra(diretorio));
    } on Object catch (erro) {
      if (!mounted) return;
      setState(() => _erroAgenda = '$erro');
    }
  }

  /// Se a tabela não abre, o Início só não diz nada; a tela do evento mostra a
  /// falha.
  Future<void> _contarSemCifra(String diretorio) async {
    var faltam = 0;
    final proximo = AgendaEmOrdem(
      _eventos,
      widget.relogio(),
    ).proximos.firstOrNull;
    if (proximo != null) {
      try {
        final tabela = await widget.carregarTabela(
          baseDir: diretorio,
          eventoId: proximo.id,
        );
        faltam = tabela.linhas.where((linha) => !linha.temCifra).length;
      } on Object {
        faltam = 0;
      }
    }
    if (mounted) setState(() => _semCifra = faltam);
  }

  Future<void> _abrirEvento(EventoAgenda evento) => _abrir(
    () => EventoDaAgendaPage(
      evento: evento,
      todosOsEventos: _eventos,
      diretorioBase: _diretorio,
      carregarTabela: widget.carregarTabela,
      abrirSetlist: widget.abrirSetlist,
      relogio: widget.relogio,
    ),
  );

  Future<void> _continuar(UltimaAberta aberta, SongSummary musica) async {
    final onde = aberta.estudoEm;
    if (onde == null) {
      return _abrir(() => widget.abrirCifra(_musicas, musica.id, _diretorio));
    }
    await widget.abrirEstudo(
      context,
      id: musica.id,
      titulo: musica.title,
      comecarEm: onde,
    );
    if (mounted) await _carregar();
  }

  Future<void> _abrir(Widget Function() construir) async {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => construir()));
    // Ao voltar (pelo `<` do AppBar, gesto ou pop do sistema), a Início relê
    // biblioteca e agenda: importar ou editar numa tela filha não pode deixar
    // o painel mostrando o retrato antigo até abrir a Biblioteca.
    if (mounted) await _carregar();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = CoreL10n.of(context);
    final pedidos =
        BandaScope.maybeOf(context)?.pedidos ?? const <PedidoVisto>[];
    final vazio =
        _musicas.isEmpty &&
        _eventos.isEmpty &&
        pedidos.isEmpty &&
        _erroBiblioteca == null &&
        _erroAgenda == null;
    return AreaPrincipal(
      tela: TelaPrincipal.inicio,
      appBar: KentronAppBar(titulo: l10n.navHome),
      body: !_leu
          ? const SizedBox.shrink()
          : Center(
              child: SingleChildScrollView(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: Padding(
                    padding: EdgeInsets.all(vazio ? 24 : 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: vazio
                          ? _boasVindas(l10n)
                          : _painel(l10n, pedidos),
                    ),
                  ),
                ),
              ),
            ),
    );
  }

  List<Widget> _boasVindas(CoreL10n l10n) => <Widget>[
    const Align(
      alignment: Alignment.centerLeft,
      child: KentronEmptyMark(icone: Icons.graphic_eq),
    ),
    const SizedBox(height: 20),
    Text(l10n.homeWelcome, style: KentronType.displayLgMobile),
    const SizedBox(height: 10),
    Text(
      l10n.homeLead,
      style: KentronType.bodyMd.copyWith(color: KentronColors.onSurfaceVariant),
    ),
    const SizedBox(height: 24),
    // O caminho natural do primeiro uso: o áudio é o que enche o acervo.
    KentronCard(
      destaque: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          // O que o músico ganha ao importar, em etiquetas: é a promessa
          // concreta da tela, não adjetivo.
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: <Widget>[
              KentronTag(l10n.audioImportBpm),
              KentronTag(l10n.audioImportKey),
              KentronTag(l10n.audioImportTime),
            ],
          ),
          const SizedBox(height: 12),
          FilledButton(
            key: const Key('home-importar-audio'),
            onPressed: () => _abrir(widget.abrirImportar),
            child: Text(l10n.audioImportTitle),
          ),
        ],
      ),
    ),
  ];

  List<Widget> _painel(CoreL10n l10n, List<PedidoVisto> pedidos) {
    final agora = widget.relogio();
    final proximos = AgendaEmOrdem(_eventos, agora).proximos;
    final proximo = proximos.firstOrNull;
    final backup = lerUltimoBackup(pastaDeBackupsDe(_diretorio));
    final cobrarBackup =
        backup == null ||
        agora.difference(backup.quando).inDays >= diasParaCobrarBackup;
    final linhaDoBackup = _Linha(
      key: const Key('home-backup'),
      texto: fraseDoUltimoBackup(l10n, backup, agora),
      espera: cobrarBackup,
      aoTocar: () => _abrir(widget.abrirBackup),
    );
    final porId = <String, SongSummary>{for (final m in _musicas) m.id: m};
    final continuar = <(UltimaAberta, SongSummary)>[
      for (final aberta in (widget.abertas ?? ultimasAbertas).lista)
        if (porId[aberta.id] case final musica?) (aberta, musica),
    ].take(3);
    return <Widget>[
      if (_erroAgenda case final erro?)
        _FalhaNaHome(
          key: const Key('home-erro-agenda'),
          mensagem: l10n.homeAgendaLoadFailed,
          detalhe: erro,
          aoTentarNovamente: _carregar,
        )
      else if (proximo != null)
        CartaoDoProximoEvento(
          key: const Key('home-proximo'),
          evento: proximo,
          todos: _eventos,
          agora: agora,
          semCifra: _semCifra,
          aoTocar: () => _abrirEvento(proximo),
          aoAbrirNoPalco: () => _abrir(
            () => abrirEventoNoPalco(widget.abrirSetlist, proximo, _diretorio),
          ),
          aoEnsaiar: () => _abrir(
            () => EnsaioPage(
              diretorioBase: widget.diretorioBase,
              evento: proximo,
              abrirSetlist: widget.abrirSetlist,
              relogio: widget.relogio,
            ),
          ),
        ),
      if (_erroBiblioteca case final erro?) ...<Widget>[
        const SizedBox(height: 16),
        _FalhaNaHome(
          key: const Key('home-erro-biblioteca'),
          mensagem: l10n.homeLibraryLoadFailed,
          detalhe: erro,
          aoTentarNovamente: _carregar,
        ),
      ],
      if (pedidos.isNotEmpty || _semCifra > 0 || cobrarBackup)
        _Secao(
          key: const Key('home-esperando'),
          titulo: l10n.homeEsperando,
          linhas: <Widget>[
            for (final pedido in pedidos)
              _Linha(
                key: Key('home-pedido-${pedido.id}'),
                texto: l10n.homePedido(pedido.nome),
                espera: true,
                aoTocar: () => _abrir(widget.abrirBanda),
              ),
            if (_semCifra > 0 && proximo != null)
              _Linha(
                key: const Key('home-sem-cifra'),
                texto: l10n.homeSemCifra(_semCifra),
                detalhe: proximo.nome,
                espera: true,
                aoTocar: () => _abrirEvento(proximo),
              ),
            if (cobrarBackup) linhaDoBackup,
          ],
        ),
      if (continuar.isNotEmpty)
        _Secao(
          key: const Key('home-continuar'),
          titulo: l10n.homeContinuar,
          linhas: <Widget>[
            for (final (aberta, musica) in continuar)
              _Linha(
                key: ValueKey<String>('home-obra-${musica.id}'),
                texto: musica.titulo.isEmpty ? musica.title : musica.titulo,
                detalhe: _ondeParou(l10n, aberta, agora),
                aoTocar: () => _continuar(aberta, musica),
              ),
          ],
        )
      // Quem ainda não abriu nenhuma vai à lista inteira.
      else if (_musicas.isNotEmpty)
        _Secao(
          key: const Key('home-biblioteca'),
          titulo: l10n.navLibrary,
          linhas: <Widget>[
            _Linha(
              key: const Key('home-abrir-biblioteca'),
              texto: l10n.setlistSongCount(_musicas.length),
              aoTocar: () => _abrir(widget.abrirBiblioteca),
            ),
          ],
        ),
      if (_eventos.isNotEmpty)
        _Secao(
          key: const Key('home-agenda'),
          titulo: proximos.length > 1 ? l10n.homeDepois : l10n.navAgenda,
          acao: TextButton(
            key: const Key('home-abrir-agenda'),
            onPressed: () => _abrir(widget.abrirAgenda),
            child: Text(l10n.homeAgendaOpen),
          ),
          linhas: <Widget>[
            if (proximo == null)
              Padding(
                key: const Key('home-sem-proximos'),
                padding: const EdgeInsets.all(16),
                child: Text(l10n.homeAgendaSemProximos),
              ),
            for (final depois in proximos.skip(1).take(1))
              EventoNaLista(
                key: ValueKey<String>('home-evento-${depois.id}'),
                evento: depois,
                todos: _eventos,
                agora: agora,
                aoTocar: () => _abrirEvento(depois),
              ),
          ],
        ),
      if (!cobrarBackup) ...<Widget>[
        const SizedBox(height: 12),
        KentronCard(padding: EdgeInsets.zero, child: linhaDoBackup),
      ],
    ];
  }

  String _ondeParou(CoreL10n l10n, UltimaAberta aberta, DateTime agora) {
    if (aberta.estudoEm case final onde?) {
      return l10n.homeEstudoParado(minutosESegundos(onde));
    }
    final dias = DateTime.utc(agora.year, agora.month, agora.day)
        .difference(
          DateTime.utc(
            aberta.quando.year,
            aberta.quando.month,
            aberta.quando.day,
          ),
        )
        .inDays;
    return l10n.homeAberta(dias < 0 ? 0 : dias);
  }
}

/// Um título e as linhas dele, num cartão só. Sem linhas, fica o título.
class _Secao extends StatelessWidget {
  const _Secao({
    super.key,
    required this.titulo,
    required this.linhas,
    this.acao,
  });

  final String titulo;
  final List<Widget> linhas;
  final Widget? acao;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 20),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        KentronSectionTitle(titulo, trailing: acao),
        const SizedBox(height: 4),
        if (linhas.isNotEmpty)
          KentronCard(
            padding: EdgeInsets.zero,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                for (final (i, linha) in linhas.indexed) ...<Widget>[
                  if (i > 0)
                    const Divider(height: 1, color: KentronColors.borderSubtle),
                  linha,
                ],
              ],
            ),
          ),
      ],
    ),
  );
}

/// Uma linha que abre o que diz. A que [espera] pela pessoa leva o ponto dourado
/// e a palavra “Ver”.
class _Linha extends StatelessWidget {
  const _Linha({
    super.key,
    required this.texto,
    required this.aoTocar,
    this.detalhe,
    this.espera = false,
  });

  final String texto;
  final String? detalhe;
  final bool espera;
  final VoidCallback aoTocar;

  @override
  Widget build(BuildContext context) => Material(
    type: MaterialType.transparency,
    child: ListTile(
      minLeadingWidth: 12,
      leading: espera
          ? const Icon(Icons.circle, size: 10, color: KentronColors.secondary)
          : null,
      title: Text(texto),
      subtitle: detalhe == null ? null : Text(detalhe!),
      trailing: espera
          ? Text(
              CoreL10n.of(context).homeVer,
              style: KentronType.labelMd.copyWith(color: KentronColors.primary),
            )
          : const Icon(Icons.chevron_right, size: 18),
      onTap: aoTocar,
    ),
  );
}

/// Falha de leitura de uma das seções da Início: a mensagem fica visível
/// (fail-loud), com o motivo em “Ver detalhe” e o botão de tentar de novo.
class _FalhaNaHome extends StatelessWidget {
  const _FalhaNaHome({
    super.key,
    required this.mensagem,
    required this.detalhe,
    required this.aoTentarNovamente,
  });

  final String mensagem;
  final String detalhe;
  final VoidCallback aoTentarNovamente;

  @override
  Widget build(BuildContext context) => KentronCard(
    child: FraseDeErro(
      mensagem,
      detalhe: detalhe,
      aoTentarNovamente: aoTentarNovamente,
    ),
  );
}
