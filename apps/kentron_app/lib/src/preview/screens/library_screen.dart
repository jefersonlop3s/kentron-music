import 'package:material_ui/material_ui.dart';

import '../mock_data.dart';
import '../models.dart';
import '../theme/kentron_theme.dart';
import '../widgets/common.dart';
import 'audio_import_screen.dart';
import 'reader_screen.dart';

/// Biblioteca da prévia: acervo ordenado, filtros avançados, lista 6/8 com
/// stems e importador (brief: `biblioteca_*`).
class LibraryScreen extends StatefulWidget {
  const LibraryScreen({super.key});

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  final TextEditingController _busca = TextEditingController();
  String _ordem = 'Título (A–Z)';
  bool _somente68 = false;
  String _tomFiltro = 'Todos';

  List<LibrarySong> get _lista {
    final base = _somente68 ? kSongs68Stems : kLibrarySongs;
    final termo = _busca.text.trim().toLowerCase();
    final filtrada = base.where((song) {
      final casaBusca =
          termo.isEmpty ||
          song.title.toLowerCase().contains(termo) ||
          song.artist.toLowerCase().contains(termo) ||
          song.key.toLowerCase().contains(termo);
      final casaTom = _tomFiltro == 'Todos' || song.key.startsWith(_tomFiltro);
      return casaBusca && casaTom;
    }).toList();
    if (_ordem.contains('Z → A')) {
      filtrada.sort((a, b) => b.title.compareTo(a.title));
    } else if (_ordem.contains('BPM')) {
      filtrada.sort((a, b) => a.bpm.compareTo(b.bpm));
    } else {
      filtrada.sort((a, b) => a.title.compareTo(b.title));
    }
    return filtrada;
  }

