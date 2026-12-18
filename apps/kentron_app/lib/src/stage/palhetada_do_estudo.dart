import 'package:core_l10n/core_l10n.dart';
import 'package:material_ui/material_ui.dart';

/// A direção de um golpe de palhetada.
enum GolpeDePalhetada { paraBaixo, paraCima }

/// Um padrão de palhetada em **meios pulsos**: cada tempo tem dois espaços (o
/// tempo e o contratempo); `null` é pausa.
class PadraoDePalhetada {
  const PadraoDePalhetada({required this.id, required this.golpes});

  /// `down`, `alternate` ou `syncopated` — a tela traduz pelo ARB.
  final String id;
  final List<GolpeDePalhetada?> golpes;
}

/// O numerador do compasso em `time` (`4/4` → 4, `3/4` → 3, `6/8` → 6).
///
/// `null` quando o compasso não é legível: a palhetada não afirma um compasso
/// que a obra não trouxe.
int? batidasDePalhetada(String? time) {
  if (time == null) return null;
  final numerador = int.tryParse(time.split('/').first.trim());
  if (numerador == null || numerador < 1 || numerador > 12) return null;
  return numerador;
}

List<GolpeDePalhetada?> _alternado(int pulsos) => <GolpeDePalhetada?>[
  for (var i = 0; i < pulsos * 2; i++)
    i.isEven ? GolpeDePalhetada.paraBaixo : GolpeDePalhetada.paraCima,
];

List<GolpeDePalhetada?> _soParaBaixo(int pulsos) => <GolpeDePalhetada?>[
  for (var i = 0; i < pulsos * 2; i++)
    i.isEven ? GolpeDePalhetada.paraBaixo : null,
];

List<GolpeDePalhetada?>? _sincopado(int pulsos) {
  const b = GolpeDePalhetada.paraBaixo;
  const c = GolpeDePalhetada.paraCima;
  return switch (pulsos) {
    3 => const <GolpeDePalhetada?>[b, null, b, c, b, c],
    4 => const <GolpeDePalhetada?>[b, null, b, c, null, c, b, c],
    6 => const <GolpeDePalhetada?>[
      b,
      null,
      b,
      c,
      null,
      c,
      b,
      null,
      b,
      c,
      null,
      c,
    ],
    _ => null,
  };
}

/// Os padrões disponíveis para um compasso de [pulsos] tempos.
///
/// Para 3, 4 e 6 pulsos há o padrão sincopado além de "para baixo" e
/// "alternado"; em outros numeradores ficam os dois primeiros (sem inventar uma
/// síncope para uma grade que não é a de 3, 4 ou 6). O catálogo é do estudo, não
/// do motor: nenhum padrão é atribuído à gravação sem escolha do músico.
List<PadraoDePalhetada> padroesDePalhetada(int pulsos) {
  final n = pulsos.clamp(1, 12);
  final lista = <PadraoDePalhetada>[
    PadraoDePalhetada(id: 'down', golpes: _soParaBaixo(n)),
    PadraoDePalhetada(id: 'alternate', golpes: _alternado(n)),
  ];
  final sincopado = _sincopado(n);
  if (sincopado != null) {
    lista.add(PadraoDePalhetada(id: 'syncopated', golpes: sincopado));
  }
  return lista;
}

/// O espaço (em meios pulsos) do padrão que está soando em [posicao].
///
/// Usa o BPM **detectado** (`widget.bpm`) sobre a posição de mídia: a velocidade
/// do player já escala a posição, então o pulso visual acompanha o BPM pedido
/// sem recalcular a fórmula. `null` quando não há BPM válido.
int? indiceDoGolpe(Duration posicao, double bpm, int quantidadeDeEspacos) {
  if (bpm <= 0 || quantidadeDeEspacos <= 0) return null;
  final segundos = posicao.inMicroseconds / 1000000.0;
  return (segundos * bpm / 60.0 * 2).floor() % quantidadeDeEspacos;
}

String nomeDoPadraoDePalhetada(CoreL10n l10n, String id) => switch (id) {
  'alternate' => l10n.studyStrumPatternAlternate,
  'syncopated' => l10n.studyStrumPatternSyncopated,
  _ => l10n.studyStrumPatternDown,
};

