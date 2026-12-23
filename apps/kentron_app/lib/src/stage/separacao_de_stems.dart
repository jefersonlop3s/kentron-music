import 'package:core_l10n/core_l10n.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:material_ui/material_ui.dart';

/// Diálogo de confirmação quando a memória está abaixo do recomendado
/// (ADR-0062: a memória avisa, não bloqueia; quem decide tentar é o usuário).
Future<bool> confirmarSeparacaoComPoucaMemoria(
  BuildContext context,
  CoreL10n l10n,
  MemoriaParaSeparar memoria,
) async {
  if (memoria.pode) return true;
  final motivo = memoria.motivo;
  final resposta = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      key: const Key('audio-import-separacao-confirmar-dialogo'),
      title: Text(l10n.separacaoConfirmarTitulo),
      content: Text(
        <String>[
          l10n.separacaoIncompativelLocal,
          if (motivo != null && motivo.trim().isNotEmpty) motivo,
          l10n.separacaoConfirmarMensagem,
        ].join('\n\n'),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: Text(l10n.comumCancelar),
        ),
        FilledButton(
          key: const Key('audio-import-separacao-confirmar-tentar'),
          onPressed: () => Navigator.of(ctx).pop(true),
          child: Text(l10n.separacaoConfirmarTentar),
        ),
      ],
    ),
  );
  return resposta ?? false;
}

/// Explica o processo e o risco de memória (ícone `(i)`).
Future<void> mostrarInfoSeparacao(BuildContext context, CoreL10n l10n) async {
  await showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      key: const Key('audio-import-separacao-info-dialogo'),
      title: Text(l10n.separacaoInfoTitulo),
      content: SingleChildScrollView(
        child: Text(l10n.separacaoInfoCorpo),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(),
          child: Text(l10n.separacaoInfoEntendi),
        ),
      ],
    ),
  );
}

/// Alerta explícito de falha — além do erro inline que fica na tela.
Future<void> alertarFalhaSeparacao(
  BuildContext context,
  CoreL10n l10n,
  String motivo,
) async {
  await showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      key: const Key('audio-import-separacao-falhou-dialogo'),
      title: Text(l10n.separacaoFalhouTitulo),
      content: SingleChildScrollView(
        child: Text(l10n.separacaoFalhouMensagem(motivo)),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(),
          child: Text(l10n.separacaoInfoEntendi),
        ),
      ],
    ),
  );
}

/// Barra + porcentagem real da separação (`fracao` vem dos chunks do motor).
class ProgressoDaSeparacao extends StatelessWidget {
  const ProgressoDaSeparacao({
    super.key,
    required this.fracao,
    required this.l10n,
  });

  final double fracao;
  final CoreL10n l10n;

  @override
  Widget build(BuildContext context) {
    final f = fracao.clamp(0.0, 1.0).toDouble();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        LinearProgressIndicator(
          key: const Key('audio-import-separacao-progresso'),
          value: f,
        ),
        const SizedBox(height: 4),
        Text(
          l10n.separacaoProgresso((f * 100).round()),
          key: const Key('audio-import-separacao-percentual'),
        ),
      ],
    );
  }
}
