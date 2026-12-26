import 'dart:async';
import 'dart:math' as math;

import 'package:core_l10n/core_l10n.dart';
import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/afinacoes.dart';
import 'package:kentron_app/src/stage/chord_dictionary_page.dart'
    show DiagramaDoBraco, desenharDicionario;
import 'package:kentron_app/src/stage/erro_do_nucleo.dart';
import 'package:kentron_app/src/stage/sistemas_de_notacao.dart';
import 'package:kentron_app/src/stage/teclado_do_acorde.dart';
import 'package:material_ui/material_ui.dart';

/// O acorde que a cifra já tem, com a posição que o estudo usa para acender e
/// rolar. `linha` é o índice plano da linha (como o `CifraRenderizada` percorre).
class MarcaDaCifra {
  const MarcaDaCifra({
    required this.indice,
    required this.linha,
    required this.acorde,
  });

  final int indice;
  final int linha;
  final String acorde;
}

/// Todas as marcas de acorde da cifra, na ordem de leitura (seção → linha →
/// acorde). Serve de régua para alinhar o relatório do motor ao texto.
List<MarcaDaCifra> achatarMarcasDaCifra(SongDetail cifra) {
  final marcas = <MarcaDaCifra>[];
  var linha = 0;
  for (final secao in cifra.sections) {
    for (final texto in secao.lines) {
      for (final mark in texto.chords) {
        marcas.add(
          MarcaDaCifra(indice: marcas.length, linha: linha, acorde: mark.chord),
        );
      }
      linha++;
    }
  }
  return marcas;
}

/// Quantidade de linhas da cifra (cada linha recebe uma chave de rolagem).
int totalDeLinhasDaCifra(SongDetail cifra) {
  var total = 0;
  for (final secao in cifra.sections) {
    total += secao.lines.length;
  }
  return total;
}

/// Alinha os trechos de tempo do motor aos acordes escritos na cifra.
///
/// O relatório do motor é **mais longo** que a cifra: ele tem cada troca (e
/// trechos repetidos do mesmo acorde), enquanto a cifra omite acordes de
/// passagem/intervalos e mescla repetições. Procurar a próxima marca igual a
/// partir de um cursor único (o que era feito) pulava marcas demais e chegava
/// ao fim da cifra com a música ainda em 20–30 s, como o dono viu no Estudo.
///
/// Aqui os trechos consecutivos do mesmo acorde viram **um grupo**, e os grupos
/// são alinhados às marcas por **subsequência comum máxima** (LCS) em ordem:
/// cada trecho pertence a um grupo, cada grupo casa com UMA marca — a mais
/// cedo que preserve o maior casamento dali para frente. Cifra em outro tom que
/// o da gravação casa transposta: vale a transposição que mais casa. O que sobra
/// entre dois casamentos é resolvido em [_completar]: acorde trocado na cifra,
/// passagem ou trecho que ela não tem, que devolve `null` (a tela abstém, não
/// acende fora de ordem). Se quase nada casa, distribui as marcas
/// proporcionalmente pelo tempo do relatório — a rolagem continua acompanhando a
/// música em vez de parar no primeiro trecho.
List<int?> alinharAcordesComCifra(
  List<TrechoAcorde> trechos,
  SongDetail cifra,
) {
  final marcas = achatarMarcasDaCifra(cifra);
  if (trechos.isEmpty || marcas.isEmpty) {
    return List<int?>.filled(trechos.length, null);
  }

  // Agrupa trechos consecutivos com o mesmo acorde (o relatório traz vários
  // segmentos do mesmo acorde; a cifra normalmente tem uma marca só).
  final grupos = <({int inicio, int fim, String acorde})>[];
  for (var i = 0; i < trechos.length; i++) {
    final nome = trechos[i].acorde.trim();
    if (grupos.isNotEmpty && grupos.last.acorde == nome) {
      final anterior = grupos.removeLast();
      grupos.add((inicio: anterior.inicio, fim: i + 1, acorde: nome));
    } else {
      grupos.add((inicio: i, fim: i + 1, acorde: nome));
    }
  }
  final m = marcas.length;

  // Somar uma oitava só padroniza o nome: F# e Gb são o mesmo acorde.
  final escritos = <String>[
    for (final marca in marcas) transporAcorde(marca.acorde.trim(), 12),
  ];
  var casa = const <int?>[];
  var melhor = 0;
  for (var semitons = 0; semitons < 12; semitons++) {
    final (peso, tentativa) = _casar(<String>[
      for (final g in grupos) transporAcorde(g.acorde, 12 + semitons),
    ], escritos);
    if (peso <= melhor) continue;
    melhor = peso;
    casa = tentativa;
  }
  final casados = casa.whereType<int>().length;
  if (casados == 0 || (m >= 4 && casados * 3 < m)) {
    return _alinharPorTempo(trechos, m);
  }
  _completar(casa, <({double inicioS, double fimS})>[
    for (final grupo in grupos)
      (
        inicioS: trechos[grupo.inicio].inicioS,
        fimS: trechos[grupo.fim - 1].fimS,
      ),
  ], m);

  final resultado = List<int?>.filled(trechos.length, null);
  for (var g = 0; g < grupos.length; g++) {
    for (var k = grupos[g].inicio; k < grupos[g].fim; k++) {
      resultado[k] = casa[g];
    }
  }
  return resultado;
}

