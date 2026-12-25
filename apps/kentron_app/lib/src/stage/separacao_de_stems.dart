import 'package:core_l10n/core_l10n.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/erro_do_nucleo.dart';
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
  String detalhe,
) async {
  await showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      key: const Key('audio-import-separacao-falhou-dialogo'),
      title: Text(l10n.separacaoFalhouTitulo),
      content: SingleChildScrollView(
        child: FraseDeErro(l10n.separacaoFalhouMensagem, detalhe: detalhe),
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

/// Explica que a tentativa anterior foi interrompida pelo Android (LMK/OOM)
/// antes de terminar; o marcador foi consumido ao abrir a tela.
Future<void> alertarSeparacaoInterrompida(
  BuildContext context,
  CoreL10n l10n,
) async {
  await showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      key: const Key('separacao-interrompida-dialogo'),
      title: Text(l10n.separacaoInterrompidaTitulo),
      content: SingleChildScrollView(
        child: Text(l10n.separacaoInterrompidaMensagem),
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

/// Barra + rótulo da etapa/porcentagem real da separação (`fracao` vem dos
/// chunks do motor; nas etapas de preparação a barra é indeterminada).
class ProgressoDaSeparacao extends StatelessWidget {
  const ProgressoDaSeparacao({
    super.key,
    required this.etapa,
    required this.fracao,
    required this.l10n,
  });

  final EtapaSeparacao etapa;
  final double fracao;
  final CoreL10n l10n;

  @override
  Widget build(BuildContext context) {
    final f = fracao.clamp(0.0, 1.0).toDouble();
    final determinada =
        etapa == EtapaSeparacao.separando ||
        etapa == EtapaSeparacao.concluida;
    final texto = switch (etapa) {
      EtapaSeparacao.preparando => l10n.separacaoEtapaPreparando,
      EtapaSeparacao.decodificando => l10n.separacaoEtapaDecodificando,
      EtapaSeparacao.reamostrando => l10n.separacaoEtapaReamostrando,
      EtapaSeparacao.carregandoModelo => l10n.separacaoEtapaCarregandoModelo,
      EtapaSeparacao.separando => l10n.separacaoProgresso((f * 100).round()),
      EtapaSeparacao.concluida => l10n.separacaoProgresso(100),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        LinearProgressIndicator(
          key: const Key('audio-import-separacao-progresso'),
          value: determinada ? f : null,
        ),
        const SizedBox(height: 4),
        Text(
          texto,
          key: const Key('audio-import-separacao-percentual'),
        ),
      ],
    );
  }
}
