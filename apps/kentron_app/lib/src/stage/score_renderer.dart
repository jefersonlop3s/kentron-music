import 'dart:async';
import 'dart:math' as math;

import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/bass_chart.dart';
import 'package:material_ui/material_ui.dart';

/// Modo de desenho da notação na `ScorePage`.
enum ScoreMode { staff, tab }

/// Ticks de semicolcheia de um compasso — a mesma unidade do `notacao::Partitura`
/// do núcleo (4 por semínima). Devolve 16 quando a fórmula não é reconhecida.
int ticksDaBarra(int numerador, int denominador) {
  if (numerador <= 0 || !const <int>[2, 4, 8, 16, 32].contains(denominador)) {
    return 16;
  }
  return math.max(1, (16 * numerador) ~/ denominador);
}

/// Duração de um compasso em segundos, a partir do BPM da notação.
///
/// O BPM é o da semínima (a mesma unidade do relatório do motor): cada
/// semicolcheia dura `60 / bpm / 4` s, e um compasso tem [ticksDaBarra]
/// semicolcheias. `null` quando o BPM ou o compasso não são válidos.
double? duracaoDoCompassoEmSegundos(NotacaoResumo resumo) {
  final bpm = resumo.bpm;
  if (!bpm.isFinite || bpm <= 0) return null;
  if (resumo.compassoNum <= 0 || resumo.compassoDen <= 0) return null;
  final ticks = ticksDaBarra(resumo.compassoNum, resumo.compassoDen);
  if (ticks <= 0) return null;
  return ticks * (60.0 / bpm) / 4.0;
}

/// O índice do compasso que **soa** em [posicao]; `null` fora dos compassos.
int? compassoEm(NotacaoResumo resumo, Duration posicao) {
  final duracao = duracaoDoCompassoEmSegundos(resumo);
  if (duracao == null || resumo.compassos.isEmpty) return null;
  final segundos = posicao.inMicroseconds / 1000000.0;
  if (segundos < 0) return null;
  final indice = (segundos / duracao).floor();
  return indice < resumo.compassos.length ? indice : null;
}

/// A fração `[0, 1]` do compasso corrente em [posicao]; `null` fora dos compassos.
double? fracaoNoCompassoEm(NotacaoResumo resumo, Duration posicao) {
  final duracao = duracaoDoCompassoEmSegundos(resumo);
  if (duracao == null || resumo.compassos.isEmpty) return null;
  final segundos = posicao.inMicroseconds / 1000000.0;
  if (segundos < 0) return null;
  final posicaoNoCompasso = segundos / duracao;
  final indice = posicaoNoCompasso.floor();
  if (indice >= resumo.compassos.length) return null;
  return posicaoNoCompasso - indice;
}

/// Quantos compassos cabem numa linha (sistema) para a largura disponível.
int compassosPorSistema(double largura) {
  if (!largura.isFinite || largura <= 0) return 1;
  return math.max(1, math.min(4, ((largura - 80) / 170).floor()));
}

/// Se a notação tem tablatura desenhável (afinação + notas com corda/traste).
bool temTablatura(NotacaoResumo resumo) {
  if (resumo.afinacao.isEmpty) return false;
  for (final compasso in resumo.compassos) {
    for (final evento in compasso.eventos) {
      for (final nota in evento.notas) {
        if (nota.corda != null && nota.traste != null) return true;
      }
    }
  }
  return false;
}

/// Quantas notas a notação carrega.
int totalDeNotas(NotacaoResumo resumo) {
  var total = 0;
  for (final compasso in resumo.compassos) {
    for (final evento in compasso.eventos) {
      total += evento.notas.length;
    }
  }
  return total;
}

/// Se a notação tem algum acorde ou nota (senão a tela diz que o motor não
/// encontrou eventos, em vez de desenhar compassos vazios).
bool temEventos(NotacaoResumo resumo) {
  for (final compasso in resumo.compassos) {
    for (final evento in compasso.eventos) {
      if (evento.acorde != null || evento.notas.isNotEmpty) return true;
    }
  }
  return false;
}

