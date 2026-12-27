import 'dart:async';

import 'package:core_l10n/core_l10n.dart';
import 'package:flutter/services.dart';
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
    this.motivo,
    this.detalheTecnico,
    this.onTentarNovamente,
  });

  /// O que falhou, já localizado (ex.: `agendaLoadFailed`).
  final String mensagem;

  /// Mensagem **curta e legível** (validação, aviso). Fica visível.
  final String? motivo;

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
          if (motivo != null)
            Text(
              motivo!,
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
                      fontSize: 12,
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

/// Só o nome, para mostrar à pessoa um arquivo que ela escolheu.
String nomeDoArquivo(String caminho) => caminho.split(RegExp(r'[/\\]')).last;

/// A pasta e o nome (`Downloads/backup.zip`): diz **onde** a cópia ficou sem
/// mostrar o caminho inteiro do aparelho.
String lugarDoArquivo(String caminho) {
  final partes = caminho.split(RegExp(r'[/\\]')).where((p) => p.isNotEmpty);
  return partes.skip(partes.length > 2 ? partes.length - 2 : 0).join('/');
}

/// A frase das recusas do núcleo que **a pessoa consegue resolver**; para o
/// resto, [geral] (ou “Não deu certo. Tente de novo.”).
///
/// O trecho comparado é o da mensagem em Rust: `bridge_test.dart` provoca cada
/// recusa no núcleo de verdade e reprova se o texto de lá mudar.
String fraseDoNucleo(CoreL10n l10n, Object erro, [String? geral]) {
  final texto = '$erro';
  return switch (null) {
    _ when texto.contains('não é a mesma gravação') => l10n.recusaOutraGravacao,
    _ when texto.contains('os stems são de outra gravação') =>
      l10n.recusaStemsDeOutraGravacao,
    _ when texto.contains('já existe um evento com o id') =>
      l10n.recusaEventoJaExiste,
    _ when texto.contains('não é um pacote de agenda') =>
      l10n.recusaNaoEPacoteDeAgenda,
    _ when texto.contains('não é um backup') => l10n.recusaNaoEBackup,
    _
        when texto.contains('sem administrador') ||
            texto.contains('última pessoa administradora') =>
      l10n.comunidadeUltimoAdministrador,
    _ when texto.contains('já está vinculado a outra pessoa') =>
      l10n.comunidadeAparelhoDeOutraPessoa,
    _
        when texto.contains('nome da pessoa não pode ser vazio') ||
            texto.contains('nome da formação não pode ser vazio') ||
            texto.contains('nome da função não pode ser vazio') =>
      l10n.comunidadeNomeVazio,
    _ when texto.contains('função repetida') => l10n.funcaoRepetida,
    _ when texto.contains('formação precisa informar a banda') =>
      l10n.comunidadeBandaVazia,
    _ => geral ?? l10n.comumNaoDeuCerto,
  };
}

/// O aviso de rodapé de uma falha: a frase para o músico, e o texto técnico
/// atrás de “Ver detalhe”. Nome de classe, de função ou de arquivo nunca entra
/// na frase (E-016 F0.12); `test/frase_de_erro_test.dart` recusa quem tentar.
void avisarErro(ScaffoldMessengerState mensageiro, String frase, Object erro) {
  mensageiro.showSnackBar(
    SnackBar(
      // Dá tempo de ler e alcançar o botão.
      duration: const Duration(seconds: 8),
      content: FraseDeErro(frase, detalhe: '$erro'),
    ),
  );
}

/// Uma falha no meio da tela, na mesma forma do [avisarErro].
class FraseDeErro extends StatelessWidget {
  const FraseDeErro(
    this.frase, {
    super.key,
    required this.detalhe,
    this.aoTentarNovamente,
  });

  /// O que houve, na língua da pessoa.
  final String frase;

  /// O texto do núcleo ou do sistema, como veio. Só aparece se pedirem.
  final String detalhe;

  /// Recarrega, quando há o que recarregar. O botão fica **embaixo** da frase:
  /// ao lado, com a letra em 200%, ele a espremia letra por letra.
  final VoidCallback? aoTentarNovamente;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: <Widget>[
      const Padding(
        padding: EdgeInsets.only(top: 2),
        child: Icon(Icons.error_outline, size: 20, color: KentronColors.error),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(frase, style: KentronType.bodyMd),
            Wrap(
              spacing: 24,
              children: <Widget>[
                TextButton(
                  key: const Key('erro-ver-detalhe'),
                  style: TextButton.styleFrom(
                    padding: EdgeInsets.zero,
                    minimumSize: const Size(48, 48),
                    alignment: AlignmentDirectional.centerStart,
                  ),
                  onPressed: () => unawaited(_mostrarDetalhe(context)),
                  child: Text(CoreL10n.of(context).erroVerDetalhe),
                ),
                if (aoTentarNovamente case final tentar?)
                  TextButton(
                    style: TextButton.styleFrom(
                      padding: EdgeInsets.zero,
                      minimumSize: const Size(48, 48),
                      alignment: AlignmentDirectional.centerStart,
                    ),
                    onPressed: tentar,
                    child: Text(CoreL10n.of(context).comumTentarNovamente),
                  ),
              ],
            ),
          ],
        ),
      ),
    ],
  );

  Future<void> _mostrarDetalhe(BuildContext context) => showDialog<void>(
    context: context,
    builder: (ctx) {
      final l10n = CoreL10n.of(ctx);
      return AlertDialog(
        key: const Key('erro-detalhe'),
        scrollable: true,
        title: Text(l10n.erroDetalhesTecnicos),
        content: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(frase),
            const SizedBox(height: 12),
            SelectableText(
              detalhe,
              style: const TextStyle(
                fontSize: 13,
                fontFamily: KentronType.mono,
              ),
            ),
          ],
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () =>
                unawaited(Clipboard.setData(ClipboardData(text: detalhe))),
            child: Text(MaterialLocalizations.of(ctx).copyButtonLabel),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(MaterialLocalizations.of(ctx).closeButtonLabel),
          ),
        ],
      );
    },
  );
}
