//! Recursos gráficos das lojas e ícones de marca.
//!
//! Roda **só** quando pedido, porque gera binários versionados:
//!
//!   flutter test test/loja_google_play_test.dart \
//!     --dart-define=CAPTURAS_LOJA=true
//!
//! As artes usam as capturas tiradas nos aparelhos por
//! `integration_test/loja_capturas_test.dart`, em `build/loja/`.
//!
//! Saída:
//! - `assets/brand/`: fontes da marca (ícone mestre, arredondado, frente
//!   adaptativa e monocromático), todas desenhadas pelo mesmo `Icons.graphic_eq`
//!   e tokens do `KentronLogo`;
//! - `../../store/google-play/`: ícone 512×512, gráfico de recursos 1024×500,
//!   capturas de telefone 1080×1920 e de telas grandes 1920×1080;
//! - `../../store/microsoft-store/screenshots/`: capturas 1920×1080 do Windows;
//! - `../../store/microsoft-store/logotipos/`: pôster 9:16, arte 1:1 e blocos;
//! - as mesmas artes em inglês e espanhol, em `<loja>/en-us/` e `<loja>/es-es/`,
//!   com as capturas de `build/loja/<sistema>/<en|es>/`.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:material_ui/material_ui.dart';

const bool _rodar = bool.fromEnvironment('CAPTURAS_LOJA');

/// As chamadas de venda de um idioma.
typedef _Idioma = ({
  String captura,
  String pasta,
  String chamada,
  String publico,
  double tamanhoDaChamada,
  Map<String, (String, String)>? pecas,
});

const List<_Idioma> _idiomas = <_Idioma>[
  (
    captura: '',
    pasta: '',
    chamada: 'Do áudio à cifra.\nDa cifra ao palco.',
    publico: 'Para bandas e equipes de louvor',
    tamanhoDaChamada: 48,
    pecas: null,
  ),
  (
    captura: 'en/',
    pasta: '/en-us',
    chamada: 'From audio to chords.\nFrom chords to stage.',
    publico: 'For bands and worship teams',
    tamanhoDaChamada: 46,
    pecas: <String, (String, String)>{
      'palco': ('On stage,\nnever lost', "Big chords, in today's key"),
      'importar-cifra': (
        'From audio\nto chords',
        'Key, tempo and chords read on your device',
      ),
      'estudo-ouvir': (
        'Rehearse every\ninstrument',
        'Hear only bass, vocals or drums, slower and on a loop',
      ),
      'partitura': (
        "Your band's\nscore",
        'Vocals, bass and chords on the same page',
      ),
      'banda-convite': (
        'The whole band\ntogether',
        "Over the venue's Wi‑Fi, no internet",
      ),
      'evento': ('Your service,\norganized', 'Songs, keys and who plays'),
      'dicionario': (
        'Every chord\nat hand',
        'Diagrams for guitar and keyboard',
      ),
      'biblioteca': (
        'Your repertoire\nin your pocket',
        'No account and no ads',
      ),
    },
  ),
  (
    captura: 'es/',
    pasta: '/es-es',
    chamada: 'Del audio al cifrado.\nDel cifrado al escenario.',
    publico: 'Para bandas y equipos de alabanza',
    tamanhoDaChamada: 42,
    pecas: <String, (String, String)>{
      'palco': (
        'En el escenario,\nsin perderte',
        'Acordes grandes, en el tono del día',
      ),
      'importar-cifra': (
        'Del audio\nal cifrado',
        'Tono, tempo y acordes leídos en tu dispositivo',
      ),
      'estudo-ouvir': (
        'Ensaya cada\ninstrumento',
        'Solo bajo, voz o batería, más lento y en bucle',
      ),
      'partitura': (
        'La partitura\nde la banda',
        'Voz, bajo y acordes en la misma página',
      ),
      'banda-convite': (
        'Toda la banda\nunida',
        'Por el Wi‑Fi del lugar, sin internet',
      ),
      'evento': ('El culto\norganizado', 'Canciones, tono y quién toca'),
      'dicionario': (
        'Cada acorde\na mano',
        'Diagramas para guitarra y teclado',
      ),
      'biblioteca': (
        'Tu repertorio\nen el bolsillo',
        'Sin cuenta y sin anuncios',
      ),
    },
  ),
];

