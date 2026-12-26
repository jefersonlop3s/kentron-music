//! Medidor de experiência de uso (E-016). Monta as telas do app com a ponte real
//! e um acervo inventado, fotografa e mede alvos de toque, textos, contraste e
//! rolagem. É o instrumento da auditoria de 2026-12-24.
//!
//!   cd apps/kentron_app
//!   flutter test medicoes/ux                                   # tudo
//!   flutter test medicoes/ux/telas_do_palco_test.dart --name palco-evento-cel
//!
//! Sai em `build/ux/`: as fotos, `medidas-*.csv`, `tarefas.csv` e `provas.csv`.
//! No fim, cada arquivo imprime o que mudou em relação à medição guardada em
//! `docs/audits/2026-12-24-auditoria-de-ux/`.
//!
//! Fica em `medicoes/`, fora de `test/`: mede e compara, não reprova. Nada é
//! lido nem gravado na biblioteca de quem roda.
import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:core_l10n/core_l10n.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/banda_no_app.dart';
import 'package:kentron_app/src/stage/banda_scope.dart';
import 'package:kentron_app/src/stage/biblioteca_dir.dart';
import 'package:kentron_app/src/stage/idioma.dart';
import 'package:kentron_app/src/stage/troca_de_area.dart';
import 'package:material_ui/material_ui.dart';

import '../../test/suporte/ponte_real.dart';
import 'exemplos.dart';

/// Telas da auditoria: o menor aparelho da banda, o mais comum, tablet e notebook.
const Size iphone8 = Size(375, 667);
const Size redmi = Size(393, 851);
const Size tablet = Size(1280, 800);
const Size tabletEmPe = Size(800, 1280);
const Size macbook = Size(1440, 900);

const String _anterior = '../../docs/audits/2026-12-24-auditoria-de-ux';

/// Pasta do acervo de exemplo, a pasta que o contém e uma biblioteca vazia.
late String acervo;
late String raiz;
late String vazio;

final GlobalKey _moldura = GlobalKey();
int _estouros = 0;
final Map<String, List<Object>> _linhas = <String, List<Object>>{};

/// Uma vez por arquivo: fontes, ponte, acervo novo e a comparação no fim.
void preparar(String arquivo, {List<String> colunas = colunasDasTelas}) {
  setUpAll(() async {
    await _fontes();
    await abrirPonteReal();
    // Caminho relativo: aparece em algumas telas e não pode mudar as medidas
    // de uma máquina para outra.
    raiz = 'build/ux/$arquivo';
    final pasta = Directory(raiz);
    if (pasta.existsSync()) pasta.deleteSync(recursive: true);
    acervo = '$raiz/library';
    vazio = '$raiz/vazia/library';
    for (final d in <String>[acervo, vazio]) {
      Directory(d).createSync(recursive: true);
    }
    // `medicoes/` não conta como teste para o analisador, mas é um.
    // ignore: invalid_use_of_visible_for_testing_member
    definirBibliotecaDirParaTeste(acervo);
    await garantirBiblioteca(baseDir: vazio);
    await semear(acervo);
  });
  tearDownAll(() => _comparar(arquivo, colunas));
}

/// Guarda uma linha do CSV do arquivo em curso.
void registrar(String nome, List<Object> valores) => _linhas[nome] = valores;

void _comparar(String arquivo, List<String> colunas) {
  final linhas = <String>[
    for (final e in _linhas.entries) <Object>[e.key, ...e.value].join(','),
  ]..sort();
  final telas = identical(colunas, colunasDasTelas);
  File(
    'build/ux/${telas ? 'medidas-$arquivo' : arquivo}.csv',
  ).writeAsStringSync('${<String>[colunas.join(','), ...linhas].join('\n')}\n');
  final guardada = File('$_anterior/${telas ? 'medidas' : arquivo}.csv');
  if (!guardada.existsSync()) return;
  final antes = <String, List<String>>{
    for (final l in guardada.readAsLinesSync().skip(1))
      l.split(',').first: l.split(','),
  };
  var iguais = 0;
  for (final l in linhas) {
    final novo = l.split(',');
    final velho = antes[novo.first];
    final mudou = <String>[
      if (velho == null)
        'linha nova'
      else
        for (var i = 1; i < novo.length; i++)
          if (novo[i] != velho[i]) '${colunas[i]} ${velho[i]} → ${novo[i]}',
    ];
    mudou.isEmpty
        ? iguais++
        : debugPrint('UX ${novo.first}: ${mudou.join(', ')}');
  }
  debugPrint('UX $arquivo: $iguais de ${linhas.length} iguais a 2026-12-24.');
}

