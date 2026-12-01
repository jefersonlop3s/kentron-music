import 'package:material_ui/material_ui.dart';

import '../mock_data.dart';
import '../models.dart';
import '../theme/kentron_theme.dart';
import '../widgets/common.dart';

/// Agenda & Setlists da prévia — evento, montagem, reordenação, transposição
/// coletiva, export/nuvem e sync P2P (brief: `agenda_*`).
class AgendaScreen extends StatefulWidget {
  const AgendaScreen({super.key});

  @override
  State<AgendaScreen> createState() => _AgendaScreenState();
}

class _AgendaScreenState extends State<AgendaScreen> {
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

  int _semitons = 0;
  bool _preservarCapo = true;
  bool _editando = false;
  late final List<SetlistSong> _setlist = List<SetlistSong>.of(kSetlist);

  String _transpor(String nome) {
    if (_semitons == 0) return nome;
    final match = RegExp(r'^([A-G][#]?b?)(.*)$').firstMatch(nome);
    if (match == null) return nome;
    var raiz = match.group(1)!;
    if (raiz.endsWith('b')) {
      const bemois = <String, String>{
        'Db': 'C#',
        'Eb': 'D#',
        'Gb': 'F#',
        'Ab': 'G#',
        'Bb': 'A#',
        'Cb': 'B',
        'Fb': 'E',
      };
      raiz = bemois[raiz] ?? raiz;
    }
    final indice = _cromatico.indexOf(raiz);
    if (indice < 0) return nome;
    return '${_cromatico[(indice + _semitons + 12) % 12]}${match.group(2)}';
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: <Widget>[
        PreviewCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Row(
                children: <Widget>[
                  Pill('Próximo evento', color: KentronColors.secondary),
                  Spacer(),
                  PreviewNotice(),
                ],
              ),
              const SizedBox(height: 8),
              const Text(kAgendaEventTitle, style: KentronType.headlineSm),
              const SizedBox(height: 4),
              Row(
                children: <Widget>[
                  const Icon(
                    Icons.schedule,
                    size: 14,
                    color: KentronColors.primary,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    '$kAgendaEventWhen · $kAgendaEventWhere',
                    style: KentronType.labelSm.copyWith(fontSize: 11),
                  ),
                  const Spacer(),
                  const Pill(kAgendaReadiness, color: KentronColors.primary),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: <Widget>[
                  for (final pessoa in kAgendaTeam)
                    Pill(
                      pessoa,
                      color: KentronColors.onSurfaceVariant,
                      bg: KentronColors.surfaceContainer,
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: <Widget>[
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _abrirSync(),
                      icon: const Icon(
                        Icons.sensors,
                        size: 16,
                        color: KentronColors.primary,
                      ),
                      label: Text(
                        'Sincronizar',
                        style: KentronType.labelSm.copyWith(
                          color: KentronColors.textPrimary,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _abrirExport(),
                      icon: const Icon(
                        Icons.cloud_upload_outlined,
                        size: 16,
                        color: KentronColors.secondary,
                      ),
                      label: Text(
                        'Exportar',
                        style: KentronType.labelSm.copyWith(
                          color: KentronColors.textPrimary,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Repetir último evento (prévia — reaproveita o setlist anterior)',
                          ),
                        ),
                      ),
                      icon: const Icon(
                        Icons.replay,
                        size: 16,
                        color: KentronColors.onSurfaceVariant,
                      ),
                      label: Text(
                        'Repetir',
                        style: KentronType.labelSm.copyWith(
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
                    Icons.swap_vert,
                    size: 18,
                    color: KentronColors.primary,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Transposição coletiva',
                    style: KentronType.titleMd.copyWith(fontSize: 14),
                  ),
                  const Spacer(),
                  if (_semitons != 0)
                    Pill(
                      '${_semitons > 0 ? '+' : ''}$_semitons st · intervalo M2',
                      color: KentronColors.secondary,
                    )
                  else
                    const Pill('tons originais', color: KentronColors.primary),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'Ajuste global de semitons preservando as distâncias intervalares e as modulações planejadas.',
                style: KentronType.bodyMd.copyWith(
                  fontSize: 13,
                  color: KentronColors.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: <Widget>[
                  for (final passo in <int>[-3, -2, -1, 0, 1, 2, 3, 4, 5])
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 2),
                        child: InkWell(
                          onTap: () => setState(() => _semitons = passo),
                          child: Container(
                            height: 40,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: _semitons == passo
                                  ? (_semitons == 0
                                        ? KentronColors.primaryContainer
                                              .withValues(alpha: 0.5)
                                        : KentronColors.secondary.withValues(
                                            alpha: 0.2,
                                          ))
                                  : KentronColors.surfaceContainer,
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: _semitons == passo
                                    ? (_semitons == 0
                                          ? KentronColors.primary
                                          : KentronColors.secondary)
                                    : KentronColors.borderSubtle,
                              ),
                            ),
                            child: Text(
                              passo == 0
                                  ? '0'
                                  : '${passo > 0 ? '+' : ''}$passo',
                              style: KentronType.labelSm.copyWith(
                                color: _semitons == passo
                                    ? KentronColors.textPrimary
                                    : KentronColors.onSurfaceVariant,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      'Preservar capo nos violões (capo 2/3 ajustados automaticamente)',
                      style: KentronType.labelSm.copyWith(fontSize: 11),
                    ),
                  ),
                  Switch(
                    value: _preservarCapo,
                    onChanged: (novo) => setState(() => _preservarCapo = novo),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: <Widget>[
            const Expanded(child: SectionTitle('Setlist · ~24 min')),
            TextButton.icon(
              onPressed: () => setState(() => _editando = !_editando),
              icon: Icon(
                _editando ? Icons.check : Icons.timeline,
                size: 16,
                color: KentronColors.primary,
              ),
              label: Text(
                _editando ? 'Concluir' : 'Reordenar',
                style: KentronType.labelSm.copyWith(
                  color: KentronColors.primary,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        if (_editando)
          SizedBox(
            height: _setlist.length * 96.0,
            child: ReorderableListView.builder(
              buildDefaultDragHandles: true,
              itemCount: _setlist.length,
              onReorderItem: (antigo, novo) {
                setState(() {
                  final item = _setlist.removeAt(antigo);
                  _setlist.insert(novo, item);
                  for (var i = 0; i < _setlist.length; i++) {
                    _setlist[i] = SetlistSong(
                      position: i + 1,
                      title: _setlist[i].title,
                      artist: _setlist[i].artist,
                      key: _setlist[i].key,
                      bpm: _setlist[i].bpm,
                      timeSignature: _setlist[i].timeSignature,
                      capo: _setlist[i].capo,
                      stemsLabel: _setlist[i].stemsLabel,
                      durationLabel: _setlist[i].durationLabel,
                      transition: _setlist[i].transition,
                      originalKey: _setlist[i].originalKey,
                    );
                  }
                });
              },
              itemBuilder: (context, index) => _ItemDoSetlist(
                key: ValueKey<String>(
                  '${_setlist[index].position}-${_setlist[index].title}',
                ),
                song: _setlist[index],
                tom: _transpor(_setlist[index].key.split(' ').first),
                editando: true,
              ),
            ),
          )
        else
          for (final song in _setlist)
            _ItemDoSetlist(
              song: song,
              tom: _transpor(song.key.split(' ').first),
              editando: false,
            ),
        const SizedBox(height: 8),
        PreviewCard(
          color: KentronColors.surfaceContainer,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  const Icon(
                    Icons.flag_outlined,
                    size: 16,
                    color: KentronColors.secondary,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Instruções de palco & transição',
                    style: KentronType.titleMd.copyWith(fontSize: 14),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'Aviso do líder FOH: transição direta da música 1 para a 2, sem intervalo de fala; a bateria mantém o 6/8 no chimbal durante o pad de transição.',
                style: KentronType.bodyMd.copyWith(
                  fontSize: 13,
                  color: KentronColors.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 6),
              const PreviewNotice(),
            ],
          ),
        ),
      ],
    );
  }

  void _abrirSync() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Row(
                children: <Widget>[
                  Icon(Icons.sensors, size: 20, color: KentronColors.primary),
                  SizedBox(width: 8),
                  Text('Transmissão P2P mesh', style: KentronType.headlineSm),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                '6/6 confirmados (100%) · 1.4 ms AVG (fixture)',
                style: KentronType.labelSm.copyWith(
                  color: KentronColors.primary,
                ),
              ),
              const SizedBox(height: 12),
              for (final node in kMeshNodes)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    children: <Widget>[
                      Container(
                        width: 34,
                        height: 34,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: KentronColors.primaryContainer,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          node.initials,
                          style: KentronType.labelSm.copyWith(fontSize: 11),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              '${node.name} · ${node.instrument.split('·').first.trim()}',
                              style: KentronType.titleMd.copyWith(fontSize: 13),
                            ),
                            Text(
                              '${node.device} · ${node.latency}',
                              style: KentronType.labelSm.copyWith(fontSize: 10),
                            ),
                          ],
                        ),
                      ),
                      const Icon(
                        Icons.check_circle,
                        size: 16,
                        color: KentronColors.primary,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'ACK',
                        style: KentronType.labelSm.copyWith(
                          color: KentronColors.primary,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 8),
              const PreviewCard(
                color: KentronColors.surfaceContainer,
                child: Column(
                  children: <Widget>[
                    KeyValueRow(
                      label: 'Protocolo P2P',
                      value: 'Matrix E2EE + Iroh',
                    ),
                    KeyValueRow(label: 'Topologia', value: 'Full mesh (6 nós)'),
                    KeyValueRow(
                      label: 'Payload',
                      value: '18 cifras .cho · 142 KB',
                    ),
                    KeyValueRow(label: 'Criptografia', value: 'Olm/Megolm'),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: KentronColors.primaryContainer,
                  foregroundColor: KentronColors.textPrimary,
                  minimumSize: const Size.fromHeight(52),
                ),
                onPressed: () => Navigator.of(context).pop(),
                child: Text(
                  'Iniciar palco ao vivo com a banda',
                  style: KentronType.titleMd.copyWith(fontSize: 14),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _abrirExport() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Row(
                children: <Widget>[
                  Icon(
                    Icons.cloud_upload_outlined,
                    size: 20,
                    color: KentronColors.secondary,
                  ),
                  SizedBox(width: 8),
                  Text(
                    'Export & nuvem conectada',
                    style: KentronType.headlineSm,
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                '842 MB compactados · sha256 7f8a9d18…c041 · íntegro & assinado (fixture)',
                style: KentronType.labelSm.copyWith(fontSize: 10),
              ),
              const SizedBox(height: 12),
              for (final conta in kCloudAccounts)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    children: <Widget>[
                      const Icon(
                        Icons.cloud_done_outlined,
                        size: 16,
                        color: KentronColors.primary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              conta.name,
                              style: KentronType.titleMd.copyWith(fontSize: 13),
                            ),
                            Text(
                              conta.detail,
                              style: KentronType.labelSm.copyWith(fontSize: 10),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        conta.status,
                        style: KentronType.labelSm.copyWith(
                          color: KentronColors.primary,
                          fontSize: 10,
                        ),
                      ),
                    ],
                  ),
                ),
              const Divider(color: KentronColors.borderSubtle),
              const SectionTitle(
                'Status dos dispositivos',
                trailing: Pill('5 / 6 prontos', color: KentronColors.secondary),
              ),
              const SizedBox(height: 8),
              for (final dispositivo in kDeviceSync)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Row(
                    children: <Widget>[
                      SizedBox(
                        width: 40,
                        child: Text(
                          dispositivo.initials,
                          style: KentronType.labelSm.copyWith(
                            color: KentronColors.primary,
                            fontSize: 11,
                          ),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          '${dispositivo.name} · ${dispositivo.role}',
                          style: KentronType.labelSm.copyWith(
                            color: KentronColors.textPrimary,
                            fontSize: 11,
                          ),
                        ),
                      ),
                      Text(
                        dispositivo.status,
                        style: KentronType.labelSm.copyWith(fontSize: 10),
                      ),
                    ],
                  ),
                ),
              const Divider(color: KentronColors.borderSubtle),
              const SectionTitle('Formatos empacotados (.zip)'),
              const SizedBox(height: 8),
              for (final componente in kExportComponents)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    children: <Widget>[
                      const Icon(
                        Icons.inventory_2_outlined,
                        size: 16,
                        color: KentronColors.primary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              componente.title,
                              style: KentronType.titleMd.copyWith(fontSize: 13),
                            ),
                            Text(
                              componente.detail,
                              style: KentronType.labelSm.copyWith(fontSize: 10),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        componente.sizeLabel,
                        style: KentronType.labelSm.copyWith(
                          color: KentronColors.secondary,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 12),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: KentronColors.primaryContainer,
                  foregroundColor: KentronColors.textPrimary,
                  minimumSize: const Size.fromHeight(52),
                ),
                onPressed: () => Navigator.of(context).pop(),
                child: Text(
                  'Enviar pacote para a banda (mesh)',
                  style: KentronType.titleMd.copyWith(fontSize: 14),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ItemDoSetlist extends StatelessWidget {
  const _ItemDoSetlist({
    super.key,
    required this.song,
    required this.tom,
    required this.editando,
  });

  final SetlistSong song;
  final String tom;
  final bool editando;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: PreviewCard(
        color: KentronColors.surfaceContainerLow,
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                SizedBox(
                  width: 34,
                  child: Text(
                    '#${song.position.toString().padLeft(2, '0')}',
                    style: KentronType.labelSm.copyWith(
                      color: KentronColors.secondary,
                      fontSize: 11,
                    ),
                  ),
                ),
                Expanded(
                  child: Text(
                    song.title,
                    style: KentronType.titleMd.copyWith(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                if (editando)
                  const Icon(
                    Icons.drag_handle,
                    size: 18,
                    color: KentronColors.onSurfaceVariant,
                  ),
                if (!editando)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: KentronColors.primaryContainer.withValues(
                        alpha: 0.35,
                      ),
                      borderRadius: BorderRadius.circular(5),
                    ),
                    child: Text(
                      tom,
                      style: KentronType.labelSm.copyWith(
                        color: KentronColors.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 2),
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    song.artist,
                    style: KentronType.labelSm.copyWith(fontSize: 11),
                  ),
                ),
                Text(
                  '${song.bpm} BPM · ${song.timeSignature}${song.stemsLabel != null ? ' · ${song.stemsLabel}' : ''}',
                  style: KentronType.labelSm.copyWith(fontSize: 10),
                ),
              ],
            ),
            if (song.originalKey != null) ...<Widget>[
              const SizedBox(height: 4),
              Row(
                children: <Widget>[
                  if (song.originalKey != tom.split(' ').first)
                    Pill(
                      'original: ${song.originalKey}',
                      color: KentronColors.onSurfaceVariant,
                      bg: KentronColors.surfaceContainer,
                    )
                  else
                    const Pill(
                      'sem transposição',
                      color: KentronColors.onSurfaceVariant,
                      bg: KentronColors.surfaceContainer,
                    ),
                  const SizedBox(width: 6),
                  if (song.capo != null)
                    Pill(
                      song.capo!,
                      color: KentronColors.onSurfaceVariant,
                      bg: KentronColors.surfaceContainer,
                    ),
                  const Spacer(),
                  if (song.durationLabel != null)
                    Text(
                      song.durationLabel!,
                      style: KentronType.labelSm.copyWith(fontSize: 10),
                    ),
                ],
              ),
            ],
            if (song.transition != null) ...<Widget>[
              const SizedBox(height: 6),
              Text(
                song.transition!,
                style: KentronType.labelSm.copyWith(
                  fontSize: 10,
                  color: KentronColors.secondary,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
