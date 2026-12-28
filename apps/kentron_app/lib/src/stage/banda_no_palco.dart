import 'dart:async';

import 'package:core_l10n/core_l10n.dart';
import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:kentron_app/src/design/kentron_widgets.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/agenda_page.dart';
import 'package:kentron_app/src/stage/banda_no_app.dart';
import 'package:kentron_app/src/stage/biblioteca_dir.dart';
import 'package:kentron_app/src/stage/enviar_a_banda.dart' show CarregarNomes;
import 'package:kentron_app/src/stage/evento_na_lista.dart';
import 'package:kentron_app/src/stage/funcao_no_palco.dart';
import 'package:kentron_app/src/stage/ordem_da_agenda.dart';
import 'package:kentron_app/src/stage/quem_esta_no_palco.dart';
import 'package:kentron_app/src/stage/sessao_de_palco.dart';
import 'package:kentron_app/src/stage/song_reader_page.dart';
import 'package:material_ui/material_ui.dart';

/// Lê os eventos deste aparelho.
typedef LerEventos =
    Future<List<EventoAgenda>> Function({required String baseDir});

/// Abre [lista] na música [indice], já seguindo quem conduz.
typedef AbrirSeguindo =
    Widget Function(ListaParaSeguir lista, int indice, String diretorio);

/// As músicas que o aparelho abre para acompanhar a banda.
class ListaParaSeguir {
  const ListaParaSeguir({required this.ids, this.evento});

  final List<String> ids;

  /// De que evento é a lista; `null` quando é a biblioteca inteira.
  final EventoAgenda? evento;
}

/// Quem conduz só diz a música e a posição dela. Vale o evento mais próximo que
/// tem essa música nessa posição, porque é ele que traz o tom combinado; sem
/// nenhum, a biblioteca. `null` quando a música não está neste aparelho.
ListaParaSeguir? listaParaSeguir({
  required String musica,
  required int? indice,
  required List<EventoAgenda> eventos,
  required Iterable<String> biblioteca,
  required DateTime agora,
}) {
  final obras = biblioteca.toList(growable: false);
  if (!obras.contains(musica)) return null;
  for (final evento in AgendaEmOrdem(eventos, agora).todos) {
    final ids = <String>[for (final e in evento.execucoes) e.songId];
    if (indice != null && indice < ids.length && ids[indice] == musica) {
      return ListaParaSeguir(ids: ids, evento: evento);
    }
  }
  return ListaParaSeguir(ids: obras);
}

Widget abrirSeguindo(ListaParaSeguir lista, int indice, String diretorio) {
  final evento = lista.evento;
  final execucoes = evento?.execucoes ?? const <ExecucaoAgenda>[];
  final leitor = SongReaderPage(
    input: '',
    idsBiblioteca: lista.ids,
    tonsDoEvento: tonsDasExecucoes(execucoes),
    caposDoEvento: caposDasExecucoes(execucoes),
    bpmsDoEvento: bpmsDasExecucoes(execucoes),
    compassosDoEvento: compassosDasExecucoes(execucoes),
    diretorioBase: diretorio,
    sessao: SessaoDePalco(musicas: lista.ids, atual: indice),
    seguirAoAbrir: true,
    fundoPreto: true,
  );
  return evento == null ? leitor : EventoNoPalco(evento: evento, child: leitor);
}

/// O que a banda faz agora e o que vem: quem está no palco, com “Seguir”, e o
/// próximo evento de quem participa (quem criou a banda já o vê no Início).
class BandaNoPalco extends StatefulWidget {
  const BandaNoPalco({
    super.key,
    required this.banda,
    required this.carregarBiblioteca,
    this.carregarAgenda = listarAgenda,
    this.abrir = abrirSeguindo,
    this.abrirSetlist = abrirSetlistNoPalco,
    this.relogio = DateTime.now,
    this.diretorio,
  });

  final BandaDaTela banda;
  final CarregarNomes carregarBiblioteca;
  final LerEventos carregarAgenda;
  final AbrirSeguindo abrir;
  final AbrirSetlist abrirSetlist;
  final DateTime Function() relogio;

  /// Onde ficam as músicas (`null`: a pasta do app).
  final String? diretorio;

  @override
  State<BandaNoPalco> createState() => _BandaNoPalcoState();
}

class _BandaNoPalcoState extends State<BandaNoPalco> {
  late QuemEstaNoPalco _noPalco = QuemEstaNoPalco(widget.banda);
  Listenable? _cifras;
  List<EventoAgenda> _eventos = const <EventoAgenda>[];
  Map<String, String> _titulos = const <String, String>{};
  bool _leu = false;

  String get _diretorio => widget.diretorio ?? bibliotecaDir();

  @override
  void initState() {
    super.initState();
    _ouvirCifras();
    unawaited(_carregar());
  }

  @override
  void didUpdateWidget(BandaNoPalco antes) {
    super.didUpdateWidget(antes);
    if (!identical(antes.banda, widget.banda)) {
      _noPalco.dispose();
      _noPalco = QuemEstaNoPalco(widget.banda);
    }
    _ouvirCifras();
  }

