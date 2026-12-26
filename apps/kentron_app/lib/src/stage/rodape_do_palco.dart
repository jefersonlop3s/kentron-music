import 'package:core_l10n/core_l10n.dart';
import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:kentron_app/src/design/kentron_widgets.dart';
import 'package:material_ui/material_ui.dart';

/// O rodapé do Palco, em uma linha: voltar, a banda e a próxima música pelo nome.
///
/// Os comandos da banda ficam escritos na tela larga. No celular vão para uma
/// folha, atrás de um botão, porque a fileira deles tomava o lugar da cifra
/// (E-016, F1.3).
class RodapeDoPalco extends StatelessWidget {
  const RodapeDoPalco({
    super.key,
    required this.cor,
    required this.navega,
    required this.anterior,
    required this.proxima,
    required this.tituloDaProxima,
    this.comandos = const <AcaoDaBarra>[],
    this.estado = const <Widget>[],
    this.faixa,
  });

  final Color cor;

  /// Há mais de uma música na lista.
  final bool navega;

  /// `null` na primeira e na última música.
  final VoidCallback? anterior;
  final VoidCallback? proxima;
  final String? tituloDaProxima;

  /// O que este aparelho pode fazer com a banda agora; vazio fora de evento. No
  /// celular, só a ação [AcaoDaBarra.fixa] fica à vista; as outras vão à folha.
  final List<AcaoDaBarra> comandos;

  /// Quem conduz e o que aconteceu com a condução.
  final List<Widget> estado;

  /// Um convite passageiro acima dos botões, como “Ana está no palco · Seguir”.
  final Widget? faixa;

  Future<void> _abrirComandos(
    BuildContext context,
    List<AcaoDaBarra> comandos,
  ) => showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (folha) => SafeArea(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            for (final linha in estado)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: linha,
              ),
            for (final comando in comandos)
              ListTile(
                key: comando.chave,
                leading: Icon(comando.icone, color: KentronColors.primary),
                title: Text(comando.nome),
                enabled: comando.fazer != null,
                onTap: () {
                  Navigator.of(folha).pop();
                  comando.fazer?.call();
                },
              ),
          ],
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = CoreL10n.of(context);
    final tela = MediaQuery.sizeOf(context);
    final larga = tela.width >= 600;
    // Com o aparelho deitado, cada ponto de altura é da cifra.
    final baixa = tela.height < 480;
    final lado = baixa ? 48.0 : 56.0;
    final folga = baixa ? 4.0 : 8.0;

    Widget quadrado({
      required Key chave,
      required IconData icone,
      required String nome,
      required VoidCallback? fazer,
    }) => IconButton.outlined(
      key: chave,
      tooltip: nome,
      onPressed: fazer,
      icon: Icon(icone),
      style: IconButton.styleFrom(
        foregroundColor: cor,
        minimumSize: Size.square(lado),
        fixedSize: Size.square(lado),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );

    final seguinte = FilledButton(
      key: const Key('palco-proxima'),
      onPressed: proxima,
      style: FilledButton.styleFrom(
        minimumSize: Size(0, lado),
        padding: EdgeInsets.fromLTRB(16, folga / 2, 8, folga / 2),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                if (proxima != null && tituloDaProxima != null)
                  Text(
                    l10n.stageUpNext,
                    style: const TextStyle(fontSize: 12, height: 1.3),
                  ),
                Text(
                  proxima == null
                      ? l10n.stageLastSong
                      : tituloDaProxima ?? l10n.stageNextSong,
                  key: const Key('leitura-proxima'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 16,
                    height: 1.25,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right),
        ],
      ),
    );

    final daBanda = larga
        ? Wrap(
            spacing: 6,
            runSpacing: 2,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              ...estado,
              for (final comando in comandos)
                TextButton(
                  key: comando.chave,
                  onPressed: comando.fazer,
                  child: Text(comando.nome),
                ),
            ],
          )
        : null;
    final naFolha = comandos.where((c) => !c.fixa).toList();

    return SafeArea(
      top: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          ?faixa,
          Padding(
            padding: EdgeInsets.all(folga),
            child: Row(
              spacing: 8,
              children: <Widget>[
                if (navega)
                  quadrado(
                    chave: const Key('palco-anterior'),
                    icone: Icons.chevron_left,
                    nome: l10n.stagePreviousSong,
                    fazer: anterior,
                  ),
                if (larga)
                  Expanded(child: daBanda!)
                else ...<Widget>[
                  if (naFolha.length == 1)
                    quadrado(
                      chave: naFolha.single.chave,
                      icone: naFolha.single.icone,
                      nome: naFolha.single.nome,
                      fazer: naFolha.single.fazer,
                    )
                  else if (naFolha.isNotEmpty)
                    quadrado(
                      chave: const Key('palco-banda'),
                      icone: Icons.hub_outlined,
                      nome: l10n.navBand,
                      fazer: () => _abrirComandos(context, naFolha),
                    ),
                  for (final comando in comandos.where((c) => c.fixa))
                    quadrado(
                      chave: comando.chave,
                      icone: comando.icone,
                      nome: comando.nome,
                      fazer: comando.fazer,
                    ),
                ],
                if (navega)
                  if (larga)
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 320),
                      child: seguinte,
                    )
                  else
                    Expanded(child: seguinte),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
