import 'package:core_l10n/core_l10n.dart';
import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:kentron_app/src/stage/cues_de_palco.dart';
import 'package:material_ui/material_ui.dart';

/// Quanto da tela uma folha do Palco pode cobrir (decisão do dono, 2026-12-25): a
/// estrofe em uso continua à vista.
const double parteDaFolhaDoPalco = .4;

/// Abre uma folha baixa por cima do Palco, sem escurecer a cifra. Tocar fora
/// fecha.
Future<T?> abrirFolhaDoPalco<T>(
  BuildContext context, {
  required WidgetBuilder builder,
}) => showModalBottomSheet<T>(
  context: context,
  isScrollControlled: true,
  barrierColor: Colors.transparent,
  constraints: BoxConstraints(
    maxWidth: 640,
    maxHeight: MediaQuery.sizeOf(context).height * parteDaFolhaDoPalco,
  ),
  builder: (folha) => SafeArea(
    top: false,
    minimum: const EdgeInsets.only(bottom: 8),
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Builder(builder: builder),
    ),
  ),
);

/// Os avisos rápidos de quem conduz: sete a um toque, e “Escrever…”.
class FolhaDeAvisos extends StatelessWidget {
  const FolhaDeAvisos({
    super.key,
    required this.resumo,
    required this.rotuloDoCue,
    required this.onCue,
    required this.onEscrever,
    required this.onQuem,
  });

  /// “3 de 4 acompanham”, atualizado enquanto a folha está aberta.
  final Widget resumo;
  final String Function(TipoDeCue) rotuloDoCue;
  final ValueChanged<TipoDeCue> onCue;
  final VoidCallback onEscrever;
  final VoidCallback onQuem;

  static const _icones = <TipoDeCue, IconData>{
    TipoDeCue.bandaCompleta: Icons.groups,
    TipoDeCue.repetirRefrao: Icons.repeat,
    TipoDeCue.soTeclado: Icons.piano,
    TipoDeCue.aCapella: Icons.mic,
    TipoDeCue.ponteDireta: Icons.redo,
    TipoDeCue.espontaneo: Icons.all_inclusive,
    TipoDeCue.corteSeco: Icons.content_cut,
  };

  @override
  Widget build(BuildContext context) {
    final l10n = CoreL10n.of(context);
    // Em tela baixa, três colunas, sem ícone, botões de 48 e “quem acompanha” na
    // nona casa, sem cabeçalho: uma estrofe de quatro linhas quebradas cabe acima
    // da folha.
    final baixa = MediaQuery.sizeOf(context).height < 700;
    final colunas = baixa ? 3 : 2;
    Widget botao(Key chave, IconData icone, String nome, VoidCallback fazer) {
      final estilo = OutlinedButton.styleFrom(
        foregroundColor: Theme.of(context).colorScheme.onSurface,
        minimumSize: Size.fromHeight(baixa ? 48 : 56),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      );
      final texto = Text(nome, textAlign: TextAlign.center);
      return baixa
          ? OutlinedButton(
              key: chave,
              onPressed: fazer,
              style: estilo,
              child: texto,
            )
          : OutlinedButton.icon(
              key: chave,
              onPressed: fazer,
              style: estilo,
              icon: Icon(icone, size: 20),
              label: texto,
            );
    }

    final quem = TextButton(
      key: const Key('avisos-quem'),
      onPressed: onQuem,
      style: TextButton.styleFrom(
        minimumSize: const Size.fromHeight(48),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      ),
      child: resumo,
    );
    final botoes = <Widget>[
      for (final tipo in TipoDeCue.values)
        botao(
          Key('cue-${tipo.codigo}'),
          _icones[tipo]!,
          rotuloDoCue(tipo),
          () => onCue(tipo),
        ),
      botao(
        const Key('sessao-talkback-enviar'),
        Icons.chat_outlined,
        l10n.stageWriteMessage,
        onEscrever,
      ),
      if (baixa) quem,
    ];
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: baixa ? l10n.stageAlertBand : null,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (!baixa)
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(l10n.stageAlertBand, style: KentronType.titleMd),
                ),
                Expanded(child: quem),
              ],
            ),
          for (var i = 0; i < botoes.length; i += colunas)
            Padding(
              padding: EdgeInsets.only(top: i == 0 ? 0 : 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 8,
                children: <Widget>[
                  for (var c = i; c < i + colunas; c++)
                    Expanded(
                      child: c < botoes.length
                          ? botoes[c]
                          : const SizedBox.shrink(),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
