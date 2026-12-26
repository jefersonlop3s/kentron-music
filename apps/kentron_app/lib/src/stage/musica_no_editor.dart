import 'package:core_l10n/core_l10n.dart';
import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:kentron_app/src/design/kentron_widgets.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/escala_da_agenda.dart';
import 'package:kentron_app/src/stage/evento_na_lista.dart' show estiloDaAgenda;
import 'package:material_ui/material_ui.dart';

/// Uma execução em edição: a obra, a versão, o tom e os campos do setlist
/// operacional (F1.1: capo, BPM, compasso, medley e nota de transição).
class ExecucaoEditavel {
  ExecucaoEditavel({
    required this.songId,
    required this.titulo,
    String? versao,
    this.tom,
    this.capo,
    int? bpm,
    String? compasso,
    this.medley = false,
    String? notaTransicao,
    Map<String, Set<String>>? atribuicoes,
  }) : versao = TextEditingController(text: versao ?? ''),
       bpm = TextEditingController(text: bpm?.toString() ?? ''),
       compasso = TextEditingController(text: compasso ?? ''),
       notaTransicao = TextEditingController(text: notaTransicao ?? ''),
       atribuicoes = atribuicoes ?? <String, Set<String>>{};

  /// O id da obra na biblioteca — é ele que o núcleo grava na execução.
  final String songId;

  /// Título da obra, só para a tela: o núcleo lê o título do bundle.
  final String titulo;

  String get nome => titulo.isEmpty ? songId : titulo;

  /// O campo de versão. Vazio é "não declarada" — o núcleo registra a ausência.
  final TextEditingController versao;

  /// Tom declarado para o evento, ou `null` para "não declarado".
  String? tom;

  /// Capotraste (0–12), ou `null` para "não declarado".
  int? capo;

  /// Andamento em BPM (20–400), como texto até salvar; vazio = não declarado.
  final TextEditingController bpm;

  /// Compasso `N/D` (`4/4`, `6/8`), como texto; vazio = não declarado.
  final TextEditingController compasso;

  /// `true` quando a música emenda na próxima (medley).
  bool medley;

  /// Nota de transição para a próxima música; vazio = não declarada.
  final TextEditingController notaTransicao;

  /// A escala **desta música**: papel → nomes. Vazio = escala do evento.
  Map<String, Set<String>> atribuicoes;

  List<TextEditingController> get campos => <TextEditingController>[
    versao,
    bpm,
    compasso,
    notaTransicao,
  ];

  void dispose() {
    for (final campo in campos) {
      campo.dispose();
    }
  }
}

/// Uma música no editor do evento. Fechada, mostra o nome e como se toca; aberta,
/// os campos. Só uma fica aberta por vez (E-016 F2.4).
class MusicaNoEditor extends StatelessWidget {
  const MusicaNoEditor({
    super.key,
    required this.musica,
    required this.aberta,
    required this.tons,
    required this.alca,
    required this.onAbrir,
    required this.onRemover,
    required this.onMudar,
    required this.onEscala,
    required this.participantes,
  });

  final ExecucaoEditavel musica;
  final bool aberta;
  final List<String> tons;
  final Widget alca;
  final VoidCallback onAbrir;
  final VoidCallback onRemover;

  /// Faz a mudança dentro do estado do editor.
  final ValueChanged<VoidCallback> onMudar;
  final VoidCallback onEscala;
  final List<ParticipanteAgenda> participantes;

