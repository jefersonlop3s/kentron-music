import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/chord_line.dart';
import 'package:kentron_app/src/stage/sistemas_de_notacao.dart';
import 'package:material_ui/material_ui.dart';

/// A cifra **desenhada como o músico lê**: o acorde em cima da sílaba, a letra
/// embaixo, as seções nomeadas.
///
/// Existe porque a tela de importação mostrava o **ChordPro cru** (monoespaçado,
/// `[F#sus2]Santo…`) e o Estudo não mostrava cifra nenhuma — o dono cobrou os dois
/// em 2026-12-02. O leitor (`SongReaderPage`) e o Estudo passam a desenhar por
/// aqui, com o mesmo estilo.
class CifraRenderizada extends StatelessWidget {
  const CifraRenderizada({
    super.key,
    required this.cifra,
    this.sistema = SistemaDeNotacao.common,
  });

  final SongDetail cifra;

  /// O sistema de notação escolhido no Ajustes (exibição; a cifra não muda).
  final SistemaDeNotacao sistema;

  /// A fonte da cifra: monoespaçada, porque coluna de caractere é coluna de
  /// texto no alinhamento acorde↔sílaba.
  static const TextStyle _mono = TextStyle(
    fontFamily: 'JetBrainsMono',
    fontSize: 14,
    height: 1.35,
  );

  @override
  Widget build(BuildContext context) {
    final cores = Theme.of(context).colorScheme;
    if (cifra.sections.isEmpty) {
      return Text('—', style: _mono.copyWith(color: cores.onSurfaceVariant));
    }
    // A cifra é uma **régua de caracteres**: o acorde fica na coluna da sílaba.
    // Se cada `Text` quebrar por conta própria, a linha de acordes e a de letra
    // quebram em pontos diferentes e o acorde sai de cima da sílaba. Por isso a
    // cifra **não quebra** (`softWrap: false`) e rola na horizontal; é o que
    // mantém a frase densa ("orchestra attack") legível.
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              cifra.artist == null
                  ? cifra.title
                  : '${cifra.title} · ${cifra.artist}',
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          for (final secao in cifra.sections) ...<Widget>[
            Padding(
              padding: const EdgeInsets.only(top: 12, bottom: 4),
              child: Text(
                secao.name ?? '',
                style: Theme.of(
                  context,
                ).textTheme.labelLarge?.copyWith(color: cores.primary),
              ),
            ),
            for (final linha in secao.lines)
              _LinhaDaCifra(
                linha: linha,
                mono: _mono,
                sistema: sistema,
                tom: cifra.key,
              ),
          ],
        ],
      ),
    );
  }
}

class _LinhaDaCifra extends StatelessWidget {
  const _LinhaDaCifra({
    required this.linha,
    required this.mono,
    required this.sistema,
    required this.tom,
  });

  final SongLine linha;
  final TextStyle mono;
  final SistemaDeNotacao sistema;
  final String? tom;

  @override
  Widget build(BuildContext context) {
    final cores = Theme.of(context).colorScheme;
    final acordes = chordLine(<ChordMark>[
      for (final ChordMark acorde in linha.chords)
        ChordMark(
          position: acorde.position,
          chord: nomeDoAcorde(acorde.chord, sistema, tom: tom),
        ),
    ]);
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          if (acordes.isNotEmpty)
            Text(
              acordes,
              softWrap: false,
              style: mono.copyWith(color: cores.tertiary),
            ),
          if (linha.text.isNotEmpty)
            Text(
              linha.text,
              softWrap: false,
              style: mono.copyWith(color: cores.onSurface),
            ),
        ],
      ),
    );
  }
}
