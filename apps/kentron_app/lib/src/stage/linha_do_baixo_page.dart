import 'package:core_l10n/core_l10n.dart';
import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:kentron_app/src/design/kentron_widgets.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:material_ui/material_ui.dart';

/// A **linha do baixo limpa**: só os nomes das notas, quatro por linha.
///
/// A tela de importação não despeja a sequência completa nem a pauta cheia;
/// quem quer conferir a linha do baixo abre esta visualização pelo botão
/// "Linha do baixo". O desenho em pauta/partitura fica na `ScorePage`.
class LinhaDoBaixoPage extends StatelessWidget {
  const LinhaDoBaixoPage({super.key, required this.notas});

  final List<NotaLinhaBaixo> notas;

  @override
  Widget build(BuildContext context) {
    final l10n = CoreL10n.of(context);
    final cores = Theme.of(context).colorScheme;
    final linhas = (notas.length + 3) ~/ 4;
    return Scaffold(
      key: const Key('linha-do-baixo-page'),
      appBar: AppBar(title: NomeDaTela(l10n.linhaDoBaixoTitulo)),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Text(
              l10n.linhaDoBaixoQuatroPorLinha,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: cores.onSurfaceVariant),
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              itemCount: linhas,
              itemBuilder: (context, linha) {
                return Padding(
                  key: ValueKey<String>('linha-do-baixo-linha-$linha'),
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    children: <Widget>[
                      for (var coluna = 0; coluna < 4; coluna++)
                        Expanded(
                          child: _CelulaDaNota(
                            indice: linha * 4 + coluna,
                            notas: notas,
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _CelulaDaNota extends StatelessWidget {
  const _CelulaDaNota({required this.indice, required this.notas});

  final int indice;
  final List<NotaLinhaBaixo> notas;

  @override
  Widget build(BuildContext context) {
    if (indice >= notas.length) return const SizedBox.shrink();
    final cores = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 3),
      child: Container(
        key: ValueKey<String>('linha-do-baixo-nota-$indice'),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
        decoration: BoxDecoration(
          color: cores.surfaceContainerHighest.withValues(alpha: 0.45),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          notas[indice].nota,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
            fontFamily: KentronType.mono,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}
