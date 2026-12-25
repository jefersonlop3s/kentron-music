import 'dart:math' as math;

import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:material_ui/material_ui.dart';

/// A **grade da bateria** (E-005 F3.4): cada peça numa faixa, os golpes no tempo
/// em que o motor os reconheceu no stem de percussão.
///
/// A ordem das faixas é a de cima para baixo como um baterista lê um chart:
/// pratos e chimbau em cima, tons no meio, caixa e bumbo embaixo.
class DrumChart extends StatelessWidget {
  const DrumChart({
    super.key,
    required this.golpes,
    required this.duracao,
    required this.rotulos,
    this.compassoS,
    this.batidas,
    this.resumo,
  });

  /// As peças na ordem de cima para baixo da grade.
  static const List<String> pecas = <String>[
    'crash',
    'hihat',
    'rack_tom',
    'floor_tom',
    'snare',
    'kick',
  ];

  /// A altura de cada faixa.
  static const double alturaDaFaixa = 22;

  /// A largura reservada ao rótulo da peça.
  static const double larguraDoRotulo = 76;

  final List<GolpePeca> golpes;
  final Duration duracao;

  /// Nome da peça (`kick`, `snare`, …) → rótulo já localizado.
  final Map<String, String> rotulos;

  /// A duração da barra (motor), para as linhas do pulso.
  final double? compassoS;
  final int? batidas;

  /// O resumo já localizado (`Bumbo 12 · Caixa 20`); `null` esconde.
  final String? resumo;

  /// Quantos golpes de cada peça — a contagem que o resumo mostra.
  static Map<String, int> contagem(List<GolpePeca> golpes) {
    final contagem = <String, int>{};
    for (final golpe in golpes) {
      contagem[golpe.peca] = (contagem[golpe.peca] ?? 0) + 1;
    }
    return contagem;
  }

  @override
  Widget build(BuildContext context) {
    final cores = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        for (final peca in pecas)
          Row(
            children: <Widget>[
              SizedBox(
                width: larguraDoRotulo,
                height: alturaDaFaixa,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    rotulos[peca] ?? peca,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                ),
              ),
              Expanded(
                child: SizedBox(
                  height: alturaDaFaixa,
                  child: CustomPaint(
                    painter: _FaixaDeGolpes(
                      golpes: golpes
                          .where((GolpePeca golpe) => golpe.peca == peca)
                          .toList(),
                      duracao: duracao,
                      compassoS: compassoS,
                      batidas: batidas,
                      cor: cores.primary,
                      grade: cores.onSurface.withValues(alpha: 0.18),
                    ),
                  ),
                ),
              ),
            ],
          ),
        if (resumo != null)
          Text(
            resumo!,
            style: TextStyle(
              fontFamily: KentronType.mono,
              fontSize: 12,
              color: cores.onSurfaceVariant,
            ),
          ),
      ],
    );
  }
}

/// Pinta uma faixa: as linhas do pulso e os golpes daquela peça.
class _FaixaDeGolpes extends CustomPainter {
  const _FaixaDeGolpes({
    required this.golpes,
    required this.duracao,
    required this.compassoS,
    required this.batidas,
    required this.cor,
    required this.grade,
  });

  final List<GolpePeca> golpes;
  final Duration duracao;
  final double? compassoS;
  final int? batidas;
  final Color cor;
  final Color grade;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;
    final totalS = math.max(duracao.inMicroseconds / 1e6, 0.001);

    // Linhas do pulso: dão o tempo sem precisar de número em cada faixa.
    final compasso = compassoS;
    final batidasNoCompasso = batidas ?? 0;
    if (compasso != null && compasso > 0 && batidasNoCompasso > 0) {
      final batida = compasso / batidasNoCompasso;
      if (batida / totalS * size.width >= 6) {
        var indice = 0;
        for (var s = 0.0; s <= totalS + 1e-6; s += batida, indice++) {
          final x = s / totalS * size.width;
          canvas.drawLine(
            Offset(x, 0),
            Offset(x, size.height),
            Paint()
              ..color = grade.withValues(
                alpha: indice % batidasNoCompasso == 0 ? 0.45 : 0.18,
              )
              ..strokeWidth = 1,
          );
        }
      }
    }

    // Os golpes.
    final tinta = Paint()..color = cor;
    final centro = size.height / 2;
    for (final golpe in golpes) {
      final x = (golpe.tempoS / totalS).clamp(0.0, 1.0) * size.width;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(x, centro), width: 5, height: 10),
          const Radius.circular(2),
        ),
        tinta,
      );
    }
  }

  @override
  bool shouldRepaint(_FaixaDeGolpes anterior) =>
      anterior.duracao != duracao ||
      anterior.compassoS != compassoS ||
      anterior.batidas != batidas ||
      anterior.cor != cor ||
      anterior.golpes.length != golpes.length ||
      !identical(anterior.golpes, golpes);
}
