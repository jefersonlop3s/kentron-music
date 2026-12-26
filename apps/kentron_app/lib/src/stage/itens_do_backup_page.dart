import 'package:core_l10n/core_l10n.dart';
import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:kentron_app/src/design/kentron_widgets.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/backup_selecao.dart';
import 'package:material_ui/material_ui.dart';

/// Escolher, uma a uma, as músicas, os eventos e as gravações do backup. É
/// opcional: o caminho curto são as três chaves da tela de Backup.
///
/// Mexe direto em [marcados]; voltar já deixa valendo.
class ItensDoBackupPage extends StatefulWidget {
  const ItensDoBackupPage({
    super.key,
    required this.itens,
    required this.marcados,
  });

  final List<ItemDeBackupVisto> itens;
  final Set<String> marcados;

  @override
  State<ItensDoBackupPage> createState() => _ItensDoBackupPageState();
}

class _ItensDoBackupPageState extends State<ItensDoBackupPage> {
  /// Título de categoria (`String`) ou item, na ordem da tela.
  late final List<Object> _linhas = <Object>[
    for (final categoria in categoriasDoBackup)
      if (widget.itens.any((i) => i.categoria == categoria)) ...<Object>[
        categoria,
        ...widget.itens.where((i) => i.categoria == categoria),
      ],
  ];

  @override
  Widget build(BuildContext context) {
    final l10n = CoreL10n.of(context);
    return Scaffold(
      appBar: KentronAppBar(titulo: l10n.backupItemPorItem),
      body: ListView.builder(
        padding: const EdgeInsets.only(bottom: 24),
        itemCount: _linhas.length,
        itemBuilder: (context, i) => switch (_linhas[i]) {
          final ItemDeBackupVisto item => CheckboxListTile(
            key: Key('backup-item-${item.caminho}'),
            controlAffinity: ListTileControlAffinity.leading,
            value: widget.marcados.contains(item.caminho),
            onChanged: (marcado) => setState(
              () => marcado ?? false
                  ? widget.marcados.add(item.caminho)
                  : widget.marcados.remove(item.caminho),
            ),
            title: Text(item.nome, style: KentronType.bodyMd),
            // O peso só ajuda a decidir no que pesa.
            subtitle:
                item.categoria == categoriaStem ||
                    item.categoria == categoriaAudio
                ? Text(formatarBytes(item.bytes))
                : null,
          ),
          final Object categoria => Padding(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 4),
            child: Text(
              rotuloDaCategoria(l10n, '$categoria'),
              style: KentronType.labelMd,
            ),
          ),
        },
      ),
    );
  }
}
