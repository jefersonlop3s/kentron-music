import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:material_ui/material_ui.dart';

/// Um canal da **grade** (E-005 F3.4): o nome já localizado e o envelope de
/// pico por balde, vindo do motor (`onda::picos`).
class CanalDaGrade {
  const CanalDaGrade({required this.nome, required this.picos});

  final String nome;

  /// O pico de cada balde, em `[0, 1]`. Vazio = o envelope ainda não chegou (ou
  /// o arquivo não pôde ser lido): a faixa aparece sem onda, não some da grade.
  final List<double> picos;
}

/// A **grade multitrack** do Estudo: uma faixa por stem, o envelope da onda, a
/// régua do compasso, o loop A/B e o cursor da reprodução (E-005 F3.4).
///
/// Tocar na grade busca a posição — é a mesma leitura de um DAW, sem inventar
/// alça: o desenho e o cursor mostram onde está; o toque move.
class DawGrid extends StatelessWidget {
  const DawGrid({
    super.key,
    required this.canais,
    required this.posicao,
    required this.duracao,
    this.loopA,
    this.loopB,
    this.compassoS,
    this.batidas,
    this.aoBuscar,
  });

  /// A largura reservada ao nome do canal, à esquerda.
  static const double larguraDoRotulo = 76;

  /// A altura de cada faixa.
  static const double alturaDoCanal = 44;

  /// A altura da régua (números de compasso e cursor).
  static const double alturaDaRegua = 18;

  final List<CanalDaGrade> canais;
  final Duration posicao;
  final Duration duracao;
  final Duration? loopA;
  final Duration? loopB;

  /// A duração da barra (motor). `null` = o motor abstém: sem linhas de grade.
  final double? compassoS;

  /// As batidas por compasso (motor).
  final int? batidas;

  /// Busca a posição tocada. `null` desliga o toque (só leitura).
  final ValueChanged<Duration>? aoBuscar;

  /// A fração da barra que cobre o passo `passo_s` — só para o teste poder
  /// conferir a conta sem tocar no canvas.
  static double? fracaoDoTempo(Duration total, double segundos) {
    final totalMs = total.inMilliseconds;
    if (totalMs <= 0) return null;
    return (segundos * 1000.0 / totalMs).clamp(0.0, 1.0);
  }

