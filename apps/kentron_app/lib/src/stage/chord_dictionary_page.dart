import 'dart:typed_data';

import 'package:core_l10n/core_l10n.dart';
import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:kentron_app/src/design/kentron_widgets.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/afinacoes.dart';
import 'package:kentron_app/src/stage/erro_do_nucleo.dart';
import 'package:kentron_app/src/stage/glossario_page.dart';
import 'package:kentron_app/src/stage/teclado_do_acorde.dart';
import 'package:material_ui/material_ui.dart';

/// Desenha o dicionário pelo **motor** (E-005 F5.2). Função de topo para a tela
/// receber um dublê nos testes herméticos.
Future<List<AcordeComPosicoes>> desenharDicionario(
  List<String> acordes,
  List<double> aberturaHz,
) => dicionarioDeAcordes(acordes: acordes, aberturaHz: aberturaHz);

/// O que o dicionário mostra: o braço na afinação escolhida ou o teclado com
/// as notas que o motor entrega para o acorde escrito (ADR-0050).
enum VisaoDoDicionario { braco, teclado }

/// O **dicionário de acordes** da análise: as notas de cada acorde e onde a mão
/// põe cada um no braço, na afinação escolhida (E-005 F5.2, ADR-0026).
///
/// Os acordes vêm da análise (o motor detectou; é candidato, o músico confere) e
/// as posições vêm do motor **na afinação escolhida** — a mesma do afinador. Sem
/// posição, a tela mostra a **abstenção** com o motivo; não desenha acorde
/// inventado.
class ChordDictionaryPage extends StatefulWidget {
  const ChordDictionaryPage({
    super.key,
    required this.acordes,
    this.desenhar = desenharDicionario,
  });

  /// Os acordes, na ordem em que aparecem na cifra.
  final List<String> acordes;

  /// Desenha as posições. Default: a ponte; os testes injetam um dublê.
  final Future<List<AcordeComPosicoes>> Function(
    List<String> acordes,
    List<double> aberturaHz,
  )
  desenhar;

  @override
  State<ChordDictionaryPage> createState() => _ChordDictionaryPageState();
}

class _ChordDictionaryPageState extends State<ChordDictionaryPage> {
  int _afinacaoEscolhida = 0;
  VisaoDoDicionario _visao = VisaoDoDicionario.braco;
  bool _carregando = false;
  List<AcordeComPosicoes>? _acordes;
  String? _erro;

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  /// Desenha o dicionário na afinação escolhida.
  ///
  /// A tela guarda o resultado inteiro: trocar de afinação refaz a chamada — as
  /// posições mudam com a afinação, e mostrar as da anterior seria mentir.
  Future<void> _carregar() async {
    final alvos = kAfinacoes[_afinacaoEscolhida].cordas
        .map((CordaAlvo corda) => corda.hz)
        .toList();
    setState(() {
      _carregando = true;
      _erro = null;
    });
    try {
      final acordes = await widget.desenhar(widget.acordes, alvos);
      if (!mounted) return;
      setState(() => _acordes = acordes);
    } on Object catch (erro) {
      if (!mounted) return;
      setState(() => _erro = '$erro');
    } finally {
      if (mounted) setState(() => _carregando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = CoreL10n.of(context);
    final cores = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: NomeDaTela(l10n.dicionarioTitle),
        actions: <Widget>[
          // O termo do contexto: "Voicing" é o que o teclado ainda não escolhe
          // (ADR-0050) e está no glossário do dono.
          IconButton(
            key: const Key('dicionario-glossario'),
            tooltip: l10n.glossarioTitulo,
            icon: const Icon(Icons.menu_book_outlined),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const GlossarioPage(termoInicial: 'Voicing'),
              ),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          // Controles compactos em uma linha: Visualização (Violão/Teclado) e,
          // no braço, a Afinação. No teclado a afinação não se aplica — as
          // teclas mostram as notas do acorde escrito.
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                flex: 3,
                child: _Seletor(
                  rotulo: l10n.studyDiagramView,
                  filho: DropdownButton<VisaoDoDicionario>(
                    key: const Key('dicionario-visao'),
                    value: _visao,
                    isDense: true,
                    isExpanded: true,
                    style: const TextStyle(
                      fontSize: 14,
                      fontFamily: KentronType.sans,
                    ),
                    items: <DropdownMenuItem<VisaoDoDicionario>>[
                      DropdownMenuItem<VisaoDoDicionario>(
                        value: VisaoDoDicionario.braco,
                        child: Text(
                          l10n.studyDiagramFretboard,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      DropdownMenuItem<VisaoDoDicionario>(
                        value: VisaoDoDicionario.teclado,
                        child: Text(
                          l10n.studyDiagramKeyboard,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                    onChanged: (visao) {
                      if (visao != null) setState(() => _visao = visao);
                    },
                  ),
                ),
              ),
              if (_visao == VisaoDoDicionario.braco) ...<Widget>[
                const SizedBox(width: 12),
                Expanded(
                  flex: 7,
                  child: _Seletor(
                    rotulo: l10n.studyGuidedTuning,
                    filho: DropdownButton<int>(
                      key: const Key('dicionario-afinacao'),
                      value: _afinacaoEscolhida,
                      isDense: true,
                      isExpanded: true,
                      style: const TextStyle(
                        fontSize: 14,
                        fontFamily: KentronType.sans,
                      ),
                      items: <DropdownMenuItem<int>>[
                        for (var i = 0; i < kAfinacoes.length; i++)
                          DropdownMenuItem<int>(
                            value: i,
                            child: Text(
                              nomeDaAfinacao(l10n, kAfinacoes[i].id),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                      onChanged: (valor) {
                        if (valor == null || valor == _afinacaoEscolhida) {
                          return;
                        }
                        setState(() => _afinacaoEscolhida = valor);
                        _carregar();
                      },
                    ),
                  ),
                ),
              ],
            ],
          ),
          if (_visao == VisaoDoDicionario.teclado) ...<Widget>[
            const SizedBox(height: 4),
            Text(
              l10n.dicionarioKeyboardNote,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: cores.onSurfaceVariant),
            ),
          ],
          const SizedBox(height: 12),
          if (_carregando) const LinearProgressIndicator(),
          if (_erro != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: FraseDeErro(l10n.dicionarioFalhou, detalhe: '$_erro'),
            ),
          if (_acordes != null && _acordes!.isEmpty) Text(l10n.dicionarioEmpty),
          for (final acorde in _acordes ?? const <AcordeComPosicoes>[])
            _CartaoDoAcorde(acorde: acorde, visao: _visao, l10n: l10n),
        ],
      ),
    );
  }
}

class _Seletor extends StatelessWidget {
  const _Seletor({required this.rotulo, required this.filho});

  final String rotulo;
  final Widget filho;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          rotulo,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
        filho,
      ],
    );
  }
}

/// Um acorde no dicionário: o nome, as notas com o grau e o desenho — as
/// posições no braço ou o teclado com as notas do acorde.
class _CartaoDoAcorde extends StatelessWidget {
  const _CartaoDoAcorde({
    required this.acorde,
    required this.visao,
    required this.l10n,
  });

