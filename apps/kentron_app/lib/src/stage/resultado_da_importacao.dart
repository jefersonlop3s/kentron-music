import 'dart:io';

import 'package:core_l10n/core_l10n.dart';
import 'package:file_selector/file_selector.dart';
import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:kentron_app/src/design/kentron_widgets.dart';
import 'package:kentron_app/src/rust/acervo.dart';
import 'package:kentron_app/src/stage/biblioteca_dir.dart';
import 'package:kentron_app/src/stage/erro_do_nucleo.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

/// O arquivo ou a pasta de onde se importa: o nome, o que há dentro e o botão de
/// trocar. Nunca o caminho (E-016 F4.5, PAS-1).
class CartaoDaOrigem extends StatelessWidget {
  const CartaoDaOrigem({
    super.key,
    required this.icone,
    required this.nome,
    this.detalhe,
    required this.chaveDoBotao,
    required this.aoTrocar,
  });

  final IconData icone;
  final String nome;
  final String? detalhe;
  final Key chaveDoBotao;

  /// `null` enquanto a importação roda.
  final VoidCallback? aoTrocar;

  @override
  Widget build(BuildContext context) => KentronCard(
    padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
    child: Row(
      children: <Widget>[
        Icon(icone, color: KentronColors.onSurfaceVariant),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(nome, style: KentronType.titleMd),
              if (detalhe case final texto?)
                Text(texto, style: _apagado),
            ],
          ),
        ),
        TextButton(
          key: chaveDoBotao,
          onPressed: aoTrocar,
          child: Text(CoreL10n.of(context).importarTrocar),
        ),
      ],
    ),
  );
}

final TextStyle _apagado = KentronType.bodyMd.copyWith(
  color: KentronColors.onSurfaceVariant,
);

/// Um resultado por linha: o que houve, a consequência e, quando há o que ver,
/// o botão “Ver” (E-016 F4.5, PAS-3).
class LinhaDoResultado extends StatelessWidget {
  const LinhaDoResultado({
    super.key,
    required this.icone,
    this.cor = KentronColors.onSurfaceVariant,
    required this.titulo,
    this.detalhe,
    this.acao,
    this.aoTocar,
  });

  /// O que entrou.
  const LinhaDoResultado.entrou({
    super.key,
    required this.titulo,
    this.detalhe,
  }) : icone = Icons.check_circle,
       cor = KentronColors.primary,
       acao = null,
       aoTocar = null;

  final IconData icone;
  final Color cor;
  final String titulo;
  final String? detalhe;

  /// O verbo do botão; `null` escreve “Ver”.
  final String? acao;
  final VoidCallback? aoTocar;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      children: <Widget>[
        Icon(icone, color: cor),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(titulo, style: KentronType.bodyLg),
              if (detalhe case final texto? when texto.isNotEmpty)
                Text(texto, style: _apagado),
            ],
          ),
        ),
        if (aoTocar != null)
          TextButton(
            onPressed: aoTocar,
            child: Text(acao ?? CoreL10n.of(context).importarVer),
          ),
      ],
    ),
  );
}

/// Os primeiros nomes de uma lista, para a linha dizer de quem fala.
String primeirosNomes(Iterable<String> nomes) {
  final lista = nomes.toList();
  return lista.length <= 2 ? lista.join(', ') : '${lista.take(2).join(', ')}…';
}

/// Os arquivos que não entraram, cada um com o que fazer.
Future<void> mostrarArquivosComFalha(
  BuildContext context,
  String titulo,
  List<ArquivoComFalha> falhas,
) {
  final l10n = CoreL10n.of(context);
  return mostrarListaDaImportacao(context, titulo, <Widget>[
    for (final falha in falhas)
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(nomeDoArquivo(falha.nome), style: KentronType.bodyLg),
            if (falha.formatoRecusado)
              Text(l10n.importarFormatoRecusado, style: _apagado)
            else
              FraseDeErro(l10n.importarNaoAbriu, detalhe: falha.motivo),
          ],
        ),
      ),
  ]);
}

/// A folha que o “Ver” abre.
Future<void> mostrarListaDaImportacao(
  BuildContext context,
  String titulo,
  List<Widget> linhas,
) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (folha) => SafeArea(
    child: ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(folha).height * 0.7,
      ),
      child: ListView(
        key: const Key('importar-lista'),
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        children: <Widget>[
          Text(titulo, style: KentronType.titleMd),
          const SizedBox(height: 12),
          ...linhas,
        ],
      ),
    ),
  ),
);

/// Entrega um arquivo que o app criou: no computador, onde a pessoa escolher; no
/// celular, pela folha de compartilhar. `null` quando ela desiste.
Future<String?> entregarArquivo(
  String nome,
  List<int> bytes, {
  required String mimeType,
  required XTypeGroup tipo,
}) async {
  if (Platform.isMacOS || Platform.isLinux || Platform.isWindows) {
    final destino = await getSaveLocation(
      suggestedName: nome,
      acceptedTypeGroups: <XTypeGroup>[tipo],
    );
    if (destino == null) return null;
    await File(destino.path).writeAsBytes(bytes);
    return destino.path;
  }
  final pasta = Directory('${raizDoApp()}/exports')
    ..createSync(recursive: true);
  final arquivo = File('${pasta.path}/$nome');
  await arquivo.writeAsBytes(bytes);
  await SharePlus.instance.share(
    ShareParams(
      files: <XFile>[XFile(arquivo.path, mimeType: mimeType)],
      subject: nome,
    ),
  );
  return arquivo.path;
}