Future<void> _fontes() async {
  Future<void> carregar(String familia, List<String> arquivos) {
    final l = FontLoader(familia);
    for (final a in arquivos) {
      l.addFont(rootBundle.load(a));
    }
    return l.load();
  }

  List<String> pesos(String familia, List<String> nomes) => <String>[
    for (final n in nomes) 'assets/fonts/$familia-$n.ttf',
  ];
  const quatro = <String>['Regular', 'Medium', 'SemiBold', 'Bold'];
  final sans = pesos('IBMPlexSans', quatro);
  final mono = pesos('JetBrainsMono', quatro);
  await carregar('IBMPlexSerif', pesos('IBMPlexSerif', quatro.sublist(2)));
  await carregar('MaterialIcons', <String>['fonts/MaterialIcons-Regular.otf']);
  await carregar('JetBrainsMono', mono);
  // Sem isto, o texto sem família sai na fonte de teste, com largura falsa.
  for (final f in <String>[
    'IBMPlexSans', 'Roboto', 'Ahem', 'FlutterTest', 'Arial', 'Helvetica', //
    'Helvetica Neue', 'sans-serif', '.AppleSystemUIFont', '.SF NS',
    '.SF UI Text', '.SF UI Display', 'CupertinoSystemText',
    'CupertinoSystemDisplay',
  ]) {
    await carregar(f, sans);
  }
  // Fora do macOS, ✓ e ♭ saem como quadrado na foto; as medidas não mudam.
  final simbolos = File('/System/Library/Fonts/Supplemental/Arial Unicode.ttf');
  if (simbolos.existsSync()) {
    await (FontLoader(
          'Simbolos',
        )..addFont(simbolos.readAsBytes().then((b) => ByteData.sublistView(b))))
        .load();
  }
}

ThemeData _tema() {
  final t = KentronTheme.dark();
  TextTheme com(TextTheme x) =>
      x.apply(fontFamilyFallback: const <String>['Simbolos']);
  return t.copyWith(
    textTheme: com(t.textTheme),
    primaryTextTheme: com(t.primaryTextTheme),
  );
}

/// Abre [tela] no [tamanho] pedido, com as bordas de um celular quando for um.
Future<void> montar(
  WidgetTester tester,
  Widget tela, {
  required Size tamanho,
  double texto = 1,
  double teclado = 0,
  BandaDaTela? banda,
  TrocaDeArea troca = TrocaDeArea.menu,
}) async {
  final celular = tamanho.shortestSide < 600;
  final topo = celular ? 28.0 : 0.0;
  final base = celular ? 16.0 : 0.0;
  tester.view
    ..devicePixelRatio = 1
    ..physicalSize = tamanho
    ..padding = FakeViewPadding(top: topo, bottom: teclado > 0 ? 0 : base)
    ..viewPadding = FakeViewPadding(top: topo, bottom: base)
    ..viewInsets = FakeViewPadding(bottom: teclado);
  tester.platformDispatcher.textScaleFactorTestValue = texto;
  await tester.pumpWidget(const SizedBox.shrink());

  Widget app(Widget inicio) {
    final a = IdiomaScope(
      controle: ControleDeIdioma(const Locale('pt'), salvar: (_) async {}),
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: _tema(),
        locale: const Locale('pt'),
        localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
          CoreL10n.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: CoreL10n.supportedLocales,
        home: inicio,
      ),
    );
    return RepaintBoundary(
      key: _moldura,
      child: TrocaDeAreaScope(
        controle: ControleDaTrocaDeArea(troca, salvar: (_) {}),
        child: banda == null ? a : BandaScope(banda: banda, child: a),
      ),
    );
  }

  const raizes = <String>{
    'HomePage', 'LibraryPage', 'AgendaPage', 'BandaPage', 'AjustesPage', //
    'OnboardingPage', 'Builder',
  };
  if (raizes.contains('${tela.runtimeType}')) {
    await tester.pumpWidget(app(tela));
  } else {
    // No app estas telas abrem por cima de outra: há seta de voltar.
    await tester.pumpWidget(app(const Scaffold()));
    unawaited(
      navegador(tester).push(MaterialPageRoute<void>(builder: (_) => tela)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
  }
  await assentar(tester);
}

NavigatorState navegador(WidgetTester tester) =>
    tester.state<NavigatorState>(find.byType(Navigator).first);

/// Deixa a ponte (assíncrona de verdade) responder e assenta os quadros.
Future<void> assentar(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 60)),
    );
    await tester.pump(const Duration(milliseconds: 120));
    if (i > 2 && find.bySubtype<ProgressIndicator>().evaluate().isEmpty) {
      break;
    }
  }
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pump(const Duration(milliseconds: 400));
}

