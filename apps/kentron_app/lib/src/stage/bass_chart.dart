import 'dart:math' as math;

import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:material_ui/material_ui.dart';

/// O **gráfico do baixo** (E-005 F3.4): a pauta em clave de fá com a nota que o
/// motor sustenta em cada trecho da música.
///
/// A leitura vertical é a altura (o contorno melódico do baixo); a horizontal, o
/// tempo. Cada trecho é uma barra do comprimento que ele dura — como numa cifra
/// com o baixo escrito, e não uma lista de nomes fora do tempo.
class BassChart extends StatelessWidget {
  const BassChart({
    super.key,
    required this.trechos,
    required this.duracao,
    this.resumo,
    this.onTap,
  });

  final List<BaixoTrecho> trechos;

  /// Duração total da música, para a escala do tempo.
  final Duration duracao;

  /// O resumo já localizado das notas (ex.: `E2 · G2 · A2`); `null` esconde.
  final String? resumo;

  /// Toque na pauta — o gesto leva à partitura (que ainda não existe).
  final VoidCallback? onTap;

  /// A altura do desenho da pauta.
  static const double altura = 120;

  /// Os passos **diatônicos** do MIDI: 7 por oitava, na ordem da pauta.
  ///
  /// `C4` (MIDI 60) = 28. A linha de baixo da pauta de fá é `G2` (MIDI 43) = 18.
  static int diatonico(int midi) {
    const passos = <int>[0, 1, 1, 2, 2, 3, 3, 4, 4, 5, 5, 6];
    return (midi ~/ 12 - 1) * 7 + passos[midi % 12];
  }

  /// O deslocamento vertical de `midi`, em **meios-espaços** a partir da linha
  /// de baixo da pauta: `0` = sobre a linha; `1` = no espaço logo acima.
  static int meiosEspacos(int midi) => diatonico(midi) - diatonico(43);

  /// Quantos passos diatônicos deslocar para a **mediana** cair na pauta.
  ///
  /// `G1` (a linha do baixo real) fica 7 passos abaixo: desenhar no lugar
  /// literal virava uma segunda linha de notas ilegível (dono, 2026-12-06).
  /// O deslocamento é múltiplo de 7 (uma oitava) e a tela marca `8vb`/`8va`.
  static int deslocamentoDaOitava(List<int> midis) {
    if (midis.isEmpty) return 0;
    final meios = midis.map(meiosEspacos).toList()..sort();
    final mediana = meios[meios.length ~/ 2];
    var deslocamento = 0;
    while (mediana + deslocamento < 0) {
      deslocamento += 7;
    }
    while (mediana + deslocamento > 6) {
      deslocamento -= 7;
    }
    return deslocamento;
  }

