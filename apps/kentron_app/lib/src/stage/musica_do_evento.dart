import 'dart:async';

import 'package:core_l10n/core_l10n.dart';
import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:kentron_app/src/design/kentron_widgets.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/evento_na_lista.dart' show estiloDaAgenda;
import 'package:kentron_app/src/stage/gravacao_da_obra.dart';
import 'package:kentron_app/src/stage/links_de_audio.dart';
import 'package:material_ui/material_ui.dart';

/// Uma música do evento em duas linhas: o nome e, embaixo, como se toca naquele
/// dia. Cabe em 360 px sem rolar de lado (E-016 F2.6).
class MusicaDoEvento extends StatelessWidget {
  const MusicaDoEvento({
    super.key,
    required this.linha,
    required this.execucao,
    this.meusPapeis = const <String>[],
  });

  final LinhaDaTabelaAgenda linha;

  /// O que o evento declarou para ela: capotraste, BPM, compasso, transição.
  final ExecucaoAgenda? execucao;

  /// O que quem usa o aparelho toca nesta música.
  final List<String> meusPapeis;

  @override
  Widget build(BuildContext context) {
    final l10n = CoreL10n.of(context);
    final tom = linha.tom ?? linha.tomOriginal;
    final resto = <String>[
      if ((execucao?.capo ?? 0) > 0) l10n.eventoCapo(execucao!.capo!),
      if (execucao?.bpm case final bpm?) '$bpm BPM',
      ?execucao?.compasso,
    ];
    final notas = <String>[
      if (execucao?.medley ?? false) l10n.eventoMedley,
      if ((execucao?.notaTransicao ?? '').isNotEmpty) execucao!.notaTransicao!,
      if ((linha.versao ?? '').isNotEmpty) linha.versao!,
    ];
    return DecoratedBox(
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: KentronColors.borderSubtle)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: <Widget>[
            ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 28),
              child: Text(
                '${linha.indice}',
                style: KentronType.notationMd.copyWith(
                  color: KentronColors.primary,
                ),
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 2,
                children: <Widget>[
                  Text(
                    linha.titulo.isEmpty ? linha.songId : linha.titulo,
                    style: KentronType.titleMd,
                  ),
                  if (tom != null || resto.isNotEmpty)
                    Text.rich(
                      TextSpan(
                        children: <InlineSpan>[
                          if (tom != null)
                            TextSpan(
                              text: tom,
                              style: const TextStyle(
                                color: KentronColors.secondary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          if (tom != null && resto.isNotEmpty)
                            const TextSpan(text: ' · '),
                          TextSpan(text: resto.join(' · ')),
                        ],
                      ),
                      key: Key('agenda-como-${linha.songId}'),
                      style: estiloDaAgenda.copyWith(fontSize: 14),
                    ),
                  if (notas.isNotEmpty)
                    Text(notas.join(' · '), style: estiloDaAgenda),
                  if (meusPapeis.isNotEmpty)
                    Text(
                      l10n.eventoVoceNaMusica(meusPapeis.join(', ')),
                      style: estiloDaAgenda.copyWith(
                        color: KentronColors.primary,
                      ),
                    ),
                ],
              ),
            ),
            if (!linha.temCifra)
              KentronTag(l10n.agendaCifraMissing, destaque: true),
            _Ouvir(linha: linha),
          ],
        ),
      ),
    );
  }
}

/// ▶ cheio: há gravação aqui. ▶ vazado: ouve-se pela internet.
class _Ouvir extends StatelessWidget {
  const _Ouvir({required this.linha});

  final LinhaDaTabelaAgenda linha;

  @override
  Widget build(BuildContext context) {
    final l10n = CoreL10n.of(context);
    return IconButton(
      key: Key('agenda-ouvir-${linha.songId}'),
      tooltip: linha.temGravacao
          ? '${l10n.ouvirTitulo} · ${l10n.agendaAudioGravacao}'
          : l10n.ouvirTitulo,
      icon: Icon(
        linha.temGravacao ? Icons.play_circle : Icons.play_circle_outline,
        color: linha.temGravacao
            ? KentronColors.primary
            : KentronColors.onSurfaceVariant,
      ),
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
    );
  }
}