final RegExp _fundamental = RegExp('^[A-G][#b]?(?:m(?!aj))?');

/// O acorde sem extensão nem baixo: C7M e C, G/B e G são o mesmo. O motor
/// simplifica o nome que o músico escreve por inteiro.
String _base(String acorde) => _fundamental.stringMatch(acorde) ?? acorde;

/// Casa [tocados] com [escritos], em ordem, somando o maior peso possível: 3 no
/// nome igual, 2 na mesma base. Devolve o peso e, para cada tocado, o índice do
/// escrito com que ele casou.
(int, List<int?>) _casar(List<String> tocados, List<String> escritos) {
  final n = tocados.length;
  final m = escritos.length;
  final baseTocada = tocados.map(_base).toList();
  final baseEscrita = escritos.map(_base).toList();
  int peso(int i, int j) => baseTocada[i] != baseEscrita[j]
      ? 0
      : tocados[i] == escritos[j]
      ? 3
      : 2;
  // dp[i][j] = maior peso usando tocados[i..] e escritos[j..].
  final dp = List<List<int>>.generate(n + 1, (_) => List<int>.filled(m + 1, 0));
  for (var i = n - 1; i >= 0; i--) {
    for (var j = m - 1; j >= 0; j--) {
      final junto = peso(i, j);
      dp[i][j] = math.max(
        junto == 0 ? 0 : junto + dp[i + 1][j + 1],
        math.max(dp[i + 1][j], dp[i][j + 1]),
      );
    }
  }
  final casa = List<int?>.filled(n, null);
  var i = 0;
  var j = 0;
  while (i < n && j < m) {
    final junto = peso(i, j);
    if (junto > 0 && dp[i][j] == junto + dp[i + 1][j + 1]) {
      casa[i++] = j++;
    } else if (dp[i + 1][j] == dp[i][j]) {
      i++;
    } else {
      j++;
    }
  }
  return (dp[0][0], casa);
}

/// Resolve o que sobrou entre dois acordes que casaram.
///
/// - A cifra escreve outros acordes ali: foram trocados, e valem os escritos, na
///   ordem. Antes do primeiro casamento há introdução e depois do último há
///   final, então ficam os trechos mais perto da cifra.
/// - A cifra não escreve nada ali: é passagem, e o acorde de antes continua.
/// - Sobra música demais, mais de dois acordes comuns para cada escrito: é solo ou
///   repetição que a cifra não tem, e fica sem acorde.
void _completar(
  List<int?> casa,
  List<({double inicioS, double fimS})> tocados,
  int escritos,
) {
  double dura(int de, int ate) => tocados[ate - 1].fimS - tocados[de].inicioS;
  final casados = <int>[
    for (var g = 0; g < casa.length; g++)
      if (casa[g] != null) g,
  ];
  final comum =
      casados.fold(0.0, (soma, g) => soma + dura(g, g + 1)) / casados.length;
  for (var g = 0; g < casa.length; g++) {
    if (casa[g] != null) continue;
    var ate = g;
    while (ate < casa.length && casa[ate] == null) {
      ate++;
    }
    final fim = ate;
    var de = g;
    final anterior = g == 0 ? -1 : casa[g - 1]!;
    final proxima = fim == casa.length ? escritos : casa[fim]!;
    final sobram = proxima - anterior - 1;
    if (sobram > 0) {
      if (anterior < 0) de = math.max(de, ate - sobram);
      if (proxima == escritos) ate = math.min(ate, de + sobram);
    }
    if (dura(de, ate) <= 2 * math.max(sobram, 1) * comum) {
      for (var k = de; k < ate; k++) {
        if (sobram > 0) {
          casa[k] = anterior + 1 + (k - de) * sobram ~/ (ate - de);
        } else if (anterior >= 0) {
          casa[k] = anterior;
        }
      }
    }
    g = fim;
  }
}

