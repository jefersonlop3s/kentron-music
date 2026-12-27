import 'dart:convert';

import 'package:core_l10n/core_l10n.dart';
import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/biblioteca_dir.dart';
import 'package:kentron_app/src/stage/erro_do_nucleo.dart';
import 'package:kentron_app/src/stage/resultado_da_importacao.dart';

/// A partitura da banda de uma gravação separada (ADR-0074).
typedef GerarPartituraDaBanda =
    Future<PartituraDaBanda> Function(String caminho, String compasso);

/// Entrega o MusicXML à pessoa.
typedef EntregarPartitura = Future<void> Function(String nome, List<int> bytes);

Future<PartituraDaBanda> gerarPartituraDaBandaNaBiblioteca(
  String caminho,
  String compasso,
) => partituraDaBanda(
  baseDir: bibliotecaDir(),
  caminho: caminho,
  compasso: compasso,
);

Future<void> entregarPartitura(String nome, List<int> bytes) => entregarArquivo(
  nome,
  bytes,
  mimeType: 'application/vnd.recordare.musicxml+xml',
  tipo: const XTypeGroup(label: 'MusicXML', extensions: <String>['musicxml']),
);

/// Gera a partitura de voz, guitarra, solo, arranjo, harmonia, baixo e bateria
/// e a entrega como arquivo, para abrir num editor de partituras.
class BotaoPartituraDaBanda extends StatefulWidget {
  const BotaoPartituraDaBanda({
    super.key,
    required this.caminho,
    required this.titulo,
    this.gerar = gerarPartituraDaBandaNaBiblioteca,
    this.entregar = entregarPartitura,
  });

  final String caminho;
  final String titulo;
  final GerarPartituraDaBanda gerar;
  final EntregarPartitura entregar;

  @override
  State<BotaoPartituraDaBanda> createState() => _BotaoPartituraDaBandaState();
}

class _BotaoPartituraDaBandaState extends State<BotaoPartituraDaBanda> {
  bool _montando = false;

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
      var partitura = await widget.gerar(widget.caminho, '');
      if (partitura.compassoIncerto) {
        if (!mounted) return;
        final compasso = await _perguntarCompasso(l10n);
        if (compasso == null) return;
        partitura = await widget.gerar(widget.caminho, compasso);
      }
      if (partitura.faltaOLeitor) {
        mensageiro.showSnackBar(
          SnackBar(content: Text(l10n.partituraBandaSemLeitor)),
        );
        return;
      }
      final nome = widget.titulo.replaceAll(RegExp(r'[\\/:*?"<>|]'), '-');
      await widget.entregar('$nome.musicxml', utf8.encode(partitura.musicxml));
    } on Object catch (erro) {
      avisarErro(mensageiro, l10n.partituraBandaFalhou, erro);
    } finally {
      if (mounted) setState(() => _montando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = CoreL10n.of(context);
    return OutlinedButton.icon(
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
  }
}
