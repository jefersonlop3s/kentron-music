import 'package:core_l10n/core_l10n.dart';
import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:kentron_app/src/design/kentron_widgets.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/agenda_editor_page.dart' show agora;
import 'package:kentron_app/src/stage/agenda_page.dart';
import 'package:kentron_app/src/stage/biblioteca_dir.dart';
import 'package:kentron_app/src/stage/data_do_evento.dart';
import 'package:kentron_app/src/stage/erro_do_nucleo.dart';
import 'package:kentron_app/src/stage/horario_da_agenda.dart';
import 'package:kentron_app/src/stage/library_page.dart';
import 'package:kentron_app/src/stage/ordem_da_agenda.dart';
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
  final Set<String> _selecionadas = <String>{};
  bool _carregando = true;
  String? _erro;

  String get _diretorio => widget.diretorioBase ?? bibliotecaDir();

  @override
  void initState() {
    super.initState();
    _carregar();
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
        _musicas = musicas;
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
    final ids = _selecionadas.toList(growable: false);
    _abrir(() => widget.abrirSetlist(ids, _diretorio, const <String?>[]));
  }

  String _resumoDoEvento(EventoAgenda evento, CoreL10n l10n) {
    final horario = horarioEfetivoDoEvento(evento, _eventos);
    return <String>[
      ?dataDoEventoPorExtenso(context, evento.data, hoje: widget.relogio()),
      if (horario != null) horario.intervalo,
      l10n.setlistSongCount(evento.execucoes.length),
    ].join(' · ');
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
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              children: <Widget>[
                Text(
                  l10n.ensaioExplicacao,
                  style: KentronType.bodyMd.copyWith(
                    color: KentronColors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 16),
                KentronSectionTitle(l10n.ensaioPartirDoEvento),
                const SizedBox(height: 6),
                if (_eventos.isEmpty)
                  KentronCard(
                    child: Text(l10n.ensaioSemEventos, style: KentronType.bodyMd),
                  )
                else
                  for (final evento in _eventos)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: KentronCard(
                        padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
                        child: Row(
                          children: <Widget>[
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(evento.nome, style: KentronType.titleMd),
                                  Text(
                                    _resumoDoEvento(evento, l10n),
                                    style: KentronType.labelSm,
                                  ),
                                  if (evento.participantes.isNotEmpty)
                                    Text(
                                      evento.participantes
                                          .map(
                                            (ParticipanteAgenda pessoa) =>
                                                pessoa.nome,
                                          )
                                          .join(' · '),
                                      style: KentronType.labelSm.copyWith(
                                        fontSize: 10,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                ],
                              ),
                            ),
                            IconButton(
                              tooltip: l10n.ensaioIniciar,
                              onPressed: evento.execucoes.isEmpty
                                  ? null
                                  : () => _abrir(
                                      () => abrirEventoNoPalco(
                                        widget.abrirSetlist,
                                        evento,
                                        _diretorio,
                                      ),
                                    ),
                              icon: const Icon(
                                Icons.play_circle_outline,
                                color: KentronColors.primary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                const SizedBox(height: 16),
                KentronSectionTitle(l10n.ensaioAvulso),
                const SizedBox(height: 6),
                if (_musicas.isEmpty)
                  KentronCard(
                    child: Text(l10n.ensaioSemMusicas, style: KentronType.bodyMd),
                  )
                else
                  KentronCard(
                    padding: EdgeInsets.zero,
                    child: Material(
                      type: MaterialType.transparency,
                      child: Column(
                        children: <Widget>[
                          for (final musica in _musicas)
                            CheckboxListTile(
                              dense: true,
                              controlAffinity: ListTileControlAffinity.leading,
                              value: _selecionadas.contains(musica.id),
                              onChanged: (marcada) {
                                setState(() {
                                  if (marcada ?? false) {
                                    _selecionadas.add(musica.id);
                                  } else {
                                    _selecionadas.remove(musica.id);
                                  }
                                });
                              },
                              title: Text(
                                musica.title,
                                style: KentronType.bodyMd,
                              ),
                              subtitle: musica.artist == null
                                  ? null
                                  : Text(
                                      musica.artist!,
                                      style: KentronType.labelSm,
                                    ),
                            ),
                        ],
                      ),
                    ),
                  ),
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton.icon(
                    onPressed: _selecionadas.isEmpty ? null : _iniciarAvulso,
                    icon: const Icon(Icons.play_arrow, size: 18),
                    label: Text(
                      _selecionadas.isEmpty
                          ? l10n.ensaioIniciar
                          : l10n.ensaioIniciarCom(_selecionadas.length),
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}