/// As peças no idioma [i]; deitadas, o título vai numa linha só.
List<_Peca> _noIdioma(List<_Peca> base, _Idioma i, {required bool emPe}) {
  final textos = i.pecas;
  if (textos == null) return base;
  return <_Peca>[
    for (final p in base)
      (
        tela: p.tela,
        titulo: emPe
            ? textos[p.tela]!.$1
            : textos[p.tela]!.$1.replaceAll('\n', ' '),
        frase: textos[p.tela]!.$2,
        tom: p.tom,
      ),
  ];
}

const String _dirMarca = 'assets/brand';
const String _dirLoja = '../../store/google-play';
const String _dirMicrosoft = '../../store/microsoft-store';

Future<void> _fontes() async {
  final sans = FontLoader('IBMPlexSans')
    ..addFont(rootBundle.load('assets/fonts/IBMPlexSans-Regular.ttf'))
    ..addFont(rootBundle.load('assets/fonts/IBMPlexSans-Medium.ttf'))
    ..addFont(rootBundle.load('assets/fonts/IBMPlexSans-SemiBold.ttf'))
    ..addFont(rootBundle.load('assets/fonts/IBMPlexSans-Bold.ttf'));
  await sans.load();
  final serifa = FontLoader('IBMPlexSerif')
    ..addFont(rootBundle.load('assets/fonts/IBMPlexSerif-SemiBold.ttf'))
    ..addFont(rootBundle.load('assets/fonts/IBMPlexSerif-Bold.ttf'));
  await serifa.load();
  final mono = FontLoader('JetBrainsMono')
    ..addFont(rootBundle.load('assets/fonts/JetBrainsMono-Regular.ttf'))
    ..addFont(rootBundle.load('assets/fonts/JetBrainsMono-Medium.ttf'))
    ..addFont(rootBundle.load('assets/fonts/JetBrainsMono-SemiBold.ttf'))
    ..addFont(rootBundle.load('assets/fonts/JetBrainsMono-Bold.ttf'));
  await mono.load();
  final icones = FontLoader('MaterialIcons')
    ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
  await icones.load();
  // Os seletores sem família explícita caem no Ahem do harness de teste.
  // Registrá-lo com a fonte do app mantém a captura fiel à tela real.
  for (final familia in <String>['Roboto', 'Ahem']) {
    final fallback = FontLoader(familia)
      ..addFont(rootBundle.load('assets/fonts/IBMPlexSans-Regular.ttf'))
      ..addFont(rootBundle.load('assets/fonts/IBMPlexSans-Medium.ttf'))
      ..addFont(rootBundle.load('assets/fonts/IBMPlexSans-SemiBold.ttf'))
      ..addFont(rootBundle.load('assets/fonts/IBMPlexSans-Bold.ttf'));
    await fallback.load();
  }
}

Future<void> _salvarImagem(
  WidgetTester tester,
  GlobalKey chave,
  String caminho, {
  double pixelRatio = 1,
}) async {
  await tester.pump();
  final boundary =
      chave.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  late Uint8List bytes;
  await tester.runAsync(() async {
    final imagem = await boundary.toImage(pixelRatio: pixelRatio);
    final dados = await imagem.toByteData(format: ui.ImageByteFormat.png);
    bytes = dados!.buffer.asUint8List();
    imagem.dispose();
  });
  final arquivo = File(caminho);
  arquivo.parent.createSync(recursive: true);
  arquivo.writeAsBytesSync(bytes);
  debugPrint('LOJA $caminho (${bytes.length} bytes)');
}

void _tamanhoDaTela(WidgetTester tester, Size logico, double escala) {
  tester.view.physicalSize = logico * escala;
  tester.view.devicePixelRatio = escala;
  addTearDown(tester.view.reset);
}

