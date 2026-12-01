import 'package:material_ui/material_ui.dart';

import '../mock_data.dart';
import '../models.dart';
import '../theme/kentron_theme.dart';
import '../widgets/common.dart';

/// Estudo da prévia — sessão de ensaio com stems, tablatura/clave de fá/drum
/// chart, velocidade com pitch lock e anotações (brief: `estudo_*`).
class StudyScreen extends StatefulWidget {
  const StudyScreen({super.key});

  @override
  State<StudyScreen> createState() => _StudyScreenState();
}

class _StudyScreenState extends State<StudyScreen> {
  static const List<double> _velocidades = <double>[0.75, 0.8, 0.9, 1.0];
  static const List<(String, String)> _presets = <(String, String)>[
    ('Padrão', 'mix completo'),
    ('Desacelerado 0.8×', 'pitch lock'),
    ('Cozinha rítmica', 'bumbo + baixo'),
    ('Grade DAW', 'multitrack'),
    ('Modo baixo', 'clave de fá'),
    ('Modo bateria', 'drum chart'),
  ];

  int _aba = 0;
  int _velocidade = 3;
  int _preset = 0;
  bool _tocando = true;
  final Set<String> _mutes = <String>{'Voz'};
  final Set<String> _solos = <String>{'Click'};
  late final TextEditingController _notas = TextEditingController(
    text:
        'Atenção: entrada suave no verso 2; dinâmica sobe no refrão final com prato de condução aberto.',
  );

  static const int _bpmBase = 72;

  int get _bpm => (_bpmBase * _velocidades[_velocidade]).round();

  @override
  void dispose() {
    _notas.dispose();
    super.dispose();
  }

