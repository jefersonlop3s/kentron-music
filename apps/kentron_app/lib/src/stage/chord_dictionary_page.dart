import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:core_l10n/core_l10n.dart';
import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:kentron_app/src/design/kentron_widgets.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/afinacoes.dart';
import 'package:kentron_app/src/stage/erro_do_nucleo.dart';
import 'package:kentron_app/src/stage/glossario_page.dart';
import 'package:kentron_app/src/stage/som_do_acorde.dart';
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
    this.titulo,
    this.desenhar = desenharDicionario,
    this.criarSom = SomDoAcorde.new,
  });

  /// Os acordes, na ordem em que aparecem na cifra.
  final List<String> acordes;

  /// O nome da música de onde os acordes vieram.
  final String? titulo;

  /// Desenha as posições. Default: a ponte; os testes injetam um dublê.
  final Future<List<AcordeComPosicoes>> Function(
    List<String> acordes,
    List<double> aberturaHz,
  )
  desenhar;

  final SomDoAcorde Function() criarSom;

  @override
  State<ChordDictionaryPage> createState() => _ChordDictionaryPageState();
}

class _ChordDictionaryPageState extends State<ChordDictionaryPage> {
  late final SomDoAcorde _som = widget.criarSom();
  int _afinacaoEscolhida = 0;
  int _escolhido = 0;
  VisaoDoDicionario _visao = VisaoDoDicionario.braco;
  bool _carregando = false;
  List<AcordeComPosicoes>? _acordes;
  String? _erro;

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  @override
  void dispose() {
    unawaited(_som.liberar());
    super.dispose();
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

  Future<void> _ouvir(AcordeComPosicoes acorde) async {
    final mensageiro = ScaffoldMessenger.of(context);
    final frase = CoreL10n.of(context).dicionarioOuvirFalhou;
    try {
      await _som.tocar(
        alturasDoAcorde(
          acorde,
          posicao: _visao == VisaoDoDicionario.braco
              ? acorde.posicoes.firstOrNull
              : null,
        ),
      );
    } on Object catch (erro) {
      if (mounted) avisarErro(mensageiro, frase, erro);
    }
  }

  Future<void> _mudarAfinacao(CoreL10n l10n) async {
    final escolha = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      builder: (folha) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              for (final (i, afinacao) in kAfinacoes.indexed)
                ListTile(
                  key: Key('dicionario-afinacao-${afinacao.id}'),
                  selected: i == _afinacaoEscolhida,
                  title: Text(nomeDaAfinacao(l10n, afinacao.id)),
                  subtitle: Text(_cordas(afinacao)),
                  trailing: i == _afinacaoEscolhida
                      ? const Icon(Icons.check)
                      : null,
                  onTap: () => Navigator.of(folha).pop(i),
                ),
            ],
          ),
        ),
      ),
    );
    if (escolha == null || escolha == _afinacaoEscolhida || !mounted) return;
    setState(() => _afinacaoEscolhida = escolha);
    await _carregar();
  }

  /// As cordas soltas, da grave para a aguda, como o músico fala.
  static String _cordas(Afinacao afinacao) => afinacao.cordas
      .map((corda) => corda.rotulo.replaceAll(RegExp(r'\d'), ''))
      .join(' ');

  @override
  Widget build(BuildContext context) {
    final l10n = CoreL10n.of(context);
    final acordes = _acordes ?? const <AcordeComPosicoes>[];
    final musica = switch (widget.titulo) {
      final titulo? when titulo.isNotEmpty => titulo,
      _ => null,
    };
    return Scaffold(
      appBar: KentronAppBar(
        titulo: musica ?? l10n.dicionarioTitle,
        detalhe: musica == null ? null : l10n.dicionarioTitle,
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            children: <Widget>[
              EscolhaEmLinha<VisaoDoDicionario>(
                opcoes: <(VisaoDoDicionario, String, String)>[
                  (
                    VisaoDoDicionario.braco,
                    'dicionario-violao',
                    l10n.studyDiagramFretboard,
                  ),
                  (
                    VisaoDoDicionario.teclado,
                    'dicionario-teclado',
                    l10n.studyDiagramKeyboard,
                  ),
                ],
                valor: _visao,
                aoEscolher: (visao) => setState(() => _visao = visao),
              ),
              const SizedBox(height: 12),
              if (_carregando) const LinearProgressIndicator(),
              if (_erro case final erro?)
                FraseDeErro(l10n.dicionarioFalhou, detalhe: erro)
              else if (_acordes != null && acordes.isEmpty)
                Text(l10n.dicionarioEmpty, style: KentronType.bodyMd)
              else if (acordes.isNotEmpty) ...<Widget>[
                if (acordes.length > 1)
                  Wrap(
                    spacing: 8,
                    children: <Widget>[
                      for (final (i, acorde) in acordes.indexed)
                        ChoiceChip(
                          key: ValueKey<String>(
                            'dicionario-acorde-${acorde.acorde}',
                          ),
                          label: Text(acorde.acorde),
                          labelStyle: KentronType.labelMd.copyWith(
                            fontSize: 16,
                            color: KentronColors.textPrimary,
                          ),
                          showCheckmark: false,
                          materialTapTargetSize: MaterialTapTargetSize.padded,
                          selectedColor: KentronColors.primaryContainer,
                          selected: i == _escolhido,
                          onSelected: (_) => setState(() => _escolhido = i),
                        ),
                    ],
                  ),
                const SizedBox(height: 8),
                _CartaoDoAcorde(
                  acorde: acordes[_escolhido],
                  visao: _visao,
                  l10n: l10n,
                  aoOuvir: () => _ouvir(acordes[_escolhido]),
                ),
                const SizedBox(height: 8),
                // A afinação só vale para o violão.
                if (_visao == VisaoDoDicionario.braco)
                  ListTile(
                    key: const Key('dicionario-afinacao'),
                    leading: const Icon(Icons.tune),
                    title: Text(
                      l10n.dicionarioAfinacao(
                        nomeDaAfinacao(l10n, kAfinacoes[_afinacaoEscolhida].id),
                      ),
                    ),
                    subtitle: Text(_cordas(kAfinacoes[_afinacaoEscolhida])),
                    trailing: Text(
                      l10n.dicionarioMudar,
                      style: KentronType.bodyMd.copyWith(
                        color: KentronColors.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    onTap: () => _mudarAfinacao(l10n),
                  ),
                ListTile(
                  key: const Key('dicionario-glossario'),
                  leading: const Icon(Icons.menu_book_outlined),
                  title: Text(l10n.dicionarioVoicing),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) =>
                          const GlossarioPage(termoInicial: 'Voicing'),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Um acorde: o nome, o som, as notas com o papel de cada uma e o desenho.
class _CartaoDoAcorde extends StatelessWidget {
  const _CartaoDoAcorde({
    required this.acorde,
    required this.visao,
    required this.l10n,
    required this.aoOuvir,
  });

  final AcordeComPosicoes acorde;
  final VisaoDoDicionario visao;
  final CoreL10n l10n;
  final VoidCallback aoOuvir;

  @override
  Widget build(BuildContext context) {
    final semDesenho = visao == VisaoDoDicionario.braco
        ? acorde.posicoes.isEmpty
        : acorde.notas.isEmpty;
    return KentronCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  acorde.acorde,
                  key: const Key('dicionario-nome'),
                  style: KentronType.headlineMd.copyWith(
                    fontFamily: KentronType.mono,
                    color: KentronColors.secondary,
                  ),
                ),
              ),
              if (!semDesenho)
                OutlinedButton.icon(
                  key: const Key('dicionario-ouvir'),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 48),
                  ),
                  onPressed: aoOuvir,
                  icon: const Icon(Icons.volume_up),
                  label: Text(l10n.dicionarioOuvir),
                ),
            ],
          ),
          if (acorde.notas.isNotEmpty) ...<Widget>[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                if (acorde.baixo case final baixo?)
                  _NotaComPapel(baixo, l10n.dicionarioGrau('baixo')),
                for (final nota in acorde.notas)
                  _NotaComPapel(
                    nota.nota,
                    l10n.dicionarioGrau(
                      'g${nota.grau.replaceAll(RegExp(r'\D'), '')}',
                    ),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 16),
          if (semDesenho)
            Text(
              l10n.dicionarioSemDesenho,
              style: KentronType.bodyMd.copyWith(
                color: KentronColors.onSurfaceVariant,
              ),
            )
          else if (visao == VisaoDoDicionario.teclado) ...<Widget>[
            LayoutBuilder(
              builder: (context, limites) {
                final largura = math.min(limites.maxWidth, 420.0);
                return Align(
                  child: TecladoDoAcorde(
                    notas: acorde.notas,
                    raiz: acorde.raiz,
                    baixo: acorde.baixo,
                    largura: largura,
                    altura: largura * .45,
                  ),
                );
              },
            ),
            const SizedBox(height: 12),
            Text(
              l10n.dicionarioKeyboardNote,
              style: KentronType.bodyMd.copyWith(
                color: KentronColors.onSurfaceVariant,
              ),
            ),
          ] else
            LayoutBuilder(
              builder: (context, limites) {
                // Dois desenhos por linha no celular, quantos couberem fora dele.
                final porLinha = math.max(2, limites.maxWidth ~/ 170);
                final largura =
                    (limites.maxWidth - 12 * (porLinha - 1)) / porLinha;
                return Wrap(
                  key: const Key('dicionario-posicoes'),
                  spacing: 12,
                  runSpacing: 20,
                  children: <Widget>[
                    for (final posicao in acorde.posicoes)
                      SizedBox(
                        width: largura.floorToDouble(),
                        child: _PosicaoNoBraco(posicao: posicao, l10n: l10n),
                      ),
                  ],
                );
              },
            ),
        ],
      ),
    );
  }
}