  @override
  Widget build(BuildContext context) {
    final cores = Theme.of(context).colorScheme;
    final total = duracao;
    final totalMs = total.inMilliseconds;

    void buscar(Offset posicaoLocal, double largura) {
      final chamar = aoBuscar;
      if (chamar == null || totalMs <= 0 || largura <= 0) return;
      final fracao = (posicaoLocal.dx / largura).clamp(0.0, 1.0);
      chamar(Duration(milliseconds: (fracao * totalMs).round()));
    }

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints restricoes) {
        final largura = restricoes.maxWidth - larguraDoRotulo;
        final alturaTotal = alturaDaRegua + alturaDoCanal * canais.length;
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            SizedBox(
              width: larguraDoRotulo,
              child: Column(
                children: <Widget>[
                  const SizedBox(height: alturaDaRegua),
                  for (final canal in canais)
                    SizedBox(
                      height: alturaDoCanal,
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          canal.nome,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.labelMedium,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Expanded(
              child: GestureDetector(
                onTapDown: (TapDownDetails detalhe) =>
                    buscar(detalhe.localPosition, largura),
                child: SizedBox(
                  height: alturaTotal,
                  child: CustomPaint(
                    painter: _GradePintada(
                      canais: canais,
                      posicao: posicao,
                      duracao: total,
                      loopA: loopA,
                      loopB: loopB,
                      compassoS: compassoS,
                      batidas: batidas,
                      tinta: cores.onSurface,
                      destaque: cores.primary,
                      fundo: cores.surfaceContainerHighest,
                      loop: cores.tertiary.withValues(alpha: 0.18),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Pinta a régua, as faixas com a onda, o loop e o cursor.
class _GradePintada extends CustomPainter {
  const _GradePintada({
    required this.canais,
    required this.posicao,
    required this.duracao,
    required this.loopA,
    required this.loopB,
    required this.compassoS,
    required this.batidas,
    required this.tinta,
    required this.destaque,
    required this.fundo,
    required this.loop,
  });

  final List<CanalDaGrade> canais;
  final Duration posicao;
  final Duration duracao;
  final Duration? loopA;
  final Duration? loopB;
  final double? compassoS;
  final int? batidas;
  final Color tinta;
  final Color destaque;
  final Color fundo;
  final Color loop;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;
    final largura = size.width;
    const alturaDaRegua = DawGrid.alturaDaRegua;
    const alturaDoCanal = DawGrid.alturaDoCanal;
    final piso = size.height;

    // Fundo alternado das faixas: sem ele, uma onda no silêncio some.
    final fundoDaFaixa = Paint()..color = fundo.withValues(alpha: 0.35);
    for (var i = 0; i < canais.length; i++) {
      if (i.isOdd) {
        canvas.drawRect(
          Rect.fromLTWH(0, alturaDaRegua + alturaDoCanal * i, largura, alturaDoCanal),
          fundoDaFaixa,
        );
      }
    }

    // Loop A/B: o trecho que o músico escolheu repetir.
    final inicioLoop = loopA;
    final fimLoop = loopB;
    if (inicioLoop != null && fimLoop != null && fimLoop > inicioLoop) {
      final x1 = _x(inicioLoop, largura);
      final x2 = _x(fimLoop, largura);
      canvas.drawRect(
        Rect.fromLTRB(x1, alturaDaRegua, x2, piso),
        Paint()..color = loop,
      );
    }

    // Régua: uma linha por batida quando cabe; número por compasso.
    final compasso = compassoS;
    final batidasNoCompasso = batidas ?? 0;
    if (compasso != null && compasso > 0 && batidasNoCompasso > 0) {
      final batida = compasso / batidasNoCompasso;
      final passoPx = batida / _duracaoS * largura;
      final traco = Paint()
        ..color = tinta.withValues(alpha: 0.25)
        ..strokeWidth = 1;
      final tracoForte = Paint()
        ..color = tinta.withValues(alpha: 0.45)
        ..strokeWidth = 1.5;
      if (passoPx >= 6) {
        var indice = 0;
        for (var s = 0.0; s <= _duracaoS + 1e-6; s += batida, indice++) {
          final x = s / _duracaoS * largura;
          final noCompasso = indice % batidasNoCompasso == 0;
          canvas.drawLine(
            Offset(x, noCompasso ? 0 : alturaDaRegua - 5),
            Offset(x, piso),
            noCompasso ? tracoForte : traco,
          );
          if (noCompasso && passoPx * batidasNoCompasso >= 22) {
            final numero = TextPainter(
              text: TextSpan(
                text: '${indice ~/ batidasNoCompasso + 1}',
                style: TextStyle(
                  color: tinta.withValues(alpha: 0.7),
                  fontFamily: KentronType.mono,
                  fontSize: 12,
                ),
              ),
              textDirection: TextDirection.ltr,
            )..layout();
            numero.paint(canvas, Offset(x + 2, 1));
          }
        }
      }
    }

    // As ondas.
    for (var i = 0; i < canais.length; i++) {
      final topo = alturaDaRegua + alturaDoCanal * i;
      final centro = topo + alturaDoCanal / 2;
      final picos = canais[i].picos;
      if (picos.isEmpty) continue;
      final barra = Paint()..color = destaque.withValues(alpha: 0.55);
      final passo = largura / picos.length;
      final larguraDaBarra = passo > 1.2 ? passo - 0.4 : 1.0;
      for (var j = 0; j < picos.length; j++) {
        final alturaDaBarra = (picos[j].clamp(0.0, 1.0) * (alturaDoCanal - 6)) / 2;
        if (alturaDaBarra <= 0.2) continue;
        canvas.drawRect(
          Rect.fromLTWH(j * passo, centro - alturaDaBarra, larguraDaBarra, alturaDaBarra * 2),
          barra,
        );
      }
    }

    // O cursor da reprodução, por cima de tudo.
    final x = _x(posicao, largura);
    canvas.drawLine(
      Offset(x, 0),
      Offset(x, piso),
      Paint()
        ..color = destaque
        ..strokeWidth = 2,
    );
    final cabeca = Path()
      ..moveTo(x - 5, 0)
      ..lineTo(x + 5, 0)
      ..lineTo(x, 6)
      ..close();
    canvas.drawPath(cabeca, Paint()..color = destaque);
  }

  double get _duracaoS {
    final segundos = duracao.inMicroseconds / 1e6;
    return segundos > 0 ? segundos : 1.0;
  }

  double _x(Duration quando, double largura) {
    final fracao = DawGrid.fracaoDoTempo(duracao, quando.inMicroseconds / 1e6) ?? 0.0;
    return fracao * largura;
  }

  @override
  bool shouldRepaint(_GradePintada anterior) =>
      anterior.posicao != posicao ||
      anterior.duracao != duracao ||
      anterior.loopA != loopA ||
      anterior.loopB != loopB ||
      anterior.compassoS != compassoS ||
      anterior.batidas != batidas ||
      anterior.tinta != tinta ||
      anterior.destaque != destaque ||
      !_mesmosCanais(anterior.canais, canais);

  static bool _mesmosCanais(List<CanalDaGrade> a, List<CanalDaGrade> b) {
    if (identical(a, b)) return true;
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i].nome != b[i].nome || !identical(a[i].picos, b[i].picos)) {
        return false;
      }
    }
    return true;
  }
}
