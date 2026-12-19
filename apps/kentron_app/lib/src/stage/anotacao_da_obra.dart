import 'dart:async';

import 'package:core_l10n/core_l10n.dart';
import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:kentron_app/src/rust/anotacao.dart';
import 'package:material_ui/material_ui.dart';

/// O teto da anotação, em **pontos de código** (como o Rust conta; `String.length`
/// contaria unidades UTF-16 e discordaria dele em emoji). ADR-0060, decisão 2.
const int limiteDaAnotacao = 20000;

/// Lê a anotação da obra (default: a ponte; os testes injetam um dublê).
typedef LerAnotacao =
    Future<AnotacaoDaObra> Function({
      required String baseDir,
      required String id,
    });

/// Grava a anotação da obra (default: a ponte; os testes injetam um dublê).
typedef SalvarAnotacao =
    Future<void> Function({
      required String baseDir,
      required String id,
      required String texto,
    });

enum _Estado {
  carregando,
  salvando,
  salvo,
  naoSalvo,
  longaDemais,
  ilegivel,
}

/// O cartão **"Minhas anotações"** do Estudo (ADR-0060): um texto livre por obra,
/// só neste aparelho. Grava sozinho, com atraso curto depois da última
/// digitação, ao ir para segundo plano e ao sair da tela. Não há botão de salvar.
///
/// Texto **acima do limite não é gravado nem cortado**: a tela diz quanto passou.
/// Falha de gravação avisa e **mantém o texto na sessão**. Se a leitura falhar
/// (versão mais nova do formato, disco), o campo fica **travado**: escrever por
/// cima do que não se conseguiu ler seria perder a anotação.
class AnotacaoDaObraCard extends StatefulWidget {
  const AnotacaoDaObraCard({
    super.key,
    required this.obraId,
    required this.baseDir,
    required this.ler,
    required this.salvar,
    this.atraso = const Duration(milliseconds: 800),
  });

  final String obraId;
  final String baseDir;
  final LerAnotacao ler;
  final SalvarAnotacao salvar;

  /// Quanto esperar depois da última digitação antes de gravar.
  final Duration atraso;

  @override
  State<AnotacaoDaObraCard> createState() => _AnotacaoDaObraCardState();
}