  /// O evento que chega da banda aparece aqui sem sair da tela.
  void _ouvirCifras() {
    final atual = widget.banda.cifras;
    if (identical(atual, _cifras)) return;
    _cifras?.removeListener(_recarregar);
    _cifras = atual?..addListener(_recarregar);
  }

  void _recarregar() => unawaited(_carregar());

  /// Sem conseguir ler, a tela ainda diz quem está no palco; Início e Agenda são
  /// quem mostra a falha.
  Future<void> _carregar() async {
    var eventos = const <EventoAgenda>[];
    var titulos = const <String, String>{};
    try {
      final (agenda, musicas) = await (
        widget.carregarAgenda(baseDir: _diretorio),
        widget.carregarBiblioteca(baseDir: _diretorio),
      ).wait;
      eventos = agenda;
      titulos = <String, String>{
        for (final m in musicas) m.id: m.titulo.isEmpty ? m.title : m.titulo,
      };
    } on Object {
      // Fica vazio.
    }
    if (!mounted) return;
    setState(() {
      _eventos = eventos;
      _titulos = titulos;
      _leu = true;
    });
  }

  @override
  void dispose() {
    _cifras?.removeListener(_recarregar);
    _noPalco.dispose();
    super.dispose();
  }

  Future<void> _abrir(Widget tela) async {
    await Navigator.of(
      context,
    ).push<void>(MaterialPageRoute<void>(builder: (_) => tela));
    if (mounted) _recarregar();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _noPalco,
    builder: (context, _) {
      final l10n = CoreL10n.of(context);
      final agora = widget.relogio();
      final musica = _noPalco.musica;
      final aoVivo =
          _noPalco.value && !widget.banda.possoPublicar && musica != null;
      final lista = !aoVivo || !_leu
          ? null
          : listaParaSeguir(
              musica: musica,
              indice: _noPalco.indice,
              eventos: _eventos,
              biblioteca: _titulos.keys,
              agora: agora,
            );
      // A mesma música pode estar duas vezes no evento: vale a posição.
      final posicao = lista == null
          ? 0
          : lista.evento == null
          ? lista.ids.indexOf(musica!)
          : _noPalco.indice!;
      final proximo = widget.banda.papel == PapelNaBanda.membro
          ? AgendaEmOrdem(_eventos, agora).proximos.firstOrNull
          : null;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (aoVivo) ...<Widget>[
            _CartaoAoVivo(
              nome: quemConduz(widget.banda),
              titulo: _leu ? _titulos[musica] : '',
              lista: lista,
              indice: posicao,
              aoSeguir: lista == null
                  ? null
                  : () => _abrir(widget.abrir(lista, posicao, _diretorio)),
            ),
            const SizedBox(height: 12),
          ],
          // O evento em curso já está no cartão de cima.
          if (proximo != null && proximo.id != lista?.evento?.id) ...<Widget>[
            Text(l10n.bandaProximoEvento, style: KentronType.titleMd),
            const SizedBox(height: 8),
            KentronCard(
              padding: EdgeInsets.zero,
              child: EventoNaLista(
                key: const Key('banda-proximo-evento'),
                evento: proximo,
                todos: _eventos,
                agora: agora,
                aoTocar: () => _abrir(
                  abrirEventoNoPalco(widget.abrirSetlist, proximo, _diretorio),
                ),
              ),
            ),
            const SizedBox(height: 12),
          ],
        ],
      );
    },
  );
}

class _CartaoAoVivo extends StatelessWidget {
  const _CartaoAoVivo({
    required this.nome,
    required this.titulo,
    required this.lista,
    required this.indice,
    required this.aoSeguir,
  });

  final String? nome;

  /// O nome da música; `null` quando ela não está neste aparelho e vazio enquanto
  /// a biblioteca não foi lida.
  final String? titulo;
  final ListaParaSeguir? lista;
  final int indice;
  final VoidCallback? aoSeguir;

  @override
  Widget build(BuildContext context) {
    final l10n = CoreL10n.of(context);
    final quem = nome;
    final evento = lista?.evento;
    return KentronCard(
      key: const Key('banda-ao-vivo'),
      destaque: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Semantics(
            liveRegion: true,
            child: Text(
              quem == null
                  ? l10n.bandaNoPalcoSemNome
                  : l10n.bandaNoPalcoAgora(quem),
              style: KentronType.titleMd.copyWith(color: KentronColors.primary),
            ),
          ),
          const SizedBox(height: 8),
          Text(titulo ?? l10n.bandaMusicaQueFalta, style: KentronType.headlineSm),
          if (evento != null)
            Text(
              <String>[
                l10n.stagePosition(indice + 1, lista!.ids.length),
                evento.nome,
              ].join(' · '),
              style: KentronType.bodyMd,
            ),
          // Sem a música, abrir mostraria outra: espera a próxima.
          if (aoSeguir case final seguir?) ...<Widget>[
            const SizedBox(height: 12),
            FilledButton.icon(
              key: const Key('banda-seguir'),
              onPressed: seguir,
              icon: const Icon(Icons.play_arrow),
              label: Text(
                quem == null ? l10n.stageFollow : l10n.bandaSeguirQuem(quem),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
