import 'package:core_l10n/core_l10n.dart';
import 'package:file_selector/file_selector.dart';
import 'package:kentron_app/src/design/kentron_widgets.dart';
import 'package:kentron_app/src/rust/acervo.dart';
import 'package:kentron_app/src/stage/biblioteca_dir.dart';
import 'package:kentron_app/src/stage/erro_do_nucleo.dart';
import 'package:material_ui/material_ui.dart';

/// Abre o seletor da pasta do lote. Injetável nos testes.
Future<String?> escolherPastaDoLote() => getDirectoryPath();

/// Propõe o casamento da pasta com as obras sem gravação (`acervo.rs`).
Future<List<CasamentoDeAudio>> casarLoteNoNucleo({
  required String baseDir,
  required String pasta,
}) => casarLoteDeAudio(baseDir: baseDir, pasta: pasta);

/// Anexa o que o usuário confirmou (`acervo.rs`).
Future<ResumoDoAnexo> anexarLoteNoNucleo({
  required String baseDir,
  required List<ParDeAnexo> pares,
}) => anexarLoteCasado(baseDir: baseDir, pares: pares);

/// Situações que o usuário pode marcar sozinho: o título casa e, quando há
/// duração dos dois lados, ela confere. As demais (`duracao_diverge`,
/// `ambiguo`…) só aparecem como aviso e **nunca** são anexadas por esta tela.
bool _anexavel(CasamentoDeAudio c) =>
    c.obraId != null &&
    (c.situacao == 'nome_e_duracao' || c.situacao == 'so_nome');

/// **Casar áudios com a biblioteca** (E-007 B2): a pasta do lote que a
/// ferramenta do próprio usuário produziu é casada, por **nome e duração**, com
/// as obras que ainda não têm gravação. A tela só **propõe**; o áudio entra na
/// obra quando o usuário confirma, rotulado como extraído pelo usuário.
class CasarLotePage extends StatefulWidget {
  const CasarLotePage({
    super.key,
    this.diretorioBase,
    this.escolherPasta = escolherPastaDoLote,
    this.casar = casarLoteNoNucleo,
    this.anexar = anexarLoteNoNucleo,
  });

  final String? diretorioBase;
  final Future<String?> Function() escolherPasta;
  final Future<List<CasamentoDeAudio>> Function({
    required String baseDir,
    required String pasta,
  })
  casar;
  final Future<ResumoDoAnexo> Function({
    required String baseDir,
    required List<ParDeAnexo> pares,
  })
  anexar;

  @override
  State<CasarLotePage> createState() => _CasarLotePageState();
}

class _CasarLotePageState extends State<CasarLotePage> {
  List<CasamentoDeAudio>? _propostas;
  final Set<String> _marcados = <String>{};
  bool _ocupado = false;
  String? _erro;
  ResumoDoAnexo? _resumo;

  String get _baseDir => widget.diretorioBase ?? bibliotecaDir();

  Future<void> _escolher() async {
    final pasta = await widget.escolherPasta();
    if (pasta == null || !mounted) return;
    setState(() {
      _ocupado = true;
      _erro = null;
      _resumo = null;
      _propostas = null;
    });
    try {
      final propostas = await widget.casar(baseDir: _baseDir, pasta: pasta);
      if (!mounted) return;
      setState(() {
        _propostas = propostas;
        _marcados
          ..clear()
          ..addAll(propostas.where(_anexavel).map((c) => c.arquivo));
        _ocupado = false;
      });
    } on Object catch (erro) {
      if (!mounted) return;
      setState(() {
        _erro = '$erro';
        _ocupado = false;
      });
    }
  }

  Future<void> _anexar() async {
    final propostas = _propostas ?? const <CasamentoDeAudio>[];
    final pares = <ParDeAnexo>[
      for (final c in propostas)
        if (_anexavel(c) && _marcados.contains(c.arquivo))
          ParDeAnexo(obraId: c.obraId!, arquivo: c.arquivo),
    ];
    if (pares.isEmpty || _ocupado) return;
    setState(() => _ocupado = true);
    try {
      final resumo = await widget.anexar(baseDir: _baseDir, pares: pares);
      if (!mounted) return;
      setState(() {
        _resumo = resumo;
        _propostas = null;
        _ocupado = false;
      });
    } on Object catch (erro) {
      if (!mounted) return;
      setState(() {
        _erro = '$erro';
        _ocupado = false;
      });
    }
  }

  String _rotuloDaSituacao(CoreL10n l10n, String situacao) => switch (situacao) {
    'nome_e_duracao' => l10n.casarLoteNomeEDuracao,
    'so_nome' => l10n.casarLoteSoNome,
    'duracao_diverge' => l10n.casarLoteDuracaoDiverge,
    'ambiguo' => l10n.casarLoteAmbiguo,
    'repetido_no_lote' => l10n.casarLoteRepetido,
    'recusado' => l10n.casarLoteRecusado,
    _ => l10n.casarLoteSemObra,
  };

  @override
  Widget build(BuildContext context) {
    final l10n = CoreL10n.of(context);
    final propostas = _propostas;
    return Scaffold(
      appBar: AppBar(title: NomeDaTela(l10n.casarLoteTitulo)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          Text(l10n.casarLoteDetalhe),
          const SizedBox(height: 12),
          FilledButton.icon(
            key: const Key('casar-lote-escolher'),
            onPressed: _ocupado ? null : _escolher,
            icon: const Icon(Icons.folder_open),
            label: Text(l10n.casarLoteEscolher),
          ),
          if (_ocupado) const LinearProgressIndicator(),
          if (_erro != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: FraseDeErro(
                l10n.comumNaoDeuCerto,
                key: const Key('casar-lote-erro'),
                detalhe: _erro!,
              ),
            ),
          if (_resumo != null) ...<Widget>[
            const SizedBox(height: 12),
            Text(
              l10n.casarLoteResultado(_resumo!.anexadas, _resumo!.falhas),
              key: const Key('casar-lote-resultado'),
            ),
            for (final e in _resumo!.erros) Text(e),
          ],
          if (propostas != null && propostas.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(l10n.casarLoteNenhum),
            ),
          if (propostas != null && propostas.isNotEmpty) ...<Widget>[
            const SizedBox(height: 8),
            for (final c in propostas)
              _anexavel(c)
                  ? CheckboxListTile(
                      key: Key('casar-lote-item-${c.obraId}'),
                      value: _marcados.contains(c.arquivo),
                      onChanged: (marcado) => setState(() {
                        if (marcado ?? false) {
                          _marcados.add(c.arquivo);
                        } else {
                          _marcados.remove(c.arquivo);
                        }
                      }),
                      title: Text(c.obraTitulo ?? ''),
                      subtitle: Text(
                        '${_rotuloDaSituacao(l10n, c.situacao)} · ${c.arquivo}',
                      ),
                    )
                  : ListTile(
                      key: Key('casar-lote-aviso-${c.arquivo}'),
                      leading: const Icon(Icons.info_outline),
                      title: Text(
                        c.obraTitulo ?? _rotuloDaSituacao(l10n, c.situacao),
                      ),
                      subtitle: Text(
                        '${_rotuloDaSituacao(l10n, c.situacao)} · ${c.motivo}\n${nomeDoArquivo(c.arquivo)}',
                      ),
                    ),
            const SizedBox(height: 12),
            FilledButton(
              key: const Key('casar-lote-anexar'),
              onPressed: _ocupado || _marcados.isEmpty ? null : _anexar,
              child: Text(l10n.casarLoteAnexar(_marcados.length)),
            ),
          ],
        ],
      ),
    );
  }
}
