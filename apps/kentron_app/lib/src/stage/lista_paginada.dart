import 'package:core_l10n/core_l10n.dart';
import 'package:material_ui/material_ui.dart';

/// Itens por página da Biblioteca e da Agenda. Abaixo disso a lista fica como
/// sempre foi, sem rodapé.
const int kItensPorPagina = 25;

/// Quantas páginas a lista tem (sempre ao menos uma, mesmo vazia).
int totalDePaginas(int itens, {int tamanho = kItensPorPagina}) =>
    itens <= 0 ? 1 : (itens + tamanho - 1) ~/ tamanho;

/// A página pedida, presa ao que existe: a lista pode encolher (filtro,
/// recarga, exclusão) depois de o músico ter avançado.
int paginaValida(int pagina, int itens, {int tamanho = kItensPorPagina}) {
  final ultima = totalDePaginas(itens, tamanho: tamanho) - 1;
  if (pagina < 0) return 0;
  return pagina > ultima ? ultima : pagina;
}

/// A faixa `[inicio, fim)` de índices que a página mostra.
({int inicio, int fim}) faixaDaPagina(
  int pagina,
  int itens, {
  int tamanho = kItensPorPagina,
}) {
  final p = paginaValida(pagina, itens, tamanho: tamanho);
  final inicio = p * tamanho;
  final fim = inicio + tamanho;
  return (inicio: inicio, fim: fim > itens ? itens : fim);
}

/// Rodapé "Anterior · Página X de Y · Próxima". Some quando só há uma página.
class RodapeDePaginas extends StatelessWidget {
  const RodapeDePaginas({
    required this.pagina,
    required this.total,
    required this.aoMudar,
    this.prefixoDaChave = 'paginas',
    super.key,
  });

  /// Página atual, a partir de zero.
  final int pagina;
  final int total;
  final ValueChanged<int> aoMudar;
  final String prefixoDaChave;

  @override
  Widget build(BuildContext context) {
    if (total <= 1) return const SizedBox.shrink();
    final l10n = CoreL10n.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          IconButton(
            key: Key('$prefixoDaChave-anterior'),
            tooltip: MaterialLocalizations.of(context).previousPageTooltip,
            onPressed: pagina > 0 ? () => aoMudar(pagina - 1) : null,
            icon: const Icon(Icons.chevron_left),
          ),
          Flexible(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Text(
                l10n.paginaDeTotal(pagina + 1, total),
                key: Key('$prefixoDaChave-rotulo'),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
          IconButton(
            key: Key('$prefixoDaChave-proxima'),
            tooltip: MaterialLocalizations.of(context).nextPageTooltip,
            onPressed: pagina < total - 1 ? () => aoMudar(pagina + 1) : null,
            icon: const Icon(Icons.chevron_right),
          ),
        ],
      ),
    );
  }
}
