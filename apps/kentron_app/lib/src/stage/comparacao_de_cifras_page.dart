import 'package:core_l10n/core_l10n.dart';
import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:kentron_app/src/design/kentron_widgets.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/cifra_editavel.dart';
import 'package:kentron_app/src/stage/linha_da_cifra.dart';
import 'package:kentron_app/src/stage/mudancas_da_cifra.dart';
import 'package:kentron_app/src/stage/sistemas_de_notacao.dart';
import 'package:material_ui/material_ui.dart';

/// O que muda ao ir da cifra em uso à versão escolhida (E-016, F4.4): primeiro em
/// frases, depois só as linhas que mudaram, desenhadas como cifra. Devolve `true`
/// quando o músico usa a versão.
class ComparacaoDeCifrasPage extends StatefulWidget {
  const ComparacaoDeCifrasPage({
    super.key,
    required this.titulo,
    required this.antes,
    required this.depois,
    required this.verbo,
    this.sistema,
  });

  final String titulo;

  /// A cifra em uso e a versão escolhida, em ChordPro.
  final String antes;
  final String depois;

  /// “Voltar para esta” ou “Usar esta”.
  final String verbo;

  /// O sistema de notação; `null` lê o de Ajustes.
  final SistemaDeNotacao? sistema;

  @override
  State<ComparacaoDeCifrasPage> createState() => _ComparacaoDeCifrasPageState();
}

class _ComparacaoDeCifrasPageState extends State<ComparacaoDeCifrasPage> {
  late final MudancasDaCifra _mudancas = mudancasDaCifra(
    widget.antes,
    widget.depois,
  );
  late SistemaDeNotacao _sistema = widget.sistema ?? SistemaDeNotacao.common;
  bool _inteira = false;

  @override
  void initState() {
    super.initState();
    if (widget.sistema != null) return;
    carregarSistema().then((valor) {
      if (mounted) setState(() => _sistema = valor);
    }, onError: (Object _) {});
  }

  EstiloDaCifra get _estilo => const EstiloDaCifra(
    tamanho: 16,
    corDaLetra: KentronColors.onSurface,
    corDoAcorde: KentronColors.secondary,
  );

  Widget _cifra(List<LinhaEditavel> linhas, {String? tom}) => LinhasDaCifra(
    linhas: <SongLine>[
      for (final l in linhas)
        SongLine(
          text: l.text,
          chords: <ChordMark>[
            for (final a in l.chords)
              ChordMark(
                position: a.position,
                chord: a.chord,
                articulacao: a.articulacao,
              ),
          ],
        ),
    ],
    estilo: _estilo,
    sistema: _sistema,
    tom: tom,
  );

  Widget _nomeDaParte(SecaoEditavel parte, CoreL10n l10n) => Padding(
    padding: const EdgeInsets.only(top: 20, bottom: 6),
    child: Text(
      parte.name ?? l10n.mudancaSemNome,
      style: KentronType.bodyMd.copyWith(
        color: KentronColors.primary,
        fontWeight: FontWeight.w600,
      ),
    ),
  );

  /// Uma linha que sai ou que entra: o sinal, a palavra para quem ouve a tela, e
  /// a cifra como se toca.
  Widget _linha(
    String chave,
    LinhaEditavel linha,
    CoreL10n l10n, {
    required bool entra,
  }) {
    final cor = entra ? KentronColors.primary : KentronColors.error;
    return Container(
      key: ValueKey<String>('linha-${entra ? 'entrou' : 'saiu'}-$chave'),
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
      decoration: BoxDecoration(
        color: KentronColors.surfaceContainerLow,
        border: Border(left: BorderSide(color: cor, width: 3)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(
            entra ? Icons.add : Icons.remove,
            size: 18,
            color: cor,
            semanticLabel: entra ? l10n.revisaoEntra : l10n.revisaoSai,
          ),
          const SizedBox(width: 8),
          Expanded(child: _cifra(<LinhaEditavel>[linha])),
        ],
      ),
    );
  }

  List<Widget> _soOQueMudou(CoreL10n l10n) => <Widget>[
    for (final (i, parte) in _mudancas.partes.indexed)
      if (parte.linhas.isNotEmpty) ...<Widget>[
        _nomeDaParte((parte.depois ?? parte.antes)!, l10n),
        for (final (j, par) in parte.linhas.indexed) ...<Widget>[
          if (par.antes != null)
            _linha('$i-$j', par.antes!, l10n, entra: false),
          if (par.depois != null)
            _linha('$i-$j', par.depois!, l10n, entra: true),
          const SizedBox(height: 6),
        ],
      ],
  ];

  List<Widget> _cifraInteira(CoreL10n l10n) {
    final cifra = CifraEditavel.parse(widget.depois);
    return <Widget>[
      for (final parte in cifra.sections) ...<Widget>[
        _nomeDaParte(parte, l10n),
        _cifra(parte.lines, tom: cifra.metadata['key']),
      ],
    ];
  }

  @override
  Widget build(BuildContext context) {
    final l10n = CoreL10n.of(context);
    final frases = frasesDasMudancas(l10n, _mudancas);
    final temLinhas = _mudancas.partes.any((p) => p.linhas.isNotEmpty);
    return Scaffold(
      appBar: AppBar(
        title: NomeDaTela(widget.titulo, detalhe: l10n.revisaoCompararTitulo),
      ),
      body: Column(
        children: <Widget>[
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 720),
                  child: SizedBox(
                    width: double.infinity,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        if (frases.isEmpty) Text(l10n.revisaoSemDiferenca),
                        for (final frase in frases)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: Text(
                              frase,
                              style: KentronType.bodyMd.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        if (_mudancas.noTomNovo)
                          Text(l10n.mudancaAcordesNoTomNovo),
                        if (temLinhas && !_inteira)
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(
                              l10n.revisaoCompararLegenda,
                              style: KentronType.bodyMd.copyWith(
                                fontSize: 14,
                                color: KentronColors.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ..._inteira
                            ? _cifraInteira(l10n)
                            : _soOQueMudou(l10n),
                        const SizedBox(height: 8),
                        TextButton.icon(
                          key: const Key('comparacao-inteira'),
                          onPressed: () => setState(() => _inteira = !_inteira),
                          icon: Icon(
                            _inteira ? Icons.expand_less : Icons.expand_more,
                            size: 18,
                          ),
                          label: Text(
                            _inteira
                                ? l10n.revisaoVerSoMudancas
                                : l10n.revisaoVerInteira,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          KentronRodape(
            child: Center(
              heightFactor: 1,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    key: const Key('comparacao-usar'),
                    onPressed: () => Navigator.of(context).pop(true),
                    child: Text(widget.verbo),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