/// A marca do app: caixa esmeralda com o glifo de onda (`KentronLogo`).
Widget _marca({
  required double lado,
  required double raio,
  required double icone,
  bool arredondada = true,
  bool transparencia = false,
  Color corDoGlifo = KentronColors.primary,
}) {
  final caixa = arredondada
      ? Container(
          width: lado,
          height: lado,
          decoration: BoxDecoration(
            color: transparencia
                ? Colors.transparent
                : KentronColors.primaryContainer,
            borderRadius: BorderRadius.circular(raio),
          ),
          alignment: Alignment.center,
          child: Icon(Icons.graphic_eq, size: icone, color: corDoGlifo),
        )
      : SizedBox(
          width: lado,
          height: lado,
          child: ColoredBox(
            color: transparencia
                ? Colors.transparent
                : KentronColors.primaryContainer,
            child: Center(
              child: Icon(Icons.graphic_eq, size: icone, color: corDoGlifo),
            ),
          ),
        );
  return Directionality(textDirection: TextDirection.ltr, child: caixa);
}

// ── As artes de divulgação ───────────────────────────────────────────────────

/// Uma peça: a captura [tela] sob o [titulo] e a [frase] de venda.
typedef _Peca = ({String tela, String titulo, String frase, Color tom});

const Color _verde = Color(0xFF0F4D3B);
const Color _azul = Color(0xFF173454);
const Color _vinho = Color(0xFF3A2140);
const Color _petroleo = Color(0xFF0E434C);

const List<_Peca> _celular = <_Peca>[
  (
    tela: 'palco',
    titulo: 'No palco,\nsem se perder',
    frase: 'Cifra grande, no tom do dia',
    tom: _verde,
  ),
  (
    tela: 'importar-cifra',
    titulo: 'Do áudio\nà cifra',
    frase: 'Tom, andamento e acordes lidos no aparelho',
    tom: _azul,
  ),
  (
    tela: 'estudo-ouvir',
    titulo: 'Ensaie cada\ninstrumento',
    frase: 'Ouça só o baixo, a voz ou a bateria, mais lento e em loop',
    tom: _petroleo,
  ),
  (
    tela: 'partitura',
    titulo: 'Partitura\nda banda',
    frase: 'Voz, baixo e acordes na mesma página',
    tom: _vinho,
  ),
  (
    tela: 'banda-convite',
    titulo: 'A banda toda\njunta',
    frase: 'Pelo Wi‑Fi do local, sem internet',
    tom: _verde,
  ),
  (
    tela: 'evento',
    titulo: 'O culto\norganizado',
    frase: 'Músicas, tom, escala e quem toca',
    tom: _azul,
  ),
  (
    tela: 'dicionario',
    titulo: 'Todo acorde\nà mão',
    frase: 'Diagramas no violão e no teclado',
    tom: _petroleo,
  ),
  (
    tela: 'biblioteca',
    titulo: 'Seu repertório\nno bolso',
    frase: 'Sem conta e sem anúncios',
    tom: _vinho,
  ),
];

const List<_Peca> _largas = <_Peca>[
  (
    tela: 'palco',
    titulo: 'No palco, sem se perder',
    frase: 'Cifra grande, no tom do dia',
    tom: _verde,
  ),
  (
    tela: 'importar-cifra',
    titulo: 'Do áudio à cifra',
    frase: 'Tom, andamento e acordes lidos no aparelho',
    tom: _azul,
  ),
  (
    tela: 'estudo-ouvir',
    titulo: 'Ensaie cada instrumento',
    frase: 'Ouça só o baixo, a voz ou a bateria, mais lento e em loop',
    tom: _petroleo,
  ),
  (
    tela: 'partitura',
    titulo: 'Partitura da banda',
    frase: 'Voz, baixo e acordes na mesma página',
    tom: _vinho,
  ),
  (
    tela: 'banda-convite',
    titulo: 'A banda toda junta',
    frase: 'Pelo Wi‑Fi do local, sem internet',
    tom: _verde,
  ),
  (
    tela: 'evento',
    titulo: 'O culto organizado',
    frase: 'Músicas, tom, escala e quem toca',
    tom: _azul,
  ),
];

