import 'package:core_l10n/core_l10n.dart';
import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

/// Onde ouvir a obra — e a resposta para quem **não** tem o áudio nem os stems.
///
/// O desenho (2026-12-10): a obra carrega os links do "áudio equivalente"
/// (`audio_youtube`, `audio_deezer`, `audio_spotify`). Quando o link existe, ele é
/// usada **exato** — evita cair no cover ou na versão ao vivo. Quando não existe,
/// a busca por `título + artista` é o caminho, e ela sempre existe.
///
/// **YouTube por link apenas** (decisão do dono): não há OAuth do YouTube agora.
/// Spotify e Deezer terão OAuth (playlist na conta do usuário) quando o app
/// estiver registrado; a resolução de link é a mesma nos dois casos.
class LinksDeAudio {
  const LinksDeAudio({
    required this.youtube,
    required this.deezer,
    required this.spotify,
    required this.exato,
  });

  final String youtube;
  final String deezer;
  final String spotify;

  /// `true` quando ao menos uma plataforma veio do **metadado da obra** (link
  /// exato), e não de busca.
  final bool exato;
}

/// Chaves do metadado da obra (as mesmas do ChordPro e do MusicXML).
const String chaveYoutube = 'audio_youtube';
const String chaveDeezer = 'audio_deezer';
const String chaveSpotify = 'audio_spotify';

/// Consulta da busca: título + artista, sem espaços sobrando.
String consultaDeBusca(String titulo, String? artista) {
  final partes = <String>[
    titulo.trim(),
    if ((artista ?? '').trim().isNotEmpty) artista!.trim(),
  ];
  return partes.where((p) => p.isNotEmpty).join(' ');
}

/// Resolve os três links. O exato ganha; a busca é o plano B — e nunca falha.
LinksDeAudio resolverLinks({
  required String titulo,
  String? artista,
  Map<String, String>? metadados,
}) {
  final meta = metadados ?? const <String, String>{};
  final consulta = consultaDeBusca(titulo, artista);
  final codificada = Uri.encodeQueryComponent(consulta);

  String exatoOu(String chave, String busca) {
    final link = (meta[chave] ?? '').trim();
    return link.isEmpty ? busca : link;
  }

  final youtube = exatoOu(
    chaveYoutube,
    'https://www.youtube.com/results?search_query=$codificada',
  );
  final deezer = exatoOu(
    chaveDeezer,
    'https://www.deezer.com/search/$codificada',
  );
  final spotify = exatoOu(
    chaveSpotify,
    'https://open.spotify.com/search/$codificada',
  );
  final exato = <String>[
    chaveYoutube,
    chaveDeezer,
    chaveSpotify,
  ].any((c) => (meta[c] ?? '').trim().isNotEmpty);

  return LinksDeAudio(
    youtube: youtube,
    deezer: deezer,
    spotify: spotify,
    exato: exato,
  );
}

// ── A escolha de onde ouvir (UI) ──────────────────────────────────────────

/// Os `audio_*` do núcleo no formato de metadado que [resolverLinks] entende.
Map<String, String> metadadosDosLinks(LinksDaObra links) => <String, String>{
  if ((links.youtube ?? '').trim().isNotEmpty)
    chaveYoutube: links.youtube!.trim(),
  if ((links.deezer ?? '').trim().isNotEmpty) chaveDeezer: links.deezer!.trim(),
  if ((links.spotify ?? '').trim().isNotEmpty)
    chaveSpotify: links.spotify!.trim(),
};

/// Como o link é aberto. Injetável para o teste não depender de canal de
/// plataforma (o app real abre no app oficial).
typedef AbrirUrl = Future<bool> Function(Uri url);

/// Abre o link **fora** do app: app oficial no celular, navegador no desktop.
Future<bool> abrirUrlExterna(Uri url) =>
    launchUrl(url, mode: LaunchMode.externalApplication);

/// Mostra as três plataformas e abre a escolhida.
///
/// O link **exato da obra** ganha; sem ele, a linha mostra que é
/// [CoreL10n.ouvirBusca] — o usuário sabe se está abrindo a faixa certa ou uma
/// busca. Abrir é só redirecionar: nenhuma API, nenhuma conta (decisão do dono,
/// 2026-12-10).
Future<void> escolherOndeOuvir(
  BuildContext context, {
  required String titulo,
  String? artista,
  LinksDaObra? links,
  AbrirUrl abrir = abrirUrlExterna,
}) async {
  final l10n = CoreL10n.of(context);
  final mensageiro = ScaffoldMessenger.of(context);
  final resolved = resolverLinks(
    titulo: titulo,
    artista: artista,
    metadados: links == null ? null : metadadosDosLinks(links),
  );
  final exatoYoutube = (links?.youtube ?? '').trim().isNotEmpty;
  final exatoDeezer = (links?.deezer ?? '').trim().isNotEmpty;
  final exatoSpotify = (links?.spotify ?? '').trim().isNotEmpty;

  Future<void> abrirEscolhido(BuildContext folha, String url) async {
    Navigator.of(folha).pop();
    final abriu = await abrir(Uri.parse(url));
    if (!abriu) {
      mensageiro.showSnackBar(SnackBar(content: Text(l10n.ouvirAbrirFalhou)));
    }
  }

  await showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (folha) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          ListTile(
            title: Text(l10n.ouvirTitulo, style: KentronType.titleMd),
            subtitle: Text(
              titulo,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          _OpcaoDeAudio(
            icone: Icons.smart_display_outlined,
            nome: l10n.ouvirYoutube,
            detalhe: exatoYoutube ? l10n.ouvirExato : l10n.ouvirBusca,
            aoTocar: () => abrirEscolhido(folha, resolved.youtube),
          ),
          _OpcaoDeAudio(
            icone: Icons.graphic_eq,
            nome: l10n.ouvirDeezer,
            detalhe: exatoDeezer ? l10n.ouvirExato : l10n.ouvirBusca,
            aoTocar: () => abrirEscolhido(folha, resolved.deezer),
          ),
          _OpcaoDeAudio(
            icone: Icons.headphones_outlined,
            nome: l10n.ouvirSpotify,
            detalhe: exatoSpotify ? l10n.ouvirExato : l10n.ouvirBusca,
            aoTocar: () => abrirEscolhido(folha, resolved.spotify),
          ),
        ],
      ),
    ),
  );
}

class _OpcaoDeAudio extends StatelessWidget {
  const _OpcaoDeAudio({
    required this.icone,
    required this.nome,
    required this.detalhe,
    required this.aoTocar,
  });

  final IconData icone;
  final String nome;
  final String detalhe;
  final VoidCallback aoTocar;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icone, color: KentronColors.primary),
      title: Text(nome),
      subtitle: Text(detalhe),
      trailing: const Icon(Icons.open_in_new, size: 18),
      onTap: aoTocar,
    );
  }
}