  final AcordeComPosicoes acorde;
  final VisaoDoDicionario visao;
  final CoreL10n l10n;

  @override
  Widget build(BuildContext context) {
    final cores = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              acorde.acorde,
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(color: cores.primary),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: <Widget>[
                for (final nota in acorde.notas)
                  Chip(
                    visualDensity: VisualDensity.compact,
                    label: Text('${nota.nota} · ${nota.grau}'),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            if (acorde.motivo != null)
              Text(
                l10n.dicionarioAbstain(acorde.motivo!),
                style: TextStyle(color: cores.onSurfaceVariant),
              )
            else if (visao == VisaoDoDicionario.teclado)
              if (acorde.notas.isEmpty)
                Text(
                  l10n.dicionarioAbstain(l10n.afinacaoAbstain),
                  style: TextStyle(color: cores.onSurfaceVariant),
                )
              else
                Align(
                  alignment: Alignment.centerLeft,
                  child: TecladoDoAcorde(
                    notas: acorde.notas,
                    raiz: acorde.raiz,
                    largura: 240,
                    altura: 120,
                  ),
                )
            else
              Wrap(
                key: const Key('dicionario-posicoes'),
                spacing: 16,
                runSpacing: 12,
                children: <Widget>[
                  for (final posicao in acorde.posicoes)
                    _PosicaoNoBraco(posicao: posicao, l10n: l10n),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

/// Uma posição: o diagrama do braço, a leitura `x 3 2 0 1 0` e o custo em dedos.
class _PosicaoNoBraco extends StatelessWidget {
  const _PosicaoNoBraco({required this.posicao, required this.l10n});

  final PosicaoAcorde posicao;
  final CoreL10n l10n;

  /// A leitura linear da posição — o que qualquer cifra de violão usa.
  static String leitura(PosicaoAcorde posicao) =>
      posicao.casas.map((int casa) => casa < 0 ? 'x' : '$casa').join(' ');

  @override
  Widget build(BuildContext context) {
    final cores = Theme.of(context).colorScheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        SizedBox(
          width: 150,
          height: 170,
          child: CustomPaint(
            painter: _BracoNoPainel(
              casas: posicao.casas,
              pestana: posicao.pestana,
              casaMin: posicao.casaMin,
              tinta: cores.onSurface,
              nodo: cores.primary,
            ),
          ),
        ),
        Text(
          leitura(posicao),
          style: const TextStyle(fontFamily: KentronType.mono),
        ),
        Text(
          l10n.dicionarioFingers(posicao.dedos),
          style: TextStyle(fontSize: 12, color: cores.onSurfaceVariant),
        ),
        if (posicao.pestana != null)
          Text(
            l10n.dicionarioBarre(posicao.pestana!.casa),
            style: TextStyle(fontSize: 12, color: cores.onSurfaceVariant),
          ),
      ],
    );
  }
}

/// O braço de uma posição para uso compacto (o Estudo guiado, ADR-0039?):
/// só o desenho, sem a leitura e os dedos do dicionário.
class DiagramaDoBraco extends StatelessWidget {
  const DiagramaDoBraco({
    super.key,
    required this.posicao,
    this.largura = 104,
    this.altura = 126,
  });

  final PosicaoAcorde posicao;
  final double largura;
  final double altura;

  @override
  Widget build(BuildContext context) {
    final cores = Theme.of(context).colorScheme;
    return SizedBox(
      width: largura,
      height: altura,
      child: CustomPaint(
        painter: _BracoNoPainel(
          casas: posicao.casas,
          pestana: posicao.pestana,
          casaMin: posicao.casaMin,
          tinta: cores.onSurface,
          nodo: cores.primary,
        ),
      ),
    );
  }
}

/// O braço desenhado: cordas verticais, casas horizontais, pestana e dedos.
class _BracoNoPainel extends CustomPainter {
  const _BracoNoPainel({
    required this.casas,
    required this.pestana,
    required this.casaMin,
    required this.tinta,
    required this.nodo,
  });

  final Int32List casas;
  final PestanaAcorde? pestana;
  final int casaMin;
  final Color tinta;
  final Color nodo;

  /// Casas mostradas no desenho — a janela da mão.
  static const int casasVisiveis = 5;
  static const double _topo = 20;
  static const double _rodape = 4;

  @override
  void paint(Canvas canvas, Size size) {
    final cordas = casas.length;
    if (cordas == 0) return;
    final passoX = size.width / (cordas + 1);
    final altura = size.height - _topo - _rodape;
    final passoY = altura / casasVisiveis;
    // A pestana (ou a casa mais grave pisada) define o topo da janela; acima
    // disso o desenho mente sobre onde a mão está.
    final base = casaMin <= 1 ? 1 : casaMin;

    final linha = Paint()
      ..color = tinta.withValues(alpha: 0.6)
      ..strokeWidth = 1;
    final nut = Paint()
      ..color = tinta
      ..strokeWidth = 4;

    // Cordas.
    for (var i = 0; i < cordas; i++) {
      final x = passoX * (i + 1);
      canvas.drawLine(Offset(x, _topo), Offset(x, _topo + altura), linha);
    }
    // Casas (a primeira é a pestana do braço quando a janela começa na 1ª).
    for (var casa = 0; casa <= casasVisiveis; casa++) {
      final y = _topo + passoY * casa;
      canvas.drawLine(
        Offset(passoX, y),
        Offset(passoX * cordas, y),
        casa == 0 && base == 1 ? nut : linha,
      );
    }

    // Número da casa-base, quando o desenho não começa no cavalete.
    if (base > 1) {
      final texto = TextPainter(
        text: TextSpan(
          text: '$baseª',
          style: TextStyle(
            color: tinta,
            fontFamily: KentronType.mono,
            fontSize: 11,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      texto.paint(canvas, Offset(0, _topo + passoY * 0.5 - 7));
    }

    // Soltas (O) e abafadas (X) acima da pestana.
    for (var i = 0; i < cordas; i++) {
      final casa = casas[i];
      if (casa > 0) continue;
      final x = passoX * (i + 1);
      final centro = Offset(x, _topo - 10);
      if (casa < 0) {
        final risco = Paint()
          ..color = tinta.withValues(alpha: 0.7)
          ..strokeWidth = 1.5;
        const raio = 4.0;
        canvas.drawLine(
          centro + const Offset(-raio, -raio),
          centro + const Offset(raio, raio),
          risco,
        );
        canvas.drawLine(
          centro + const Offset(-raio, raio),
          centro + const Offset(raio, -raio),
          risco,
        );
      } else {
        canvas.drawCircle(
          centro,
          4,
          Paint()
            ..color = tinta.withValues(alpha: 0.7)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5,
        );
      }
    }

    // Dedos.
    final preenchido = Paint()..color = nodo;
    for (var i = 0; i < cordas; i++) {
      final casa = casas[i];
      if (casa <= 0) continue;
      final linhaDaCasa = casa - base;
      if (linhaDaCasa < 0 || linhaDaCasa >= casasVisiveis) continue;
      final centro = Offset(
        passoX * (i + 1),
        _topo + passoY * (linhaDaCasa + 0.5),
      );
      canvas.drawCircle(centro, passoX * 0.36, preenchido);
    }

    // Pestana: uma barra sobre as cordas que o dedo prende.
    final barra = pestana;
    if (barra != null) {
      final linhaDaCasa = barra.casa - base;
      if (linhaDaCasa >= 0 && linhaDaCasa < casasVisiveis) {
        final y = _topo + passoY * (linhaDaCasa + 0.5);
        final x1 = passoX * (barra.daCorda + 1);
        final x2 = passoX * (barra.ateCorda + 1);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTRB(x1 - 6, y - 7, x2 + 6, y + 7),
            const Radius.circular(7),
          ),
          preenchido,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_BracoNoPainel anterior) =>
      anterior.casaMin != casaMin ||
      anterior.pestana != pestana ||
      anterior.tinta != tinta ||
      anterior.nodo != nodo ||
      !_mesmasCasas(anterior.casas, casas);

  static bool _mesmasCasas(Int32List a, Int32List b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}