Widget _fundo(Color tom, {required Widget child}) => DecoratedBox(
  decoration: BoxDecoration(
    gradient: LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: <Color>[tom, const Color(0xFF0A0E12)],
      stops: const <double>[0, 0.72],
    ),
  ),
  child: child,
);

/// A captura dentro de uma moldura de aparelho.
Widget _aparelho(MemoryImage captura, Size tela, {required double raio}) =>
    Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF05070A),
        borderRadius: BorderRadius.circular(raio + 12),
        border: Border.all(color: const Color(0x55FFFFFF), width: 2),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x99000000),
            blurRadius: 60,
            offset: Offset(0, 30),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(raio),
        child: Image(
          image: captura,
          width: tela.width,
          height: tela.height,
          fit: BoxFit.cover,
          filterQuality: FilterQuality.high,
        ),
      ),
    );

TextStyle _titulo(double tamanho) => KentronType.displayLg.copyWith(
  fontSize: tamanho,
  height: 1.08,
  fontWeight: FontWeight.w700,
  letterSpacing: -1,
  color: Colors.white,
);

TextStyle _frase(double tamanho) => KentronType.titleLg.copyWith(
  fontSize: tamanho,
  height: 1.3,
  color: KentronColors.primary,
);

Widget _arteEmPe(_Peca p, MemoryImage captura, double proporcao) {
  const altura = 1400.0;
  return _fundo(
    p.tom,
    child: Column(
      children: <Widget>[
        const SizedBox(height: 88),
        Text(p.titulo, textAlign: TextAlign.center, style: _titulo(86)),
        const SizedBox(height: 22),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 60),
          child: Text(p.frase, textAlign: TextAlign.center, style: _frase(36)),
        ),
        const Spacer(),
        _aparelho(captura, Size(altura * proporcao, altura), raio: 46),
        const SizedBox(height: 40),
      ],
    ),
  );
}

Widget _arteDeitada(_Peca p, MemoryImage captura, double proporcao) {
  const altura = 800.0;
  return _fundo(
    p.tom,
    child: Column(
      children: <Widget>[
        const SizedBox(height: 44),
        Text(p.titulo, style: _titulo(66)),
        const SizedBox(height: 8),
        Text(p.frase, style: _frase(31)),
        const Spacer(),
        _aparelho(captura, Size(altura * proporcao, altura), raio: 20),
        const SizedBox(height: 30),
      ],
    ),
  );
}

Widget _graficoDeRecursos(MemoryImage palco, double proporcao, _Idioma i) =>
    _fundo(
      _verde,
      child: Stack(
        clipBehavior: Clip.hardEdge,
        children: <Widget>[
          Positioned(
            right: 66,
            top: 44,
            child: Transform.rotate(
              angle: 0.07,
              child: _aparelho(palco, Size(286, 286 / proporcao), raio: 26),
            ),
          ),
          Positioned(
            left: 58,
            top: 0,
            bottom: 0,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    _marca(lado: 62, raio: 14, icone: 40),
                    const SizedBox(width: 16),
                    Text('Kentron', style: _titulo(40)),
                  ],
                ),
                const SizedBox(height: 34),
                Text(i.chamada, style: _titulo(i.tamanhoDaChamada)),
                const SizedBox(height: 18),
                Text(i.publico, style: _frase(23)),
              ],
            ),
          ),
        ],
      ),
    );

/// A captura do aparelho e a sua proporção (largura ÷ altura).
Future<(MemoryImage, double)> _captura(
  WidgetTester tester,
  String caminho,
) async {
  final arquivo = File('build/loja/$caminho.png');
  if (!arquivo.existsSync()) {
    fail(
      'falta ${arquivo.path}: rode integration_test/loja_capturas_test.dart',
    );
  }
  final bytes = arquivo.readAsBytesSync();
  final imagem = MemoryImage(bytes);
  late double proporcao;
  await tester.runAsync(() async {
    final quadro = await (await ui.instantiateImageCodec(bytes)).getNextFrame();
    proporcao = quadro.image.width / quadro.image.height;
    quadro.image.dispose();
  });
  return (imagem, proporcao);
}

