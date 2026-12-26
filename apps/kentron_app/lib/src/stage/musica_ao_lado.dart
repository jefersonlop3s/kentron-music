import 'package:core_l10n/core_l10n.dart';
import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/busca_de_musicas.dart' show nomeDaMusica;
import 'package:kentron_app/src/stage/cifra_renderizada.dart';
import 'package:kentron_app/src/stage/erro_do_nucleo.dart';
import 'package:kentron_app/src/stage/sistemas_de_notacao.dart';
import 'package:material_ui/material_ui.dart';

/// A música escolhida, ao lado da lista, na tela grande (E-016 F5.5): o nome, o
/// que fazer com ela e a cifra, sem sair da biblioteca.
class MusicaAoLado extends StatefulWidget {
  const MusicaAoLado({
    super.key,
    required this.musica,
    required this.versao,
    required this.menu,
    required this.carregar,
    required this.aoAbrirNoPalco,
    required this.aoEstudar,
    required this.aoEditar,
    required this.aoGerarCifra,
    this.raiz,
  });

  final SongSummary musica;

  /// Muda a cada releitura da biblioteca: a cifra editada tem o mesmo resumo, e
  /// sem isto o painel mostraria a de antes.
  final int versao;

  /// O menu com as outras ações da música, o mesmo das linhas da lista.
  final Widget menu;
  final Future<SongDetail> Function(String id) carregar;
  final VoidCallback aoAbrirNoPalco;
  final VoidCallback aoEstudar;
  final VoidCallback aoEditar;
  final VoidCallback aoGerarCifra;

  /// Raiz do `ajustes.json`; `null` usa a pasta real do usuário.
  final String? raiz;

  @override
  State<MusicaAoLado> createState() => _MusicaAoLadoState();
}

class _MusicaAoLadoState extends State<MusicaAoLado> {
  Future<(SongDetail, SistemaDeNotacao)>? _cifra;

  bool get _temCifra => widget.musica.sections > 0;

  @override
  void initState() {
    super.initState();
    _ler();
  }

  @override
  void didUpdateWidget(MusicaAoLado antes) {
    super.didUpdateWidget(antes);
    if (antes.musica.id != widget.musica.id || antes.versao != widget.versao) {
      _ler();
    }
  }

  void _ler() {
    Future<(SongDetail, SistemaDeNotacao)> ler() async => (
      await widget.carregar(widget.musica.id),
      await carregarSistema(raiz: widget.raiz),
    );
    _cifra = _temCifra ? ler() : null;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = CoreL10n.of(context);
    final musica = widget.musica;
    final detalhes = <String>[
      ?musica.artist ?? musica.interprete,
      ?musica.key,
      if (musica.bpm != null) '${musica.bpm!.round()} BPM',
      ?musica.time,
    ].where((parte) => parte.trim().isNotEmpty).join(' · ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(32, 16, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          nomeDaMusica(musica),
                          key: const Key('biblioteca-lado-nome'),
                          style: KentronType.headlineMd,
                        ),
                        if (detalhes.isNotEmpty)
                          Text(
                            detalhes,
                            style: KentronType.labelMd.copyWith(
                              color: KentronColors.onSurfaceVariant,
                            ),
                          ),
                      ],
                    ),
                  ),
                  widget.menu,
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 12,
                runSpacing: 8,
                children: <Widget>[
                  if (_temCifra)
                    FilledButton.icon(
                      key: const Key('biblioteca-lado-palco'),
                      onPressed: widget.aoAbrirNoPalco,
                      icon: const Icon(Icons.play_arrow),
                      label: Text(l10n.agendaOpenInStage),
                    ),
                  if (musica.temGravacao)
                    // Um botão cheio só: sem cifra, estudar é o que há a fazer.
                    (_temCifra ? OutlinedButton.icon : FilledButton.icon)(
                      key: const Key('biblioteca-lado-estudar'),
                      onPressed: widget.aoEstudar,
                      icon: const Icon(Icons.headphones),
                      label: Text(l10n.bibliotecaEstudar),
                    ),
                  if (_temCifra)
                    OutlinedButton.icon(
                      key: const Key('biblioteca-lado-editar'),
                      onPressed: widget.aoEditar,
                      icon: const Icon(Icons.edit_note),
                      label: Text(l10n.cifraEditar),
                    )
                  else if (musica.temGravacao)
                    OutlinedButton.icon(
                      key: const Key('biblioteca-lado-gerar'),
                      onPressed: widget.aoGerarCifra,
                      icon: const Icon(Icons.auto_awesome_outlined),
                      label: Text(l10n.obraGerarCifra),
                    ),
                ],
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: FutureBuilder<(SongDetail, SistemaDeNotacao)>(
            // Outra música começa do zero: nem a cifra nem a rolagem da anterior.
            key: ValueKey<String>(musica.id),
            future: _cifra,
            builder: (context, leitura) {
              if (!_temCifra) {
                return Padding(
                  padding: const EdgeInsets.all(32),
                  child: Text(l10n.bibliotecaSemCifra),
                );
              }
              if (leitura.error case final erro?) {
                return Padding(
                  padding: const EdgeInsets.all(32),
                  child: FraseDeErro(
                    l10n.stageLoadFailed,
                    detalhe: erro.toString(),
                  ),
                );
              }
              return switch (leitura.data) {
                null => const Center(child: CircularProgressIndicator()),
                (final cifra, final sistema) => SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(32, 8, 32, 32),
                  child: CifraRenderizada(
                    key: const Key('biblioteca-lado-cifra'),
                    cifra: cifra,
                    sistema: sistema,
                    comTitulo: false,
                  ),
                ),
              };
            },
          ),
        ),
      ],
    );
  }
}