class _AnotacaoDaObraCardState extends State<AnotacaoDaObraCard>
    with WidgetsBindingObserver {
  final TextEditingController _controle = TextEditingController();
  Timer? _timer;
  _Estado _estado = _Estado.carregando;
  bool _aberto = false;
  bool _arquivoIlegivel = false;
  bool _gravando = false;
  bool _regravar = false;
  String _gravado = '';
  int _tamanho = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_carregar());
  }

  Future<void> _carregar() async {
    try {
      final anotacao = await widget.ler(
        baseDir: widget.baseDir,
        id: widget.obraId,
      );
      if (!mounted) return;
      setState(() {
        _controle.text = anotacao.texto;
        _gravado = anotacao.texto;
        _tamanho = anotacao.texto.runes.length;
        _arquivoIlegivel = anotacao.arquivoIlegivel;
        _aberto = anotacao.texto.isNotEmpty || anotacao.arquivoIlegivel;
        _estado = _Estado.salvo;
      });
    } on Object {
      if (!mounted) return;
      setState(() {
        _aberto = true;
        _estado = _Estado.ilegivel;
      });
    }
  }

  bool get _travado =>
      _estado == _Estado.ilegivel || _estado == _Estado.carregando;

  void _mudou(String texto) {
    _timer?.cancel();
    final tamanho = texto.runes.length;
    if (tamanho > limiteDaAnotacao) {
      setState(() {
        _tamanho = tamanho;
        _estado = _Estado.longaDemais;
      });
      return;
    }
    final sujo = texto != _gravado;
    setState(() {
      _tamanho = tamanho;
      _estado = sujo ? _Estado.salvando : _Estado.salvo;
    });
    if (sujo) _timer = Timer(widget.atraso, _gravar);
  }

  Future<void> _gravar() async {
    _timer?.cancel();
    final texto = _controle.text;
    if (texto == _gravado || texto.runes.length > limiteDaAnotacao) return;
    if (_gravando) {
      _regravar = true;
      return;
    }
    _gravando = true;
    try {
      await widget.salvar(
        baseDir: widget.baseDir,
        id: widget.obraId,
        texto: texto,
      );
      _gravado = texto;
      if (mounted && _estado != _Estado.longaDemais) {
        setState(
          () => _estado = _controle.text == _gravado
              ? _Estado.salvo
              : _Estado.salvando,
        );
      }
    } on Object {
      if (mounted) {
        setState(() => _estado = _Estado.naoSalvo);
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          SnackBar(content: Text(CoreL10n.of(context).studyNotesSaveFailed)),
        );
      }
    } finally {
      _gravando = false;
      if (_regravar && mounted) {
        _regravar = false;
        unawaited(_gravar());
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState estado) {
    // Indo para segundo plano o sistema pode matar o app: grava agora.
    if (estado == AppLifecycleState.paused ||
        estado == AppLifecycleState.inactive) {
      unawaited(_gravar());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    final texto = _controle.text;
    if (!_travado &&
        texto != _gravado &&
        texto.runes.length <= limiteDaAnotacao) {
      // Saindo da tela: a última digitação não pode se perder. Não há onde
      // avisar de uma falha aqui; o texto anterior fica como estava no disco.
      unawaited(
        widget
            .salvar(baseDir: widget.baseDir, id: widget.obraId, texto: texto)
            .then<void>((_) {}, onError: (Object _) {}),
      );
    }
    _controle.dispose();
    super.dispose();
  }

  String _linhaDeEstado(CoreL10n l10n) => switch (_estado) {
    _Estado.carregando => '',
    _Estado.salvo => l10n.studyNotesSaved,
    _Estado.salvando => l10n.studyNotesSaving,
    _Estado.naoSalvo => l10n.studyNotesSaveFailed,
    _Estado.longaDemais => l10n.studyNotesTooLong(_tamanho, limiteDaAnotacao),
    _Estado.ilegivel => l10n.studyNotesLoadFailed,
  };

  @override
  Widget build(BuildContext context) {
    final l10n = CoreL10n.of(context);
    final tema = Theme.of(context);
    final problema =
        _estado == _Estado.naoSalvo ||
        _estado == _Estado.longaDemais ||
        _estado == _Estado.ilegivel;
    return Container(
      key: const Key('anotacao-da-obra'),
      decoration: BoxDecoration(
        border: Border.all(color: tema.colorScheme.outlineVariant),
        borderRadius: BorderRadius.circular(8),
      ),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          InkWell(
            key: const Key('anotacao-cabecalho'),
            onTap: () => setState(() => _aberto = !_aberto),
            child: Row(
              children: <Widget>[
                const Icon(Icons.sticky_note_2_outlined, size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    l10n.studyNotesTitle,
                    style: KentronType.labelSm.copyWith(letterSpacing: 1.4),
                  ),
                ),
                Icon(_aberto ? Icons.expand_less : Icons.expand_more, size: 20),
              ],
            ),
          ),
          if (_aberto) ...<Widget>[
            const SizedBox(height: 8),
            TextField(
              key: const Key('anotacao-campo'),
              controller: _controle,
              enabled: !_travado,
              minLines: 3,
              maxLines: 10,
              keyboardType: TextInputType.multiline,
              // Sem `maxLength`: o Flutter CORTARIA o texto colado. Acima do teto
              // a anotação não é gravada, e a linha de estado diz quanto passou.
              decoration: InputDecoration(
                hintText: l10n.studyNotesHint,
                border: const OutlineInputBorder(),
              ),
              onChanged: _mudou,
            ),
            const SizedBox(height: 6),
            Text(
              _linhaDeEstado(l10n),
              key: const Key('anotacao-estado'),
              style: tema.textTheme.bodySmall?.copyWith(
                color: problema ? tema.colorScheme.error : null,
              ),
            ),
            if (_arquivoIlegivel)
              Text(
                l10n.studyNotesCorrupted,
                key: const Key('anotacao-ilegivel'),
                style: tema.textTheme.bodySmall,
              ),
            Text(l10n.studyNotesLocalOnly, style: tema.textTheme.bodySmall),
          ],
        ],
      ),
    );
  }
}
