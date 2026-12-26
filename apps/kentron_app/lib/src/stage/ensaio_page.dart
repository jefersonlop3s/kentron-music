import 'package:core_l10n/core_l10n.dart';
import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:kentron_app/src/design/kentron_widgets.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/agenda_editor_page.dart' show agora;
import 'package:kentron_app/src/stage/agenda_page.dart';
import 'package:kentron_app/src/stage/biblioteca_dir.dart';
import 'package:kentron_app/src/stage/busca_de_musicas.dart';
import 'package:kentron_app/src/stage/data_do_evento.dart';
import 'package:kentron_app/src/stage/erro_do_nucleo.dart';
import 'package:kentron_app/src/stage/evento_na_lista.dart';
import 'package:kentron_app/src/stage/library_page.dart';
import 'package:kentron_app/src/stage/ordem_da_agenda.dart';
import 'package:kentron_app/src/stage/ordem_da_biblioteca.dart';
import 'package:kentron_app/src/stage/tela_acesa.dart';
import 'package:material_ui/material_ui.dart';

/// A tela de **ensaio**: a sessão pode partir de um evento da agenda — o ensaio
/// marcado horas antes, com as mesmas músicas — ou ser **avulsa**, escolhendo as
/// obras na biblioteca (decisão do dono, 2026-12-11).
///
/// A sessão desta tela é **local e transitória**: ela compõe a ordem e abre o
/// Modo Palco. A sessão ao vivo (líder → seguidores, ADR-0035) já existe e é
/// ligada no leitor (botão Rede); esta tela não a liga sozinha.
class EnsaioPage extends StatefulWidget {
  const EnsaioPage({
    super.key,
    this.carregarAgenda = lerAgendaDoNucleo,
    this.carregarBiblioteca = listarBiblioteca,
    this.diretorioBase,
    this.evento,
    this.abrirSetlist = abrirSetlistNoPalco,
    this.relogio = agora,
  });

  final Future<List<EventoAgenda>> Function(String baseDir) carregarAgenda;
  final Future<List<SongSummary>> Function({required String baseDir})
  carregarBiblioteca;
  final String? diretorioBase;
  final AbrirSetlist abrirSetlist;

  /// O evento de onde se veio: aparece em primeiro lugar.
  final EventoAgenda? evento;

  /// A hora de agora: o evento a ensaiar é o próximo, e vem primeiro.
  final DateTime Function() relogio;

  @override
  State<EnsaioPage> createState() => _EnsaioPageState();
}