Future<void> _gravarArte(
  WidgetTester tester,
  Size tamanho,
  MemoryImage captura,
  Widget arte,
  String destino,
) async {
  _tamanhoDaTela(tester, tamanho, 1);
  final chave = GlobalKey();
  Widget app(Widget home) => RepaintBoundary(
    key: chave,
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: KentronTheme.dark(),
      home: Material(child: home),
    ),
  );
  await tester.pumpWidget(app(const SizedBox.shrink()));
  await tester.runAsync(
    () => precacheImage(captura, tester.element(find.byType(Material).first)),
  );
  await tester.pumpWidget(app(arte));
  await tester.pumpAndSettle();
  await _salvarImagem(tester, chave, destino);
}

/// Pôster e arte de caixa da Microsoft Store: a marca, o nome e a chamada, no
/// alto — a Store pode sobrepor texto ao pé da imagem.
Widget _arteDeLogotipo(_Idioma i, {required bool emPe}) => _fundo(
  _verde,
  child: Align(
    alignment: Alignment(0, emPe ? -0.35 : 0),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        _marca(lado: 300, raio: 300 * 6 / 28, icone: 300 * 18 / 28),
        const SizedBox(height: 48),
        const Text(
          'Kentron\nMusic Hub',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: 'IBMPlexSerif',
            fontWeight: FontWeight.w700,
            fontSize: 96,
            height: 1.05,
            color: Colors.white,
          ),
        ),
        const SizedBox(height: 32),
        Text(
          i.chamada,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontFamily: 'IBMPlexSans',
            fontWeight: FontWeight.w600,
            fontSize: 40,
            height: 1.3,
            color: Color(0xFF87D6B5),
          ),
        ),
      ],
    ),
  ),
);

