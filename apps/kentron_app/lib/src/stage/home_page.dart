import 'dart:async';

import 'package:core_l10n/core_l10n.dart';
import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:kentron_app/src/design/kentron_widgets.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/agenda_editor_page.dart' show agora;
import 'package:kentron_app/src/stage/agenda_page.dart';
import 'package:kentron_app/src/stage/audio_import_page.dart';
import 'package:kentron_app/src/stage/erro_do_nucleo.dart';
import 'package:kentron_app/src/stage/horario_da_agenda.dart';
import 'package:kentron_app/src/stage/library_page.dart';
import 'package:kentron_app/src/stage/menu_principal.dart';
import 'package:kentron_app/src/stage/ordem_da_agenda.dart';
import 'package:material_ui/material_ui.dart';

/// Abre a Biblioteca a partir da Início. Função de topo para os testes
/// injetarem uma tela vazia sem tocar na ponte.
Widget abrirBibliotecaPadrao() => const LibraryPage();

/// Abre a Agenda a partir da Início.
Widget abrirAgendaPadrao() => const AgendaPage();

/// Abre a Importação a partir da Início.
Widget abrirImportacaoPadrao() => const AudioImportPage();

/// A tela inicial: a saudação e a ação de importar **sempre**; quando já há
/// acervo, os widgets da **biblioteca** (obras e quantas) e da **agenda**
/// (próximos eventos, com data, tipo e músicas) aparecem abaixo — a Início
/// deixa de ser só um botão de importar áudio.
///
/// A leitura é injetável (`carregarBiblioteca`/`carregarAgenda`): os testes
/// herméticos passam dublês; o app usa o núcleo. Falha de leitura aparece na
/// tela com "Tentar de novo" (fail-loud) e não finge acervo vazio.
class HomePage extends StatefulWidget {
  const HomePage({
    super.key,
    this.diretorioBase,
    this.carregarBiblioteca = listarBiblioteca,
    this.carregarAgenda = listarAgenda,
    this.abrirBiblioteca = abrirBibliotecaPadrao,
    this.abrirAgenda = abrirAgendaPadrao,
    this.abrirImportar = abrirImportacaoPadrao,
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

  /// Abre as músicas do próximo evento no Palco.
  final AbrirSetlist abrirSetlist;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  List<SongSummary> _musicas = const <SongSummary>[];
  List<EventoAgenda> _eventos = const <EventoAgenda>[];
  String? _erroBiblioteca;
  String? _erroAgenda;

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  Future<void> _carregar() async {
    final diretorio = widget.diretorioBase ?? bibliotecaDir();
    unawaited(_carregarBiblioteca(diretorio));
    unawaited(_carregarAgenda(diretorio));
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
    } on Object catch (erro) {
      if (!mounted) return;
      setState(() => _erroAgenda = '$erro');
    }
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
    final CoreL10n l10n = CoreL10n.of(context);
    final temDados =
        _musicas.isNotEmpty ||
        _eventos.isNotEmpty ||
        _erroBiblioteca != null ||
        _erroAgenda != null;
    return AreaPrincipal(
      tela: TelaPrincipal.inicio,
      appBar: KentronAppBar(titulo: l10n.navHome),
      body: Center(
        // Rolável: em tela baixa (o teste roda em 800×600) a coluna nova passa
        // e estourava 36 px; o estado vazio não pode depender da altura.
        child: SingleChildScrollView(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  if (!temDados) ...<Widget>[
                    const KentronEmptyMark(icone: Icons.graphic_eq),
                    const SizedBox(height: 20),
                    // A manchete em serifa é a assinatura tipográfica do design; o
                    // texto em mono acima dela é o "kicker" que dá cara de estúdio.
                    Text(l10n.homeWelcome, style: KentronType.displayLgMobile),
                    const SizedBox(height: 10),
                    Text(
                      l10n.homeLead,
                      style: KentronType.bodyMd.copyWith(
                        color: KentronColors.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 24),
                    // O caminho natural do primeiro uso: o áudio é o que enche o
                    // acervo (a cifra e a agenda vêm depois). O cartão de destaque
                    // dá o peso visual que o botão solto não tinha.
                    KentronCard(
                      destaque: true,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          // O que o músico ganha ao importar, em etiquetas: o
                          // motor lê **tom, andamento e compasso** — é a
                          // promessa concreta da tela, não adjetivo.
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
                          SizedBox(
                            width: double.infinity,
                            child: FilledButton(
                              key: const Key('home-importar-audio'),
                              onPressed: () => _abrir(widget.abrirImportar),
                              child: Text(l10n.audioImportTitle),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ] else ...<Widget>[
                    // Com acervo/agenda, a Início vira o painel: a saudação em
                    // uma linha e o importar como ação secundária, para os
                    // widgets de Biblioteca e Agenda caberem na tela.
                    Text(
                      l10n.homeWelcome,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      key: const Key('home-importar-audio'),
                      onPressed: () => _abrir(widget.abrirImportar),
                      icon: const Icon(Icons.audio_file_outlined, size: 18),
                      label: Text(l10n.audioImportTitle),
                    ),
                  ],
                  // O próximo evento vem antes: é o que a pessoa abre no dia.
                  if (_erroAgenda != null) ...<Widget>[
                    const SizedBox(height: 20),
                    _FalhaNaHome(
                      key: const Key('home-erro-agenda'),
                      mensagem: l10n.homeAgendaLoadFailed,
                      detalhe: _erroAgenda!,
                      aoTentarNovamente: _carregar,
                    ),
                  ] else if (_eventos.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 20),
                    _SecaoDaAgenda(
                      agora: widget.relogio(),
                      eventos: _eventos,
                      l10n: l10n,
                      aoAbrir: () => _abrir(widget.abrirAgenda),
                      aoAbrirNoPalco: (evento) => _abrir(
                        () => abrirEventoNoPalco(
                          widget.abrirSetlist,
                          evento,
                          widget.diretorioBase ?? bibliotecaDir(),
                        ),
                      ),
                    ),
                  ],
                  if (_erroBiblioteca != null) ...<Widget>[
                    const SizedBox(height: 20),
                    _FalhaNaHome(
                      key: const Key('home-erro-biblioteca'),
                      mensagem: l10n.homeLibraryLoadFailed,
                      detalhe: _erroBiblioteca!,
                      aoTentarNovamente: _carregar,
                    ),
                  ] else if (_musicas.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 20),
                    _SecaoDaBiblioteca(
                      musicas: _musicas,
                      l10n: l10n,
                      aoAbrir: () => _abrir(widget.abrirBiblioteca),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// O resumo da biblioteca na Início: contagem e até 3 obras (título, artista,
/// tom/BPM e a marca de gravação), com o caminho para a Biblioteca inteira.
class _SecaoDaBiblioteca extends StatelessWidget {
  const _SecaoDaBiblioteca({
    required this.musicas,
    required this.l10n,
    required this.aoAbrir,
  });

  final List<SongSummary> musicas;
  final CoreL10n l10n;
  final VoidCallback aoAbrir;

  @override
  Widget build(BuildContext context) {
    final cores = Theme.of(context).colorScheme;
    final mostradas = musicas.take(3).toList(growable: false);
    return Column(
      key: const Key('home-biblioteca'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        KentronSectionTitle(
          l10n.navLibrary,
          trailing: Text(
            l10n.setlistSongCount(musicas.length),
            style: KentronType.labelSm.copyWith(color: KentronColors.outline),
          ),
        ),
        const SizedBox(height: 4),
        KentronCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: <Widget>[
              for (var i = 0; i < mostradas.length; i++) ...<Widget>[
                if (i > 0)
                  const Divider(height: 1, color: KentronColors.borderSubtle),
                _ObraNaHome(
                  musica: mostradas[i],
                  l10n: l10n,
                  cores: cores,
                  aoTocar: aoAbrir,
                ),
              ],
            ],
          ),
        ),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton.icon(
            key: const Key('home-abrir-biblioteca'),
            onPressed: aoAbrir,
            icon: const Icon(Icons.chevron_right, size: 18),
            label: Text(l10n.homeLibraryOpen),
          ),
        ),
      ],
    );
  }
}

class _ObraNaHome extends StatelessWidget {
  const _ObraNaHome({
    required this.musica,
    required this.l10n,
    required this.cores,
    required this.aoTocar,
  });

  final SongSummary musica;
  final CoreL10n l10n;
  final ColorScheme cores;
  final VoidCallback aoTocar;

  @override
  Widget build(BuildContext context) {
    final titulo = musica.titulo.isNotEmpty ? musica.titulo : musica.title;
    final inicial = titulo.trim().isEmpty
        ? '?'
        : titulo.trim().characters.first;
    final detalhes = <String>[
      if ((musica.artist ?? musica.interprete ?? '').trim().isNotEmpty)
        musica.artist ?? musica.interprete!,
      if (musica.bpm != null) '${musica.bpm!.round()} BPM',
      if ((musica.key ?? '').trim().isNotEmpty) musica.key!,
    ].join(' · ');
    return InkWell(
      key: ValueKey<String>('home-obra-${musica.id}'),
      onTap: aoTocar,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
        child: Row(
          children: <Widget>[
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: KentronColors.surfaceContainer,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: musica.temGravacao
                      ? KentronColors.secondaryContainer
                      : KentronColors.borderSubtle,
                ),
              ),
              alignment: Alignment.center,
              child: Text(
                inicial.toUpperCase(),
                style: KentronType.titleMd.copyWith(fontSize: 15),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    titulo.isEmpty ? '(sem título)' : titulo,
                    style: KentronType.titleMd.copyWith(fontSize: 15),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    <String>[
                      if (detalhes.isNotEmpty) detalhes,
                      if (musica.temGravacao) l10n.libraryHasAudio,
                    ].join(' · '),
                    style: KentronType.labelSm.copyWith(
                      color: cores.onSurfaceVariant,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.chevron_right,
              size: 18,
              color: KentronColors.outline,
            ),
          ],
        ),
      ),
    );
  }
}

/// O resumo da agenda na Início: os próximos eventos (até 2) com data, tipo,
/// quantidade de músicas e quem toca; o botão abre a Agenda inteira.
class _SecaoDaAgenda extends StatelessWidget {
  const _SecaoDaAgenda({
    required this.agora,
    required this.eventos,
    required this.l10n,
    required this.aoAbrir,
    required this.aoAbrirNoPalco,
  });

  final DateTime agora;
  final List<EventoAgenda> eventos;
  final CoreL10n l10n;
  final VoidCallback aoAbrir;
  final ValueChanged<EventoAgenda> aoAbrirNoPalco;

  @override
  Widget build(BuildContext context) {
    final mostrados = AgendaEmOrdem(
      eventos,
      agora,
    ).proximos.take(2).toList(growable: false);
    return Column(
      key: const Key('home-agenda'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        KentronSectionTitle(
          l10n.navAgenda,
          trailing: Text(
            l10n.homeAgendaSummary(eventos.length),
            style: KentronType.labelSm.copyWith(color: KentronColors.outline),
          ),
        ),
        const SizedBox(height: 4),
        KentronCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: <Widget>[
              if (mostrados.isEmpty)
                Padding(
                  key: const Key('home-sem-proximos'),
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    l10n.homeAgendaSemProximos,
                    style: KentronType.bodyMd,
                  ),
                ),
              for (var i = 0; i < mostrados.length; i++) ...<Widget>[
                if (i > 0)
                  const Divider(height: 1, color: KentronColors.borderSubtle),
                _EventoNaHome(
                  evento: mostrados[i],
                  todos: eventos,
                  l10n: l10n,
                  aoTocar: aoAbrir,
                ),
                // Do Início ao Palco em um toque, sem passar pela Agenda.
                if (i == 0 && mostrados[i].execucoes.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                    child: SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        key: const Key('home-abrir-no-palco'),
                        onPressed: () => aoAbrirNoPalco(mostrados[i]),
                        icon: const Icon(Icons.play_arrow, size: 18),
                        label: Text(l10n.agendaOpenInStage),
                      ),
                    ),
                  ),
              ],
            ],
          ),
        ),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton.icon(
            key: const Key('home-abrir-agenda'),
            onPressed: aoAbrir,
            icon: const Icon(Icons.chevron_right, size: 18),
            label: Text(l10n.homeAgendaOpen),
          ),
        ),
      ],
    );
  }
}

