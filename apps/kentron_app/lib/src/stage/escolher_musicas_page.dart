import 'package:core_l10n/core_l10n.dart';
import 'package:kentron_app/src/design/kentron_widgets.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/busca_de_musicas.dart';
import 'package:kentron_app/src/stage/erro_do_nucleo.dart';
import 'package:kentron_app/src/stage/ordem_da_biblioteca.dart';
import 'package:material_ui/material_ui.dart';

/// Escolhe várias músicas de uma vez, com busca, e devolve na ordem em que foram
/// marcadas (E-016 F2.4). Abre já no campo: quem chega aqui quer procurar.
class EscolherMusicasPage extends StatefulWidget {
  const EscolherMusicasPage({
    super.key,
    required this.carregar,
    this.jaEscolhidas = const <String>{},
    this.titulo,
    this.detalhe,
    this.uma = false,
  });

  /// Lê a biblioteca. O erro sobe para a tela: biblioteca ilegível não vira
  /// lista vazia.
  final Future<List<SongSummary>> Function() carregar;

  /// As que já estão no evento não aparecem: o núcleo recusa música repetida.
  final Set<String> jaEscolhidas;

  /// O nome da tela; `null` é “Adicionar músicas”.
  final String? titulo;
  final String? detalhe;

  /// Escolhe uma só: o toque na música já devolve a escolha.
  final bool uma;

  @override
  State<EscolherMusicasPage> createState() => _EscolherMusicasPageState();
}

class _EscolherMusicasPageState extends State<EscolherMusicasPage> {
  final TextEditingController _busca = TextEditingController();
  final FocusNode _foco = FocusNode();
  final List<String> _marcadas = <String>[];
  List<SongSummary>? _musicas;
  String? _erro;

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  @override
  void dispose() {
    _busca.dispose();
    _foco.dispose();
    super.dispose();
  }

  Future<void> _carregar() async {
    setState(() {
      _musicas = null;
      _erro = null;
    });
    try {
      final musicas = await widget.carregar();
      if (!mounted) return;
      setState(
        () => _musicas = ordenarObras(
          musicas
              .where((musica) => !widget.jaEscolhidas.contains(musica.id))
              .toList(),
          OrdemDaBiblioteca.musica,
        ),
      );
    } on Object catch (erro) {
      if (mounted) setState(() => _erro = '$erro');
    }
  }

  void _marcar(String id) {
    if (widget.uma) {
      final escolha = _musicas!.where((m) => m.id == id).toList();
      return Navigator.of(context).pop(escolha);
    }
    setState(() {
      if (!_marcadas.remove(id)) _marcadas.add(id);
    });
    prepararProximaBusca(_busca, _foco);
  }

  void _adicionar() {
    final porId = <String, SongSummary>{for (final m in _musicas!) m.id: m};
    Navigator.of(
      context,
    ).pop(<SongSummary>[for (final id in _marcadas) porId[id]!]);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = CoreL10n.of(context);
    return Scaffold(
      appBar: AppBar(title: NomeDaTela(
          widget.titulo ?? l10n.agendaAddExecution,
          detalhe: widget.detalhe,
        )),
      body: Column(
        children: <Widget>[
          Expanded(child: _corpo(l10n)),
          if (!widget.uma) KentronRodape(
            child: SizedBox(
              width: double.infinity,
              child: FilledButton(
                key: const Key('escolher-adicionar'),
                onPressed: _marcadas.isEmpty ? null : _adicionar,
                child: Text(l10n.musicasAdicionarN(_marcadas.length)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _corpo(CoreL10n l10n) {
    if (_erro case final erro?) {
      return SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: AreaDeErro(
          mensagem: l10n.agendaPickerFailed,
          detalheTecnico: erro,
          onTentarNovamente: _carregar,
        ),
      );
    }
    final musicas = _musicas;
    if (musicas == null) {
      return const Center(child: CircularProgressIndicator());
    }
    if (musicas.isEmpty) {
      return Center(child: Text(l10n.agendaPickerEmpty));
    }
    return Column(
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: CampoDeBusca(
            controle: _busca,
            foco: _foco,
            total: musicas.length,
            aberto: true,
            aoMudar: (_) => setState(() {}),
          ),
        ),
        Expanded(
          child: CustomScrollView(
            slivers: <Widget>[
              ListaParaMarcar(
                musicas: buscarMusicas(musicas, _busca.text),
                marcadas: _marcadas,
                aoMarcar: _marcar,
                uma: widget.uma,
                busca: _busca.text,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