  @override
  void dispose() {
    _busca.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final lista = _lista;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Row(
                children: <Widget>[
                  PreviewNotice(text: 'MIR SIMD · 84 faixas (exemplo)'),
                  Spacer(),
                  PreviewNotice(text: 'P2P sync · 4 músicos'),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _busca,
                onChanged: (_) => setState(() {}),
                style: KentronType.bodyMd,
                decoration: const InputDecoration(
                  hintText: 'Buscar título, autor, tom, métrica…',
                  prefixIcon: Icon(Icons.search, size: 20),
                  suffixIcon: Icon(Icons.mic_none, size: 20),
                  isDense: true,
                  contentPadding: EdgeInsets.symmetric(vertical: 12),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: <Widget>[
                  _ToggleIcon(
                    icon: Icons.grid_view,
                    active: false,
                    onTap: () {},
                  ),
                  const SizedBox(width: 6),
                  _ToggleIcon(
                    icon: Icons.view_agenda_outlined,
                    active: true,
                    onTap: () {},
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ActionChip(
                      avatar: const Icon(
                        Icons.sort,
                        size: 16,
                        color: KentronColors.onSurfaceVariant,
                      ),
                      label: Text(
                        _ordem,
                        style: KentronType.labelSm.copyWith(
                          color: KentronColors.textPrimary,
                        ),
                      ),
                      backgroundColor: KentronColors.surfaceContainer,
                      side: const BorderSide(color: KentronColors.borderSubtle),
                      onPressed: _abrirFiltros,
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: KentronColors.primaryContainer,
                      foregroundColor: KentronColors.textPrimary,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                    ),
                    onPressed: _abrirImportador,
                    icon: const Icon(Icons.add, size: 18),
                    label: Text(
                      'Importar',
                      style: KentronType.titleMd.copyWith(fontSize: 14),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: <Widget>[
                  Text(
                    _somente68
                        ? 'FILTRO 6/8 · ${lista.length} DE 84'
                        : 'ACERVO GERAL · 84 CIFRAS INDEXADAS',
                    style: KentronType.labelSm.copyWith(letterSpacing: 1),
                  ),
                  const Spacer(),
                  if (_somente68)
                    TextButton(
                      onPressed: () => setState(() => _somente68 = false),
                      child: Text(
                        'Limpar',
                        style: KentronType.labelSm.copyWith(
                          color: KentronColors.secondary,
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
            itemCount: lista.length + 1,
            separatorBuilder: (_, index) =>
                const Divider(height: 1, color: KentronColors.borderSubtle),
            itemBuilder: (context, index) {
              if (index == lista.length) {
                return const Padding(
                  padding: EdgeInsets.symmetric(vertical: 14),
                  child: Center(child: PreviewNotice()),
                );
              }
              final song = lista[index];
              return _LinhaDaMusica(
                song: song,
                onOpen: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => ReaderScreen(song: song),
                  ),
                ),
                onMenu: (acao) => _menuDaMusica(song, acao),
              );
            },
          ),
        ),
        Container(
          color: KentronColors.surfaceAlt,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            children: <Widget>[
              const Icon(
                Icons.check_box_outlined,
                size: 16,
                color: KentronColors.primary,
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'P2P mesh synced com 4 músicos',
                  style: KentronType.labelSm,
                ),
              ),
              Text(
                'PALCO PRONTO',
                style: KentronType.labelSm.copyWith(
                  color: KentronColors.secondary,
                  letterSpacing: 1,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  void _menuDaMusica(LibrarySong song, String acao) {
    switch (acao) {
      case 'estudo':
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Abrir “${song.title}” no Estudo (prévia)')),
        );
      case 'remover':
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Remover “${song.title}” (prévia — não remove nada)'),
          ),
        );
      default:
        Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => ReaderScreen(song: song)),
        );
    }
  }

  void _abrirFiltros() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setSheet) {
            const ordemOpcoes = <String>[
              'Título (A–Z)',
              'Título (Z → A)',
              'Artista (A–Z)',
              'Álbum / projeto',
              'Data de inclusão',
              'Andamento / BPM',
            ];
            const tons = <String>[
              'Todos',
              'A',
              'B',
              'C',
              'C#m',
              'D',
              'E',
              'F#',
              'G',
            ];
            const metricas = <String>['4/4', '6/8', '3/4', '12/8'];
            return Padding(
              padding: EdgeInsets.fromLTRB(
                16,
                0,
                16,
                MediaQuery.of(context).viewInsets.bottom + 16,
              ),
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        const Text(
                          'Ordenar e filtrar',
                          style: KentronType.headlineSm,
                        ),
                        const Spacer(),
                        TextButton(
                          onPressed: () => setSheet(() {
                            _ordem = 'Título (A–Z)';
                            _tomFiltro = 'Todos';
                            _somente68 = false;
                          }),
                          child: Text(
                            'Redefinir',
                            style: KentronType.labelSm.copyWith(
                              color: KentronColors.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                    ),
                    Text(
                      '84 MÚSICAS NO REPOSITÓRIO',
                      style: KentronType.labelSm.copyWith(letterSpacing: 1),
                    ),
                    const SizedBox(height: 16),
                    const SectionTitle('1. Ordenar por'),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: <Widget>[
                        for (final ordem in ordemOpcoes)
                          ChoiceChip(
                            label: Text(
                              ordem,
                              style: KentronType.labelSm.copyWith(
                                color: KentronColors.textPrimary,
                              ),
                            ),
                            selected: _ordem == ordem,
                            selectedColor: KentronColors.primaryContainer
                                .withValues(alpha: 0.5),
                            backgroundColor: KentronColors.surfaceContainer,
                            side: const BorderSide(
                              color: KentronColors.borderSubtle,
                            ),
                            onSelected: (_) => setSheet(() => _ordem = ordem),
                          ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    const SectionTitle('2. Filtrar por tom'),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      children: <Widget>[
                        for (final tom in tons)
                          ChoiceChip(
                            label: Text(
                              tom,
                              style: KentronType.labelSm.copyWith(
                                color: KentronColors.textPrimary,
                              ),
                            ),
                            selected: _tomFiltro == tom,
                            selectedColor: KentronColors.primaryContainer
                                .withValues(alpha: 0.5),
                            backgroundColor: KentronColors.surfaceContainer,
                            side: const BorderSide(
                              color: KentronColors.borderSubtle,
                            ),
                            onSelected: (_) => setSheet(() => _tomFiltro = tom),
                          ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    const SectionTitle('3. Métrica & andamento'),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      children: <Widget>[
                        for (final metrica in metricas)
                          ChoiceChip(
                            label: Text(
                              metrica,
                              style: KentronType.labelSm.copyWith(
                                color: KentronColors.textPrimary,
                              ),
                            ),
                            selected: metrica == '6/8' && _somente68,
                            selectedColor: KentronColors.secondary.withValues(
                              alpha: 0.25,
                            ),
                            backgroundColor: KentronColors.surfaceContainer,
                            side: const BorderSide(
                              color: KentronColors.borderSubtle,
                            ),
                            onSelected: (_) => setSheet(
                              () => _somente68 = metrica == '6/8'
                                  ? !_somente68
                                  : false,
                            ),
                          ),
                        for (final faixa in <String>['<70', '70–95', '>95'])
                          ChoiceChip(
                            label: Text(
                              faixa,
                              style: KentronType.labelSm.copyWith(
                                color: KentronColors.textPrimary,
                              ),
                            ),
                            selected: false,
                            backgroundColor: KentronColors.surfaceContainer,
                            side: const BorderSide(
                              color: KentronColors.borderSubtle,
                            ),
                            onSelected: (_) {},
                          ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    const SectionTitle('4. Recursos de palco & estúdio'),
                    PreviewCard(
                      color: KentronColors.surfaceContainer,
                      child: Column(
                        children: <Widget>[
                          Row(
                            children: <Widget>[
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Text(
                                      'Stems / multitrack pronta',
                                      style: KentronType.titleMd.copyWith(
                                        fontSize: 14,
                                      ),
                                    ),
                                    Text(
                                      'Playback e canais isolados',
                                      style: KentronType.labelSm.copyWith(
                                        fontSize: 11,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Switch(
                                value: _somente68,
                                onChanged: (novo) =>
                                    setSheet(() => _somente68 = novo),
                              ),
                            ],
                          ),
                          const Divider(color: KentronColors.borderSubtle),
                          Row(
                            children: <Widget>[
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Text(
                                      'Partitura / lead sheet',
                                      style: KentronType.titleMd.copyWith(
                                        fontSize: 14,
                                      ),
                                    ),
                                    Text(
                                      'Pauta com notação de arranjo',
                                      style: KentronType.labelSm.copyWith(
                                        fontSize: 11,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Switch(value: false, onChanged: (_) {}),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => Navigator.of(context).pop(),
                            child: Text(
                              'Limpar',
                              style: KentronType.titleMd.copyWith(
                                color: KentronColors.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: KentronColors.primaryContainer,
                            ),
                            onPressed: () {
                              setState(() {});
                              Navigator.of(context).pop();
                            },
                            child: Text(
                              'Aplicar filtros (${_lista.length})',
                              style: KentronType.titleMd.copyWith(fontSize: 14),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _abrirImportador() {
    const metodos = <(IconData, String, String)>[
      (
        Icons.graphic_eq,
        'Carregar áudio (MIR Rust)',
        'Detecção neural de tom, BPM e compasso',
      ),
      (
        Icons.description_outlined,
        'Arquivo .cho / ChordPro',
        'Importação direta de notação',
      ),
      (
        Icons.library_music_outlined,
        'MusicXML / Sibelius',
        'Pautas e polifonia completas',
      ),
      (Icons.content_paste, 'Colar cifra / letra', 'Parser do texto direto'),
    ];
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const Text('Métodos de entrada', style: KentronType.headlineSm),
            Text(
              'Partitura, áudio ou texto — o motor indexa o resto.',
              style: KentronType.bodyMd.copyWith(
                color: KentronColors.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),
            for (final (icone, titulo, detalhe) in metodos) ...<Widget>[
              PreviewCard(
                color: KentronColors.surfaceContainer,
                padding: const EdgeInsets.all(12),
                onTap: () {
                  Navigator.of(context).pop();
                  if (titulo.startsWith('Carregar áudio')) {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const AudioImportScreen(),
                      ),
                    );
                  } else {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          '$titulo — fluxo real na prévia (E-005 cobre a integração)',
                        ),
                      ),
                    );
                  }
                },
                child: Row(
                  children: <Widget>[
                    Icon(icone, color: KentronColors.primary, size: 20),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(titulo, style: KentronType.titleMd),
                          Text(
                            detalhe,
                            style: KentronType.labelSm.copyWith(fontSize: 11),
                          ),
                        ],
                      ),
                    ),
                    const Icon(
                      Icons.chevron_right,
                      size: 18,
                      color: KentronColors.onSurfaceVariant,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
            ],
          ],
        ),
      ),
    );
  }
}

class _ToggleIcon extends StatelessWidget {
  const _ToggleIcon({
    required this.icon,
    required this.active,
    required this.onTap,
  });

  final IconData icon;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(6),
      onTap: onTap,
      child: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: active
              ? KentronColors.primaryContainer.withValues(alpha: 0.4)
              : KentronColors.surfaceContainer,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: KentronColors.borderSubtle),
        ),
        child: Icon(
          icon,
          size: 18,
          color: active
              ? KentronColors.primary
              : KentronColors.onSurfaceVariant,
        ),
      ),
    );
  }
}

class _LinhaDaMusica extends StatelessWidget {
  const _LinhaDaMusica({
    required this.song,
    required this.onOpen,
    required this.onMenu,
  });

  final LibrarySong song;
  final VoidCallback onOpen;
  final ValueChanged<String> onMenu;

  Color get _corDoTom {
    if (song.key.contains('m')) return KentronColors.surfaceContainerHighest;
    if (song.key.contains('#')) return KentronColors.secondaryContainer;
    return KentronColors.primaryContainer;
  }

  Color get _corDoTextoDoTom {
    if (song.key.contains('m')) return KentronColors.onSurface;
    if (song.key.contains('#')) return KentronColors.onSecondaryContainer;
    return KentronColors.onPrimaryContainer;
  }

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onOpen,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Flexible(
                        child: Text(
                          song.title,
                          style: KentronType.titleMd.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (song.badge != null) ...<Widget>[
                        const SizedBox(width: 6),
                        Pill(song.badge!, color: KentronColors.secondary),
                      ],
                    ],
                  ),
                  Text(
                    '${song.artist}${song.recentLabel != null ? ' · ${song.recentLabel}' : ''}',
                    style: KentronType.labelSm.copyWith(fontSize: 11),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(
              width: 44,
              height: 32,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: _corDoTom,
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                song.key,
                style: KentronType.labelMd.copyWith(color: _corDoTextoDoTom),
              ),
            ),
            const SizedBox(width: 10),
            Text(
              '♪ ${song.bpm}',
              style: KentronType.labelSm.copyWith(
                color: KentronColors.secondary,
              ),
            ),
            const SizedBox(width: 10),
            Text(
              song.timeSignature,
              style: KentronType.labelSm.copyWith(
                color: KentronColors.textPrimary,
              ),
            ),
            PopupMenuButton<String>(
              icon: const Icon(
                Icons.more_vert,
                size: 18,
                color: KentronColors.onSurfaceVariant,
              ),
              color: KentronColors.surfaceContainerHigh,
              onSelected: onMenu,
              itemBuilder: (context) => const <PopupMenuEntry<String>>[
                PopupMenuItem<String>(
                  value: 'abrir',
                  child: Text('Abrir cifra'),
                ),
                PopupMenuItem<String>(
                  value: 'estudo',
                  child: Text('Abrir no Estudo'),
                ),
                PopupMenuItem<String>(value: 'remover', child: Text('Remover')),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
