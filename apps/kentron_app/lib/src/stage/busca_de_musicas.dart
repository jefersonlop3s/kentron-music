import 'package:core_l10n/core_l10n.dart';
import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/glossario.dart'
    show normalizarBuscaDeGlossario;
import 'package:material_ui/material_ui.dart';

/// O nome da música, sem o artista e o álbum que o resumo junta a ele.
String nomeDaMusica(SongSummary musica) => musica.titulo.isNotEmpty
    ? musica.titulo
    : musica.title.isNotEmpty
    ? musica.title
    : musica.id;

/// As músicas que têm **todas** as palavras de [busca] no nome ou no artista, sem
/// acento e sem caixa. Quem começa com o que foi digitado vem primeiro; no resto,
/// a ordem de [musicas] fica. Busca vazia devolve a própria lista.
List<SongSummary> buscarMusicas(List<SongSummary> musicas, String busca) {
  final texto = normalizarBuscaDeGlossario(busca.trim());
  if (texto.isEmpty) return musicas;
  final palavras = texto.split(RegExp(r'\s+'));
  final comecam = <SongSummary>[];
  final contem = <SongSummary>[];
  for (final musica in musicas) {
    final nome = normalizarBuscaDeGlossario(nomeDaMusica(musica));
    final onde = normalizarBuscaDeGlossario(
      <String?>[
        nomeDaMusica(musica),
        musica.title,
        musica.artist,
        musica.interprete,
      ].whereType<String>().join(' '),
    );
    if (!palavras.every(onde.contains)) continue;
    (nome.startsWith(texto) ? comecam : contem).add(musica);
  }
  return <SongSummary>[...comecam, ...contem];
}

/// Depois de marcar uma música, seleciona o texto buscado: o próximo nome digitado
/// entra no lugar deste, sem apagar nada à mão.
void prepararProximaBusca(TextEditingController busca, FocusNode foco) {
  if (!foco.hasFocus || busca.text.isEmpty) return;
  busca.selection = TextSelection(
    baseOffset: 0,
    extentOffset: busca.text.length,
  );
}

/// O campo de busca de toda lista de músicas (E-016 F2.1): Biblioteca, ensaio e
/// evento. Diz em quantas músicas procura e tem o botão de limpar.
class CampoDeBusca extends StatelessWidget {
  const CampoDeBusca({
    super.key,
    required this.controle,
    required this.total,
    required this.aoMudar,
    this.foco,
    this.aberto = false,
  });

  final TextEditingController controle;
  final FocusNode? foco;

  /// Em quantas músicas se procura.
  final int total;
  final ValueChanged<String> aoMudar;

  /// Já com o teclado aberto, quando a tela existe para buscar.
  final bool aberto;

  @override
  Widget build(BuildContext context) {
    final l10n = CoreL10n.of(context);
    return TextField(
      controller: controle,
      focusNode: foco,
      autofocus: aberto,
      onChanged: aoMudar,
      textInputAction: TextInputAction.search,
      autocorrect: false,
      style: KentronType.bodyLg,
      decoration: InputDecoration(
        hintText: l10n.buscaDeMusicas(total),
        prefixIcon: const Icon(Icons.search),
        suffixIcon: controle.text.isEmpty
            ? null
            : IconButton(
                key: const Key('busca-limpar'),
                tooltip: l10n.buscaLimpar,
                onPressed: () {
                  controle.clear();
                  aoMudar('');
                },
                icon: const Icon(Icons.close),
              ),
        border: const OutlineInputBorder(),
        isDense: true,
      ),
    );
  }
}

/// Marcar várias músicas de uma vez: a mesma lista no ensaio e no evento. A ordem
/// em que se marca é a ordem de tocar. É um sliver: a tela manda na rolagem.
class ListaParaMarcar extends StatelessWidget {
  const ListaParaMarcar({
    super.key,
    required this.musicas,
    required this.marcadas,
    required this.aoMarcar,
    this.busca = '',
    this.uma = false,
  });

  /// As músicas já filtradas pela busca.
  final List<SongSummary> musicas;
  final List<String> marcadas;
  final ValueChanged<String> aoMarcar;

  /// O texto procurado, para dizer o que não foi achado.
  final String busca;

  /// Escolher uma só: a linha perde a caixa de marcar.
  final bool uma;

  @override
  Widget build(BuildContext context) {
    if (musicas.isEmpty) {
      return SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Text(
            CoreL10n.of(context).buscaSemResultado(busca.trim()),
            style: KentronType.bodyMd,
          ),
        ),
      );
    }
    return SliverList.builder(
      itemCount: musicas.length,
      itemBuilder: (context, indice) {
        final musica = musicas[indice];
        final detalhe = <String>[
          ?musica.artist ?? musica.interprete,
          ?musica.key,
        ].where((parte) => parte.isNotEmpty).join(' · ');
        final titulo = Text(nomeDaMusica(musica), style: KentronType.bodyLg);
        final embaixo = detalhe.isEmpty
            ? null
            : Text(
                detalhe,
                style: KentronType.bodyMd.copyWith(
                  fontSize: 13,
                  color: KentronColors.onSurfaceVariant,
                ),
              );
        if (uma) {
          return ListTile(
            key: Key('marcar-${musica.id}'),
            dense: true,
            minTileHeight: 48,
            onTap: () => aoMarcar(musica.id),
            title: titulo,
            subtitle: embaixo,
          );
        }
        return CheckboxListTile(
          key: Key('marcar-${musica.id}'),
          dense: true,
          controlAffinity: ListTileControlAffinity.leading,
          value: marcadas.contains(musica.id),
          onChanged: (_) => aoMarcar(musica.id),
          title: titulo,
          subtitle: embaixo,
        );
      },
    );
  }
}