class _EnsaioPageState extends State<EnsaioPage>
    with MantemTelaAcesa<EnsaioPage> {
  List<EventoAgenda> _eventos = const <EventoAgenda>[];
  List<SongSummary> _musicas = const <SongSummary>[];
  /// Na ordem em que foram marcadas: é a ordem do ensaio.
  final List<String> _selecionadas = <String>[];
  final TextEditingController _busca = TextEditingController();
  final FocusNode _foco = FocusNode();
  bool _todosOsEventos = false;
  bool _carregando = true;
  String? _erro;

  String get _diretorio => widget.diretorioBase ?? bibliotecaDir();

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  @override
  void dispose() {
    _busca.dispose();
    _foco.dispose();
    super.dispose();
  }

  Future<void> _carregar() async {
    setState(() {
      _carregando = true;
      _erro = null;
    });
    try {
      final eventos = await widget.carregarAgenda(_diretorio);
      final musicas = await widget.carregarBiblioteca(baseDir: _diretorio);
      if (!mounted) return;
      setState(() {
        final emOrdem = AgendaEmOrdem(eventos, widget.relogio()).todos;
        _eventos = <EventoAgenda>[
          ...emOrdem.where((evento) => evento.id == widget.evento?.id),
          ...emOrdem.where((evento) => evento.id != widget.evento?.id),
        ];
        _musicas = ordenarObras(musicas, OrdemDaBiblioteca.musica);
        _carregando = false;
      });
    } on Object catch (erro) {
      if (!mounted) return;
      setState(() {
        _erro = '$erro';
        _carregando = false;
      });
    }
  }

  void _abrir(Widget Function() palco) => Navigator.of(
    context,
  ).push(MaterialPageRoute<void>(builder: (_) => palco()));

  /// O ensaio avulso não tem o que impor: cada música abre como está salva.
  void _iniciarAvulso() {
    final ids = List<String>.of(_selecionadas);
    _abrir(() => widget.abrirSetlist(ids, _diretorio, const <String?>[]));
  }

  void _marcar(String id) {
    setState(() {
      if (!_selecionadas.remove(id)) _selecionadas.add(id);
    });
    // O próximo nome digitado entra no lugar deste.
    if (_foco.hasFocus && _busca.text.isNotEmpty) {
      _busca.selection = TextSelection(
        baseOffset: 0,
        extentOffset: _busca.text.length,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = CoreL10n.of(context);
    return Scaffold(
      appBar: KentronAppBar(titulo: l10n.navEnsaio),
      body: _carregando
          ? const Center(child: CircularProgressIndicator())
          : _erro != null
          ? Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: AreaDeErro(
                  mensagem: l10n.ensaioFalhou,
                  detalheTecnico: _erro,
                  onTentarNovamente: _carregar,
                ),
              ),
            )
          : Column(
              children: <Widget>[
                Expanded(child: _escolha(l10n)),
                KentronRodape(
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          l10n.ensaioNaOrdem(_selecionadas.length),
                          style: KentronType.bodyMd.copyWith(
                            color: KentronColors.onSurfaceVariant,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      FilledButton.icon(
                        key: const Key('ensaio-iniciar'),
                        onPressed: _selecionadas.isEmpty
                            ? null
                            : _iniciarAvulso,
                        icon: const Icon(Icons.play_arrow, size: 18),
                        label: Text(l10n.ensaioIniciar),
                      ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }

  Widget _escolha(CoreL10n l10n) {
    final busca = _busca.text;
    final eventos = _todosOsEventos ? _eventos : _eventos.take(1);
    return CustomScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      slivers: <Widget>[
        // Quem busca quer a lista: com o teclado aberto não sobra tela.
        if (busca.trim().isEmpty)
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            sliver: SliverList.list(
              children: <Widget>[
                KentronSectionTitle(l10n.ensaioPartirDoEvento),
                const SizedBox(height: 6),
                if (_eventos.isEmpty)
                  Text(l10n.ensaioSemEventos, style: KentronType.bodyMd),
                for (final evento in eventos) _cartaoDoEvento(evento, l10n),
                if (_eventos.length > eventos.length)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton(
                      key: const Key('ensaio-ver-todos'),
                      onPressed: () => setState(() => _todosOsEventos = true),
                      child: Text(l10n.ensaioVerTodos(_eventos.length)),
                    ),
                  ),
              ],
            ),
          ),
        SliverPadding(
          key: const Key('ensaio-avulso'),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          sliver: SliverList.list(
            children: <Widget>[
              KentronSectionTitle(l10n.ensaioAvulso),
              const SizedBox(height: 6),
              if (_musicas.isEmpty)
                Text(l10n.ensaioSemMusicas, style: KentronType.bodyMd)
              else
                CampoDeBusca(
                  key: const Key('ensaio-busca'),
                  controle: _busca,
                  foco: _foco,
                  total: _musicas.length,
                  aoMudar: (_) => setState(() {}),
                ),
            ],
          ),
        ),
        if (_musicas.isNotEmpty)
          ListaParaMarcar(
            musicas: buscarMusicas(_musicas, busca),
            marcadas: _selecionadas,
            aoMarcar: _marcar,
            busca: busca,
          ),
      ],
    );
  }

  Widget _cartaoDoEvento(EventoAgenda evento, CoreL10n l10n) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: KentronCard(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(evento.nome, style: KentronType.titleMd),
                Text(
                  <String>[
                    ?dataDoEventoPorExtenso(
                      context,
                      evento.data,
                      hoje: widget.relogio(),
                      curta: true,
                    ),
                    resumoDoEvento(l10n, evento, _eventos),
                  ].join(' · '),
                  style: estiloDaAgenda,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          OutlinedButton(
            key: Key('ensaio-evento-${evento.id}'),
            onPressed: evento.execucoes.isEmpty
                ? null
                : () => _abrir(
                    () => abrirEventoNoPalco(
                      widget.abrirSetlist,
                      evento,
                      _diretorio,
                    ),
                  ),
            child: Text(l10n.agendaEnsaiar),
          ),
        ],
      ),
    ),
  );
}
