import 'package:material_ui/material_ui.dart';

import '../models.dart';
import '../theme/kentron_theme.dart';
import '../widgets/common.dart';
import 'chord_dictionary_screen.dart';
import 'foh_screen.dart';

/// Leitor clássico da prévia — cifra textual com seções, dinâmica,
/// transposição e atalho para o dicionário (brief: `cifra_textual_*`).
class ReaderScreen extends StatefulWidget {
  const ReaderScreen({super.key, required this.song});

  final LibrarySong song;

  @override
  State<ReaderScreen> createState() => _ReaderScreenState();
}

class _ReaderScreenState extends State<ReaderScreen> {
  int _semitons = 0;

  static const List<String> _cromatico = <String>[
    'C',
    'C#',
    'D',
    'D#',
    'E',
    'F',
    'F#',
    'G',
    'G#',
    'A',
    'A#',
    'B',
  ];

  static const List<SongSection> _secoes = <SongSection>[
    SongSection(
      title: 'Verso 2 · suave — crescendo',
      dynamicMark: 'pp → mf',
      barRange: 'Compassos 33 – 48',
      lines: <ChordLine>[
        ChordLine(
          chords: <ChordEvent>[
            ChordEvent(root: 'E'),
            ChordEvent(root: 'B/D#', bass: 'D#'),
          ],
          lyrics: 'Cantamos juntos nesta casa,',
          beatLabels: <String>['1T', '2T'],
        ),
        ChordLine(
          chords: <ChordEvent>[
            ChordEvent(root: 'C#m7'),
            ChordEvent(root: 'A9'),
          ],
          lyrics: 'e a Tua luz nos guiará.',
          beatLabels: <String>['3T', '4T'],
        ),
      ],
    ),
    SongSection(
      title: 'Pré-refrão · tenso',
      dynamicMark: 'crescendo',
      barRange: 'Compassos 49 – 56',
      hint: 'Passagem na 4ª cabeça — preparar o clímax.',
      lines: <ChordLine>[
        ChordLine(
          chords: <ChordEvent>[
            ChordEvent(root: 'A9'),
            ChordEvent(root: 'B/D#', bass: 'D#'),
          ],
          lyrics: 'Seguimos firmes na jornada,',
          beatLabels: <String>['4ª cabeça', 'virada'],
        ),
      ],
    ),
    SongSection(
      title: 'Refrão · explosão',
      dynamicMark: 'ff',
      barRange: 'Compasso 57 em diante',
      hint: 'FOH full · entrada de banda completa no 1.',
      lines: <ChordLine>[
        ChordLine(
          chords: <ChordEvent>[
            ChordEvent(root: 'C#m7'),
            ChordEvent(root: 'A9'),
          ],
          lyrics: 'Com gratidão e adoração,',
          beatLabels: <String>['1', '4'],
        ),
        ChordLine(
          chords: <ChordEvent>[
            ChordEvent(root: 'E'),
            ChordEvent(root: 'B'),
          ],
          lyrics: 'e a Tua casa nos acolhe em paz.',
          beatLabels: <String>['1', '4'],
        ),
      ],
    ),
    SongSection(
      title: 'Ponte · repetição dinâmica',
      dynamicMark: 'mf',
      barRange: 'Tomada gradual',
      lines: <ChordLine>[
        ChordLine(
          chords: <ChordEvent>[
            ChordEvent(root: 'C#m7'),
            ChordEvent(root: 'A9'),
          ],
          lyrics: 'Se a estrada for longa, eu sigo confiando em Ti.',
          beatLabels: <String>['1', '3'],
        ),
        ChordLine(
          chords: <ChordEvent>[
            ChordEvent(root: 'E'),
            ChordEvent(root: 'B'),
          ],
          lyrics: 'e a Tua mão me guiará.',
          beatLabels: <String>['1', '3'],
        ),
      ],
    ),
  ];

  String _transpor(String nome) {
    if (_semitons == 0) return nome;
    final match = RegExp(r'^([A-G][#]?)(.*)$').firstMatch(nome);
    if (match == null) return nome;
    final raiz = match.group(1)!;
    final resto = match.group(2) ?? '';
    final indice = _cromatico.indexOf(raiz);
    if (indice < 0) return nome;
    final novo = _cromatico[(indice + _semitons + 12) % 12];
    return '$novo$resto';
  }

