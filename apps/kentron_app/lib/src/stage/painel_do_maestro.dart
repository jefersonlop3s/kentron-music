import 'package:core_l10n/core_l10n.dart';
import 'package:flutter/services.dart';
import 'package:kentron_app/src/stage/cues_de_palco.dart';
import 'package:kentron_app/src/stage/sessao_mesh.dart';
import 'package:material_ui/material_ui.dart';

/// A partir desta largura o leitor de quem publica a sessão se divide.
const double larguraDaDivisaoDoMaestro = 900;

/// O lado do maestro na tela dividida: os cues a um toque (ou pelas teclas
/// 1–7) e o talkback escrito sem abrir diálogo. A cifra fica ao lado, nunca
/// abaixo disto (decisão da revisão F8.1).
class PainelDoMaestro extends StatefulWidget {
  const PainelDoMaestro({
    super.key,
    required this.cor,
    required this.estado,
    required this.rotuloDoCue,
    required this.onCue,
    required this.onTalkback,
  });

  final Color cor;

  /// Quem conduz, quantos estão em sync, o cue ativo: montado pelo leitor.
  final List<Widget> estado;
  final String Function(TipoDeCue) rotuloDoCue;
  final ValueChanged<TipoDeCue> onCue;

  /// Recebe o texto já normalizado.
  final ValueChanged<String> onTalkback;

  @override
  State<PainelDoMaestro> createState() => _PainelDoMaestroState();
}

class _PainelDoMaestroState extends State<PainelDoMaestro> {
  static const _teclas = <List<LogicalKeyboardKey>>[
    [LogicalKeyboardKey.digit1, LogicalKeyboardKey.numpad1],
    [LogicalKeyboardKey.digit2, LogicalKeyboardKey.numpad2],
    [LogicalKeyboardKey.digit3, LogicalKeyboardKey.numpad3],
    [LogicalKeyboardKey.digit4, LogicalKeyboardKey.numpad4],
    [LogicalKeyboardKey.digit5, LogicalKeyboardKey.numpad5],
    [LogicalKeyboardKey.digit6, LogicalKeyboardKey.numpad6],
    [LogicalKeyboardKey.digit7, LogicalKeyboardKey.numpad7],
  ];

  final TextEditingController _texto = TextEditingController();

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_aoTeclar);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_aoTeclar);
    _texto.dispose();
    super.dispose();
  }

  /// O atalho vale só com o leitor na frente e sem campo de texto em foco:
  /// número digitado numa mensagem não pode virar cue para a banda.
  bool _aoTeclar(KeyEvent evento) {
    if (evento is! KeyDownEvent || !mounted) return false;
    final teclado = HardwareKeyboard.instance;
    if (teclado.isControlPressed ||
        teclado.isMetaPressed ||
        teclado.isAltPressed) {
      return false;
    }
    if (ModalRoute.of(context)?.isCurrent == false) return false;
    final foco = FocusManager.instance.primaryFocus?.context;
    if (foco?.findAncestorStateOfType<EditableTextState>() != null) {
      return false;
    }
    final indice = _teclas.indexWhere(
      (teclas) => teclas.contains(evento.logicalKey),
    );
    if (indice < 0 || indice >= TipoDeCue.values.length) return false;
    widget.onCue(TipoDeCue.values[indice]);
    return true;
  }

  void _enviar() {
    final texto = normalizarTalkback(_texto.text);
    if (texto == null) return;
    widget.onTalkback(texto);
    setState(_texto.clear);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = CoreL10n.of(context);
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          ...widget.estado,
          const SizedBox(height: 16),
          for (final (indice, tipo) in TipoDeCue.values.indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: OutlinedButton(
                key: Key('cue-${tipo.codigo}'),
                onPressed: () => widget.onCue(tipo),
                style: OutlinedButton.styleFrom(
                  foregroundColor: widget.cor,
                  alignment: Alignment.centerLeft,
                  minimumSize: const Size.fromHeight(48),
                ),
                child: Text('${indice + 1} · ${widget.rotuloDoCue(tipo)}'),
              ),
            ),
          const SizedBox(height: 8),
          Row(
            children: <Widget>[
              Expanded(
                child: TextField(
                  key: const Key('talkback-texto'),
                  controller: _texto,
                  maxLength: textoMaximoDeTalkback,
                  style: TextStyle(color: widget.cor),
                  decoration: InputDecoration(
                    labelText: l10n.sessaoTalkback,
                    hintText: l10n.sessaoTalkbackDica,
                    counterText: '',
                  ),
                  textInputAction: TextInputAction.send,
                  onChanged: (_) => setState(() {}),
                  onSubmitted: (_) => _enviar(),
                ),
              ),
              IconButton(
                key: const Key('talkback-enviar'),
                tooltip: l10n.sessaoTalkbackEnviar,
                color: widget.cor,
                onPressed: normalizarTalkback(_texto.text) == null
                    ? null
                    : _enviar,
                icon: const Icon(Icons.send),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