/// Distribui as marcas pelo tempo do relatório (monotônico) quando os nomes
/// não casam — a cifra foi editada/transposta pelo músico. A primeira marca
/// fica no primeiro trecho e a última no último.
List<int?> _alinharPorTempo(List<TrechoAcorde> trechos, int quantasMarcas) {
  double centro(TrechoAcorde trecho) => (trecho.inicioS + trecho.fimS) / 2.0;
  final inicio = centro(trechos.first);
  final fim = centro(trechos.last);
  final duracao = fim > inicio ? fim - inicio : 1.0;
  var ultimo = 0;
  return <int?>[
    for (final trecho in trechos)
      () {
        final fracao = ((centro(trecho) - inicio) / duracao).clamp(0.0, 1.0);
        final indice = (fracao * (quantasMarcas - 1)).round();
        if (indice < ultimo) return ultimo;
        ultimo = indice;
        return indice;
      }(),
  ];
}

/// Os acordes que passam no Estudo: o tempo é o da análise, e o nome é o da cifra
/// em uso, pela marca que [alinhamento] deu a cada trecho. Trecho sem marca fica
/// como a análise o ouviu.
List<TrechoAcorde> acordesQuePassam(
  List<TrechoAcorde> trechos,
  List<MarcaDaCifra> marcas,
  List<int?> alinhamento,
) => <TrechoAcorde>[
  for (final (i, trecho) in trechos.indexed)
    if (alinhamento.elementAtOrNull(i) case final int marca)
      TrechoAcorde(
        inicioS: trecho.inicioS,
        fimS: trecho.fimS,
        acorde: marcas[marca].acorde,
        confianca: trecho.confianca,
        origemTerca: trecho.origemTerca,
        acordeAvancado: marcas[marca].acorde,
        extensoes: const <ExtensaoResumo>[],
        micro: trecho.micro,
        posicaoCompasso: trecho.posicaoCompasso,
        deslocamentoTatum: trecho.deslocamentoTatum,
      )
    else
      trecho,
];

/// Os acordes sem repetição, na ordem em que aparecem.
List<String> acordesDistintos(Iterable<String> acordes) =>
    <String>{...acordes}.toList();

