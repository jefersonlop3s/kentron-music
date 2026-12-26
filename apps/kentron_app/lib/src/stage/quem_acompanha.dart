import 'package:core_l10n/core_l10n.dart';
import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:kentron_app/src/stage/banda_no_app.dart';
import 'package:kentron_app/src/stage/sessao_mesh.dart';
import 'package:material_ui/material_ui.dart';

/// Uma pessoa da banda vista por quem conduz. Sem [no], ela ainda não abriu o
/// palco.
typedef Acompanhante = ({String nome, NoDaSessao? no});

/// Quem deveria estar acompanhando: os outros membros da banda, com o nome deles.
/// Sem banda (só o transporte), vale quem respondeu.
List<Acompanhante> quemAcompanha(
  PublicadorDeSessao publicador,
  BandaDaTela? banda,
) {
  final nos = <String, NoDaSessao>{
    for (final no in publicador.nos) no.device: no,
  };
  if (banda == null || banda.papel == PapelNaBanda.nenhum) {
    return <Acompanhante>[
      for (final no in nos.values) (nome: no.device, no: no),
    ];
  }
  return <Acompanhante>[
    for (final membro in banda.membros)
      if (membro.chave != banda.minhaChave)
        (nome: membro.nome, no: nos[membro.chave]),
  ];
}

/// “3 de 4 acompanham”.
String resumoDeQuemAcompanha(CoreL10n l10n, List<Acompanhante> pessoas) =>
    l10n.stageFollowingOf(
      pessoas.where((p) => p.no?.presenca == PresencaNoPalco.naPagina).length,
      pessoas.length,
    );

/// “20 s”, “3 min”. Anda de cinco em cinco segundos: o que importa é a ordem de
/// grandeza, e a tela não se redesenha a cada segundo.
String tempoDeSilencio(Duration silencio) => silencio.inSeconds < 60
    ? '${silencio.inSeconds ~/ 5 * 5} s'
    : '${silencio.inMinutes} min';

/// A lista com nome e estado de cada pessoa.
class ListaDeQuemAcompanha extends StatelessWidget {
  const ListaDeQuemAcompanha({super.key, required this.pessoas});

  final List<Acompanhante> pessoas;

  @override
  Widget build(BuildContext context) {
    final l10n = CoreL10n.of(context);
    final cores = Theme.of(context).colorScheme;
    if (pessoas.isEmpty) return Text(l10n.stageNoMembers);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        for (final (:nome, :no) in pessoas)
          Builder(
            builder: (context) {
              final (estado, cor, icone) = switch (no?.presenca) {
                null => (
                  l10n.stageNotJoined,
                  KentronColors.onSurfaceVariant,
                  Icons.remove_circle_outline,
                ),
                PresencaNoPalco.naPagina => (
                  l10n.stageOnPage,
                  cores.primary,
                  Icons.check_circle,
                ),
                PresencaNoPalco.porContaPropria => (
                  l10n.stageOnMyOwn,
                  cores.secondary,
                  Icons.sync_disabled,
                ),
                PresencaNoPalco.semAMusica => (
                  l10n.stageMissingSong,
                  cores.secondary,
                  Icons.music_off,
                ),
                PresencaNoPalco.semSinal => (
                  l10n.stageNoSignal(tempoDeSilencio(no!.silencio)),
                  cores.error,
                  Icons.wifi_off,
                ),
              };
              return MergeSemantics(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    spacing: 12,
                    children: <Widget>[
                      Icon(icone, color: cor, size: 20),
                      Expanded(
                        child: Text(
                          nome,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                      Flexible(
                        child: Text(
                          estado,
                          textAlign: TextAlign.end,
                          style: TextStyle(color: cor, fontSize: 14),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
      ],
    );
  }
}
