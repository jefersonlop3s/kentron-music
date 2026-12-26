import 'package:core_l10n/core_l10n.dart';
import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:kentron_app/src/design/kentron_widgets.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/biblioteca_dir.dart';
import 'package:kentron_app/src/stage/data_do_evento.dart';
import 'package:kentron_app/src/stage/erro_do_nucleo.dart';
import 'package:material_ui/material_ui.dart';

/// Confere o pacote `.zip` de agenda sem escrever nada.
typedef ConferirPacoteAgenda =
    Future<PreviaDoPacoteAgenda> Function({
      required String baseDir,
      required String arquivo,
    });

/// Aplica o pacote: `substituir` são os conflitos escolhidos (`evento:<id>`,
/// `obra:<id>`); os demais ficam com a versão local.
typedef AplicarPacoteAgenda =
    Future<ResultadoDaImportacaoDaAgenda> Function({
      required String baseDir,
      required String arquivo,
      required List<String> substituir,
    });

Future<PreviaDoPacoteAgenda> conferirPacoteDaAgendaNoNucleo({
  required String baseDir,
  required String arquivo,
}) => agendaPacoteConferir(baseDir: baseDir, arquivo: arquivo);

Future<ResultadoDaImportacaoDaAgenda> aplicarPacoteDaAgendaNoNucleo({
  required String baseDir,
  required String arquivo,
  required List<String> substituir,
}) => agendaPacoteImportar(
  baseDir: baseDir,
  arquivo: arquivo,
  substituir: substituir,
);

/// A frase que resume o que a importação fez, para o aviso da agenda.
String mensagemDaImportacao(
  CoreL10n l10n,
  ResultadoDaImportacaoDaAgenda r,
) {
  final partes = <String>[
    if (r.eventoGravado) l10n.agendaImportEventDone,
    if (r.eventoMantido) l10n.agendaImportEventKept,
    if (r.eventoIgual) l10n.agendaImportEventSameDone,
    if (r.obrasEscritas.isNotEmpty)
      l10n.agendaImportWorksWritten(r.obrasEscritas.length),
    if (r.obrasMantidas.isNotEmpty)
      l10n.agendaImportWorksKept(r.obrasMantidas.length),
    if (r.obrasIguais.isNotEmpty)
      l10n.agendaImportWorksSame(r.obrasIguais.length),
  ];
  return partes.join(' ');
}

/// A tela de **importar agenda**: confere o pacote e mostra o que entra, o que
/// já é igual e o que conflita **antes** de escrever.
///
/// Conflito por id (evento ou obra) vira uma escolha explícita: manter local
/// (padrão) × substituir pela versão recebida. Pacote corrompido, obra que o
/// app não abre ou obra faltante desabilita o botão — nada é importado pela
/// metade.
class ImportarAgendaPage extends StatefulWidget {
  const ImportarAgendaPage({
    super.key,
    required this.arquivo,
    this.diretorioBase,
    this.conferir = conferirPacoteDaAgendaNoNucleo,
    this.aplicar = aplicarPacoteDaAgendaNoNucleo,
  });

  final String arquivo;
  final String? diretorioBase;
  final ConferirPacoteAgenda conferir;
  final AplicarPacoteAgenda aplicar;

  @override
  State<ImportarAgendaPage> createState() => _ImportarAgendaPageState();
}

class _ImportarAgendaPageState extends State<ImportarAgendaPage> {
  PreviaDoPacoteAgenda? _previa;
  bool _carregando = true;
  bool _aplicando = false;
  String? _erro;
  final Set<String> _substituir = <String>{};

  String get _diretorio => widget.diretorioBase ?? bibliotecaDir();

  @override
  void initState() {
    super.initState();
    _conferir();
  }

  Future<void> _conferir() async {
    setState(() {
      _carregando = true;
      _erro = null;
    });
    try {
      final previa = await widget.conferir(
        baseDir: _diretorio,
        arquivo: widget.arquivo,
      );
      if (!mounted) return;
      setState(() {
        _previa = previa;
        _substituir.clear();
        _carregando = false;
      });
    } on Object catch (erro) {
      if (!mounted) return;
      setState(() {
        _previa = null;
        _erro = '$erro';
        _carregando = false;
      });
    }
  }