const List<String> _tons = <String>[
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

final RegExp _nota = RegExp(r'^([A-G])([#b]?)(.*)$');

String _transporNota(String nota, int semitons) {
  final achado = _nota.firstMatch(nota.trim());
  if (achado == null) return nota;
  const bases = <String, int>{
    'C': 0,
    'D': 2,
    'E': 4,
    'F': 5,
    'G': 7,
    'A': 9,
    'B': 11,
  };
  final base = bases[achado.group(1)!]!;
  final acidente = achado.group(2) ?? '';
  final desvio = acidente == '#' ? 1 : (acidente == 'b' ? -1 : 0);
  final classe = (base + desvio + semitons) % 12;
  return '${_tons[(classe + 12) % 12]}${achado.group(3) ?? ''}';
}

/// Transpõe um acorde (nome + sufixo + baixo opcional) em [semitons].
///
/// É o **capotraste** do estudo: com capo em 2, o músico toca a **forma** dois
/// semitons abaixo do acorde escrito (a gravação não muda de tom). Nome fora do
/// formato volta como veio — não inventa.
String transporAcorde(String acorde, int semitons) {
  if (semitons == 0) return acorde;
  final partes = acorde.split('/');
  final principal = _transporNota(partes.first, semitons);
  if (partes.length == 1) return principal;
  return '$principal/${_transporNota(partes[1], semitons)}';
}

/// Os pulsos de uma contagem de um compasso, a partir do `{time}` da cifra.
///
/// `4/4` → 4, `3/4` → 3, `6/8` → 6; sem compasso legível → **4 pulsos** para a
/// contagem (a tela continua sem afirmar compasso — é só a batida da chamada).
int batidasDaContagem(String? time) {
  if (time == null) return 4;
  final numerador = int.tryParse(time.split('/').first.trim());
  if (numerador == null || numerador < 1 || numerador > 12) return 4;
  return numerador;
}

/// Chamada do [desenharDicionario] para os testes herméticos do estudo.
typedef DesenharAcordes =
    Future<List<AcordeComPosicoes>> Function(
      List<String> acordes,
      List<double> aberturaHz,
    );

/// O que o bloco de acordes mostra: o braço do violão (com afinação e
/// capotraste), o teclado ou só o título e o seletor (desenhos ocultos).
enum VisaoDeDiagrama { braco, teclado, oculto }

/// O bloco de **estudo guiado**: afinação, capotraste e os diagramas dos acordes
/// da cifra em uso, com o acorde que está soando em destaque.
class EstudoGuiado extends StatefulWidget {
  const EstudoGuiado({
    super.key,
    required this.acordes,
    required this.acordeAtivo,
    required this.sistema,
    required this.tom,
    this.visaoInicial = VisaoDeDiagrama.braco,
    this.afinacaoInicial = 0,
    this.capoInicial = 0,
    this.aoMudarVisao,
    this.aoMudarAfinacao,
    this.aoMudarCapo,
    this.desenhar = desenharDicionario,
  });

  final List<String> acordes;
  final String? acordeAtivo;
  final SistemaDeNotacao sistema;
  final String? tom;

  /// Valores carregados das preferências do estudo; a tela avisa quando mudam
  /// para o `StudyPage` gravar no `ajustes.json`.
  final VisaoDeDiagrama visaoInicial;
  final int afinacaoInicial;
  final int capoInicial;
  final ValueChanged<VisaoDeDiagrama>? aoMudarVisao;
  final ValueChanged<int>? aoMudarAfinacao;
  final ValueChanged<int>? aoMudarCapo;

  final DesenharAcordes desenhar;

  @override
  State<EstudoGuiado> createState() => _EstudoGuiadoState();
}

class _EstudoGuiadoState extends State<EstudoGuiado> {
  late int _afinacao;
  late int _capo;
  late VisaoDeDiagrama _visao;
  List<AcordeComPosicoes>? _desenhados;
  bool _carregando = false;
  String? _erro;
  int _pedido = 0;

  @override
  void initState() {
    super.initState();
    _afinacao = widget.afinacaoInicial.clamp(0, kAfinacoes.length - 1);
    _capo = widget.capoInicial.clamp(0, 7);
    _visao = widget.visaoInicial;
    _carregar();
  }

  @override
  void didUpdateWidget(EstudoGuiado anterior) {
    super.didUpdateWidget(anterior);
    if (anterior.acordes != widget.acordes ||
        anterior.desenhar != widget.desenhar) {
      _carregar();
    }
  }

  /// As formas que vão ao motor: o acorde escrito, a menos do capotraste.
  List<String> get _formas => <String>[
    for (final acorde in widget.acordes) transporAcorde(acorde, -_capo),
  ];

  /// O teclado toca o **acorde escrito** (concert): afinação e capotraste são
  /// do braço do violão; trocar de visão recarrega a composição certa.
  List<String> get _chavesParaMotor =>
      _visao == VisaoDeDiagrama.teclado ? widget.acordes : _formas;

  Future<void> _carregar() async {
    if (widget.acordes.isEmpty || _visao == VisaoDeDiagrama.oculto) {
      ++_pedido;
      setState(() {
        _desenhados = null;
        _carregando = false;
        _erro = null;
      });
      return;
    }
    final pedido = ++_pedido;
    final alvos = kAfinacoes[_afinacao].cordas
        .map((corda) => corda.hz)
        .toList();
    final chaves = _chavesParaMotor;
    setState(() {
      _carregando = true;
      _erro = null;
      _desenhados = null;
    });
    try {
      final desenhados = await widget.desenhar(chaves, alvos);
      if (!mounted || pedido != _pedido) return;
      setState(() => _desenhados = desenhados);
    } on Object catch (erro) {
      if (!mounted || pedido != _pedido) return;
      setState(() => _erro = '$erro');
    } finally {
      if (mounted && pedido == _pedido) {
        setState(() => _carregando = false);
      }
    }
  }

  void _mudouVisao(VisaoDeDiagrama visao) {
    if (visao == _visao) return;
    setState(() => _visao = visao);
    _carregar();
    widget.aoMudarVisao?.call(visao);
  }

  void _mudouAfinacao(int valor) {
    if (valor == _afinacao) return;
    setState(() => _afinacao = valor);
    _carregar();
    widget.aoMudarAfinacao?.call(valor);
  }

  void _mudouCapo(int valor) {
    if (valor == _capo) return;
    setState(() => _capo = valor);
    _carregar();
    widget.aoMudarCapo?.call(valor);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = CoreL10n.of(context);
    final cores = Theme.of(context).colorScheme;
    if (widget.acordes.isEmpty) return const SizedBox.shrink();
    final ativo = widget.acordeAtivo?.trim();
    final desenhados = _desenhados ?? const <AcordeComPosicoes>[];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          l10n.studyGuidedChords,
          style: Theme.of(context).textTheme.titleSmall,
        ),
        const SizedBox(height: 6),
        // Controles compactos em **uma linha só**: os três seletores dividem a
        // largura disponível; no celular, o Capotraste usa "Não" e o número do
        // traste para caber sem quebrar para uma segunda linha.
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Expanded(
              flex: 3,
              child: _Seletor(
                rotulo: l10n.studyDiagramView,
                filho: DropdownButton<VisaoDeDiagrama>(
                  key: const Key('estudo-visao'),
                  value: _visao,
                  isDense: true,
                  isExpanded: true,
                  style: const TextStyle(
                    fontSize: 14,
                    fontFamily: KentronType.sans,
                  ),
                  items: <DropdownMenuItem<VisaoDeDiagrama>>[
                    DropdownMenuItem<VisaoDeDiagrama>(
                      value: VisaoDeDiagrama.braco,
                      child: Text(
                        l10n.studyDiagramFretboard,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    DropdownMenuItem<VisaoDeDiagrama>(
                      value: VisaoDeDiagrama.teclado,
                      child: Text(
                        l10n.studyDiagramKeyboard,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    DropdownMenuItem<VisaoDeDiagrama>(
                      value: VisaoDeDiagrama.oculto,
                      child: Text(
                        l10n.studyDiagramHidden,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                  onChanged: (visao) {
                    if (visao != null) _mudouVisao(visao);
                  },
                ),
              ),
            ),
            if (_visao == VisaoDeDiagrama.braco) ...<Widget>[
              const SizedBox(width: 8),
              Expanded(
                flex: 6,
                child: _Seletor(
                  rotulo: l10n.studyGuidedTuning,
                  filho: DropdownButton<int>(
                    key: const Key('estudo-afinacao'),
                    value: _afinacao,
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
                      if (valor != null) _mudouAfinacao(valor);
                    },
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 3,
                child: _Seletor(
                  rotulo: l10n.studyCapoTitle,
                  filho: DropdownButton<int>(
                    key: const Key('estudo-capotraste'),
                    value: _capo,
                    isDense: true,
                    isExpanded: true,
                    style: const TextStyle(
                      fontSize: 14,
                      fontFamily: KentronType.sans,
                    ),
                    items: <DropdownMenuItem<int>>[
                      DropdownMenuItem<int>(
                        value: 0,
                        child: Text(
                          l10n.studyCapoNone,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      for (var casa = 1; casa <= 7; casa++)
                        DropdownMenuItem<int>(
                          value: casa,
                          child: Text(
                            l10n.studyCapoFret(casa),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: (valor) {
                      if (valor != null) _mudouCapo(valor);
                    },
                  ),
                ),
              ),
            ] else
              const Spacer(flex: 7),
          ],
        ),
        if (_visao == VisaoDeDiagrama.braco && _capo > 0) ...<Widget>[
          const SizedBox(height: 4),
          Text(
            l10n.studyCapoShapeNote,
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: cores.onSurfaceVariant),
          ),
        ],
        if (_visao == VisaoDeDiagrama.teclado) ...<Widget>[
          const SizedBox(height: 4),
          Text(
            l10n.studyKeyboardNote,
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: cores.onSurfaceVariant),
          ),
        ],
        if (_visao != VisaoDeDiagrama.oculto) ...<Widget>[
          const SizedBox(height: 8),
          if (_carregando) const LinearProgressIndicator(),
          if (_erro != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: FraseDeErro(
                l10n.studyGuidedDiagramsError,
                detalhe: '$_erro',
              ),
            ),
          if (desenhados.isNotEmpty)
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  for (var i = 0; i < desenhados.length; i++)
                    _CartaoDeDiagrama(
                      original: widget.acordes[i],
                      forma: _visao == VisaoDeDiagrama.braco
                          ? _formas[i]
                          : widget.acordes[i],
                      desenhado: desenhados[i],
                      capo: _visao == VisaoDeDiagrama.braco ? _capo : 0,
                      visao: _visao,
                      ativo: ativo != null && ativo == widget.acordes[i].trim(),
                      l10n: l10n,
                      sistema: widget.sistema,
                      tom: widget.tom,
                    ),
                ],
              ),
            ),
        ],
      ],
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

class _CartaoDeDiagrama extends StatelessWidget {
  const _CartaoDeDiagrama({
    required this.original,
    required this.forma,
    required this.desenhado,
    required this.capo,
    required this.visao,
    required this.ativo,
    required this.l10n,
    required this.sistema,
    required this.tom,
  });

  final String original;
  final String forma;
  final AcordeComPosicoes desenhado;
  final int capo;
  final VisaoDeDiagrama visao;
  final bool ativo;
  final CoreL10n l10n;
  final SistemaDeNotacao sistema;
  final String? tom;

  @override
  Widget build(BuildContext context) {
    final cores = Theme.of(context).colorScheme;
    final nome = nomeDoAcorde(original, sistema, tom: tom);
    final posicao = desenhado.posicoes.isEmpty
        ? null
        : desenhado.posicoes.first;
    final teclado = visao == VisaoDeDiagrama.teclado;
    final semDesenho = teclado
        ? (desenhado.motivo != null || desenhado.notas.isEmpty)
        : posicao == null;
    return Container(
      key: ativo ? const Key('estudo-diagrama-ativo') : null,
      width: teclado ? 188 : 124,
      margin: const EdgeInsets.only(right: 10),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: ativo ? cores.primaryContainer : cores.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: ativo ? cores.primary : cores.outlineVariant,
          width: ativo ? 2 : 1,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            nome,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
              color: ativo ? cores.onPrimaryContainer : cores.onSurface,
              fontWeight: FontWeight.bold,
            ),
          ),
          if (capo > 0)
            Text(
              l10n.studyCapoShape(nomeDoAcorde(forma, sistema, tom: null)),
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: ativo
                    ? cores.onPrimaryContainer
                    : cores.onSurfaceVariant,
              ),
            ),
          const SizedBox(height: 4),
          if (!semDesenho && teclado) ...<Widget>[
            TecladoDoAcorde(notas: desenhado.notas, raiz: desenhado.raiz),
            const SizedBox(height: 4),
            Text(
              desenhado.notas.map((nota) => nota.nota).join(' · '),
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: ativo
                    ? cores.onPrimaryContainer
                    : cores.onSurfaceVariant,
              ),
            ),
          ] else if (!semDesenho && posicao != null)
            DiagramaDoBraco(posicao: posicao, largura: 100, altura: 118)
          else
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 28),
              child: Text(
                switch (desenhado.motivo) {
                  final motivo? => l10n.dicionarioAbstain(motivo),
                  null => l10n.dicionarioSemDesenho,
                },
                textAlign: TextAlign.center,
                style: Theme.of(
                  context,
                ).textTheme.labelSmall?.copyWith(color: cores.onSurfaceVariant),
              ),
            ),
        ],
      ),
    );
  }
}