  @override
  Widget build(BuildContext context) {
    final cores = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: SizedBox(
            height: altura,
            width: double.infinity,
            child: CustomPaint(
              painter: _PautaDoBaixo(
                trechos: trechos,
                duracao: duracao,
                tinta: cores.onSurface.withValues(alpha: 0.55),
                nota: cores.primary,
              ),
            ),
          ),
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

/// Pinta a pauta de fá e as notas do baixo no tempo.
class _PautaDoBaixo extends CustomPainter {
  const _PautaDoBaixo({
    required this.trechos,
    required this.duracao,
    required this.tinta,
    required this.nota,
  });

  final List<BaixoTrecho> trechos;
  final Duration duracao;
  final Color tinta;
  final Color nota;

  /// O espaço entre as linhas da pauta.
  static const double espaco = 8;

  /// Onde a linha de baixo da pauta fica (a partir do topo).
  static const double _base = BassChart.altura - 48;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0) return;
    final largura = size.width;
    final linha = Paint()
      ..color = tinta
      ..strokeWidth = 1;

    // As cinco linhas da pauta.
    for (var i = 0; i < 5; i++) {
      final y = _base - i * espaco;
      canvas.drawLine(Offset(0, y), Offset(largura, y), linha);
    }

    // A clave de fá: onde ela existe na fonte do sistema; sem ela, a pauta
    // continua legível pelas linhas (e o cabeçalho diz que é o baixo).
    final clave = TextPainter(
      text: TextSpan(
        text: '𝄢',
        style: TextStyle(color: tinta, fontSize: 28, height: 1),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    clave.paint(canvas, Offset(2, _base - 3 * espaco - clave.height / 2 + 1));

    if (trechos.isEmpty) return;
    final totalS = math.max(duracao.inMicroseconds / 1e6, 0.001);

    // A linha do baixo pode estar **abaixo** da pauta (G1/A1): desenhar no
    // lugar literal exigia sete linhas suplementares e virava uma segunda
    // "linha" ilegível (dono, 2026-12-06). Desloca a **oitava** até a mediana
    // cair na pauta e marca `8vb` — a altura dita continua na lista de notas.
    final deslocamento = BassChart.deslocamentoDaOitava(
      trechos.map((t) => t.midi).toList(),
    );
    if (deslocamento != 0) {
      final marca = TextPainter(
        text: TextSpan(
          text: deslocamento > 0 ? '8vb' : '8va',
          style: TextStyle(
            color: tinta,
            fontSize: 12,
            fontFamily: KentronType.mono,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      marca.paint(canvas, Offset(largura - marca.width - 4, _base + 4));
    }

    for (final trecho in trechos) {
      if (trecho.fimS <= trecho.inicioS) continue;
      final x1 = (trecho.inicioS / totalS).clamp(0.0, 1.0) * largura;
      final x2 = (trecho.fimS / totalS).clamp(0.0, 1.0) * largura;
      final larguraDaNota = math.max(x2 - x1, 6.0);
      final meio = BassChart.meiosEspacos(trecho.midi) + deslocamento;
      final y = _base - meio * (espaco / 2);

      // Linhas suplementares: a nota fora da pauta precisa delas para ser lida.
      _linhasSuplementares(canvas, meio, x1, larguraDaNota, linha);

      // A barra da nota, do comprimento que o trecho dura.
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x1, y - espaco / 2.2, larguraDaNota, espaco / 1.1),
          const Radius.circular(3),
        ),
        Paint()..color = nota.withValues(alpha: 0.85),
      );

      // O nome, quando a barra cabe o texto.
      if (larguraDaNota >= 26) {
        final nome = TextPainter(
          text: TextSpan(
            text: trecho.nota,
            style: const TextStyle(
              fontFamily: KentronType.mono,
              fontSize: 12,
              color: Colors.black87,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        if (nome.width + 6 <= larguraDaNota) {
          nome.paint(
            canvas,
            Offset(x1 + (larguraDaNota - nome.width) / 2, y - nome.height / 2),
          );
        }
      }
    }
  }

  /// Desenha as linhas de apoio nas notas fora da pauta (abaixo de `G2` ou
  /// acima de `A3`), uma por linha diatônica alcançada.
  void _linhasSuplementares(
    Canvas canvas,
    int meio,
    double x,
    double largura,
    Paint linha,
  ) {
    if (meio > 10) {
      for (var nivel = 12; nivel <= meio; nivel += 2) {
        final y = _base - nivel * (espaco / 2);
        canvas.drawLine(Offset(x - 4, y), Offset(x + largura + 4, y), linha);
      }
    } else if (meio < 0) {
      for (var nivel = -2; nivel >= meio; nivel -= 2) {
        final y = _base - nivel * (espaco / 2);
        canvas.drawLine(Offset(x - 4, y), Offset(x + largura + 4, y), linha);
      }
    }
  }

  @override
  bool shouldRepaint(_PautaDoBaixo anterior) =>
      anterior.duracao != duracao ||
      anterior.tinta != tinta ||
      anterior.nota != nota ||
      anterior.trechos.length != trechos.length ||
      !identical(anterior.trechos, trechos);
}
