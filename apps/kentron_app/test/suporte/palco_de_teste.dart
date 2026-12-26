//! O Palco montado para os testes da E-016: seis músicas, a cifra em memória e
//! nada lido do disco nem da ponte.
import 'package:core_l10n/core_l10n.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:kentron_app/src/rust/anotacao.dart';
import 'package:kentron_app/src/rust/banda.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/banda_no_app.dart';
import 'package:kentron_app/src/stage/banda_scope.dart';
import 'package:kentron_app/src/stage/preferencias_do_palco.dart';
import 'package:kentron_app/src/stage/sessao_de_palco.dart';
import 'package:kentron_app/src/stage/sessao_mesh.dart';
import 'package:kentron_app/src/stage/sistemas_de_notacao.dart';
import 'package:kentron_app/src/stage/song_reader_page.dart';
import 'package:material_ui/material_ui.dart';

import 'banda_falsa.dart';

const celular = Size(393, 851);
const iphone8 = Size(375, 667);
const tablet = Size(1280, 800);
const notebook = Size(1440, 900);

const idsDoPalco = <String>['a', 'b', 'c', 'd', 'e', 'f'];

/// Uma cifra de [secoes] seções com [linhas] linhas cada, numeradas: o teste
/// sabe qual linha está vendo. O [resto] alonga cada linha.
SongDetail cifraDeTeste({
  String titulo = 'Rua da Estação',
  String tom = 'A',
  int secoes = 6,
  int linhas = 4,
  String resto = '',
}) => SongDetail(
  title: titulo,
  key: tom,
  time: '4/4',
  sections: <SongSection>[
    for (var s = 0; s < secoes; s++)
      SongSection(
        name: 'Parte ${s + 1}',
        lines: <SongLine>[
          for (var l = 0; l < linhas; l++)
            SongLine(
              text: 'linha ${s * linhas + l + 1} da letra$resto',
              chords: <ChordMark>[
                ChordMark(chord: tom, position: 0),
                const ChordMark(chord: 'E', position: 9),
              ],
            ),
        ],
      ),
  ],
  core: 'teste',
);

SongReaderPage palcoDeTeste({
  SongDetail? cifra,
  SessaoDePalco? sessao,
  TransporteDeSessao? rede,
  Duration tempoSemSync = const Duration(hours: 1),
  PreferenciasDoPalco preferencias = const PreferenciasDoPalco(),
  Future<PreferenciasDoPalco> Function()? carregarPreferencias,
  Future<void> Function(PreferenciasDoPalco)? salvarPreferencias,
  Map<String, String> anotacoes = const <String, String>{},
  Set<String> gravadas = const <String>{},
  void Function(String id)? aoAbrirEstudo,
  bool seguirAoAbrir = false,
}) => SongReaderPage(
  input: '',
  ler: (id) async => cifra ?? cifraDeTeste(titulo: 'Música $id'),
  transpor: (_, tom) async => cifraDeTeste(tom: tom),
  tons: () async => const <String>['A', 'D', 'G'],
  idsBiblioteca: idsDoPalco,
  caposDoEvento: const <int?>[2],
  bpmsDoEvento: const <int?>[92],
  compassosDoEvento: const <String?>['4/4'],
  diretorioBase: '/tmp/biblioteca',
  carregarCifra: (_, id) async => id,
  carregarSistemaDeNotacao: () async => SistemaDeNotacao.common,
  lerContagemDeCue: () async => false,
  sessao: sessao,
  seguirAoAbrir: seguirAoAbrir,
  abrirTransporte: rede == null ? null : () async => rede,
  intervaloRede: const Duration(hours: 1),
  tempoSemSync: tempoSemSync,
  fundoPreto: true,
  carregarPreferencias: carregarPreferencias ?? () async => preferencias,
  salvarPreferencias: salvarPreferencias ?? (_) async {},
  lerAnotacao: ({required baseDir, required id}) async =>
      AnotacaoDaObra(texto: anotacoes[id] ?? '', arquivoIlegivel: false),
  temGravacao: (id) async => gravadas.contains(id),
  lerLinks: (_, _) async => const LinksDaObra(),
  abrirEstudo: (_, {required id, required titulo}) async =>
      aoAbrirEstudo?.call(id),
);