/// Uma nota do acorde, grande, e o papel dela embaixo.
class _NotaComPapel extends StatelessWidget {
  const _NotaComPapel(this.nota, this.papel);

  final String nota;
  final String papel;

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minWidth: 72),
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
    decoration: BoxDecoration(
      color: KentronColors.surfaceContainerHigh,
      borderRadius: BorderRadius.circular(8),
    ),
    child: Column(
      children: <Widget>[
        Text(
          nota,
          style: KentronType.titleMd.copyWith(fontFamily: KentronType.mono),
        ),
        Text(
          papel,
          style: KentronType.labelSm.copyWith(
            fontFamily: KentronType.sans,
            color: KentronColors.onSurfaceVariant,
          ),
        ),
      ],
    ),
  );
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
    final detalhe = KentronType.labelSm.copyWith(
      fontFamily: KentronType.sans,
      color: KentronColors.onSurfaceVariant,
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        DiagramaDoBraco(posicao: posicao, largura: 136, altura: 154),
        const SizedBox(height: 4),
        Text(leitura(posicao), style: KentronType.labelMd),
        Text(l10n.dicionarioFingers(posicao.dedos), style: detalhe),
        if (posicao.pestana case final pestana?)
          Text(
            l10n.dicionarioBarre(pestana.casa),
            textAlign: TextAlign.center,
            style: detalhe,
          ),
      ],
    );
  }
}