/// A faixa de **palhetada** do Estudo: o padrão escolhido pelo músico em uma
/// grade de meios pulsos, com o golpe atual aceso enquanto a reprodução anda.
///
/// Não há som de palhetada nem detecção no áudio: é um guia visual sincronizado
/// ao pulso do player. O compasso vem de `{time}`; sem ele, a faixa avisa que o
/// padrão é de 4 pulsos (não afirma um compasso).
class PalhetadaDoEstudo extends StatefulWidget {
  const PalhetadaDoEstudo({
    super.key,
    required this.time,
    required this.posicao,
    required this.tocando,
    required this.bpm,
    this.padraoInicial = 'down',
    this.aoMudarPadrao,
  });

  final String? time;
  final Duration posicao;
  final bool tocando;
  final double bpm;

  /// O padrão carregado das preferências; a tela avisa quando o músico troca.
  final String padraoInicial;
  final ValueChanged<String>? aoMudarPadrao;

  @override
  State<PalhetadaDoEstudo> createState() => _PalhetadaDoEstudoState();
}

class _PalhetadaDoEstudoState extends State<PalhetadaDoEstudo> {
  late String _padraoId;

  @override
  void initState() {
    super.initState();
    _padraoId = widget.padraoInicial;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = CoreL10n.of(context);
    final cores = Theme.of(context).colorScheme;
    final conhecido = batidasDePalhetada(widget.time);
    final pulsos = conhecido ?? 4;
    final padroes = padroesDePalhetada(pulsos);
    final padrao = padroes.firstWhere(
      (p) => p.id == _padraoId,
      orElse: () => padroes.first,
    );
    final ativo = widget.tocando
        ? indiceDoGolpe(widget.posicao, widget.bpm, padrao.golpes.length)
        : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            Text(
              l10n.studyStrumTitle,
              style: Theme.of(
                context,
              ).textTheme.labelSmall?.copyWith(color: cores.onSurfaceVariant),
            ),
            const SizedBox(width: 8),
            DropdownButton<String>(
              key: const Key('estudo-palhetada-padrao'),
              value: padrao.id,
              isDense: true,
              items: <DropdownMenuItem<String>>[
                for (final p in padroes)
                  DropdownMenuItem<String>(
                    value: p.id,
                    child: Text(nomeDoPadraoDePalhetada(l10n, p.id)),
                  ),
              ],
              onChanged: (id) {
                if (id == null || id == _padraoId) return;
                setState(() => _padraoId = id);
                widget.aoMudarPadrao?.call(id);
              },
            ),
          ],
        ),
        if (conhecido == null)
          Text(
            l10n.studyStrumNoMeter,
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: cores.onSurfaceVariant),
          ),
        const SizedBox(height: 4),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: <Widget>[
              for (var i = 0; i < padrao.golpes.length; i++) ...<Widget>[
                if (i > 0 && i.isEven) const SizedBox(width: 6),
                _CelulaDePalhetada(
                  key: ValueKey<String>('palhetada-slot-$i'),
                  golpe: padrao.golpes[i],
                  ativo: ativo == i,
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _CelulaDePalhetada extends StatelessWidget {
  const _CelulaDePalhetada({
    super.key,
    required this.golpe,
    required this.ativo,
  });

  final GolpeDePalhetada? golpe;
  final bool ativo;

  @override
  Widget build(BuildContext context) {
    final cores = Theme.of(context).colorScheme;
    final pausa = golpe == null;
    final fundo = pausa
        ? (ativo ? cores.primaryContainer : cores.surfaceContainerHighest)
        : (ativo ? cores.primary : cores.surfaceContainerHighest);
    final tinta = pausa
        ? cores.onSurfaceVariant
        : (ativo ? cores.onPrimary : cores.onSurface);
    return Container(
      key: ativo ? const Key('palhetada-ativa') : null,
      width: 28,
      height: 32,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: fundo,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: ativo ? cores.primary : cores.outlineVariant,
          width: ativo ? 1.5 : 1,
        ),
      ),
      child: pausa
          ? Icon(Icons.remove, size: 14, color: tinta)
          : Icon(
              golpe == GolpeDePalhetada.paraBaixo
                  ? Icons.arrow_downward
                  : Icons.arrow_upward,
              size: 18,
              color: tinta,
            ),
    );
  }
}
