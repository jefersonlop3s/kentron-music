import 'package:core_l10n/core_l10n.dart';
import 'package:material_ui/material_ui.dart';

/// O que a pessoa quer fazer com a mudança por salvar.
enum Saida { descartar, salvar }

/// Pergunta antes de sair de uma tela com mudança por salvar. `null` é
/// continuar editando.
///
/// Serve à seta, ao gesto e ao Voltar do Android: a tela chama daqui a partir do
/// `PopScope`.
Future<Saida?> perguntarAntesDeSair(
  BuildContext context, {
  required String titulo,
  required String salvar,
}) {
  final l10n = CoreL10n.of(context);
  // Quando a pergunta fecha, o campo em edição pegaria o foco de volta e a
  // página rolaria até ele, para longe do motivo de não ter salvado.
  FocusManager.instance.primaryFocus?.unfocus();
  return showDialog<Saida>(
    context: context,
    builder: (dialogo) => AlertDialog(
      title: Text(titulo),
      content: Text(l10n.comumMudancasSemSalvar),
      actions: <Widget>[
        TextButton(
          key: const Key('sair-continuar'),
          onPressed: () => Navigator.of(dialogo).pop(),
          child: Text(l10n.editorContinuarEditando),
        ),
        TextButton(
          key: const Key('sair-descartar'),
          onPressed: () => Navigator.of(dialogo).pop(Saida.descartar),
          child: Text(l10n.editorDescartar),
        ),
        FilledButton(
          key: const Key('sair-salvar'),
          onPressed: () => Navigator.of(dialogo).pop(Saida.salvar),
          child: Text(salvar),
        ),
      ],
    ),
  );
}