/// O braço de uma posição para uso compacto (o Estudo guiado):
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
    final altura = size.height - _topo - _rodape;
    final passoY = altura / casasVisiveis;
    // Se tudo cabe nas primeiras casas, o desenho começa no topo do braço, como
    // em qualquer songbook. Senão, começa onde a mão está e diz a casa.
    final maisAlta = casas.fold(0, (int a, int b) => a > b ? a : b);
    final base = maisAlta <= casasVisiveis ? 1 : casaMin;
    final margem = base > 1 ? 14.0 : 0.0;
    final passoX = (size.width - margem) / (cordas + 1);
    double xDaCorda(int corda) => margem + passoX * (corda + 1);

    final linha = Paint()
      ..color = tinta.withValues(alpha: 0.6)
      ..strokeWidth = 1;
    final nut = Paint()
      ..color = tinta
      ..strokeWidth = 4;

    // Cordas.
    for (var i = 0; i < cordas; i++) {
      final x = xDaCorda(i);
      canvas.drawLine(Offset(x, _topo), Offset(x, _topo + altura), linha);
    }
    // Casas (a primeira é a pestana do braço quando a janela começa na 1ª).
    for (var casa = 0; casa <= casasVisiveis; casa++) {
      final y = _topo + passoY * casa;
      canvas.drawLine(
        Offset(xDaCorda(0), y),
        Offset(xDaCorda(cordas - 1), y),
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
            fontSize: 12,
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
      final x = xDaCorda(i);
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
        xDaCorda(i),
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
        final x1 = xDaCorda(barra.daCorda);
        final x2 = xDaCorda(barra.ateCorda);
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
