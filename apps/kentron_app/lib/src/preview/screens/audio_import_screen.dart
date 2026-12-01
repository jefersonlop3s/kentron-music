import 'package:material_ui/material_ui.dart';

import '../models.dart';
import '../theme/kentron_theme.dart';
import '../widgets/common.dart';

/// Importação de áudio da prévia: análise MIR em etapas e conclusão com stems
/// (brief: `importa_o_de_udio_*`).
class AudioImportScreen extends StatefulWidget {
  const AudioImportScreen({super.key, this.estadoInicial = 0});

  /// 0 = analisando, 1 = concluído com stems.
  final int estadoInicial;

  @override
  State<AudioImportScreen> createState() => _AudioImportScreenState();
}

class _AudioImportScreenState extends State<AudioImportScreen> {
  late int _fase = widget.estadoInicial;

  static const List<(String, String, double)> _etapas =
      <(String, String, double)>[
        (
          'Decodificação Symphonia',
          'Leitura dos buffers WAV direta (sem ffmpeg)',
          1,
        ),
        ('Detecção de compasso & BPM', 'Motor sobre o espectrograma', 1),
        (
          'Mapeamento harmônico & acordes',
          'Tom provável: G# (Sol# maior) · 98% de confiança (exemplo)',
          0.84,
        ),
        (
          'Separação de stems (Demucs/ONNX)',
          'Voz, bateria, baixo, guitarras, teclado',
          0,
        ),
      ];

