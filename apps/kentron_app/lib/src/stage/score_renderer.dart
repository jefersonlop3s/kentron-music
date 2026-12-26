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

/// O índice do compasso que **soa** em [posicao]; `null` fora dos compassos.
///
/// Quem diz onde cada compasso começa é o motor: a gravação pode ter introdução
/// solta e o andamento pode variar, e uma conta pelo BPM acenderia o errado.
int? compassoEm(NotacaoResumo resumo, Duration posicao) {
  final segundos = posicao.inMicroseconds / 1000000;
  final compassos = resumo.compassos;
  if (compassos.isEmpty || segundos >= resumo.fimS) return null;
  final indice = compassos.lastIndexWhere((c) => c.inicioS <= segundos);
  return indice < 0 ? null : indice;
}

/// A fração `[0, 1]` do compasso corrente em [posicao]; `null` fora deles.
double? fracaoNoCompassoEm(NotacaoResumo resumo, Duration posicao) {
  final indice = compassoEm(resumo, posicao);
  if (indice == null) return null;
  final inicio = resumo.compassos[indice].inicioS;
  final fim = indice + 1 < resumo.compassos.length
      ? resumo.compassos[indice + 1].inicioS
      : resumo.fimS;
  if (fim <= inicio) return null;
  return (posicao.inMicroseconds / 1000000 - inicio) / (fim - inicio);
}

/// Quantos compassos cabem numa linha: dois com o celular em pé, quatro deitado
/// ou numa tela larga. Um só quando nem dois cabem sem encavalar as notas.
int compassosPorSistema(double largura) => switch (largura) {
  < 300 => 1,
  < 600 => 2,
  _ => 4,
};

/// Uma nota que o motor escreveu com dúvida, e o compasso onde ela está.
typedef NotaParaConferir = ({int compasso, String nota});

/// As notas para o músico conferir, na ordem em que soam.
List<NotaParaConferir> notasParaConferir(NotacaoResumo resumo) =>
    <NotaParaConferir>[
      for (final (indice, compasso) in resumo.compassos.indexed)
        for (final evento in _emOrdem(compasso))
          for (final nota in evento.notas)
            if (nota.conferir) (compasso: indice, nota: nota.nota),
    ];

List<EventoNotacao> _emOrdem(CompassoNotacao compasso) =>
    <EventoNotacao>[...compasso.eventos]
      ..sort((a, b) => a.inicioTicks.compareTo(b.inicioTicks));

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

/// Uma nota da pauta ou da tablatura, no estilo do app.
TextPainter _texto(
  String texto,
  Color cor, {
  double tamanho = 12,
  FontWeight peso = FontWeight.w500,
}) => TextPainter(
  text: TextSpan(
    text: texto,
    style: TextStyle(
      color: cor,
      fontFamily: KentronType.mono,
      fontSize: tamanho,
      fontWeight: peso,
      height: 1,
    ),
  ),
  textDirection: TextDirection.ltr,
)..layout();

/// O que a pauta e a tablatura têm em comum: as linhas de compassos, o número e
/// os acordes de cada um, o compasso aceso, o que se confere e o cursor.
abstract class _Pintor extends CustomPainter {
  const _Pintor({
    required this.resumo,
    required this.compassoAtivo,
    required this.fracaoNoCompasso,
    required this.foco,
  });

  final NotacaoResumo resumo;
  final int? compassoAtivo;
  final double? fracaoNoCompasso;

  /// O compasso da nota que a pessoa pediu para conferir.
  final int? foco;

  static const Color tinta = KentronColors.textPrimary;
  static const Color pauta = Color(0xFF7B868C);

  /// O espaço à esquerda, onde ficam a clave ou o nome das cordas. A primeira
  /// linha leva também a fórmula de compasso.
  double margem(int sistema);

  /// De onde a onde vão as linhas, a partir do topo do sistema.
  (double, double) get faixa;

  double get alturaDoSistema;

  void linhas(Canvas canvas, double x1, double x2, double topo, int sistema);

  void evento(
    Canvas canvas,
    EventoNotacao evento,
    double x,
    double topo,
    int ticks,
  );