void main() {
  if (!_rodar) {
    test(
      'recursos gráficos da loja (desligado)',
      () {},
      skip: 'rode com --dart-define=CAPTURAS_LOJA=true para gerar os arquivos',
    );
    return;
  }
  setUpAll(_fontes);

  group('ícones de marca', () {
    testWidgets('ícone mestre 1024, arredondado, adaptativo e monocromático', (
      tester,
    ) async {
      _tamanhoDaTela(tester, const Size(1024, 1024), 1);
      final chave = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: chave,
          child: _marca(
            lado: 1024,
            raio: 0,
            icone: 1024 * 18 / 28,
            arredondada: false,
          ),
        ),
      );
      await _salvarImagem(tester, chave, '$_dirMarca/icone-mestre-1024.png');

      _tamanhoDaTela(tester, const Size(1024, 1024), 1);
      final chaveArredondada = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: chaveArredondada,
          child: _marca(lado: 1024, raio: 1024 * 6 / 28, icone: 1024 * 18 / 28),
        ),
      );
      await _salvarImagem(
        tester,
        chaveArredondada,
        '$_dirMarca/icone-arredondado-1024.png',
      );

      _tamanhoDaTela(tester, const Size(432, 432), 1);
      final chaveFrente = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: chaveFrente,
          child: _marca(
            lado: 432,
            raio: 0,
            icone: 432 * 70 / 108,
            arredondada: false,
            transparencia: true,
          ),
        ),
      );
      await _salvarImagem(
        tester,
        chaveFrente,
        '$_dirMarca/icone-adaptativo-frente-432.png',
      );

      _tamanhoDaTela(tester, const Size(432, 432), 1);
      final chaveMono = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: chaveMono,
          child: _marca(
            lado: 432,
            raio: 0,
            icone: 432 * 70 / 108,
            arredondada: false,
            transparencia: true,
            corDoGlifo: Colors.white,
          ),
        ),
      );
      await _salvarImagem(
        tester,
        chaveMono,
        '$_dirMarca/icone-monocromatico-432.png',
      );
    });

    testWidgets('ícone da ficha da Google Play 512×512', (tester) async {
      _tamanhoDaTela(tester, const Size(512, 512), 1);
      final chave = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: chave,
          child: _marca(
            lado: 512,
            raio: 0,
            icone: 512 * 18 / 28,
            arredondada: false,
          ),
        ),
      );
      await _salvarImagem(tester, chave, '$_dirLoja/icone-512.png');
      expect(
        File('$_dirLoja/icone-512.png').lengthSync(),
        lessThan(1024 * 1024),
      );
    });
  });

  for (final i in _idiomas) {
    final nome = i.pasta.isEmpty ? 'pt-BR' : i.pasta.substring(1);

    testWidgets('gráfico de recursos 1024×500, $nome', (tester) async {
      final (palco, proporcao) = await _captura(
        tester,
        'android/${i.captura}celular/palco',
      );
      await _gravarArte(
        tester,
        const Size(1024, 500),
        palco,
        _graficoDeRecursos(palco, proporcao, i),
        '$_dirLoja${i.pasta}/grafico-de-recursos-1024x500.png',
      );
    });

    for (final (grupo, origem, pasta, tamanho, pecas, emPe)
        in <(String, String, String, Size, List<_Peca>, bool)>[
          (
            'telefone',
            'android/${i.captura}celular',
            '$_dirLoja${i.pasta}/screenshots',
            const Size(1080, 1920),
            _noIdioma(_celular, i, emPe: true),
            true,
          ),
          (
            'telas grandes',
            'android/${i.captura}tablet',
            '$_dirLoja${i.pasta}/screenshots-pc',
            const Size(1920, 1080),
            _noIdioma(_largas, i, emPe: false),
            false,
          ),
          (
            'Windows',
            'windows/${i.captura}pc',
            '$_dirMicrosoft${i.pasta}/screenshots',
            const Size(1920, 1080),
            _noIdioma(_largas, i, emPe: false),
            false,
          ),
        ]) {
      testWidgets('artes: $grupo, $nome', (tester) async {
        for (var n = 0; n < pecas.length; n++) {
          final p = pecas[n];
          final (captura, proporcao) = await _captura(
            tester,
            '$origem/${p.tela}',
          );
          final numero = (n + 1).toString().padLeft(2, '0');
          await _gravarArte(
            tester,
            tamanho,
            captura,
            emPe
                ? _arteEmPe(p, captura, proporcao)
                : _arteDeitada(p, captura, proporcao),
            '$pasta/$numero-${p.tela}.png',
          );
        }
      });
    }
  }

  testWidgets('logotipos da Microsoft Store', (tester) async {
    for (final (i, nome, tamanho, emPe) in <(_Idioma, String, Size, bool)>[
      for (final i in _idiomas) ...<(_Idioma, String, Size, bool)>[
        (i, 'poster-9x16-1440x2160', const Size(720, 1080), true),
        (i, 'caixa-1x1-2160x2160', const Size(1080, 1080), false),
      ],
    ]) {
      _tamanhoDaTela(tester, tamanho, 1);
      final chave = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: chave,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: KentronTheme.dark(),
            home: Material(child: _arteDeLogotipo(i, emPe: emPe)),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await _salvarImagem(
        tester,
        chave,
        '$_dirMicrosoft${i.pasta}/logotipos/$nome.png',
        pixelRatio: 2,
      );
    }

    for (final lado in <double>[300, 150, 71]) {
      _tamanhoDaTela(tester, Size(lado, lado), 1);
      final chave = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: chave,
          child: _marca(
            lado: lado,
            raio: 0,
            icone: lado * 18 / 28,
            arredondada: false,
          ),
        ),
      );
      await _salvarImagem(
        tester,
        chave,
        '$_dirMicrosoft/logotipos/bloco-${lado.toInt()}.png',
      );
    }
  });
}
