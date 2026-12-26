// O aceite da F0.3 do E-016: o nome da música aparece inteiro em 360, 375 e 393 px;
// embaixo dele, o que este aparelho está fazendo de verdade; sem rede, nenhum texto
// diz “Sincronizado”.
import 'package:core_l10n/core_l10n.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/main.dart';
import 'package:kentron_app/src/rust/banda.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/agenda_page.dart';
import 'package:kentron_app/src/stage/banda_no_app.dart';
import 'package:kentron_app/src/stage/banda_scope.dart';
import 'package:kentron_app/src/stage/monitor_de_projecao_page.dart';
import 'package:kentron_app/src/stage/sessao_de_palco.dart';
import 'package:kentron_app/src/stage/sessao_mesh.dart';
import 'package:kentron_app/src/stage/sistemas_de_notacao.dart';
import 'package:kentron_app/src/stage/song_reader_page.dart';
import 'package:material_ui/material_ui.dart';

import 'suporte/banda_falsa.dart';

/// Inventado, e mais comprido que o maior dos hinos do app (35 letras).
const _nome = 'Quem espera na estação já conhece essa conversa';

const _cifra = SongDetail(
  title: _nome,
  key: 'G',
  sections: <SongSection>[
    SongSection(
      lines: <SongLine>[
        SongLine(
          text: 'Eu deixei a janela aberta',
          chords: <ChordMark>[ChordMark(position: 0, chord: 'G')],
        ),
      ],
    ),
  ],
  core: 'teste',
);

const _musicas = <String>['a', 'b', 'c', 'd', 'e', 'f'];

Widget _palco({
  SessaoDePalco? sessao,
  BandaDaTela? banda,
  TransporteEmMemoria? rede,
  bool fundoPreto = false,
  Locale idioma = const Locale('pt'),
}) {
  final leitor = SongReaderPage(
    input: '',
    ler: (_) async => _cifra,
    transpor: (_, _) async => _cifra,
    tons: () async => const <String>['G', 'A'],
    biblioteca: <SongSummary>[
      for (final id in _musicas)
        SongSummary(
          id: id,
          title: _nome,
          sections: 1,
          chords: const <String>[],
          temGravacao: false,
          titulo: _nome,
          core: 'teste',
        ),
    ],
    diretorioBase: '/tmp/biblioteca',
    carregarCifra: (_, _) async => '{title: $_nome}',
    carregarSistemaDeNotacao: () async => SistemaDeNotacao.common,
    sessao: sessao,
    abrirTransporte: rede == null ? null : () async => rede,
    intervaloRede: const Duration(hours: 1),
    tempoSemSync: const Duration(milliseconds: 900),
    fundoPreto: fundoPreto,
  );
  final app = KentronApp(
    locale: idioma,
    home: Builder(
      builder: (context) => TextButton(
        onPressed: () => Navigator.of(
          context,
        ).push(MaterialPageRoute<void>(builder: (_) => leitor)),
        child: const Text('abrir'),
      ),
    ),
  );
  return banda == null ? app : BandaScope(banda: banda, child: app);
}

Future<void> _abrir(WidgetTester tester, Widget app, {Size? tela}) async {
  if (tela != null) {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = tela;
    addTearDown(tester.view.reset);
  }
  await tester.pumpWidget(app);
  await tester.tap(find.text('abrir'));
  await tester.pumpAndSettle();
}

/// Todo estado que a barra escreve, com os números e um nome de tamanho comum.
List<String> _estados(CoreL10n l10n) => <String>[
  for (final estado in <String>[
    l10n.stageOnlyHere,
    l10n.stageConducting(12),
    l10n.stageFollowing('Ana Paula'),
    l10n.stageFollowing(l10n.stageTheBand),
    l10n.stageWaiting,
    l10n.stageNoSignal('12 min'),
    l10n.stageOnMyOwn,
    l10n.sessaoPausada,
  ])
    '${l10n.stagePosition(12, 24)} · $estado',
];