  @override
  Widget build(BuildContext context) {
    final l10n = CoreL10n.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: KentronCard(
        padding: EdgeInsets.zero,
        child: Material(
          type: MaterialType.transparency,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  alca,
                  Expanded(
                    child: Semantics(
                      button: true,
                      expanded: aberta,
                      child: InkWell(
                        key: Key('agenda-musica-${musica.songId}'),
                        onTap: onAbrir,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          child: Row(
                            children: <Widget>[
                              Expanded(child: _nomeEResumo(l10n)),
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                ),
                                child: Icon(
                                  aberta
                                      ? Icons.expand_less
                                      : Icons.expand_more,
                                  color: KentronColors.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              if (aberta)
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                  child: _campos(l10n),
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// Ouve os campos: BPM e compasso digitados aparecem no resumo na hora.
  Widget _nomeEResumo(CoreL10n l10n) => ListenableBuilder(
    listenable: Listenable.merge(<Listenable>[
      musica.bpm,
      musica.compasso,
      musica.versao,
    ]),
    builder: (_, _) {
      final bpm = musica.bpm.text.trim();
      final resumo = <String>[
        ?musica.tom,
        if ((musica.capo ?? 0) > 0) l10n.eventoCapo(musica.capo!),
        if (bpm.isNotEmpty) '$bpm BPM',
        musica.compasso.text.trim(),
        if (musica.medley) l10n.agendaExecutionMedley,
        musica.versao.text.trim(),
      ].where((parte) => parte.isNotEmpty).join(' · ');
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(musica.nome, style: KentronType.titleMd),
          if (resumo.isNotEmpty) Text(resumo, style: estiloDaAgenda),
        ],
      );
    },
  );

  Widget _campos(CoreL10n l10n) {
    // O valor corrente **tem** de estar entre os itens: um evento antigo pode
    // declarar um tom que a lista de hoje não traz (`C#`), e o seletor não pode
    // estourar por isso.
    final tom = musica.tom ?? '';
    final valores = <String>[
      '',
      if (!tons.contains(tom) && tom.isNotEmpty) tom,
      ...tons,
    ];
    Widget campo(
      TextEditingController controle,
      String rotulo, {
      String? chave,
      TextInputType? teclado,
    }) => TextField(
      key: chave == null ? null : Key('agenda-$chave-${musica.songId}'),
      controller: controle,
      keyboardType: teclado,
      decoration: InputDecoration(labelText: rotulo, isDense: true),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 8,
      children: <Widget>[
        Wrap(
          spacing: 20,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: <Widget>[
            Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 8,
              children: <Widget>[
                Text(l10n.stageKey, style: KentronType.bodyMd),
                DropdownButton<String>(
                  key: Key('agenda-tom-${musica.songId}'),
                  value: tom,
                  items: <DropdownMenuItem<String>>[
                    for (final valor in valores)
                      DropdownMenuItem<String>(
                        value: valor,
                        // Vazio é "não declarado": um traço, sem inventar tom.
                        child: Text(valor.isEmpty ? '—' : valor),
                      ),
                  ],
                  onChanged: (valor) => onMudar(
                    () => musica.tom = (valor ?? '').isEmpty ? null : valor,
                  ),
                ),
              ],
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 8,
              children: <Widget>[
                Text(l10n.agendaExecutionCapo, style: KentronType.bodyMd),
                DropdownButton<int?>(
                  key: Key('agenda-capo-${musica.songId}'),
                  value: musica.capo,
                  items: <DropdownMenuItem<int?>>[
                    const DropdownMenuItem<int?>(child: Text('—')),
                    for (var casa = 0; casa <= 12; casa++)
                      DropdownMenuItem<int?>(value: casa, child: Text('$casa')),
                  ],
                  onChanged: (casa) => onMudar(() => musica.capo = casa),
                ),
              ],
            ),
          ],
        ),
        Row(
          spacing: 8,
          children: <Widget>[
            Expanded(
              child: campo(
                musica.bpm,
                l10n.agendaExecutionBpm,
                chave: 'bpm',
                teclado: TextInputType.number,
              ),
            ),
            Expanded(
              child: campo(
                musica.compasso,
                l10n.agendaExecutionCompasso,
                chave: 'compasso',
              ),
            ),
            FilterChip(
              key: Key('agenda-medley-${musica.songId}'),
              label: Text(l10n.agendaExecutionMedley),
              selected: musica.medley,
              onSelected: (marcado) => onMudar(() => musica.medley = marcado),
            ),
          ],
        ),
        campo(
          musica.notaTransicao,
          l10n.agendaExecutionTransitionNote,
          chave: 'transicao',
        ),
        campo(musica.versao, l10n.agendaExecutionVersion),
        // Um embaixo do outro: em 360 px os dois não cabem lado a lado.
        Text(
          musica.atribuicoes.isEmpty
              ? l10n.agendaScaleEvento
              : resumoDaEscalaDaMusica(
                  atribuicoes: musica.atribuicoes,
                  participantes: participantes,
                  l10n: l10n,
                ).join(' · '),
          style: estiloDaAgenda,
        ),
        TextButton.icon(
          onPressed: onEscala,
          icon: const Icon(Icons.groups_outlined, size: 18),
          label: Text(l10n.agendaExecutionScale),
        ),
        TextButton.icon(
          key: Key('agenda-remover-${musica.songId}'),
          onPressed: onRemover,
          icon: const Icon(Icons.delete_outline, size: 18),
          label: Text(l10n.agendaExecutionRemove),
        ),
      ],
    );
  }
}