  Future<void> _aplicar() async {
    final previa = _previa;
    if (previa == null || !previa.podeAplicar || _aplicando) return;
    final l10n = CoreL10n.of(context);
    final mensageiro = ScaffoldMessenger.of(context);
    setState(() => _aplicando = true);
    try {
      final r = await widget.aplicar(
        baseDir: _diretorio,
        arquivo: widget.arquivo,
        substituir: _substituir.toList()..sort(),
      );
      if (!mounted) return;
      Navigator.of(context).pop(r);
    } on Object catch (erro) {
      if (!mounted) return;
      setState(() => _aplicando = false);
      avisarErro(mensageiro, fraseDoNucleo(l10n, erro, l10n.agendaImportFailed), erro);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = CoreL10n.of(context);
    return Scaffold(
      appBar: AppBar(title: NomeDaTela(l10n.agendaImportPackage)),
      body: _corpo(l10n),
    );
  }

  Widget _corpo(CoreL10n l10n) {
    if (_carregando) return const Center(child: CircularProgressIndicator());
    if (_erro != null) {
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: AreaDeErro(
            mensagem: fraseDoNucleo(
              l10n,
              _erro!,
              l10n.agendaImportCheckFailed,
            ),
            detalheTecnico: _erro!,
            onTentarNovamente: _conferir,
          ),
        ),
      );
    }
    final previa = _previa;
    if (previa == null) return const SizedBox.shrink();
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: <Widget>[
        Text(previa.eventoNome, style: KentronType.titleLg),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 4,
          children: <Widget>[
            if (dataDoEventoPorExtenso(context, previa.eventoData)
                case final data?)
              KentronTag(data),
            if (nomeDoTipoDeEvento(l10n, previa.eventoTipo) case final tipo?)
              KentronTag(tipo),
            KentronTag(_rotuloDoEstado(l10n, previa.eventoEstado)),
          ],
        ),
        const SizedBox(height: 12),
        KentronCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                l10n.agendaImportSummary(
                  previa.obrasNovas.length,
                  previa.obrasIguais.length,
                  previa.obrasConflito.length,
                ),
                style: KentronType.bodyMd,
              ),
              if (previa.corrompidos.isNotEmpty) ...<Widget>[
                const SizedBox(height: 8),
                Text(
                  l10n.agendaImportCorrupted(previa.corrompidos.length),
                  style: KentronType.bodyMd.copyWith(
                    color: KentronColors.error,
                  ),
                ),
              ],
              if (previa.obrasRecusadas.isNotEmpty) ...<Widget>[
                const SizedBox(height: 8),
                FraseDeErro(
                  l10n.agendaImportRefused(
                    previa.obrasRecusadas
                        .map((ObraRecusadaVista o) => o.obra)
                        .join('; '),
                  ),
                  detalhe: previa.obrasRecusadas
                      .map((ObraRecusadaVista o) => '${o.obra}: ${o.motivo}')
                      .join('\n'),
                ),
              ],
              if (previa.obrasFaltantes.isNotEmpty) ...<Widget>[
                const SizedBox(height: 8),
                Text(
                  l10n.agendaImportMissing(
                    previa.obrasFaltantes.join(', '),
                  ),
                  style: KentronType.bodyMd.copyWith(
                    color: KentronColors.error,
                  ),
                ),
              ],
            ],
          ),
        ),
        if (_temConflitos(previa)) ...<Widget>[
          const SizedBox(height: 20),
          KentronSectionTitle(l10n.agendaImportConflictsTitle),
          const SizedBox(height: 8),
          if (previa.eventoEstado == EstadoDoEventoAgenda.conflito)
            _LinhaDeConflito(
              chave: 'evento:${previa.eventoId}',
              titulo: l10n.agendaImportConflictEvent,
              selecionado: _substituir.contains('evento:${previa.eventoId}'),
              l10n: l10n,
              onChanged: (bool substituir) => _alternar(
                'evento:${previa.eventoId}',
                substituir,
              ),
            ),
          for (final String obra in previa.obrasConflito)
            _LinhaDeConflito(
              chave: 'obra:$obra',
              titulo: obra,
              selecionado: _substituir.contains('obra:$obra'),
              l10n: l10n,
              onChanged: (bool substituir) => _alternar('obra:$obra', substituir),
            ),
        ],
        const SizedBox(height: 20),
        Align(
          alignment: Alignment.centerRight,
          child: FilledButton.icon(
            key: const Key('agenda-importar-aplicar'),
            onPressed: previa.podeAplicar && !_aplicando ? _aplicar : null,
            icon: const Icon(Icons.download_outlined, size: 18),
            label: Text(
              _aplicando
                  ? l10n.agendaImporting
                  : l10n.agendaImportAction,
            ),
          ),
        ),
      ],
    );
  }

  bool _temConflitos(PreviaDoPacoteAgenda previa) =>
      previa.eventoEstado == EstadoDoEventoAgenda.conflito ||
      previa.obrasConflito.isNotEmpty;

  void _alternar(String chave, bool substituir) {
    setState(() {
      if (substituir) {
        _substituir.add(chave);
      } else {
        _substituir.remove(chave);
      }
    });
  }

  String _rotuloDoEstado(
    CoreL10n l10n,
    EstadoDoEventoAgenda estado,
  ) => switch (estado) {
    EstadoDoEventoAgenda.novo => l10n.agendaImportEventNew,
    EstadoDoEventoAgenda.igual => l10n.agendaImportEventSame,
    EstadoDoEventoAgenda.conflito => l10n.agendaImportEventConflict,
  };
}

class _LinhaDeConflito extends StatelessWidget {
  const _LinhaDeConflito({
    required this.chave,
    required this.titulo,
    required this.selecionado,
    required this.l10n,
    required this.onChanged,
  });

  final String chave;
  final String titulo;
  final bool selecionado;
  final CoreL10n l10n;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return SwitchListTile(
      key: Key('conflito-$chave'),
      contentPadding: EdgeInsets.zero,
      value: selecionado,
      onChanged: onChanged,
      title: Text(titulo, style: KentronType.bodyMd),
      subtitle: Text(
        selecionado
            ? l10n.agendaConflictReplace
            : l10n.agendaConflictKeepLocal,
      ),
    );
  }
}