  static const List<StudyStem> _stemsConcluidos = <StudyStem>[
    StudyStem(
      name: 'Vocal principal & backing',
      detail: 'Lead vox center · backings stereo',
      level: 0.85,
      dbLabel: '-2.1 dB',
    ),
    StudyStem(
      name: 'Bateria & percussão',
      detail: 'Kick/snare detectados (transientes nítidos)',
      level: 0.90,
      dbLabel: '-1.0 dB',
    ),
    StudyStem(
      name: 'Baixo elétrico',
      detail: 'Linha fundamental isolada (60–180 Hz)',
      level: 0.75,
      dbLabel: '-4.0 dB',
    ),
    StudyStem(
      name: 'Guitarras & violões',
      detail: 'Dedilhado & ritmo estéreo mapeados',
      level: 0.80,
      dbLabel: '-3.2 dB',
    ),
    StudyStem(
      name: 'Teclado, pads & órgão',
      detail: 'Ambiência harmônica sustentada',
      level: 0.70,
      dbLabel: '-5.0 dB',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return PreviewPageScaffold(
      title: 'Importar faixa de áudio',
      subtitle: 'Biblioteca & Importador · motor MIR local',
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          Row(
            children: <Widget>[
              Pill(
                _fase == 0
                    ? 'Rust MIR Engine · analisando'
                    : 'Rust MIR Engine · 100% concluído',
                color: KentronColors.primary,
              ),
              const Spacer(),
              const PreviewNotice(),
            ],
          ),
          const SizedBox(height: 12),
          if (_fase == 0) ..._corpoAnalisando() else ..._corpoConcluido(),
          const SizedBox(height: 16),
          Center(
            child: TextButton.icon(
              onPressed: () => setState(() => _fase = _fase == 0 ? 1 : 0),
              icon: Icon(
                _fase == 0 ? Icons.arrow_forward : Icons.replay,
                size: 16,
                color: KentronColors.onSurfaceVariant,
              ),
              label: Text(
                _fase == 0
                    ? 'Simular conclusão da análise'
                    : 'Voltar para o estado de análise',
                style: KentronType.labelSm,
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _corpoAnalisando() {
    return <Widget>[
      PreviewCard(
        child: Column(
          children: <Widget>[
            Container(
              height: 96,
              decoration: BoxDecoration(
                color: KentronColors.surfaceContainerLowest,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: KentronColors.borderSubtle),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  const Icon(
                    Icons.drag_indicator,
                    color: KentronColors.primary,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Arraste ou selecione a gravação',
                    style: KentronType.titleMd.copyWith(fontSize: 14),
                  ),
                  Text(
                    'MP3 · WAV · OGG · FLAC · M4A · AIFF (até 120 MB)',
                    style: KentronType.labelSm.copyWith(fontSize: 11),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: <Widget>[
                Expanded(
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: KentronColors.primaryContainer,
                      foregroundColor: KentronColors.textPrimary,
                    ),
                    onPressed: () {},
                    icon: const Icon(Icons.audio_file, size: 18),
                    label: Text(
                      'Selecionar arquivo',
                      style: KentronType.titleMd.copyWith(fontSize: 13),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () {},
                    icon: const Icon(
                      Icons.mic,
                      size: 18,
                      color: KentronColors.primary,
                    ),
                    label: Text(
                      'Gravar pelo mic',
                      style: KentronType.titleMd.copyWith(
                        fontSize: 13,
                        color: KentronColors.textPrimary,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      PreviewCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                const Icon(
                  Icons.graphic_eq,
                  size: 18,
                  color: KentronColors.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'Bondade_de_Deus_AoVivo_Ensaio.wav',
                        style: KentronType.titleMd.copyWith(fontSize: 14),
                      ),
                      Text(
                        '42.8 MB · 44.1 kHz / 24-bit PCM',
                        style: KentronType.labelSm.copyWith(fontSize: 11),
                      ),
                    ],
                  ),
                ),
                const Icon(
                  Icons.close,
                  size: 18,
                  color: KentronColors.onSurfaceVariant,
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    'Análise algorítmica em execução (fixture)',
                    style: KentronType.labelSm.copyWith(
                      color: KentronColors.primary,
                    ),
                  ),
                ),
                Text(
                  '84%',
                  style: KentronType.labelMd.copyWith(
                    color: KentronColors.secondary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            const MeterBar(level: 0.84, color: KentronColors.secondary),
            const SizedBox(height: 12),
            for (final (titulo, detalhe, progresso) in _etapas)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Icon(
                      progresso >= 1
                          ? Icons.check_circle
                          : (progresso > 0
                                ? Icons.sync
                                : Icons.radio_button_unchecked),
                      size: 16,
                      color: progresso >= 1
                          ? KentronColors.primary
                          : KentronColors.onSurfaceVariant,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            titulo,
                            style: KentronType.titleMd.copyWith(fontSize: 13),
                          ),
                          Text(
                            detalhe,
                            style: KentronType.labelSm.copyWith(fontSize: 11),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      progresso >= 1 ? '100%' : '${(progresso * 100).round()}%',
                      style: KentronType.labelSm,
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      PreviewCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              'Metadados & extração harmônica',
              style: KentronType.titleMd.copyWith(fontSize: 14),
            ),
            const SizedBox(height: 8),
            const KeyValueRow(
              label: 'Título da faixa',
              value: 'Bondade de Deus',
            ),
            const KeyValueRow(
              label: 'Artista / versão',
              value: 'Isaías Saad / Bethel Music',
            ),
            const KeyValueRow(
              label: 'Tom original',
              value: 'G#',
              valueColor: KentronColors.primary,
            ),
            const KeyValueRow(label: 'Sugerido', value: 'Capo 1 no shape G'),
          ],
        ),
      ),
    ];
  }

  List<Widget> _corpoConcluido() {
    return <Widget>[
      PreviewCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                const Icon(
                  Icons.verified,
                  size: 18,
                  color: KentronColors.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Stems multitrack isoladas',
                    style: KentronType.titleMd.copyWith(fontSize: 14),
                  ),
                ),
                const Pill('4/4 verificado', color: KentronColors.secondary),
              ],
            ),
            const SizedBox(height: 12),
            for (final stem in _stemsConcluidos)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            stem.name,
                            style: KentronType.titleMd.copyWith(fontSize: 13),
                          ),
                          Text(
                            stem.detail,
                            style: KentronType.labelSm.copyWith(fontSize: 11),
                          ),
                        ],
                      ),
                    ),
                    _MiniBotao(texto: 'S', ativo: false, onTap: () {}),
                    const SizedBox(width: 4),
                    _MiniBotao(texto: 'M', ativo: false, onTap: () {}),
                  ],
                ),
              ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      PreviewCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              'Metadados musicais',
              style: KentronType.titleMd.copyWith(fontSize: 14),
            ),
            const SizedBox(height: 8),
            const KeyValueRow(label: 'Título', value: 'Bondade de Deus'),
            const KeyValueRow(
              label: 'Artista',
              value: 'Isaías Saad / Bethel Music',
            ),
            const KeyValueRow(
              label: 'Tom no ensaio',
              value: 'G# (capo 1)',
              valueColor: KentronColors.primary,
            ),
            const SizedBox(height: 8),
            const Wrap(
              spacing: 6,
              children: <Widget>[
                Pill('litúrgico', color: KentronColors.primary),
                Pill('celebração', color: KentronColors.primary),
                Pill('adoração', color: KentronColors.secondary),
              ],
            ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      Column(
        children: <Widget>[
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: KentronColors.primaryContainer,
              foregroundColor: KentronColors.textPrimary,
              minimumSize: const Size.fromHeight(52),
            ),
            onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Abrir no Estudo (prévia)')),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                const Icon(
                  Icons.play_circle_outline,
                  size: 20,
                  color: KentronColors.primary,
                ),
                const SizedBox(width: 8),
                Text(
                  'Concluir análise & abrir no Estudo',
                  style: KentronType.titleMd.copyWith(fontSize: 14),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () => Navigator.of(context).maybePop(),
            icon: const Icon(
              Icons.bookmark_border,
              size: 18,
              color: KentronColors.onSurfaceVariant,
            ),
            label: Text(
              'Salvar apenas na biblioteca',
              style: KentronType.titleMd.copyWith(
                fontSize: 14,
                color: KentronColors.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    ];
  }
}

class _MiniBotao extends StatelessWidget {
  const _MiniBotao({
    required this.texto,
    required this.ativo,
    required this.onTap,
  });

  final String texto;
  final bool ativo;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Container(
        width: 34,
        height: 34,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: ativo
              ? KentronColors.secondaryContainer
              : KentronColors.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          texto,
          style: KentronType.labelSm.copyWith(fontWeight: FontWeight.w700),
        ),
      ),
    );
  }
}
