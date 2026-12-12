import 'package:core_l10n/core_l10n.dart';
import 'package:file_selector/file_selector.dart';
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
  Future<void> Function()? aoEditar,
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
      // Rolável: com a opção de editar são quatro linhas, e a folha não pode
      // estourar em tela baixa (medido no teste, 2026-12-12).
      child: SingleChildScrollView(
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
            if (aoEditar != null)
              ListTile(
                leading: const Icon(
                  Icons.edit_outlined,
                  color: KentronColors.primary,
                ),
                title: Text(l10n.ouvirEditarLinks),
                onTap: () {
                  Navigator.of(folha).pop();
                  aoEditar();
                },
              ),
          ],
        ),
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

// ── Edição dos links (UI) ─────────────────────────────────────────────────

/// Os três campos preenchidos na edição — o que a tela devolve.
typedef LinksEditados = ({String youtube, String deezer, String spotify});

/// Abre a **edição** dos links da obra; `null` quando o usuário cancela.
///
/// [lerDoArquivo] aparece como "Ler do arquivo de áudio": lê o ID3v2 do arquivo
/// do usuário (`WOAS`/`WOAF`) e preenche o que encontrar. Ler nunca grava no
/// arquivo — o Kentron não reescreve mídia do usuário em silêncio.
Future<LinksEditados?> editarLinksDeAudio(
  BuildContext context, {
  required LinksDaObra? atuais,
  Future<LinksDaObra?> Function()? lerDoArquivo,
}) {
  final l10n = CoreL10n.of(context);
  final mensageiro = ScaffoldMessenger.of(context);
  return showDialog<LinksEditados>(
    context: context,
    builder: (dialogo) => _DialogoDeLinks(
      atuais: atuais,
      lerDoArquivo: lerDoArquivo,
      l10n: l10n,
      mensageiro: mensageiro,
    ),
  );
}

/// O diálogo em si: dono dos `TextEditingController`s (o pai não pode descartá-los
/// antes da animação de saída — foi o defeito medido no teste de 2026-12-12).
class _DialogoDeLinks extends StatefulWidget {
  const _DialogoDeLinks({
    required this.atuais,
    required this.lerDoArquivo,
    required this.l10n,
    required this.mensageiro,
  });

  final LinksDaObra? atuais;
  final Future<LinksDaObra?> Function()? lerDoArquivo;
  final CoreL10n l10n;
  final ScaffoldMessengerState mensageiro;

  @override
  State<_DialogoDeLinks> createState() => _DialogoDeLinksState();
}

class _DialogoDeLinksState extends State<_DialogoDeLinks> {
  late final TextEditingController _youtube = TextEditingController(
    text: widget.atuais?.youtube ?? '',
  );
  late final TextEditingController _deezer = TextEditingController(
    text: widget.atuais?.deezer ?? '',
  );
  late final TextEditingController _spotify = TextEditingController(
    text: widget.atuais?.spotify ?? '',
  );

  @override
  void dispose() {
    _youtube.dispose();
    _deezer.dispose();
    _spotify.dispose();
    super.dispose();
  }

  Future<void> _lerDoArquivo() async {
    final leitor = widget.lerDoArquivo;
    if (leitor == null) return;
    final doArquivo = await leitor();
    if (!mounted || doArquivo == null) return;
    setState(() {
      if ((doArquivo.youtube ?? '').trim().isNotEmpty) {
        _youtube.text = doArquivo.youtube!;
      }
      if ((doArquivo.deezer ?? '').trim().isNotEmpty) {
        _deezer.text = doArquivo.deezer!;
      }
      if ((doArquivo.spotify ?? '').trim().isNotEmpty) {
        _spotify.text = doArquivo.spotify!;
      }
    });
    final achou = <String>[
      doArquivo.youtube ?? '',
      doArquivo.deezer ?? '',
      doArquivo.spotify ?? '',
    ].any((link) => link.trim().isNotEmpty);
    if (!achou) {
      widget.mensageiro.showSnackBar(
        SnackBar(content: Text(widget.l10n.linksNenhumNoArquivo)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = widget.l10n;
    return AlertDialog(
      title: Text(l10n.linksTitulo),
      content: SizedBox(
        width: double.maxFinite,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                l10n.linksAjuda,
                style: KentronType.bodyMd.copyWith(
                  color: KentronColors.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _youtube,
                keyboardType: TextInputType.url,
                decoration: InputDecoration(
                  labelText: l10n.ouvirYoutube,
                  hintText: 'https://youtu.be/...',
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _deezer,
                keyboardType: TextInputType.url,
                decoration: InputDecoration(
                  labelText: l10n.ouvirDeezer,
                  hintText: 'https://www.deezer.com/track/...',
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _spotify,
                keyboardType: TextInputType.url,
                decoration: InputDecoration(
                  labelText: l10n.ouvirSpotify,
                  hintText: 'https://open.spotify.com/track/...',
                ),
              ),
              if (widget.lerDoArquivo != null) ...<Widget>[
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: _lerDoArquivo,
                    icon: const Icon(Icons.audio_file_outlined, size: 18),
                    label: Text(l10n.linksLerDoArquivo),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.comumCancelar),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop((
            youtube: _youtube.text.trim(),
            deezer: _deezer.text.trim(),
            spotify: _spotify.text.trim(),
          )),
          child: Text(l10n.comumSalvar),
        ),
      ],
    );
  }
}

/// Abre o seletor do **arquivo de áudio** para ler o ID3. Injetável no teste.
Future<String?> escolherArquivoDeAudio() async {
  final arquivo = await openFile(
    acceptedTypeGroups: <XTypeGroup>[
      const XTypeGroup(
        label: 'Áudio',
        extensions: <String>['mp3', 'm4a', 'aac', 'flac', 'ogg', 'wav'],
      ),
    ],
  );
  return arquivo?.path;
}