  @override
  void paint(Canvas canvas, Size size) {
    final ticks = ticksDaBarra(resumo.compassoNum, resumo.compassoDen);
    final porSistema = compassosPorSistema(size.width);
    final risco = Paint()
      ..color = pauta
      ..strokeWidth = 1;
    final (cima, baixo) = faixa;
    for (var s = 0; s * porSistema < resumo.compassos.length; s++) {
      final topo = s * alturaDoSistema;
      final esquerda = margem(s);
      final largura = (size.width - esquerda - 1) / porSistema;
      final quantos = math.min(
        porSistema,
        resumo.compassos.length - s * porSistema,
      );
      final fim = esquerda + quantos * largura;
      double xDe(int coluna, double fracao) =>
          esquerda + coluna * largura + 10 + fracao * (largura - 16);
      for (var j = 0; j < quantos; j++) {
        final indice = s * porSistema + j;
        final caixa = RRect.fromLTRBR(
          esquerda + j * largura + 1,
          topo + 2,
          esquerda + (j + 1) * largura - 1,
          topo + baixo + 16,
          const Radius.circular(6),
        );
        if (indice == compassoAtivo) {
          canvas.drawRRect(
            caixa,
            Paint()
              ..color = KentronColors.primaryContainer.withValues(alpha: .45),
          );
        }
        if (indice == foco) {
          canvas.drawRRect(
            caixa,
            Paint()
              ..color = KentronColors.secondary
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2,
          );
        }
      }
      linhas(canvas, 0, fim, topo, s);
      for (var j = 0; j <= quantos; j++) {
        final x = esquerda + j * largura;
        canvas.drawLine(Offset(x, topo + cima), Offset(x, topo + baixo), risco);
      }
      for (var j = 0; j < quantos; j++) {
        final indice = s * porSistema + j;
        final xBarra = esquerda + j * largura;
        final numero = _texto('${indice + 1}', KentronColors.onSurfaceVariant)
          ..paint(canvas, Offset(xBarra + 4, topo + 8));
        var livre = xBarra + 4 + numero.width + 6;
        for (final e in _emOrdem(resumo.compassos[indice])) {
          final x = xDe(j, (e.inicioTicks / ticks).clamp(0.0, 1.0));
          if (e.acorde case final nome?) {
            // O acorde fica em cima do tempo dele; só anda para não encavalar no
            // anterior, e volta para não sair do compasso.
            final acorde = _texto(
              nome,
              KentronColors.secondary,
              tamanho: 15,
              peso: FontWeight.w700,
            );
            final teto = xBarra + largura - acorde.width - 3;
            final xNome = math.max(livre, math.min(x - 4, teto));
            acorde.paint(canvas, Offset(xNome, topo + 6));
            livre = xNome + acorde.width + 6;
          }
          evento(canvas, e, x, topo, ticks);
        }
      }
      final ativo = compassoAtivo;
      final fracao = fracaoNoCompasso;
      if (ativo != null && fracao != null && ativo ~/ porSistema == s) {
        final x = xDe(ativo % porSistema, fracao.clamp(0.0, 1.0));
        canvas.drawLine(
          Offset(x, topo + cima - 4),
          Offset(x, topo + baixo + 4),
          Paint()
            ..color = KentronColors.primary
            ..strokeWidth = 2,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _Pintor antes) =>
      antes.resumo != resumo ||
      antes.compassoAtivo != compassoAtivo ||
      antes.fracaoNoCompasso != fracaoNoCompasso ||
      antes.foco != foco;
}

/// A partitura: pauta de fá, com as notas que o motor quantizou.
class _PintorDaPauta extends _Pintor {
  _PintorDaPauta({
    required super.resumo,
    required super.compassoAtivo,
    required super.fracaoNoCompasso,
    required super.foco,
  }) : _oitava = BassChart.deslocamentoDaOitava(<int>[
         for (final c in resumo.compassos)
           for (final e in c.eventos)
             for (final n in e.notas) n.midi,
       ]);

  /// Quanto a escrita sobe ou desce para caber na pauta.
  final int _oitava;

  static const double altura = 124;
  static const double _espaco = 8;
  static const double _topoDaPauta = 46;

  @override
  double get alturaDoSistema => altura;

  @override
  (double, double) get faixa => (_topoDaPauta, _topoDaPauta + 4 * _espaco);

  @override
  double margem(int sistema) => sistema == 0 ? 44 : 28;

  @override
  void linhas(Canvas canvas, double x1, double x2, double topo, int sistema) {
    final risco = Paint()
      ..color = _Pintor.pauta
      ..strokeWidth = 1;
    final y = topo + _topoDaPauta;
    for (var i = 0; i < 5; i++) {
      canvas.drawLine(
        Offset(x1, y + i * _espaco),
        Offset(x2, y + i * _espaco),
        risco,
      );
    }
    // A clave de fá, desenhada: nem toda fonte de aparelho tem a letra dela.
    final cheio = Paint()..color = _Pintor.tinta;
    canvas
      ..drawCircle(Offset(7, y + _espaco), 3, cheio)
      ..drawCircle(Offset(23, y + _espaco / 2), 1.7, cheio)
      ..drawCircle(Offset(23, y + _espaco * 1.5), 1.7, cheio)
      ..drawPath(
        Path()
          ..moveTo(6, y + _espaco)
          ..cubicTo(5, y - 2, 18, y - 2, 18, y + _espaco)
          ..cubicTo(18, y + 18, 12, y + 24, 4, y + 29),
        Paint()
          ..color = _Pintor.tinta
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.4,
      );
    if (sistema == 0) {
      for (final (i, n) in <int>[
        resumo.compassoNum,
        resumo.compassoDen,
      ].indexed) {
        _texto(
          '$n',
          _Pintor.tinta,
          tamanho: 16,
          peso: FontWeight.w700,
        ).paint(canvas, Offset(30, y + i * 2 * _espaco));
      }
    }
    if (_oitava != 0) {
      _texto(
        _oitava > 0 ? '8vb' : '8va',
        KentronColors.onSurfaceVariant,
      ).paint(canvas, Offset(2, y + 4 * _espaco + 6));
    }
  }

  @override
  void evento(
    Canvas canvas,
    EventoNotacao evento,
    double x,
    double topo,
    int ticks,
  ) {
    final base = topo + _topoDaPauta + 4 * _espaco;
    for (final nota in evento.notas) {
      final meio = BassChart.meiosEspacos(nota.midi) + _oitava;
      final y = base - meio * (_espaco / 2);
      final risco = Paint()
        ..color = _Pintor.pauta
        ..strokeWidth = 1;
      void suplementar(int nivel) {
        final yLinha = base - nivel * (_espaco / 2);
        canvas.drawLine(Offset(x - 8, yLinha), Offset(x + 8, yLinha), risco);
      }

      for (var nivel = -2; nivel >= meio; nivel -= 2) {
        suplementar(nivel);
      }
      for (var nivel = 10; nivel <= meio; nivel += 2) {
        suplementar(nivel);
      }
      final cor = nota.conferir ? KentronColors.secondary : _Pintor.tinta;
      canvas
        ..save()
        ..translate(x, y)
        ..rotate(-.3)
        ..drawOval(
          Rect.fromCenter(center: Offset.zero, width: 10, height: 7.4),
          Paint()
            ..color = cor
            ..style = evento.duracaoTicks >= ticks ~/ 2
                ? PaintingStyle.stroke
                : PaintingStyle.fill
            ..strokeWidth = 1.6,
        )
        ..restore();
      final paraCima = meio < 4;
      if (evento.duracaoTicks < ticks) {
        final xHaste = paraCima ? x + 4.6 : x - 4.6;
        canvas.drawLine(
          Offset(xHaste, y),
          Offset(xHaste, y + (paraCima ? -25 : 25)),
          Paint()
            ..color = cor
            ..strokeWidth = 1.4,
        );
      }
      if (nota.conferir) {
        // A cor nunca é o único sinal: a dúvida leva também o ponto de
        // interrogação, do lado oposto ao da haste.
        final duvida = _texto('?', cor, peso: FontWeight.w700);
        duvida.paint(
          canvas,
          Offset(
            x - duvida.width / 2,
            paraCima ? y + 7 : y - 7 - duvida.height,
          ),
        );
      }
    }
  }
}

/// A tablatura: uma linha por corda (a aguda em cima) e o traste no tempo dele.
class _PintorDaTablatura extends _Pintor {
  const _PintorDaTablatura({
    required super.resumo,
    required super.compassoAtivo,
    required super.fracaoNoCompasso,
    required super.foco,
  });

  static const double _espaco = 14;
  static const double _topoDasCordas = 38;

  static const List<String> _nomes = <String>[
    'C', 'C#', 'D', 'Eb', 'E', 'F', 'F#', 'G', 'Ab', 'A', 'Bb', 'B', //
  ];

  int get _cordas => math.max(1, resumo.afinacao.length);

  @override
  double get alturaDoSistema => _topoDasCordas + (_cordas - 1) * _espaco + 32;

  @override
  (double, double) get faixa => (
    _topoDasCordas,
    _topoDasCordas + (_cordas - 1) * _espaco,
  );

  @override
  double margem(int sistema) => 24;

  @override
  void linhas(Canvas canvas, double x1, double x2, double topo, int sistema) {
    final risco = Paint()
      ..color = _Pintor.pauta
      ..strokeWidth = 1;
    for (var i = 0; i < _cordas; i++) {
      final y = topo + _topoDasCordas + i * _espaco;
      canvas.drawLine(Offset(margem(sistema), y), Offset(x2, y), risco);
      if (resumo.afinacao.isEmpty) continue;
      final nome = _texto(
        _nomes[resumo.afinacao[_cordas - 1 - i] % 12],
        KentronColors.onSurfaceVariant,
      );
      nome.paint(canvas, Offset(2, y - nome.height / 2));
    }
  }

  @override
  void evento(
    Canvas canvas,
    EventoNotacao evento,
    double x,
    double topo,
    int ticks,
  ) {
    for (final nota in evento.notas) {
      final corda = nota.corda;
      final traste = nota.traste;
      if (corda == null || traste == null) continue;
      final y =
          topo + _topoDasCordas + (corda - 1).clamp(0, _cordas - 1) * _espaco;
      final numero = _texto(
        nota.conferir ? '$traste?' : '$traste',
        nota.conferir ? KentronColors.secondary : _Pintor.tinta,
        tamanho: 14,
        peso: FontWeight.w700,
      );
      final meio = Offset(numero.width / 2, numero.height / 2);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(x, y),
            width: numero.width + 4,
            height: numero.height + 1,
          ),
          const Radius.circular(3),
        ),
        Paint()..color = KentronColors.surface,
      );
      numero.paint(canvas, Offset(x, y) - meio);
    }
  }
}