Finder get _estado => find.byKey(const Key('leitura-estado'));

String _textoDoEstado(WidgetTester tester) =>
    tester.widget<Text>(_estado).data!;

/// O texto coube inteiro, sem reticências e dentro da barra.
void _inteiro(WidgetTester tester, Finder texto, String onde) {
  final p = tester.renderObject<RenderParagraph>(
    find.descendant(of: texto, matching: find.byType(RichText)),
  );
  expect(p.didExceedMaxLines, isFalse, reason: '$onde: cortado');
  final barra = tester.getRect(find.byType(AppBar));
  final caixa = tester.getRect(texto);
  expect(caixa.top, greaterThanOrEqualTo(barra.top - .5), reason: onde);
  expect(caixa.bottom, lessThanOrEqualTo(barra.bottom + .5), reason: onde);
}

Future<void> _entrarNaRede(WidgetTester tester, String acao) async {
  await tester.tap(find.text('Rede'));
  await tester.pumpAndSettle();
  await tester.tap(find.text(acao));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
}

void main() {
  setUpAll(() async {
    for (final (familia, arquivo) in <(String, String)>[
      ('IBMPlexSans', 'IBMPlexSans-Regular'),
      ('JetBrainsMono', 'JetBrainsMono-Regular'),
    ]) {
      await (FontLoader(
        familia,
      )..addFont(rootBundle.load('assets/fonts/$arquivo.ttf'))).load();
    }
  });

  for (final tela in const <Size>[
    Size(360, 800),
    Size(375, 667),
    Size(393, 851),
    Size(800, 1280),
    Size(1280, 800),
  ]) {
    testWidgets('o nome e o estado cabem inteiros em ${tela.width.toInt()} px, '
        'nas três línguas e com letra de até 200%', (tester) async {
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      for (final idioma in <String>['pt', 'en', 'es']) {
        for (final letra in <double>[1, 1.3, 2]) {
          tester.platformDispatcher.textScaleFactorTestValue = letra;
          final sessao = SessaoDePalco(musicas: _musicas);
          await _abrir(
            tester,
            _palco(sessao: sessao, idioma: Locale(idioma)),
            tela: tela,
          );
          final onde = '$idioma, letra ${(letra * 100).round()}%';
          expect(
            tester.widget<Text>(find.byKey(const Key('leitura-nome'))).data,
            _nome,
            reason: onde,
          );
          _inteiro(tester, find.byKey(const Key('leitura-nome')), onde);
          _inteiro(tester, _estado, onde);
          // O que cabe em “Só neste aparelho” tem de caber em todo estado.
          final linha = tester.renderObject<RenderParagraph>(
            find.descendant(of: _estado, matching: find.byType(RichText)),
          );
          for (final estado in _estados(lookupCoreL10n(Locale(idioma)))) {
            final pintor = TextPainter(
              text: TextSpan(text: estado, style: linha.text.style),
              textDirection: TextDirection.ltr,
              textScaler: linha.textScaler,
            )..layout();
            expect(
              pintor.width,
              lessThanOrEqualTo(linha.constraints.maxWidth),
              reason: '$onde: $estado',
            );
            pintor.dispose();
          }
          expect(tester.takeException(), isNull, reason: onde);
          await tester.pumpWidget(const SizedBox.shrink());
        }
      }
    });
  }

  testWidgets('sem rede, a tela diz que é só este aparelho e não oferece sair '
      'nem voltar à banda', (tester) async {
    final sessao = SessaoDePalco(musicas: _musicas);
    await _abrir(tester, _palco(sessao: sessao));

    expect(_textoDoEstado(tester), '1 de 6 · Só neste aparelho');
    expect(find.textContaining('incronizado'), findsNothing);
    expect(find.text('Pausar'), findsNothing);
    expect(find.text('Desligar sync'), findsNothing);
    expect(find.text('Rede'), findsOneWidget, reason: 'por onde se entra');
  });

  testWidgets('da biblioteca, sem evento, só a posição', (tester) async {
    await _abrir(tester, _palco());
    expect(_textoDoEstado(tester), '1 de 6');
  });

  testWidgets('quem conduz vê quantos seguem, e o número não pisca a cada '
      'publicação', (tester) async {
    final (meu, deles) = TransporteEmMemoria.par();
    final recebidas = <MensagemDeSessao>[];
    deles.recebidas.listen(
      (texto) => recebidas.add(MensagemDeSessao.decodificar(texto)!),
    );
    final sessao = SessaoDePalco(musicas: _musicas);
    await _abrir(tester, _palco(sessao: sessao, rede: meu));
    await _entrarNaRede(tester, 'Publicar esta sessão');
    expect(_textoDoEstado(tester), '1 de 6 · Conduzindo');

    void confirmar(String aparelho) => deles.enviar(
      MensagemDeSessao.ack(
        sessao: recebidas.last.sessao,
        device: aparelho,
        seq: recebidas.last.seq,
      ).codificar(),
    );
    confirmar('bia');
    await tester.pump(const Duration(milliseconds: 50));
    expect(_textoDoEstado(tester), '1 de 6 · Conduzindo, 1 músico');
    confirmar('caio');
    await tester.pump(const Duration(milliseconds: 50));
    expect(_textoDoEstado(tester), '1 de 6 · Conduzindo, 2 músicos');

    // Publica de novo, e ninguém respondeu ainda.
    sessao.proxima();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(_textoDoEstado(tester), '2 de 6 · Conduzindo, 2 músicos');

    // Quem para de responder sai da conta.
    for (var i = 0; i < 3; i++) {
      sessao.proxima();
    }
    await tester.pumpAndSettle();
    expect(_textoDoEstado(tester), '5 de 6 · Conduzindo');
  });

  testWidgets('quem segue vê o nome de quem conduz e, se o sinal some, há '
      'quanto tempo', (tester) async {
    final (ladoLider, meu) = TransporteEmMemoria.par();
    final banda = BandaFalsa()
      ..papel = PapelNaBanda.membro
      ..minhaChave = 'bia'
      ..membros = <MembroVisto>[
        membroDe('ana', 'Ana', ehHost: true),
        membroDe('bia', 'Bia'),
      ];
    addTearDown(banda.dispose);
    final sessao = SessaoDePalco(musicas: _musicas);
    await _abrir(tester, _palco(sessao: sessao, rede: meu, banda: banda));
    await _entrarNaRede(tester, 'Entrar na sessão da banda');
    expect(_textoDoEstado(tester), '1 de 6 · Esperando a banda');

    ladoLider.enviar(
      MensagemDeSessao.estado(
        sessao: 's1',
        lider: 'ana',
        seq: 1,
        musica: 'c',
        indice: 2,
      ).codificar(),
    );
    await tester.pumpAndSettle();
    expect(_textoDoEstado(tester), '3 de 6 · Seguindo Ana');

    await tester.tap(find.text('Desligar sync'));
    await tester.pumpAndSettle();
    expect(_textoDoEstado(tester), '3 de 6 · Por conta própria');
    await tester.tap(find.text('ReSync com a banda'));
    await tester.pumpAndSettle();
    expect(_textoDoEstado(tester), '3 de 6 · Seguindo Ana');

    // Ana sai do ar. O relógio da tela é o de verdade.
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 1100)),
    );
    await tester.pump(const Duration(seconds: 1));
    expect(
      _textoDoEstado(tester),
      matches(RegExp(r'^3 de 6 · Sem sinal há [1-9] s$')),
    );
  });

  testWidgets('sair da rede devolve a tela a quem lê, na música em que está', (
    tester,
  ) async {
    final (ladoLider, meu) = TransporteEmMemoria.par();
    final sessao = SessaoDePalco(musicas: _musicas);
    await _abrir(tester, _palco(sessao: sessao, rede: meu));
    await _entrarNaRede(tester, 'Entrar na sessão da banda');
    ladoLider.enviar(
      MensagemDeSessao.estado(
        sessao: 's1',
        lider: 'ana',
        seq: 1,
        musica: 'c',
        indice: 2,
        pausado: true,
      ).codificar(),
    );
    await tester.pumpAndSettle();
    expect(_textoDoEstado(tester), '3 de 6 · Pausado');

    await _entrarNaRede(tester, 'Desligar rede');
    await tester.pumpAndSettle();
    expect(_textoDoEstado(tester), '3 de 6 · Só neste aparelho');
    expect(find.text('Retomar com sync'), findsNothing);
    expect(sessao.pausado, isFalse);
  });

  testWidgets('no celular, toda ação da música está no menu, com o nome dela', (
    tester,
  ) async {
    await _abrir(
      tester,
      _palco(sessao: SessaoDePalco(musicas: _musicas)),
      tela: const Size(375, 667),
    );
    expect(find.byTooltip('Projetar'), findsNothing);
    await tester.tap(find.byTooltip('Mais opções'));
    await tester.pumpAndSettle();
    for (final acao in <String>[
      'Editar cifra',
      'Ouvir',
      'Monitor de projeção',
      'Projetar',
      'Fundo preto',
    ]) {
      final item = find.ancestor(
        of: find.text(acao),
        matching: find.byWidgetPredicate((w) => w is PopupMenuItem),
      );
      expect(item, findsOneWidget, reason: acao);
      expect(tester.getSize(item).height, greaterThanOrEqualTo(48));
    }
    await tester.tap(find.text('Monitor de projeção'));
    await tester.pumpAndSettle();
    expect(find.byType(MonitorDeProjecaoPage), findsOneWidget);
    expect(find.textContaining('Só neste aparelho'), findsWidgets);
    expect(find.textContaining('incronizado'), findsNothing);
  });

  testWidgets('na tela larga, as mesmas ações ficam na barra', (tester) async {
    await _abrir(
      tester,
      _palco(sessao: SessaoDePalco(musicas: _musicas)),
      tela: const Size(1280, 800),
    );
    expect(find.byTooltip('Mais opções'), findsNothing);
    for (final acao in <String>[
      'Editar cifra',
      'Ouvir',
      'Monitor de projeção',
      'Projetar',
      'Fundo preto',
    ]) {
      expect(find.byTooltip(acao), findsOneWidget, reason: acao);
    }
  });

  testWidgets('o Palco abre com fundo preto, e o músico troca', (tester) async {
    Color? fundo() => tester
        .widget<Scaffold>(
          find.descendant(
            of: find.byType(SongReaderPage),
            matching: find.byType(Scaffold),
          ),
        )
        .backgroundColor;

    await _abrir(
      tester,
      _palco(sessao: SessaoDePalco(musicas: _musicas), fundoPreto: true),
      tela: const Size(393, 851),
    );
    expect(fundo(), const Color(0xFF000000));

    await tester.tap(find.byTooltip('Mais opções'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Fundo cinza'));
    await tester.pumpAndSettle();
    expect(fundo(), isNull, reason: 'o fundo do app');
  });

  test('evento e ensaio abrem o Palco com fundo preto', () {
    final pagina =
        abrirSetlistNoPalco(const <String>['a'], '/tmp', const <String?>[null])
            as SongReaderPage;
    expect(pagina.fundoPreto, isTrue);
  });

  testWidgets('o botão de voltar tem nome', (tester) async {
    await _abrir(tester, _palco(sessao: SessaoDePalco(musicas: _musicas)));
    await tester.tap(find.byTooltip('Voltar'));
    await tester.pumpAndSettle();
    expect(find.text('abrir'), findsOneWidget);
  });
}