class _Tintas {
  const _Tintas({
    required this.pauta,
    required this.nota,
    required this.acorde,
    required this.fundo,
    required this.aviso,
  });

  final Color pauta;
  final Color nota;
  final Color acorde;
  final Color fundo;
  final Color aviso;

  @override
  bool operator ==(Object other) =>
      other is _Tintas &&
      other.pauta == pauta &&
      other.nota == nota &&
      other.acorde == acorde &&
      other.fundo == fundo &&
      other.aviso == aviso;

  @override
  int get hashCode => Object.hash(pauta, nota, acorde, fundo, aviso);
}

TextPainter _texto(String texto, TextStyle estilo) => TextPainter(
  text: TextSpan(text: texto, style: estilo),
  textDirection: TextDirection.ltr,
)..layout();

double _xNoCompasso(
  double xBarra,
  double larguraBarra,
  int ticks,
  int inicioTicks,
) {
  final fracao = (inicioTicks / ticks).clamp(0.0, 1.0);
  return xBarra + 5 + fracao * math.max(1, larguraBarra - 10);
}

/// Desenha a partitura: pauta de fá (a linha do baixo), compassos, acordes
/// acima e notas quantizadas do motor.
class _ScoreStaffPainter extends CustomPainter {
  const _ScoreStaffPainter({
    required this.resumo,
    required this.tintas,
    this.compassoAtivo,
    this.fracaoNoCompasso,
  });

  final NotacaoResumo resumo;
  final _Tintas tintas;
  final int? compassoAtivo;
  final double? fracaoNoCompasso;

  static const double _margemEsq = 64;
  static const double _margemDir = 16;
  static const double _espaco = 7;
  static const double _alturaSistema = 128;

  @override
  void paint(Canvas canvas, Size size) {
    if (resumo.compassos.isEmpty || size.width <= _margemEsq + _margemDir) {
      return;
    }
    final ticks = ticksDaBarra(resumo.compassoNum, resumo.compassoDen);
    final porSistema = compassosPorSistema(size.width);
    final total = resumo.compassos.length;
    final sistemas = (total + porSistema - 1) ~/ porSistema;
    final larguraBarra = (size.width - _margemEsq - _margemDir) / porSistema;
    const xIni = _margemEsq;
    final xFim = size.width - _margemDir;

    final midis = <int>[
      for (final c in resumo.compassos)
        for (final e in c.eventos)
          for (final n in e.notas) n.midi,
    ];
    final deslocamento = BassChart.deslocamentoDaOitava(midis);
    final linhaPauta = Paint()
      ..color = tintas.pauta
      ..strokeWidth = 1;

    for (var s = 0; s < sistemas; s++) {
      final topo = 6.0 + s * _alturaSistema;
      final pautaTopo = topo + 48;
      final pautaBase = pautaTopo + 4 * _espaco;
      final n = math.min(porSistema, total - s * porSistema);
      final barraAtiva = _barraAtivaNoSistema(s, porSistema, n);

      if (barraAtiva >= 0) {
        final xAtivo = xIni + barraAtiva * larguraBarra;
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTRB(
              xAtivo + 1,
              topo + 12,
              xAtivo + larguraBarra - 1,
              pautaBase + 8,
            ),
            const Radius.circular(6),
          ),
          Paint()..color = tintas.nota.withValues(alpha: 0.14),
        );
      }

      for (var i = 0; i < 5; i++) {
        final y = pautaTopo + i * _espaco;
        canvas.drawLine(Offset(xIni - 12, y), Offset(xFim, y), linhaPauta);
      }

      // Clave de fá e a fórmula de compasso no começo do sistema.
      final clave = _texto(
        '𝄢',
        TextStyle(color: tintas.pauta, fontSize: 26, height: 1),
      );
      clave.paint(
        canvas,
        Offset(4, pautaTopo - 4 - clave.height / 2 + _espaco),
      );
      final numerador = _texto(
        '${resumo.compassoNum}',
        TextStyle(
          color: tintas.nota,
          fontFamily: KentronType.mono,
          fontSize: 15,
          fontWeight: FontWeight.w700,
          height: 1,
        ),
      );
      final denominador = _texto(
        '${resumo.compassoDen}',
        TextStyle(
          color: tintas.nota,
          fontFamily: KentronType.mono,
          fontSize: 15,
          fontWeight: FontWeight.w700,
          height: 1,
        ),
      );
      const xFormula = xIni - 24;
      numerador.paint(canvas, Offset(xFormula, pautaTopo + 1));
      denominador.paint(canvas, Offset(xFormula, pautaTopo + 2 * _espaco - 1));