  @override
  Widget build(BuildContext context) {
    final tomAtual = _transpor(widget.song.key);
    return PreviewPageScaffold(
      title: widget.song.title,
      subtitle:
          '${widget.song.artist} · ${widget.song.bpm} bpm · ${widget.song.timeSignature}',
      actions: <Widget>[
        IconButton(
          tooltip: 'Dicionário de acordes',
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => const ChordDictionaryScreen(),
            ),
          ),
          icon: const Icon(
            Icons.auto_stories_outlined,
            color: KentronColors.primary,
          ),
        ),
        IconButton(
          tooltip: 'Projeção & FOH',
          onPressed: () => Navigator.of(
            context,
          ).push(MaterialPageRoute<void>(builder: (_) => const FohScreen())),
          icon: const Icon(Icons.tv_outlined, color: KentronColors.primary),
        ),
      ],
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          const Row(
            children: <Widget>[
              Pill('Modo clássico', color: KentronColors.primary),
              Spacer(),
              PreviewNotice(),
            ],
          ),
          const SizedBox(height: 12),
          PreviewCard(
            child: Column(
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            'TOM',
                            style: KentronType.labelSm.copyWith(fontSize: 10),
                          ),
                          Text(
                            tomAtual,
                            style: KentronType.notationDisplay.copyWith(
                              fontSize: 28,
                              color: KentronColors.primary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    _PassoBotao(
                      icone: Icons.remove,
                      onTap: () => setState(() => _semitons -= 1),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Text(
                        _semitons == 0
                            ? 'Original (0)'
                            : '${_semitons > 0 ? '+' : ''}$_semitons st',
                        style: KentronType.labelSm,
                      ),
                    ),
                    _PassoBotao(
                      icone: Icons.add,
                      onTap: () => setState(() => _semitons += 1),
                    ),
                  ],
                ),
                const Divider(color: KentronColors.borderSubtle, height: 20),
                const Row(
                  children: <Widget>[
                    Expanded(
                      child: KeyValueRow(label: 'Capo', value: '0'),
                    ),
                    Expanded(
                      child: KeyValueRow(label: 'Métrica', value: '4/4'),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          for (final secao in _secoes) ...<Widget>[
            _BlocoDeSecao(secao: secao, transpor: _transpor),
            const SizedBox(height: 12),
          ],
          PreviewCard(
            color: KentronColors.surfaceContainer,
            child: Row(
              children: <Widget>[
                const Icon(
                  Icons.lightbulb_outline,
                  size: 18,
                  color: KentronColors.secondary,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Antecipação litúrgica: preparar crescendo gradual e a passagem na 4ª cabeça do pré-refrão.',
                    style: KentronType.bodyMd.copyWith(
                      fontSize: 13,
                      color: KentronColors.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          const PreviewNotice(),
        ],
      ),
    );
  }
}

class _PassoBotao extends StatelessWidget {
  const _PassoBotao({required this.icone, required this.onTap});

  final IconData icone;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          color: KentronColors.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: KentronColors.borderSubtle),
        ),
        child: Icon(icone, color: KentronColors.textPrimary),
      ),
    );
  }
}

class _BlocoDeSecao extends StatelessWidget {
  const _BlocoDeSecao({required this.secao, required this.transpor});

  final SongSection secao;
  final String Function(String) transpor;

  @override
  Widget build(BuildContext context) {
    return PreviewCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Pill('[ ${secao.title} ]', color: KentronColors.secondary),
              const Spacer(),
              Text(
                secao.barRange,
                style: KentronType.labelSm.copyWith(fontSize: 11),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: <Widget>[
              Text(
                'Dinâmica: ${secao.dynamicMark}',
                style: KentronType.labelSm.copyWith(
                  color: KentronColors.primary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          for (final linha in secao.lines)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Wrap(
                    spacing: 20,
                    children: <Widget>[
                      for (final acorde in linha.chords)
                        Text(
                          transpor(acorde.label),
                          style: KentronType.labelMd.copyWith(
                            color: KentronColors.primary,
                          ),
                        ),
                    ],
                  ),
                  Text(
                    linha.lyrics,
                    style: KentronType.bodyLg.copyWith(fontSize: 16),
                  ),
                ],
              ),
            ),
          if (secao.hint != null)
            Text(
              secao.hint!,
              style: KentronType.labelSm.copyWith(
                fontSize: 11,
                color: KentronColors.secondary,
              ),
            ),
        ],
      ),
    );
  }
}
