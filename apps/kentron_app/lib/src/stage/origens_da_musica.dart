import 'package:core_l10n/core_l10n.dart';
import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:material_ui/material_ui.dart';

/// De onde vem uma música, na ordem em que se usa (E-016 F2.1 e F2.2). O áudio
/// abre a lista por decisão do dono (2026-12-25).
enum OrigemDaMusica { audio, copiada, arquivo, pasta, planilha, casar, link }

/// As origens, ditas pelo que a pessoa tem em mãos, não pelo formato. É a mesma
/// lista no “Adicionar” e na Biblioteca vazia.
class ListaDeOrigens extends StatelessWidget {
  const ListaDeOrigens({super.key, required this.aoEscolher});

  final ValueChanged<OrigemDaMusica> aoEscolher;

  @override
  Widget build(BuildContext context) {
    final l10n = CoreL10n.of(context);
    // O fundo é transparente para a lista servir na folha e na tela.
    return Material(
      type: MaterialType.transparency,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
            child: Text(l10n.origemPergunta, style: KentronType.titleLg),
          ),
          for (final (origem, icone, nome, ajuda)
              in <(OrigemDaMusica, IconData, String, String)>[
                (
                  OrigemDaMusica.audio,
                  Icons.audio_file_outlined,
                  l10n.origemAudio,
                  l10n.origemAudioAjuda,
                ),
                (
                  OrigemDaMusica.copiada,
                  Icons.content_paste,
                  l10n.origemCopiada,
                  l10n.origemCopiadaAjuda,
                ),
                (
                  OrigemDaMusica.arquivo,
                  Icons.description_outlined,
                  l10n.origemArquivo,
                  l10n.origemArquivoAjuda,
                ),
                (
                  OrigemDaMusica.pasta,
                  Icons.folder_outlined,
                  l10n.origemPasta,
                  l10n.origemPastaAjuda,
                ),
                (
                  OrigemDaMusica.planilha,
                  Icons.table_chart_outlined,
                  l10n.origemPlanilha,
                  l10n.origemPlanilhaAjuda,
                ),
                (
                  OrigemDaMusica.casar,
                  Icons.library_music_outlined,
                  l10n.origemCasar,
                  l10n.origemCasarAjuda,
                ),
                (
                  OrigemDaMusica.link,
                  Icons.link,
                  l10n.origemLink,
                  l10n.origemLinkAjuda,
                ),
              ])
            ListTile(
              key: Key('origem-${origem.name}'),
              leading: Icon(icone, color: KentronColors.primary),
              title: Text(nome),
              subtitle: Text(ajuda),
              onTap: () => aoEscolher(origem),
            ),
        ],
      ),
    );
  }
}

/// Pergunta a origem numa folha; `null` se a pessoa fechou sem escolher.
Future<OrigemDaMusica?> perguntarOrigemDaMusica(BuildContext context) =>
    showModalBottomSheet<OrigemDaMusica>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      constraints: const BoxConstraints(maxWidth: 560),
      builder: (folha) => SingleChildScrollView(
        padding: const EdgeInsets.only(bottom: 16),
        child: ListaDeOrigens(
          aoEscolher: (origem) => Navigator.of(folha).pop(origem),
        ),
      ),
    );