      for (var j = 0; j <= n; j++) {
        final x = xIni + j * larguraBarra;
        canvas.drawLine(Offset(x, pautaTopo), Offset(x, pautaBase), linhaPauta);
      }

      for (var j = 0; j < n; j++) {
        final indice = s * porSistema + j;
        final compasso = resumo.compassos[indice];
        final xBarra = xIni + j * larguraBarra;

        final numero = _texto(
          '${indice + 1}',
          TextStyle(
            color: tintas.aviso,
            fontSize: 9,
            fontFamily: KentronType.mono,
          ),
        );
        numero.paint(canvas, Offset(xBarra + 2, topo));

        final eventos = <EventoNotacao>[...compasso.eventos]
          ..sort((a, b) => a.inicioTicks.compareTo(b.inicioTicks));
        var ultimoXAcorde = -1000.0;
        for (final evento in eventos) {
          final x = _xNoCompasso(
            xBarra,
            larguraBarra,
            ticks,
            evento.inicioTicks,
          );
          if (evento.acorde != null) {
            final tp = _texto(
              evento.acorde!,
              TextStyle(
                color: tintas.acorde,
                fontFamily: KentronType.mono,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            );
            var xTexto = x + 2;
            if (xTexto < ultimoXAcorde + 4) xTexto = ultimoXAcorde + 4;
            final limite = xBarra + larguraBarra - tp.width - 2;
            if (xTexto > limite) {
              xTexto = math.max(xBarra + 2, limite);
            }
            tp.paint(canvas, Offset(xTexto, topo + 18));
            ultimoXAcorde = xTexto + tp.width;
          }
          for (final nota in evento.notas) {
            final meio = BassChart.meiosEspacos(nota.midi) + deslocamento;
            final y = pautaBase - meio * (_espaco / 2);
            _linhasSuplementares(canvas, pautaBase, meio, x, linhaPauta);
            final oval = Rect.fromCenter(
              center: Offset(x, y),
              width: 8.5,
              height: 5.8,
            );
            final longa = evento.duracaoTicks >= ticks ~/ 2;
            if (longa) {
              canvas.drawOval(
                oval,
                Paint()
                  ..color = tintas.nota
                  ..style = PaintingStyle.stroke
                  ..strokeWidth = 1.4,
              );
            } else {
              canvas.drawOval(oval, Paint()..color = tintas.nota);
            }
            if (evento.duracaoTicks < ticks) {
              final paraCima = y > pautaTopo + 2 * _espaco;
              final xHaste = paraCima ? x + 3.7 : x - 3.7;
              final yHaste = paraCima ? y - 22 : y + 22;
              canvas.drawLine(
                Offset(xHaste, y),
                Offset(xHaste, yHaste),
                Paint()
                  ..color = tintas.nota
                  ..strokeWidth = 1.2,
              );
            }
          }
        }
      }

      if (barraAtiva >= 0 && fracaoNoCompasso != null) {
        _desenharCursor(
          canvas,
          xIni + barraAtiva * larguraBarra,
          larguraBarra,
          ticks,
          topo + 8,
          pautaBase + 8,
        );
      }

      if (deslocamento != 0) {
        final marca = _texto(
          deslocamento > 0 ? '8vb' : '8va',
          TextStyle(
            color: tintas.aviso,
            fontSize: 10,
            fontFamily: KentronType.mono,
          ),
        );
        marca.paint(canvas, Offset(xFim - marca.width - 2, pautaBase + 8));
      }
    }
  }

  void _linhasSuplementares(
    Canvas canvas,
    double pautaBase,
    int meio,
    double x,
    Paint linha,
  ) {
    if (meio < 0) {
      for (var nivel = -2; nivel >= meio; nivel -= 2) {
        final yLinha = pautaBase - nivel * (_espaco / 2);
        canvas.drawLine(Offset(x - 5, yLinha), Offset(x + 5, yLinha), linha);
      }
    } else if (meio > 8) {
      for (var nivel = 10; nivel <= meio; nivel += 2) {
        final yLinha = pautaBase - nivel * (_espaco / 2);
        canvas.drawLine(Offset(x - 5, yLinha), Offset(x + 5, yLinha), linha);
      }
    }
  }

  int _barraAtivaNoSistema(int sistema, int porSistema, int n) {
    final ativo = compassoAtivo;
    if (ativo == null || ativo < 0) return -1;
    if (ativo ~/ porSistema != sistema) return -1;
    final j = ativo % porSistema;
    return j < n ? j : -1;
  }

  void _desenharCursor(
    Canvas canvas,
    double xBarra,
    double larguraBarra,
    int ticks,
    double yTopo,
    double yBase,
  ) {
    final fracao = fracaoNoCompasso!.clamp(0.0, 1.0);
    final x = _xNoCompasso(
      xBarra,
      larguraBarra,
      ticks,
      (fracao * ticks).round(),
    );
    canvas.drawLine(
      Offset(x, yTopo),
      Offset(x, yBase),
      Paint()
        ..color = tintas.nota
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(covariant _ScoreStaffPainter oldDelegate) =>
      oldDelegate.resumo != resumo ||
      oldDelegate.tintas != tintas ||
      oldDelegate.compassoAtivo != compassoAtivo ||
      oldDelegate.fracaoNoCompasso != fracaoNoCompasso;
}

/// Desenha a tablatura: uma linha por corda (da aguda no topo à grave embaixo),
/// o número do traste no tempo e os acordes acima.
class _ScoreTabPainter extends CustomPainter {
  const _ScoreTabPainter({
    required this.resumo,
    required this.tintas,
    this.compassoAtivo,
    this.fracaoNoCompasso,
  });

  final NotacaoResumo resumo;
  final _Tintas tintas;
  final int? compassoAtivo;
  final double? fracaoNoCompasso;

  static const double _margemEsq = 38;
  static const double _margemDir = 16;
  static const double _espaco = 12;
  static const double _alturaSistema = 108;

  static const List<String> _nomes = <String>[
    'C',
    'Db',
    'D',
    'Eb',
    'E',
    'F',
    'Gb',
    'G',
    'Ab',
    'A',
    'Bb',
    'B',
  ];

  @override
  void paint(Canvas canvas, Size size) {
    if (resumo.compassos.isEmpty || size.width <= _margemEsq + _margemDir) {
      return;
    }
    final ticks = ticksDaBarra(resumo.compassoNum, resumo.compassoDen);
    final porSistema = compassosPorSistema(size.width);
    final total = resumo.compassos.length;
    final sistemas = (total + porSistema - 1) ~/ porSistema;
    final larguraBarra = (size.width - _margemEsq - _margemDir) / porSistema;
    const xIni = _margemEsq;
    final xFim = size.width - _margemDir;
    final nCordas = math.max(
      1,
      resumo.afinacao.isEmpty ? 4 : resumo.afinacao.length,
    );
    final linha = Paint()
      ..color = tintas.pauta
      ..strokeWidth = 1;

    for (var s = 0; s < sistemas; s++) {
      final topo = 6.0 + s * _alturaSistema;
      final linhaTopo = topo + 36;
      final linhaBase = linhaTopo + (nCordas - 1) * _espaco;
      final n = math.min(porSistema, total - s * porSistema);
      final barraAtiva = _barraAtivaNoSistema(s, porSistema, n);

      if (barraAtiva >= 0) {
        final xAtivo = xIni + barraAtiva * larguraBarra;
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTRB(
              xAtivo + 1,
              topo + 8,
              xAtivo + larguraBarra - 1,
              linhaBase + 8,
            ),
            const Radius.circular(6),
          ),
          Paint()..color = tintas.nota.withValues(alpha: 0.14),
        );
      }

      for (var i = 0; i < nCordas; i++) {
        final y = linhaTopo + i * _espaco;
        canvas.drawLine(Offset(xIni, y), Offset(xFim, y), linha);
        if (resumo.afinacao.isNotEmpty) {
          final midi =
              resumo.afinacao[resumo.afinacao.length -
                  1 -
                  i % resumo.afinacao.length];
          final nome = _texto(
            _nomes[midi % 12],
            TextStyle(
              color: tintas.aviso,
              fontSize: 9,
              fontFamily: KentronType.mono,
            ),
          );
          nome.paint(canvas, Offset(8, y - nome.height / 2));
        }
      }

      for (var j = 0; j <= n; j++) {
        final x = xIni + j * larguraBarra;
        canvas.drawLine(
          Offset(x, linhaTopo - 3),
          Offset(x, linhaBase + 3),
          linha,
        );
      }

      for (var j = 0; j < n; j++) {
        final indice = s * porSistema + j;
        final compasso = resumo.compassos[indice];
        final xBarra = xIni + j * larguraBarra;
        final numero = _texto(
          '${indice + 1}',
          TextStyle(
            color: tintas.aviso,
            fontSize: 9,
            fontFamily: KentronType.mono,
          ),
        );
        numero.paint(canvas, Offset(xBarra + 2, topo));

        final eventos = <EventoNotacao>[...compasso.eventos]
          ..sort((a, b) => a.inicioTicks.compareTo(b.inicioTicks));
        var ultimoXAcorde = -1000.0;
        for (final evento in eventos) {
          final x = _xNoCompasso(
            xBarra,
            larguraBarra,
            ticks,
            evento.inicioTicks,
          );
          if (evento.acorde != null) {
            final tp = _texto(
              evento.acorde!,
              TextStyle(
                color: tintas.acorde,
                fontFamily: KentronType.mono,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            );
            var xTexto = x + 2;
            if (xTexto < ultimoXAcorde + 4) xTexto = ultimoXAcorde + 4;
            final limite = xBarra + larguraBarra - tp.width - 2;
            if (xTexto > limite) {
              xTexto = math.max(xBarra + 2, limite);
            }
            tp.paint(canvas, Offset(xTexto, topo + 15));
            ultimoXAcorde = xTexto + tp.width;
          }
          for (final nota in evento.notas) {
            final corda = nota.corda;
            final traste = nota.traste;
            if (corda == null || traste == null) continue;
            final indiceCorda = (corda - 1).clamp(0, nCordas - 1);
            final y = linhaTopo + indiceCorda * _espaco;
            final tp = _texto(
              '$traste',
              TextStyle(
                color: tintas.nota,
                fontSize: 11,
                fontWeight: FontWeight.w700,
                fontFamily: KentronType.mono,
                height: 1,
              ),
            );
            final fundo = RRect.fromRectAndRadius(
              Rect.fromCenter(
                center: Offset(x, y),
                width: tp.width + 5,
                height: tp.height + 3,
              ),
              const Radius.circular(2),
            );
            canvas.drawRRect(fundo, Paint()..color = tintas.fundo);
            tp.paint(canvas, Offset(x - tp.width / 2, y - tp.height / 2));
          }
        }
      }

      if (barraAtiva >= 0 && fracaoNoCompasso != null) {
        final fracao = fracaoNoCompasso!.clamp(0.0, 1.0);
        final xCursor = _xNoCompasso(
          xIni + barraAtiva * larguraBarra,
          larguraBarra,
          ticks,
          (fracao * ticks).round(),
        );
        canvas.drawLine(
          Offset(xCursor, topo + 8),
          Offset(xCursor, linhaBase + 8),
          Paint()
            ..color = tintas.nota
            ..strokeWidth = 2,
        );
      }
    }
  }

  int _barraAtivaNoSistema(int sistema, int porSistema, int n) {
    final ativo = compassoAtivo;
    if (ativo == null || ativo < 0) return -1;
    if (ativo ~/ porSistema != sistema) return -1;
    final j = ativo % porSistema;
    return j < n ? j : -1;
  }

  @override
  bool shouldRepaint(covariant _ScoreTabPainter oldDelegate) =>
      oldDelegate.resumo != resumo ||
      oldDelegate.tintas != tintas ||
      oldDelegate.compassoAtivo != compassoAtivo ||
      oldDelegate.fracaoNoCompasso != fracaoNoCompasso;
}

