import 'package:material_ui/material_ui.dart';

import '../mock_data.dart';
import '../theme/kentron_theme.dart';
import '../widgets/common.dart';

/// Dicionário de acordes da prévia — braço, piano, afinações e pitch monitor
/// (brief: `dicion_rio_de_acordes_*`).
class ChordDictionaryScreen extends StatefulWidget {
  const ChordDictionaryScreen({super.key});

  @override
  State<ChordDictionaryScreen> createState() => _ChordDictionaryScreenState();
}

class _ChordDictionaryScreenState extends State<ChordDictionaryScreen> {
  int _afinacao = 0;
  int _posicao = 0;
  final Set<String> _tocados = <String>{};

  @override
  Widget build(BuildContext context) {
    final afinacao = kTunings[_afinacao];
    final leituras = switch (afinacao.name) {
      'Drop D' => kStringsDropD,
      'E standard' => kStringsStandard,
      _ => null,
    };
    final posicao = kNeckPositions[_posicao];
    return PreviewPageScaffold(
      title: 'Dicionário · $kDictionaryChord',
      subtitle: 'Way Maker (Aqui Estás) · tom de E · BPM 68',
      actions: <Widget>[
        IconButton(
          tooltip: 'Fechar',
          onPressed: () => Navigator.of(context).maybePop(),
          icon: const Icon(Icons.close, color: KentronColors.onSurfaceVariant),
        ),
      ],
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          const Row(
            children: <Widget>[
              Text(kDictionaryChord, style: KentronType.notationDisplay),
              Spacer(),
              PreviewNotice(),
            ],
          ),
          const SizedBox(height: 4),
          const Row(
            children: <Widget>[
              Pill(kDictionaryDegree, color: KentronColors.primary),
              SizedBox(width: 8),
              Pill(
                kDictionaryName,
                color: KentronColors.onSurfaceVariant,
                bg: KentronColors.surfaceContainer,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'Fórmula: $kDictionaryFormula',
            style: KentronType.labelSm.copyWith(color: KentronColors.primary),
          ),
          const SizedBox(height: 14),
          Row(
            children: <Widget>[
              Expanded(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: KentronColors.primaryContainer,
                    foregroundColor: KentronColors.textPrimary,
                    minimumSize: const Size.fromHeight(48),
                  ),
                  onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Ouvir violão (prévia sem áudio)'),
                    ),
                  ),
                  icon: const Icon(
                    Icons.graphic_eq,
                    size: 18,
                    color: KentronColors.primary,
                  ),
                  label: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'Ouvir violão',
                        style: KentronType.titleMd.copyWith(fontSize: 14),
                      ),
                      Text(
                        'Aço/nylon · 6 cordas · 440 Hz',
                        style: KentronType.labelSm.copyWith(fontSize: 10),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              _InstrumentoBotao(
                label: 'Violão solo',
                ativo: true,
                onTap: () {},
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: <Widget>[
              _InstrumentoBotao(
                label: 'Violão & teclado (dual)',
                ativo: false,
                onTap: () {},
              ),
              const SizedBox(width: 8),
              _InstrumentoBotao(
                label: 'Piano solo',
                ativo: false,
                onTap: () {},
              ),
            ],
          ),
          const SizedBox(height: 18),
          const SectionTitle(
            'Afinações alternativas & pitch monitor',
            trailing: PreviewNotice(text: 'afinado ±0.0 cent'),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              for (var i = 0; i < kTunings.length; i++)
                ChoiceChip(
                  label: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        kTunings[i].name,
                        style: KentronType.labelSm.copyWith(
                          color: KentronColors.textPrimary,
                          fontSize: 12,
                        ),
                      ),
                      Text(
                        kTunings[i].notes,
                        style: KentronType.labelSm.copyWith(
                          fontSize: 10,
                          color: KentronColors.primary,
                        ),
                      ),
                    ],
                  ),
                  selected: _afinacao == i,
                  selectedColor: KentronColors.primaryContainer.withValues(
                    alpha: 0.5,
                  ),
                  backgroundColor: KentronColors.surfaceContainer,
                  side: const BorderSide(color: KentronColors.borderSubtle),
                  onSelected: (_) => setState(() => _afinacao = i),
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (leituras != null)
            PreviewCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Text(
                        'Pitch monitor das 6 cordas',
                        style: KentronType.titleMd.copyWith(fontSize: 14),
                      ),
                      const Spacer(),
                      Text(
                        'Calibração: ${afinacao.name}',
                        style: KentronType.labelSm.copyWith(
                          color: KentronColors.primary,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  for (final corda in leituras)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Row(
                        children: <Widget>[
                          SizedBox(
                            width: 52,
                            child: Text(
                              corda.label,
                              style: KentronType.labelSm.copyWith(
                                color: KentronColors.textPrimary,
                              ),
                            ),
                          ),
                          SizedBox(
                            width: 56,
                            child: Text(corda.hz, style: KentronType.labelSm),
                          ),
                          Expanded(
                            child: MeterBar(
                              level:
                                  0.5 +
                                  (corda.cents.startsWith('-') ? -0.02 : 0.02),
                              height: 5,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            corda.cents,
                            style: KentronType.labelSm.copyWith(
                              color: KentronColors.primary,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            )
          else
            const PlaceholderBlock(
              label:
                  'Na prévia, a leitura fina cobre E standard e Drop D.\nAs demais afinações chegam com o afinador real (E-005).',
            ),
          const SizedBox(height: 16),
          const SectionTitle('Formato / posição no braço'),
          const SizedBox(height: 8),
          for (var i = 0; i < kNeckPositions.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: PreviewCard(
                color: i == _posicao
                    ? KentronColors.primaryContainer.withValues(alpha: 0.25)
                    : KentronColors.surfaceContainer,
                onTap: () => setState(() => _posicao = i),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            kNeckPositions[i].$1,
                            style: KentronType.titleMd.copyWith(fontSize: 14),
                          ),
                          Text(
                            kNeckPositions[i].$2,
                            style: KentronType.labelSm.copyWith(fontSize: 11),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      kNeckPositions[i].$3,
                      style: KentronType.labelMd.copyWith(
                        color: KentronColors.primary,
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 8),
          PreviewCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Diagrama · ${posicao.$1}',
                  style: KentronType.titleMd.copyWith(fontSize: 14),
                ),
                const SizedBox(height: 10),
                _BracoDoViolao(posicao: posicao.$3),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const SectionTitle(
            'Teclado & voicing',
            trailing: PreviewNotice(text: 'extensão C3–B4'),
          ),
          const SizedBox(height: 8),
          PreviewCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                for (final tecla in kPianoKeys)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: <Widget>[
                        SizedBox(
                          width: 52,
                          child: Text(
                            tecla.$1,
                            style: KentronType.labelMd.copyWith(
                              color: KentronColors.secondary,
                            ),
                          ),
                        ),
                        SizedBox(
                          width: 120,
                          child: Text(
                            tecla.$2,
                            style: KentronType.labelSm.copyWith(
                              color: KentronColors.textPrimary,
                              fontSize: 11,
                            ),
                          ),
                        ),
                        Text(
                          tecla.$3,
                          style: KentronType.labelSm.copyWith(fontSize: 11),
                        ),
                        const Spacer(),
                        const Icon(
                          Icons.piano,
                          size: 14,
                          color: KentronColors.onSurfaceVariant,
                        ),
                      ],
                    ),
                  ),
                const Divider(color: KentronColors.borderSubtle),
                for (final voicing in kPianoVoicings)
                  KeyValueRow(label: voicing.$1, value: voicing.$2),
              ],
            ),
          ),
          const SizedBox(height: 12),
          PreviewCard(
            color: KentronColors.surfaceContainer,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    const Icon(
                      Icons.lightbulb_outline,
                      size: 18,
                      color: KentronColors.secondary,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Dica de execução',
                      style: KentronType.titleMd.copyWith(fontSize: 14),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'Com ${kTunings[_afinacao].name.toLowerCase()} ativa, deixe as cordas soltas '
                  'soarem para a ressonância plena e abafe a 6ª quando o baixo for de outra corda.',
                  style: KentronType.bodyMd.copyWith(
                    fontSize: 13,
                    color: KentronColors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: <Widget>[
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () =>
                      setState(() => _tocados.add(kDictionaryChord)),
                  icon: const Icon(Icons.bookmark_add_outlined, size: 18),
                  label: Text(
                    'Salvar no caderno',
                    style: KentronType.titleMd.copyWith(
                      fontSize: 14,
                      color: KentronColors.textPrimary,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: KentronColors.primaryContainer,
                  ),
                  onPressed: () => Navigator.of(context).maybePop(),
                  icon: const Icon(
                    Icons.check,
                    size: 18,
                    color: KentronColors.primary,
                  ),
                  label: Text(
                    'Voltar à cifra',
                    style: KentronType.titleMd.copyWith(fontSize: 14),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _InstrumentoBotao extends StatelessWidget {
  const _InstrumentoBotao({
    required this.label,
    required this.ativo,
    required this.onTap,
  });

  final String label;
  final bool ativo;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          height: 48,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: ativo
                ? KentronColors.secondary.withValues(alpha: 0.15)
                : KentronColors.surfaceContainer,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: ativo
                  ? KentronColors.secondary
                  : KentronColors.borderSubtle,
            ),
          ),
          child: Text(
            label,
            style: KentronType.labelSm.copyWith(
              color: ativo
                  ? KentronColors.secondary
                  : KentronColors.onSurfaceVariant,
              fontSize: 12,
            ),
            textAlign: TextAlign.center,
          ),
        ),
      ),
    );
  }
}

/// Desenho do braço do violão (grade 6 cordas × 12 casas) com os pontos da
/// posição selecionada — puro layout, sem pintura custom.
class _BracoDoViolao extends StatelessWidget {
  const _BracoDoViolao({required this.posicao});

  /// Formato "x 4 6 4 5 4" (6ª → 1ª corda).
  final String posicao;

  @override
  Widget build(BuildContext context) {
    final valores = posicao.split(' ').toList();
    return SizedBox(
      height: 132,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Column(
            children: <Widget>[
              for (var corda = 0; corda < 6; corda++)
                SizedBox(
                  height: 20,
                  child: Text(
                    '${6 - corda}ª',
                    style: KentronType.labelSm.copyWith(fontSize: 10),
                  ),
                ),
            ],
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Stack(
              children: <Widget>[
                for (var corda = 0; corda < 6; corda++)
                  Positioned(
                    top: corda * 20.0 + 9,
                    left: 0,
                    right: 0,
                    child: Container(
                      height: 1.4,
                      color: KentronColors.surfaceContainerHighest,
                    ),
                  ),
                for (var casa = 0; casa <= 12; casa++)
                  Positioned(
                    top: 0,
                    bottom: 0,
                    left: casa / 12 * 300,
                    child: Container(
                      width: casa == 0 ? 3 : 1,
                      color: casa == 0
                          ? KentronColors.onSurfaceVariant
                          : KentronColors.borderSubtle,
                    ),
                  ),
                for (
                  var corda = 0;
                  corda < 6 && corda < valores.length;
                  corda++
                )
                  if (valores[corda] != 'x' &&
                      int.tryParse(valores[corda]) != null)
                    Positioned(
                      top: corda * 20.0,
                      left: (int.parse(valores[corda]) - 1) / 12 * 300 + 4,
                      child: Container(
                        width: 18,
                        height: 18,
                        decoration: const BoxDecoration(
                          color: KentronColors.primary,
                          shape: BoxShape.circle,
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          '$corda',
                          style: KentronType.labelSm.copyWith(
                            fontSize: 9,
                            color: KentronColors.onPrimary,
                          ),
                        ),
                      ),
                    )
                  else if (valores[corda] == 'x')
                    Positioned(
                      top: corda * 20.0 + 2,
                      left: 2,
                      child: Text(
                        '×',
                        style: KentronType.labelSm.copyWith(
                          color: KentronColors.error,
                          fontSize: 14,
                        ),
                      ),
                    ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