class _EventoNaHome extends StatelessWidget {
  const _EventoNaHome({
    required this.evento,
    required this.todos,
    required this.l10n,
    required this.aoTocar,
  });

  final EventoAgenda evento;
  final List<EventoAgenda> todos;
  final CoreL10n l10n;
  final VoidCallback aoTocar;

  @override
  Widget build(BuildContext context) {
    final cores = Theme.of(context).colorScheme;
    final total = evento.execucoes.length;
    final horario = horarioEfetivoDoEvento(evento, todos);
    final motivo = horario == null ? null : motivoDoFimEfetivo(l10n, horario);
    return InkWell(
      key: ValueKey<String>('home-evento-${evento.id}'),
      onTap: aoTocar,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Container(
              width: 52,
              padding: const EdgeInsets.symmetric(vertical: 6),
              decoration: BoxDecoration(
                color: KentronColors.surfaceContainer,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: KentronColors.borderSubtle),
              ),
              alignment: Alignment.center,
              child: Text(
                _dataCurta(evento.data),
                style: KentronType.notationMd.copyWith(fontSize: 14),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    evento.nome,
                    style: KentronType.titleMd.copyWith(fontSize: 15),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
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
                    const SizedBox(height: 2),
                    Text(
                      motivo,
                      style: KentronType.labelSm.copyWith(
                        fontSize: 10,
                        color: cores.onSurfaceVariant,
                      ),
                    ),
                  ],
                  if (evento.participantes.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 4),
                    Text(
                      evento.participantes
                          .map((ParticipanteAgenda pessoa) => pessoa.nome)
                          .join(' · '),
                      style: KentronType.labelSm.copyWith(
                        fontSize: 10,
                        color: cores.onSurfaceVariant,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ],
              ),
            ),
            const Icon(
              Icons.chevron_right,
              size: 18,
              color: KentronColors.outline,
            ),
          ],
        ),
      ),
    );
  }

  static String _dataCurta(String? data) {
    final partes = (data ?? '').split('-');
    if (partes.length != 3) return '—';
    return '${partes[2]}/${partes[1]}';
  }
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
