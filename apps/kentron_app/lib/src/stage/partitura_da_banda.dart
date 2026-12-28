import 'package:core_l10n/core_l10n.dart';
import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/rust/partitura_da_obra.dart';
import 'package:kentron_app/src/stage/abrir_em_outro_programa.dart';
import 'package:kentron_app/src/stage/biblioteca_dir.dart';
import 'package:kentron_app/src/stage/erro_do_nucleo.dart';
import 'package:kentron_app/src/stage/partitura_page.dart';
import 'package:kentron_app/src/stage/resultado_da_importacao.dart';

/// A partitura da banda de uma gravação separada (ADR-0074).
typedef GerarPartituraDaBanda =
    Future<PartituraDaBanda> Function(
      String caminho,
      String compasso,
      String titulo,
    );

/// Entrega o MusicXML à pessoa.
typedef EntregarPartitura = Future<void> Function(String nome, List<int> bytes);

Future<PartituraDaBanda> gerarPartituraDaBandaNaBiblioteca(
  String caminho,
  String compasso,
  String titulo,
) => partituraDaBanda(
  baseDir: bibliotecaDir(),
  caminho: caminho,
  compasso: compasso,
  titulo: titulo,
);

const _tipoMusicXml = 'application/vnd.recordare.musicxml+xml';

/// Abre a partitura num programa do aparelho; `false` quando não há um.
typedef AbrirPartituraFora =
    Future<bool> Function(String nome, List<int> bytes);

Future<bool> abrirPartituraFora(String nome, List<int> bytes) =>
    abrirEmOutroPrograma(nome, bytes, mimeType: _tipoMusicXml);

Future<void> entregarPartitura(String nome, List<int> bytes) => entregarArquivo(
  nome,
  bytes,
  mimeType: _tipoMusicXml,
  tipo: const XTypeGroup(label: 'MusicXML', extensions: <String>['musicxml']),
);

/// A partitura guardada com a música (ADR-0074).
typedef GuardarPartitura = Future<void> Function(String id, String musicxml);

Future<void> guardarPartituraNaBiblioteca(String id, String musicxml) =>
    guardarPartituraDaObra(
      baseDir: bibliotecaDir(),
      id: id,
      musicxml: musicxml,
    );

/// Gera a partitura de voz, guitarra, solo, arranjo, harmonia, baixo e bateria,
/// guarda com a música e a abre.
class BotaoPartituraDaBanda extends StatefulWidget {
  const BotaoPartituraDaBanda({
    super.key,
    required this.caminho,
    required this.titulo,
    required this.idDaMusica,
    this.gerar = gerarPartituraDaBandaNaBiblioteca,
    this.guardar = guardarPartituraNaBiblioteca,
    this.entregar = entregarPartitura,
    this.ler = lerPartituraNaBiblioteca,
  });

  final String caminho;
  final String titulo;
  final GerarPartituraDaBanda gerar;
  final GuardarPartitura guardar;
  final EntregarPartitura entregar;
  final LerPartitura ler;

  /// A música da biblioteca que recebe a partitura, guardando a gravação nela
  /// quando ainda não está; `null` quando não há música.
  final Future<String?> Function() idDaMusica;

  @override
  State<BotaoPartituraDaBanda> createState() => _BotaoPartituraDaBandaState();
}

class _BotaoPartituraDaBandaState extends State<BotaoPartituraDaBanda> {
  bool _montando = false;

  /// A música que já tem partitura, depois de gerada nesta tela.
  String? _idComPartitura;

  Future<void> _abrir(String id) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => PartituraPage(
        id: id,
        titulo: widget.titulo,
        ler: widget.ler,
        entregar: widget.entregar,
      ),
    ),
  );

  Future<String?> _perguntarCompasso(CoreL10n l10n) => showDialog<String>(
    context: context,
    builder: (contexto) => SimpleDialog(
      title: Text(l10n.partituraBandaCompasso),
      children: <Widget>[
        for (final compasso in const <String>['4/4', '3/4', '6/8', '2/4'])
          SimpleDialogOption(
            key: Key('partitura-banda-compasso-$compasso'),
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
            onPressed: () => Navigator.of(contexto).pop(compasso),
            child: Text(compasso),
          ),
      ],
    ),
  );

  Future<void> _gerar() async {
    final l10n = CoreL10n.of(context);
    final mensageiro = ScaffoldMessenger.of(context);
    setState(() => _montando = true);
    try {
      var partitura = await widget.gerar(widget.caminho, '', widget.titulo);
      if (partitura.compassoIncerto) {
        if (!mounted) return;
        final compasso = await _perguntarCompasso(l10n);
        if (compasso == null) return;
        partitura = await widget.gerar(widget.caminho, compasso, widget.titulo);
      }
      if (partitura.faltaOLeitor) {
        mensageiro.showSnackBar(
          SnackBar(content: Text(l10n.partituraBandaSemLeitor)),
        );
        return;
      }
      final id = await widget.idDaMusica();
      if (id == null) throw StateError('sem música na biblioteca');
      await widget.guardar(id, partitura.musicxml);
      if (!mounted) return;
      setState(() => _idComPartitura = id);
      await _abrir(id);
    } on Object catch (erro) {
      avisarErro(mensageiro, l10n.partituraBandaFalhou, erro);
    } finally {
      if (mounted) setState(() => _montando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = CoreL10n.of(context);
    final gerar = OutlinedButton.icon(
      key: const Key('audio-import-partitura-banda'),
      onPressed: _montando ? null : _gerar,
      icon: _montando
          ? const SizedBox.square(
              dimension: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(Icons.library_music_outlined, size: 18),
      label: Text(
        _montando ? l10n.partituraBandaMontando : l10n.partituraBandaGerar,
      ),
    );
    final id = _idComPartitura;
    if (id == null) return gerar;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: <Widget>[
        OutlinedButton.icon(
          key: const Key('audio-import-ver-partitura'),
          onPressed: () => _abrir(id),
          icon: const Icon(Icons.library_music_outlined, size: 18),
          label: Text(l10n.partituraVer),
        ),
        gerar,
      ],
    );
  }
}