/// Toca e espera a tela assentar.
Future<void> tocar(WidgetTester tester, Finder alvo) async {
  await tester.tap(alvo);
  await assentar(tester);
}

/// Registra uma cena. Estouro de layout é contado, não derruba a medição.
void cena(String nome, Future<void> Function(WidgetTester tester) corpo) {
  testWidgets(nome, (tester) async {
    final aoErrar = FlutterError.onError;
    final semSombra = debugDisableShadows;
    debugDisableShadows = false;
    FlutterError.onError = (d) => d.exceptionAsString().contains('overflowed')
        ? _estouros++
        : aoErrar?.call(d);
    try {
      await corpo(tester);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 1));
    } finally {
      FlutterError.onError = aoErrar;
      debugDisableShadows = semSombra;
      tester.view.reset();
      tester.platformDispatcher.clearAllTestValues();
    }
  }, timeout: const Timeout(Duration(minutes: 5)));
}

/// As colunas de `medidas.csv`. “Janela” é a altura da maior área que rola na
/// vertical (no Palco e no Estudo, a da cifra); “rolagem”, o que ela esconde.
const List<String> colunasDasTelas = <String>[
  'cena', 'tela', 'alvos', 'alvos_44', 'alvos_48', 'alvos_sem_nome', //
  'textos', 'textos_menores_que_12', 'contraste_menor_que_4_5', 'cortados',
  'estouros', 'janela', 'rolagem',
];

const Set<String> _doApp = <String>{
  KentronType.sans, KentronType.serif, KentronType.mono, 'MaterialIcons', //
};

/// Textos que saem na fonte do aparelho: o estilo não diz a família, ou pede uma
/// que não vai no app. O certo é nenhum.
List<String> _fontesDeFora() => <String>[
  for (final e in find.byType(RichText).evaluate())
    if (e.renderObject case final RenderParagraph p)
      if (p.text.toPlainText().trim().isNotEmpty &&
          !_doApp.contains(p.text.style?.fontFamily))
        '“${p.text.toPlainText().trim()}”',
];

/// Fotografa a tela e guarda as medidas dela com o [nome] dado.
Future<void> foto(WidgetTester tester, String nome) async {
  final leitor = tester.ensureSemantics();
  await tester.pump();
  final moldura =
      _moldura.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  late ui.Image pixels;
  late ByteData cores;
  await tester.runAsync(() async {
    final grande = await moldura.toImage(pixelRatio: 2);
    final png = await grande.toByteData(format: ui.ImageByteFormat.png);
    grande.dispose();
    File('build/ux/fotos/$nome.png')
      ..parent.createSync(recursive: true)
      ..writeAsBytesSync(png!.buffer.asUint8List());
    pixels = await moldura.toImage();
    cores = (await pixels.toByteData())!;
  });
  final alvos = _alvos(tester);
  final textos = _textos(cores, pixels.width, pixels.height);
  final deFora = _fontesDeFora();
  if (deFora.isNotEmpty) {
    debugPrint('UX $nome: na fonte do aparelho, ${deFora.join(', ')}');
  }
  pixels.dispose();
  leitor.dispose();

  ScrollPosition? maior;
  // No Palco largo a cifra anda por colunas, para o lado (E-016, F1.6): a altura é
  // a da janela, e a rolagem, o que ficou à direita.
  final janela = find.byKey(const Key('leitura-janela'));
  final deLado = janela.evaluate().isEmpty
      ? null
      : tester
            .state<ScrollableState>(
              find
                  .descendant(of: janela, matching: find.byType(Scrollable))
                  .first,
            )
            .position;
  final colunas = deLado?.axis == Axis.horizontal ? deLado : null;
  for (final e in find.byType(Scrollable).evaluate()) {
    final p = ((e as StatefulElement).state as ScrollableState).position;
    if (p.axis != Axis.vertical || !p.hasContentDimensions) continue;
    if (maior == null || p.viewportDimension > maior.viewportDimension) {
      maior = p;
    }
  }
  int quantos<T>(Iterable<T> x, bool Function(T) teste) =>
      x.where(teste).length;
  bool cabe(_Alvo a, double px) => a.lado.width >= px && a.lado.height >= px;
  final t = tester.view.physicalSize;
  registrar(nome, <Object>[
    '${t.width.round()}x${t.height.round()}',
    alvos.length,
    quantos(alvos, (a) => cabe(a, 44)),
    quantos(alvos, (a) => cabe(a, 48)),
    quantos(alvos, (a) => a.nome.isEmpty),
    textos.length,
    quantos(textos, (x) => x.px < 12),
    quantos(textos, (x) => x.contraste < 4.5),
    quantos(textos, (x) => x.cortado),
    _estouros,
    if (colunas == null) ...<Object>[
      maior?.viewportDimension.round() ?? 0,
      maior?.maxScrollExtent.round() ?? 0,
    ] else ...<Object>[
      tester.getSize(janela).height.round(),
      colunas.maxScrollExtent.round(),
    ],
  ]);
  _estouros = 0;
}