/// Desenha a notação e rola sozinho até a linha do compasso que toca, ou até a
/// do que a pessoa pediu para conferir.
class ScoreRenderer extends StatefulWidget {
  const ScoreRenderer({
    super.key,
    required this.resumo,
    required this.mode,
    this.compassoAtivo,
    this.fracaoNoCompasso,
    this.foco,
  });

  final NotacaoResumo resumo;
  final ScoreMode mode;
  final int? compassoAtivo;
  final double? fracaoNoCompasso;
  final int? foco;

  @override
  State<ScoreRenderer> createState() => _ScoreRendererState();
}

class _ScoreRendererState extends State<ScoreRenderer> {
  final ScrollController _rolagem = ScrollController();

  _Pintor get _pintor => widget.mode == ScoreMode.staff
      ? _PintorDaPauta(
          resumo: widget.resumo,
          compassoAtivo: widget.compassoAtivo,
          fracaoNoCompasso: widget.fracaoNoCompasso,
          foco: widget.foco,
        )
      : _PintorDaTablatura(
          resumo: widget.resumo,
          compassoAtivo: widget.compassoAtivo,
          fracaoNoCompasso: widget.fracaoNoCompasso,
          foco: widget.foco,
        );

  @override
  void didUpdateWidget(ScoreRenderer antes) {
    super.didUpdateWidget(antes);
    final alvo = antes.foco != widget.foco && widget.foco != null
        ? widget.foco
        : widget.compassoAtivo;
    final mudou =
        antes.foco != widget.foco ||
        antes.compassoAtivo != widget.compassoAtivo ||
        antes.mode != widget.mode;
    if (alvo == null || !mudou) return;
    WidgetsBinding.instance.addPostFrameCallback((_) => _mostrar(alvo));
  }

