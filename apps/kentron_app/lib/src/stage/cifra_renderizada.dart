import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/linha_da_cifra.dart';
import 'package:kentron_app/src/stage/sistemas_de_notacao.dart';
import 'package:material_ui/material_ui.dart';

/// A cifra **desenhada como o músico lê**: o acorde em cima da sílaba, a letra
/// embaixo, as seções nomeadas.
///
/// Existe porque a tela de importação mostrava o **ChordPro cru** (monoespaçado,
/// `[F#sus2]Santo…`) e o Estudo não mostrava cifra nenhuma — o dono cobrou os dois
/// em 2026-12-02. Usada no Estudo, no editor e na importação. O Palco tem cabeçalho
/// e cores próprios; as linhas são as mesmas nos quatro lugares
/// ([LinhasDaCifra]).
class CifraRenderizada extends StatelessWidget {
  const CifraRenderizada({
    super.key,
    required this.cifra,
    this.sistema = SistemaDeNotacao.common,
    this.indiceAtivo,
    this.chavesDeLinha,
    this.comTitulo = true,
  });

  /// `false` quando a tela já mostra o nome da música.
  final bool comTitulo;

  final SongDetail cifra;

  /// O sistema de notação escolhido no Ajustes (exibição; a cifra não muda).
  final SistemaDeNotacao sistema;

  /// Índice global do acorde que está soando (na ordem de leitura: seção → linha
  /// → acorde). `null` = nenhum destaque; a cifra continua com o texto de sempre.
  final int? indiceAtivo;

  /// Chaves opcionais para cada linha (na mesma ordem de leitura), usadas pelo
  /// estudo para rolar até a linha do acorde ativo.
  final List<GlobalKey>? chavesDeLinha;

  @override
  Widget build(BuildContext context) {
    final cores = Theme.of(context).colorScheme;
    if (cifra.sections.isEmpty) {
      return Text('—', style: TextStyle(color: cores.onSurfaceVariant));
    }
    final estilo = EstiloDaCifra(
      tamanho: 16,
      corDaLetra: cores.onSurface,
      // Dourado é acorde, na tela que for; verde é ação.
      corDoAcorde: KentronColors.secondary,
      corDoAtivo: cores.onPrimaryContainer,
      fundoDoAtivo: cores.primaryContainer,
    );
    final filhos = <Widget>[
      if (comTitulo)
        Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(
          cifra.artist == null
              ? cifra.title
              : '${cifra.title} · ${cifra.artist}',
          style: Theme.of(context).textTheme.titleMedium,
        ),
      ),
    ];
    var linhas = 0;
    var acordes = 0;
    for (final secao in cifra.sections) {
      filhos.add(
        Padding(
          padding: const EdgeInsets.only(top: 12, bottom: 4),
          child: Text(
            secao.name ?? '',
            style: Theme.of(
              context,
            ).textTheme.labelLarge?.copyWith(color: cores.primary),
          ),
        ),
      );
      filhos.add(
        LinhasDaCifra(
          linhas: secao.lines,
          estilo: estilo,
          sistema: sistema,
          tom: cifra.key,
          acordeAtivo: indiceAtivo == null ? null : indiceAtivo! - acordes,
          chaves: chavesDeLinha?.skip(linhas).toList(),
        ),
      );
      linhas += secao.lines.length;
      acordes += secao.lines.fold(0, (n, l) => n + l.chords.length);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: filhos,
    );
  }
}