typedef _Alvo = ({String nome, Size lado});
typedef _Texto = ({double px, double contraste, bool cortado});

double _arredondar(double v, [int casas = 1]) =>
    double.parse(v.toStringAsFixed(casas));

/// Tudo que responde a toque, como o leitor de tela enxerga.
List<_Alvo> _alvos(WidgetTester tester) {
  final achados = <_Alvo>[];
  final tela = Offset.zero & tester.view.physicalSize;
  void visitar(SemanticsNode no, Matrix4 pai) {
    final m = no.transform == null
        ? pai
        : (Matrix4.copy(pai)..multiply(no.transform!));
    final r = MatrixUtils.transformRect(m, no.rect);
    final d = no.getSemanticsData();
    final responde =
        d.hasAction(ui.SemanticsAction.tap) ||
        d.hasAction(ui.SemanticsAction.longPress);
    if (responde &&
        !no.isMergedIntoParent &&
        !d.flagsCollection.isHidden &&
        !r.isEmpty &&
        r.overlaps(tela)) {
      achados.add((
        nome: d.label.isEmpty ? d.tooltip : d.label,
        lado: Size(_arredondar(r.width), _arredondar(r.height)),
      ));
    }
    no.visitChildren((f) {
      visitar(f, m);
      return true;
    });
  }

  for (final v in tester.binding.renderViews) {
    final topo = v.owner?.semanticsOwner?.rootSemanticsNode;
    if (topo != null) visitar(topo, Matrix4.identity());
  }
  return achados;
}

/// Os textos visíveis, com o fundo lido da foto: a cor mais comum na moldura.
List<_Texto> _textos(ByteData cores, int largura, int altura) {
  ui.Color ponto(int x, int y) {
    final i = (y.clamp(0, altura - 1) * largura + x.clamp(0, largura - 1)) * 4;
    return ui.Color.fromARGB(
      255,
      cores.getUint8(i),
      cores.getUint8(i + 1),
      cores.getUint8(i + 2),
    );
  }

  final achados = <_Texto>[];
  for (final e in find.byType(RichText).hitTestable().evaluate()) {
    final p = e.renderObject;
    if (p is! RenderParagraph || !p.hasSize) continue;
    final texto = p.text.toPlainText().trim();
    final estilo = p.text.style;
    if (texto.isEmpty || estilo == null) continue;
    final icone = texto.runes.length == 1 && texto.runes.first > 0xE000;
    if (icone) continue;
    final r = p.localToGlobal(Offset.zero) & p.size;
    if (r.top < 0 || r.bottom > altura || r.left < 0) continue;
    final conta = <ui.Color, int>{};
    for (var x = r.left.floor() - 2; x < r.right.ceil() + 2; x += 2) {
      for (final y in <int>[r.top.floor() - 1, r.bottom.ceil()]) {
        conta.update(ponto(x, y), (n) => n + 1, ifAbsent: () => 1);
      }
    }
    final fundo =
        (conta.entries.toList()..sort((a, b) => b.value - a.value)).first.key;
    achados.add((
      px: _arredondar(p.textScaler.scale(estilo.fontSize ?? 14)),
      contraste: _arredondar(
        _contraste(
          ui.Color.alphaBlend(
            estilo.color ?? const ui.Color(0xFFFFFFFF),
            fundo,
          ),
          fundo,
        ),
        2,
      ),
      cortado: p.didExceedMaxLines,
    ));
  }
  return achados;
}

/// Razão de contraste da WCAG 2.2.
double _contraste(ui.Color a, ui.Color b) {
  double luz(ui.Color c) {
    double f(double v) => v <= 0.03928
        ? v / 12.92
        : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
    return 0.2126 * f(c.r) + 0.7152 * f(c.g) + 0.0722 * f(c.b);
  }

  final (x, y) = (luz(a), luz(b));
  return (math.max(x, y) + 0.05) / (math.min(x, y) + 0.05);
}