/// Monta [tela] no [tamanho], com as bordas do sistema quando for celular.
Future<void> montarPalco(
  WidgetTester tester,
  Widget tela, {
  Size tamanho = celular,
  double texto = 1,
  String idioma = 'pt',
  BandaDaTela? banda,
}) async {
  final deMao = tamanho.shortestSide < 600;
  tester.view
    ..devicePixelRatio = 1
    ..physicalSize = tamanho
    ..padding = FakeViewPadding(top: deMao ? 28 : 0, bottom: deMao ? 16 : 0)
    ..viewPadding = FakeViewPadding(
      top: deMao ? 28 : 0,
      bottom: deMao ? 16 : 0,
    );
  tester.platformDispatcher.textScaleFactorTestValue = texto;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearAllTestValues);
  final app = MaterialApp(
    theme: KentronTheme.dark(),
    locale: Locale(idioma),
    localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
      CoreL10n.delegate,
      ...GlobalMaterialLocalizations.delegates,
    ],
    supportedLocales: CoreL10n.supportedLocales,
    home: tela,
  );
  await tester.pumpWidget(
    banda == null ? app : BandaScope(banda: banda, child: app),
  );
  await tester.pumpAndSettle();
}

/// Entra na rede pela tela, como quem conduz ou como quem segue. Não espera
/// assentar: a folha e o aviso têm relógio próprio.
Future<void> entrarNaRede(WidgetTester tester, {required bool conduz}) async {
  await tester.tap(find.byKey(const Key('sessao-rede')));
  await tester.pumpAndSettle();
  await tester.tap(
    find.text(conduz ? 'Publicar esta sessão' : 'Entrar na sessão da banda'),
  );
  await tester.pumpAndSettle();
}

/// As fontes do app: sem elas o texto sai com largura falsa.
Future<void> carregarFontesDoPalco() async {
  for (final (familia, arquivo) in <(String, String)>[
    ('IBMPlexSans', 'IBMPlexSans-Regular'),
    ('JetBrainsMono', 'JetBrainsMono-Regular'),
  ]) {
    await (FontLoader(
      familia,
    )..addFont(rootBundle.load('assets/fonts/$arquivo.ttf'))).load();
  }
}

/// A janela por onde se lê a cifra.
Rect janelaDaCifra(WidgetTester tester) =>
    tester.getRect(find.byKey(const Key('leitura-janela')));

MembroVisto membroDeTeste(String nome, {bool host = false}) => MembroVisto(
  chave: 'chave-$nome',
  id: nome,
  nome: nome,
  ehHost: host,
  desde: 0,
  capacidades: 0,
);

/// A banda de quem conduz: Ana é quem está com o aparelho.
BandaFalsa bandaDaAna(TransporteDeSessao rede) => BandaFalsa()
  ..papel = PapelNaBanda.ancora
  ..possoPublicar = true
  ..minhaChave = 'chave-Ana'
  ..transporte = rede
  ..membros = <MembroVisto>[
    membroDeTeste('Ana', host: true),
    membroDeTeste('Bruno'),
    membroDeTeste('Carla'),
    membroDeTeste('Davi'),
    membroDeTeste('Edu'),
  ];

/// Conta as vibrações pedidas ao aparelho.
List<String> contarVibracoes(WidgetTester tester) {
  final pedidas = <String>[];
  final canal = tester.binding.defaultBinaryMessenger;
  canal.setMockMethodCallHandler(SystemChannels.platform, (chamada) async {
    if (chamada.method == 'HapticFeedback.vibrate') {
      pedidas.add('${chamada.arguments}');
    }
    return null;
  });
  addTearDown(
    () => canal.setMockMethodCallHandler(SystemChannels.platform, null),
  );
  return pedidas;
}
