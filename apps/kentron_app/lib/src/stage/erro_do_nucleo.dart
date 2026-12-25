import 'package:core_l10n/core_l10n.dart';
import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:material_ui/material_ui.dart';

/// A falha do núcleo **na tela**: o que a operação era e a mensagem que veio dele.
///
/// Existe como widget porque a agenda, o editor e o relatório dizem a mesma
/// coisa de formas diferentes — e o que não pode variar é o erro aparecer. Erro
/// do núcleo nunca vira lista vazia nem valor inventado (fail-loud).
class AreaDeErro extends StatelessWidget {
  const AreaDeErro({
    super.key,
    required this.mensagem,
    this.erro,
    this.detalheTecnico,
    this.onTentarNovamente,
  });

  /// O que falhou, já localizado (ex.: `agendaLoadFailed`).
  final String mensagem;

  /// Mensagem **curta e legível** (validação, aviso). Fica visível.
  final String? erro;

  /// O texto do núcleo, como veio — **recolhido**. É para suporte, não para o
  /// músico: `Bad state: flutter_rust_bridge…` não pode ocupar a tela (visto no
  /// retrato da importação em 2026-12-10). Separado de [erro] porque o mesmo
  /// widget serve à validação do editor de agenda, que **tem** de ficar visível.
  final String? detalheTecnico;

  /// Recarrega, quando a tela tem um caminho de recarga. Sem ele, o botão não
  /// aparece: botão que não faz nada é pior que botão ausente.
  final VoidCallback? onTentarNovamente;

  @override
  Widget build(BuildContext context) {
    final CoreL10n l10n = CoreL10n.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(
            Icons.error_outline,
            size: 48,
            color: Theme.of(context).colorScheme.error,
          ),
          const SizedBox(height: 12),
          Text(mensagem, textAlign: TextAlign.center),
          if (erro != null)
            Text(
              erro!,
              style: TextStyle(
                fontSize: 12,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
              textAlign: TextAlign.center,
            ),
          if (detalheTecnico != null)
            Theme(
              data: Theme.of(
                context,
              ).copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                tilePadding: EdgeInsets.zero,
                childrenPadding: const EdgeInsets.only(bottom: 4),
                title: Text(
                  l10n.erroDetalhesTecnicos,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                children: <Widget>[
                  Text(
                    detalheTecnico!,
                    style: const TextStyle(
                      fontSize: 11,
                      fontFamily: KentronType.mono,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          if (onTentarNovamente != null) ...<Widget>[
            const SizedBox(height: 16),
            FilledButton(
              onPressed: onTentarNovamente,
              child: Text(l10n.agendaRetry),
            ),
          ],
        ],
      ),
    );
  }
}