  void _mostrar(int compasso) {
    if (!mounted || !_rolagem.hasClients) return;
    final posicao = _rolagem.position;
    final largura = context.size?.width ?? 0;
    final linha = compasso ~/ compassosPorSistema(largura);
    final altura = _pintor.alturaDoSistema;
    final topo = linha * altura;
    // A linha que toca fica em cima e a seguinte continua à vista. Se já está
    // tudo à vista, a tela não se mexe.
    final aVista =
        topo >= posicao.pixels &&
        topo + 2 * altura <= posicao.pixels + posicao.viewportDimension;
    if (aVista) return;
    final alvo = topo.clamp(0.0, posicao.maxScrollExtent);
    if ((alvo - posicao.pixels).abs() < 1) return;
    unawaited(
      _rolagem.animateTo(
        alvo,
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
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, limites) {
      final porSistema = compassosPorSistema(limites.maxWidth);
      final sistemas =
          (widget.resumo.compassos.length + porSistema - 1) ~/ porSistema;
      final pintor = _pintor;
      return SingleChildScrollView(
        key: const Key('score-scroll'),
        controller: _rolagem,
        child: CustomPaint(
          key: Key(
            widget.mode == ScoreMode.staff ? 'score-staff' : 'score-tab',
          ),
          size: Size(limites.maxWidth, sistemas * pintor.alturaDoSistema),
          painter: pintor,
        ),
      );
    },
  );
}