/// O widget que escolhe o painter, dá a altura da rolagem vertical e rola
/// até o sistema do compasso ativo quando ele muda.
class ScoreRenderer extends StatefulWidget {
  const ScoreRenderer({
    super.key,
    required this.resumo,
    required this.mode,
    this.compassoAtivo,
    this.fracaoNoCompasso,
  });

  final NotacaoResumo resumo;
  final ScoreMode mode;
  final int? compassoAtivo;
  final double? fracaoNoCompasso;

  @override
  State<ScoreRenderer> createState() => _ScoreRendererState();
}

class _ScoreRendererState extends State<ScoreRenderer> {
  final ScrollController _rolagem = ScrollController();
  int? _ultimoCompasso;
  double? _largura;
  double _alturaSistema = 128;

  @override
  void initState() {
    super.initState();
    _ultimoCompasso = widget.compassoAtivo;
  }

  @override
  void didUpdateWidget(ScoreRenderer anterior) {
    super.didUpdateWidget(anterior);
    if (anterior.resumo != widget.resumo || anterior.mode != widget.mode) {
      _ultimoCompasso = null;
    }
    if (anterior.mode != widget.mode ||
        anterior.compassoAtivo != widget.compassoAtivo) {
      _agendarRolagem();
    }
  }

  void _agendarRolagem() {
    final ativo = widget.compassoAtivo;
    if (ativo == null || ativo == _ultimoCompasso) return;
    _ultimoCompasso = ativo;
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _rolarParaMedida(ativo),
    );
  }

  void _rolarParaMedida(int indice) {
    if (!mounted || !_rolagem.hasClients || _largura == null) return;
    final porSistema = compassosPorSistema(_largura!);
    final sistema = indice ~/ porSistema;
    final alvo = (sistema * _alturaSistema).clamp(
      0.0,
      _rolagem.position.maxScrollExtent,
    );
    if ((alvo - _rolagem.offset).abs() < 1) return;
    unawaited(
      _rolagem.animateTo(
        alvo.toDouble(),
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      ),
    );
  }

  @override
  void dispose() {
    _rolagem.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cores = Theme.of(context).colorScheme;
    final tintas = _Tintas(
      pauta: cores.onSurface.withValues(alpha: 0.45),
      nota: cores.primary,
      acorde: cores.tertiary,
      fundo: cores.surface,
      aviso: cores.onSurfaceVariant,
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final largura = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : 720.0;
        final porSistema = compassosPorSistema(largura);
        final sistemas = math.max(
          1,
          (widget.resumo.compassos.length + porSistema - 1) ~/ porSistema,
        );
        final alturaSistema = widget.mode == ScoreMode.staff ? 128.0 : 108.0;
        final altura = 6 + sistemas * alturaSistema;
        _largura = largura;
        _alturaSistema = alturaSistema;
        return SingleChildScrollView(
          key: const Key('score-scroll'),
          controller: _rolagem,
          child: SizedBox(
            width: largura,
            height: altura,
            child: CustomPaint(
              key: ValueKey<String>(
                widget.mode == ScoreMode.staff ? 'score-staff' : 'score-tab',
              ),
              painter: widget.mode == ScoreMode.staff
                  ? _ScoreStaffPainter(
                      resumo: widget.resumo,
                      tintas: tintas,
                      compassoAtivo: widget.compassoAtivo,
                      fracaoNoCompasso: widget.fracaoNoCompasso,
                    )
                  : _ScoreTabPainter(
                      resumo: widget.resumo,
                      tintas: tintas,
                      compassoAtivo: widget.compassoAtivo,
                      fracaoNoCompasso: widget.fracaoNoCompasso,
                    ),
            ),
          ),
        );
      },
    );
  }
}