  void _aplicarPreset(int indice) {
    setState(() {
      _preset = indice;
      final nome = _presets[indice].$1;
      if (nome == 'Desacelerado 0.8×') {
        _velocidade = 1;
        _aba = 0;
      } else if (nome == 'Cozinha rítmica') {
        _velocidade = 3;
        _aba = 3;
        _mutes
          ..clear()
          ..addAll(<String>{'Voz', 'Guitarras', 'Click'});
        _solos
          ..clear()
          ..addAll(<String>{'Baixo', 'Bateria'});
      } else if (nome == 'Modo baixo') {
        _aba = 2;
      } else if (nome == 'Modo bateria') {
        _aba = 3;
      } else {
        _velocidade = 3;
        _aba = 0;
        _mutes
          ..clear()
          ..add('Voz');
        _solos
          ..clear()
          ..add('Click');
      }
    });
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
              Row(
                children: <Widget>[
                  const Pill('Modo estudo', color: KentronColors.secondary),
                  const SizedBox(width: 8),
                  const PreviewNotice(text: 'Demucs ONNX ativo (fixture)'),
                  const Spacer(),
                  IconButton(
                    tooltip: 'Loop A–B',
                    onPressed: () {},
                    icon: const Icon(
                      Icons.repeat,
                      color: KentronColors.primary,
                    ),
                  ),
                ],
              ),
              const Text('Bondade de Deus', style: KentronType.headlineSm),
              Text(
                'Isaías Saad / Bethel Music · Tom G# (capo 1) · 6/8',
                style: KentronType.labelSm.copyWith(fontSize: 11),
              ),
              const SizedBox(height: 12),
              Row(
                children: <Widget>[
                  Expanded(
                    child: _Controle(
                      rotulo: 'Tom',
                      valor: 'G#',
                      detalhe: 'original (0)',
                      onMenos: () {},
                      onMais: () {},
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _Controle(
                      rotulo: 'Metrônomo',
                      valor: '$_bpm',
                      detalhe: '6/8 · ${_velocidades[_velocidade]}×',
                      destaque: true,
                      onMenos: () => setState(
                        () => _velocidade = (_velocidade - 1).clamp(0, 3),
                      ),
                      onMais: () => setState(
                        () => _velocidade = (_velocidade + 1).clamp(0, 3),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 40,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: _presets.length,
            separatorBuilder: (_, index) => const SizedBox(width: 6),
            itemBuilder: (context, index) => ChoiceChip(
              label: Text(
                _presets[index].$1,
                style: KentronType.labelSm.copyWith(
                  color: KentronColors.textPrimary,
                  fontSize: 11,
                ),
              ),
              selected: _preset == index,
              selectedColor: KentronColors.primaryContainer.withValues(
                alpha: 0.5,
              ),
              backgroundColor: KentronColors.surfaceContainer,
              side: const BorderSide(color: KentronColors.borderSubtle),
              onSelected: (_) => _aplicarPreset(index),
            ),
          ),
        ),
        const SizedBox(height: 12),
        const SectionTitle(
          'Perspectiva instrumental',
          trailing: PreviewNotice(text: 'página 1 de 4'),
        ),
        const SizedBox(height: 6),
        SizedBox(
          height: 44,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: <Widget>[
              for (var i = 0; i < 4; i++) ...<Widget>[
                _AbaInstrumento(
                  icone: <IconData>[
                    Icons.queue_music,
                    Icons.graphic_eq,
                    Icons.music_note,
                    Icons.album,
                  ][i],
                  label: <String>[
                    'Cifra & letra',
                    'Tablatura',
                    'Baixo (fá)',
                    'Drum chart',
                  ][i],
                  ativo: _aba == i,
                  onTap: () => setState(() => _aba = i),
                ),
                const SizedBox(width: 6),
              ],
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
                    Icons.equalizer,
                    size: 18,
                    color: KentronColors.primary,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Stems isolados',
                    style: KentronType.titleMd.copyWith(fontSize: 14),
                  ),
                  const Spacer(),
                  const PreviewNotice(text: 'audio sync 0 ms'),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: <Widget>[
                  for (final stem in kStems)
                    Expanded(
                      child: _CanalDeStem(
                        stem: stem,
                        mutado: _mutes.contains(stem.name),
                        solado: _solos.contains(stem.name),
                        onMute: () => setState(() {
                          _mutes.contains(stem.name)
                              ? _mutes.remove(stem.name)
                              : _mutes.add(stem.name);
                        }),
                        onSolo: () => setState(() {
                          _solos.contains(stem.name)
                              ? _solos.remove(stem.name)
                              : _solos.add(stem.name);
                        }),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: KentronColors.surfaceContainerLowest,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: <Widget>[
                    IconButton(
                      onPressed: () => setState(() => _tocando = !_tocando),
                      icon: Icon(
                        _tocando ? Icons.pause : Icons.play_arrow,
                        color: KentronColors.primary,
                        size: 28,
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          '01:42 / 05:18',
                          style: KentronType.labelMd.copyWith(fontSize: 13),
                        ),
                        Text(
                          'Verso 2 · compasso 34 · ${_tocando ? 'tocando' : 'pausado'} ${_velocidades[_velocidade]}×',
                          style: KentronType.labelSm.copyWith(
                            color: KentronColors.secondary,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                    const Spacer(),
                    TextButton(
                      onPressed: () =>
                          setState(() => _velocidade = (_velocidade + 1) % 4),
                      child: Text(
                        '${_velocidades[_velocidade]}×',
                        style: KentronType.labelSm.copyWith(
                          color: KentronColors.textPrimary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const Icon(
                      Icons.replay_10,
                      size: 20,
                      color: KentronColors.onSurfaceVariant,
                    ),
                    const SizedBox(width: 10),
                    const Icon(
                      Icons.forward_10,
                      size: 20,
                      color: KentronColors.onSurfaceVariant,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _Notacao(aba: _aba, velocidade: _velocidades[_velocidade], bpm: _bpm),
        const SizedBox(height: 12),
        PreviewCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  const Icon(
                    Icons.sticky_note_2_outlined,
                    size: 18,
                    color: KentronColors.secondary,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Minhas anotações de ensaio',
                    style: KentronType.titleMd.copyWith(fontSize: 14),
                  ),
                  const Spacer(),
                  const Pill('salvo local', color: KentronColors.primary),
                ],
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _notas,
                maxLines: 3,
                style: KentronType.bodyMd.copyWith(fontSize: 13),
                decoration: const InputDecoration(
                  hintText: 'Observações sobre timbres, dinâmica e entradas…',
                ),
              ),
              const SizedBox(height: 8),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: KentronColors.primaryContainer,
                  foregroundColor: KentronColors.textPrimary,
                  minimumSize: const Size.fromHeight(48),
                ),
                onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text(
                      'Sincronizar anotações com a banda (prévia — E-006)',
                    ),
                  ),
                ),
                icon: const Icon(
                  Icons.sync,
                  size: 18,
                  color: KentronColors.primary,
                ),
                label: Text(
                  'Sincronizar minhas anotações com a banda',
                  style: KentronType.titleMd.copyWith(fontSize: 13),
                ),
              ),
              const SizedBox(height: 6),
              Center(
                child: Text(
                  'Rede P2P ativa: 4 músicos conectados para este ensaio.',
                  style: KentronType.labelSm.copyWith(fontSize: 10),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Controle extends StatelessWidget {
  const _Controle({
    required this.rotulo,
    required this.valor,
    required this.detalhe,
    required this.onMenos,
    required this.onMais,
    this.destaque = false,
  });

  final String rotulo;
  final String valor;
  final String detalhe;
  final VoidCallback onMenos;
  final VoidCallback onMais;
  final bool destaque;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: KentronColors.surfaceContainer,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: KentronColors.borderSubtle),
      ),
      child: Row(
        children: <Widget>[
          _BotaoRedondo(icone: Icons.remove, onTap: onMenos),
          Expanded(
            child: Column(
              children: <Widget>[
                Text(
                  rotulo.toUpperCase(),
                  style: KentronType.labelSm.copyWith(
                    fontSize: 9,
                    letterSpacing: 0.8,
                  ),
                ),
                Text(
                  valor,
                  style: KentronType.notationMd.copyWith(
                    color: destaque
                        ? KentronColors.secondary
                        : KentronColors.primary,
                  ),
                ),
                Text(detalhe, style: KentronType.labelSm.copyWith(fontSize: 9)),
              ],
            ),
          ),
          _BotaoRedondo(icone: Icons.add, onTap: onMais),
        ],
      ),
    );
  }
}

class _BotaoRedondo extends StatelessWidget {
  const _BotaoRedondo({required this.icone, required this.onTap});

  final IconData icone;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: KentronColors.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Icon(icone, size: 18, color: KentronColors.textPrimary),
      ),
    );
  }
}

class _AbaInstrumento extends StatelessWidget {
  const _AbaInstrumento({
    required this.icone,
    required this.label,
    required this.ativo,
    required this.onTap,
  });

  final IconData icone;
  final String label;
  final bool ativo;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: ativo
              ? KentronColors.primaryContainer.withValues(alpha: 0.6)
              : KentronColors.surfaceAlt,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: ativo ? KentronColors.primary : KentronColors.borderSubtle,
          ),
        ),
        child: Row(
          children: <Widget>[
            Icon(
              icone,
              size: 16,
              color: ativo
                  ? KentronColors.primary
                  : KentronColors.onSurfaceVariant,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: KentronType.labelSm.copyWith(
                color: KentronColors.textPrimary,
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CanalDeStem extends StatelessWidget {
  const _CanalDeStem({
    required this.stem,
    required this.mutado,
    required this.solado,
    required this.onMute,
    required this.onSolo,
  });

  final StudyStem stem;
  final bool mutado;
  final bool solado;
  final VoidCallback onMute;
  final VoidCallback onSolo;

  @override
  Widget build(BuildContext context) {
    final nivel = mutado ? 0.06 : stem.level;
    return Column(
      children: <Widget>[
        Text(
          stem.name,
          style: KentronType.labelSm.copyWith(
            fontSize: 9,
            color: KentronColors.textPrimary,
          ),
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: 6),
        Fader(
          level: nivel,
          color: solado
              ? KentronColors.secondary
              : (stem.highlight
                    ? KentronColors.primary
                    : KentronColors.primaryContainer),
          height: 88,
        ),
        const SizedBox(height: 4),
        Text(
          mutado ? '-∞' : stem.dbLabel,
          style: KentronType.labelSm.copyWith(
            fontSize: 9,
            color: mutado
                ? KentronColors.error
                : KentronColors.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 4),
        Row(
          children: <Widget>[
            Expanded(
              child: InkWell(
                onTap: onMute,
                child: Container(
                  height: 26,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: mutado
                        ? KentronColors.errorContainer
                        : KentronColors.surfaceContainerHigh,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    'M',
                    style: KentronType.labelSm.copyWith(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 3),
            Expanded(
              child: InkWell(
                onTap: onSolo,
                child: Container(
                  height: 26,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: solado
                        ? KentronColors.secondaryContainer
                        : KentronColors.surfaceContainerHigh,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    'S',
                    style: KentronType.labelSm.copyWith(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// Área de notação: muda conforme a aba (cifra, tablatura, baixo, drum chart).
class _Notacao extends StatelessWidget {
  const _Notacao({
    required this.aba,
    required this.velocidade,
    required this.bpm,
  });

  final int aba;
  final double velocidade;
  final int bpm;

  @override
  Widget build(BuildContext context) {
    return PreviewCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(
                <IconData>[
                  Icons.lyrics_outlined,
                  Icons.graphic_eq,
                  Icons.music_note,
                  Icons.album_outlined,
                ][aba],
                size: 18,
                color: KentronColors.secondary,
              ),
              const SizedBox(width: 8),
              Text(
                <String>[
                  'Notação & dinâmica',
                  'Tablatura · afinação padrão (capo 1)',
                  'Clave de fá & numeração',
                  'Matriz rítmica do compasso',
                ][aba],
                style: KentronType.titleMd.copyWith(fontSize: 14),
              ),
              const Spacer(),
              PreviewNotice(text: '$bpm bpm · $velocidade×'),
            ],
          ),
          const SizedBox(height: 10),
          switch (aba) {
            0 => _cifra(context),
            1 => _tablatura(context),
            2 => _baixo(context),
            _ => _bateria(context),
          },
        ],
      ),
    );
  }

  Widget _cifra(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        for (final secao in kStudySections) ...<Widget>[
          Row(
            children: <Widget>[
              Pill('[ ${secao.title} ]', color: KentronColors.secondary),
              const Spacer(),
              Text(
                secao.barRange,
                style: KentronType.labelSm.copyWith(fontSize: 10),
              ),
            ],
          ),
          const SizedBox(height: 8),
          for (final linha in secao.lines) ...<Widget>[
            ChordLyricLine(linha),
            const SizedBox(height: 10),
          ],
          if (secao.hint != null)
            Text(
              secao.hint!,
              style: KentronType.labelSm.copyWith(
                fontSize: 11,
                color: KentronColors.onSurfaceVariant,
              ),
            ),
          const SizedBox(height: 12),
        ],
        Row(
          children: <Widget>[
            const Icon(
              Icons.description_outlined,
              size: 16,
              color: KentronColors.secondary,
            ),
            const SizedBox(width: 8),
            Text(
              'Cifra textual completa',
              style: KentronType.labelSm.copyWith(
                fontSize: 11,
                color: KentronColors.textPrimary,
              ),
            ),
            const Spacer(),
            const Pill(
              kExampleLyricNotice,
              color: KentronColors.onSurfaceVariant,
            ),
          ],
        ),
      ],
    );
  }

  Widget _tablatura(BuildContext context) {
    const tab =
        'e|----------------|----------------|\n'
        'B|------0---------|------0---------|\n'
        'G|----0---0---0---|----0---0---0---|\n'
        'D|--0-------0---0-|--0-------0---0-|\n'
        'A|4---------------|4---------------|\n'
        'E|----------------|----------------|';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const Row(
          children: <Widget>[
            Pill('compasso 33 · Gadd9', color: KentronColors.primary),
            SizedBox(width: 6),
            Pill('compasso 34 · C#m7(9)', color: KentronColors.primary),
            Spacer(),
            Pill('loop A–B ativo', color: KentronColors.secondary),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          tab,
          style: KentronType.labelSm.copyWith(
            fontFamily: KentronType.mono,
            fontSize: 12,
            color: KentronColors.primary,
            height: 1.5,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Dedilhado p · i · m · a — dotted 8th delay (330 ms) · reverb shimmer 45%',
          style: KentronType.labelSm.copyWith(fontSize: 11),
        ),
      ],
    );
  }

  Widget _baixo(BuildContext context) {
    const tab =
        'G|--------------------------------|\n'
        'D|--------------------------------|\n'
        'A|---------------4/6---6---4------|\n'
        'E|--4--4--4--4-------------6--4---|';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            const Pill('Nashville · baixista', color: KentronColors.secondary),
            const Spacer(),
            Text(
              'Compassos 47 – 52',
              style: KentronType.labelSm.copyWith(fontSize: 10),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          tab,
          style: KentronType.labelSm.copyWith(
            fontFamily: KentronType.mono,
            fontSize: 12,
            color: KentronColors.primary,
            height: 1.5,
          ),
        ),
        const SizedBox(height: 8),
        const KeyValueRow(label: 'Tônica do trecho', value: 'B/D# @ c.49'),
        const KeyValueRow(
          label: 'Anotação do regente',
          value: 'sustain longo · oitavas no D#',
        ),
        const SizedBox(height: 4),
        Text(
          'Fretboard E maior: E · B · C# · A — subdom., ghost no tempo 2, oitava no tempo 4.',
          style: KentronType.labelSm.copyWith(fontSize: 11),
        ),
      ],
    );
  }

  Widget _bateria(BuildContext context) {
    const pulsos = <String>['1', '&', '2', '&', '3', '&', '4', '&'];
    const matriz = <(String, String, List<int>)>[
      (
        'Cúpula / pratos',
        'cúpula no 1 e 3 · crash no 4&',
        <int>[0, 2, 4, 6, 7],
      ),
      ('Caixa / aro', 'aro no tempo 3 + ghost notes', <int>[1, 2, 5]),
      ('Bumbo', '4 tempos firmes + síncope no 4&', <int>[0, 2, 4, 6, 7]),
      (
        'Chimbal',
        'pulsos contínuos (8 colcheias)',
        <int>[0, 1, 2, 3, 4, 5, 6, 7],
      ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            const Pill('compasso 44 de 64', color: KentronColors.primary),
            const SizedBox(width: 6),
            const Pill(
              '4/4 · adágio solene',
              color: KentronColors.onSurfaceVariant,
            ),
            const Spacer(),
            Text(
              '+3 dB click master',
              style: KentronType.labelSm.copyWith(
                fontSize: 10,
                color: KentronColors.secondary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: <Widget>[
            const SizedBox(width: 110),
            for (final pulso in pulsos)
              Expanded(
                child: Center(
                  child: Text(
                    pulso,
                    style: KentronType.labelSm.copyWith(fontSize: 10),
                  ),
                ),
              ),
          ],
        ),
        for (final (nome, detalhe, ativos) in matriz)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: <Widget>[
                SizedBox(
                  width: 110,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        nome,
                        style: KentronType.labelSm.copyWith(
                          fontSize: 11,
                          color: KentronColors.textPrimary,
                        ),
                      ),
                      Text(
                        detalhe,
                        style: KentronType.labelSm.copyWith(fontSize: 9),
                      ),
                    ],
                  ),
                ),
                for (var i = 0; i < 8; i++)
                  Expanded(
                    child: Center(
                      child: Container(
                        width: 12,
                        height: 12,
                        decoration: BoxDecoration(
                          color: ativos.contains(i)
                              ? KentronColors.primary
                              : KentronColors.surfaceContainerHighest,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        const SizedBox(height: 8),
        Text(
          kGrooveExercise,
          style: KentronType.labelSm.copyWith(
            fontSize: 11,
            color: KentronColors.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}
