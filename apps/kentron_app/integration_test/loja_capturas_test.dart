//! Capturas para as lojas, tiradas dentro do aparelho: telas reais, ponte real e
//! o acervo inventado das medições de UX. Nenhuma cifra ou letra de terceiro.
//!
//!   flutter drive --driver=test_driver/loja.dart \
//!     --target=integration_test/loja_capturas_test.dart \
//!     --dart-define=LOJA_TELAS=celular,tablet -d <aparelho>
//!
//! `LOJA_TELAS`: `celular`, `tablet`, `pc`, separadas por vírgula. Sem a
//! variável o teste não faz nada. `LOJA_IDIOMA`: `pt` (padrão), `en` ou `es`; fora
//! do português, as imagens vão para uma pasta do idioma. As artes da loja saem de
//! `test/loja_google_play_test.dart`, que usa estas capturas.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:core_l10n/core_l10n.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:kentron_app/src/rust/banda.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/rust/frb_generated.dart';
import 'package:kentron_app/src/stage/agenda_page.dart';
import 'package:kentron_app/src/stage/banda_no_app.dart';
import 'package:kentron_app/src/stage/banda_page.dart';
import 'package:kentron_app/src/stage/banda_scope.dart';
import 'package:kentron_app/src/stage/bandas_no_app.dart';
import 'package:kentron_app/src/stage/chord_dictionary_page.dart';
import 'package:kentron_app/src/stage/clique_player.dart';
import 'package:kentron_app/src/stage/evento_da_agenda_page.dart';
import 'package:kentron_app/src/stage/home_page.dart';
import 'package:kentron_app/src/stage/idioma.dart';
import 'package:kentron_app/src/stage/library_page.dart';
import 'package:kentron_app/src/stage/partitura_page.dart';
import 'package:kentron_app/src/stage/sessao_de_palco.dart';
import 'package:kentron_app/src/stage/song_reader_page.dart';
import 'package:kentron_app/src/stage/study_page.dart';
import 'package:kentron_app/src/stage/troca_de_area.dart';
import 'package:material_ui/material_ui.dart';

import '../medicoes/ux/exemplos.dart';
import '../medicoes/ux/medidor.dart' show assentar, tocar;
import '../medicoes/ux/telas_de_musica_e_banda_test.dart'
    show importarDeMentira;
import '../test/suporte/banda_falsa.dart';
import '../test/suporte/motor_duble.dart';
import 'loja_dados.dart';
import 'loja_partitura.dart';

const String _telas = String.fromEnvironment('LOJA_TELAS');
const String _idioma = String.fromEnvironment(
  'LOJA_IDIOMA',
  defaultValue: 'pt',
);

/// `null` em português, que é o idioma do acervo semeado.
final TextosDaLoja? _textos = textosDaLoja[_idioma];
final String _tituloRua = _textos?.tituloRua ?? 'Rua da Estação';
final List<String> _aparelhos =
    _textos?.aparelhos ??
    const <String>[
      'Tablet da Ana',
      'Celular do Bruno',
      'Celular da Carla',
      'Celular do Davi',
    ];

/// Tamanho lógico e escala de cada formato. A escala dá a resolução do PNG.
const Map<String, (Size, double)> _formatos = <String, (Size, double)>{
  'celular': (Size(393, 851), 3),
  'tablet': (Size(1280, 800), 1.5),
  'pc': (Size(1280, 720), 1.5),
};

final GlobalKey _moldura = GlobalKey();

class _SemClique implements CliquePlayer {
  @override
  Future<void> preparar() async {}
  @override
  void tocar() {}
  @override
  Future<void> liberar() async {}
}

const _volta = <String>['G', 'D/F#', 'Em', 'C', 'G', 'D/F#', 'Em', 'C', 'D'];

final _acordes = <TrechoAcorde>[
  for (var i = 0; i < 72; i++)
    TrechoAcorde(
      inicioS: i * 2.5,
      fimS: (i + 1) * 2.5,
      acorde: _volta[i % _volta.length],
      acordeAvancado: _volta[i % _volta.length],
      extensoes: const <ExtensaoResumo>[],
      micro: false,
      confianca: 0.8,
      origemTerca: 'croma',
      grau: 0,
      diatonico: true,
    ),
];

final _stems = Stems(
  diretorio: '/tmp/stems',
  voz: '/tmp/stems/vocals.wav',
  bateria: '/tmp/stems/drums.wav',
  baixo: '/tmp/stems/bass.wav',
  outros: '/tmp/stems/other.wav',
  guitarra: '/tmp/stems/guitar.wav',
  piano: '/tmp/stems/piano.wav',
  hashEntrada: 'a' * 64,
  hashModelo: 'b' * 64,
  separador: 'htdemucs_6s',
  cacheado: true,
);

/// A banda de exemplo sem marca de aparelho no nome: loja não aceita.
BandasFalsa _banda() {
  final banda = bandaDeExemplo()
    ..membros = <MembroVisto>[
      membroDe('aa11', _aparelhos[0], ehHost: true),
      membroDe('bb22', _aparelhos[1]),
      membroDe('cc33', _aparelhos[2]),
      membroDe('dd44', _aparelhos[3]),
    ]
    ..pedidos = const <PedidoVisto>[];
  final textos = _textos;
  if (textos != null) {
    final nome = textos.artistas.first;
    banda
      ..nomeDaBanda = nome
      ..grupos = <GrupoDaTela>[
        for (final grupo in banda.grupos)
          GrupoDaTela(
            bandaId: grupo.bandaId,
            nome: grupo.ativa ? nome : textos.coral,
            tipo: grupo.tipo,
            papel: grupo.papel,
            ativa: grupo.ativa,
            membros: grupo.membros,
          ),
      ];
  }
  return banda;
}

Widget _app(Widget inicio, {BandaDaTela? banda}) {
  final app = IdiomaScope(
    controle: ControleDeIdioma(const Locale(_idioma), salvar: (_) async {}),
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: KentronTheme.dark(),
      locale: const Locale(_idioma),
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
      controle: ControleDaTrocaDeArea(TrocaDeArea.menu, salvar: (_) {}),
      child: banda == null ? app : BandaScope(banda: banda, child: app),
    ),
  );
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  final formatos = _telas.split(',').where(_formatos.containsKey).toList();

  testWidgets('capturas das lojas', (tester) async {
    await RustLib.init();
    final raiz = Directory.systemTemp.createTempSync('kentron-loja-');
    final acervo = '${raiz.path}/library';
    Directory(acervo).createSync();
    definirBibliotecaDirParaTeste(acervo);
    await semear(acervo);
    if (_textos case final textos?) await traduzir(acervo, textos);
    final l10n = lookupCoreL10n(const Locale(_idioma));
    final cifra = await readSong(
      input: await carregarDaBiblioteca(baseDir: acervo, id: rua),
    );
    final eventos = await listarAgenda(baseDir: acervo);
    final evento = eventos.firstWhere((e) => e.id == culto);
    final ids = <String>[for (final x in evento.execucoes) x.songId];

    binding.reportData = <String, dynamic>{};
    final semSombra = debugDisableShadows;
    debugDisableShadows = false;

    for (final formato in formatos) {
      final (tamanho, escala) = _formatos[formato]!;
      await binding.setSurfaceSize(tamanho);
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = tamanho
        ..padding = FakeViewPadding.zero
        ..viewPadding = FakeViewPadding.zero
        ..viewInsets = FakeViewPadding.zero;

      Future<void> abrir(Widget tela, {BandaDaTela? banda}) async {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpWidget(_app(tela, banda: banda));
        await assentar(tester);
      }

      // Tela que no app abre por cima de outra: tem a seta de voltar.
      Future<void> empurrar(Widget tela, {BandaDaTela? banda}) async {
        await abrir(const Scaffold(), banda: banda);
        final navegador = tester.state<NavigatorState>(
          find.byType(Navigator).first,
        );
        unawaited(
          navegador.push(MaterialPageRoute<void>(builder: (_) => tela)),
        );
        await tester.pump(const Duration(milliseconds: 600));
        await assentar(tester);
      }

      Future<void> foto(String nome) async {
        await tester.pump();
        final moldura =
            _moldura.currentContext!.findRenderObject()!
                as RenderRepaintBoundary;
        final imagem = await moldura.toImage(pixelRatio: escala);
        final png = await imagem.toByteData(format: ui.ImageByteFormat.png);
        imagem.dispose();
        const pasta = _idioma == 'pt' ? '' : '$_idioma/';
        binding.reportData!['$pasta$formato/$nome'] = base64Encode(
          png!.buffer.asUint8List(),
        );
      }

      await empurrar(
        SongReaderPage(
          input: '',
          idsBiblioteca: ids,
          tonsDoEvento: tonsDasExecucoes(evento.execucoes),
          caposDoEvento: caposDasExecucoes(evento.execucoes),
          bpmsDoEvento: bpmsDasExecucoes(evento.execucoes),
          compassosDoEvento: compassosDasExecucoes(evento.execucoes),
          diretorioBase: acervo,
          sessao: SessaoDePalco(musicas: ids),
          fundoPreto: true,
        ),
      );
      await foto('palco');

      final player = MotorDuble();
      await empurrar(
        StudyPage(
          raiz: raiz.path,
          titulo: _tituloRua,
          mix: '/tmp/mix.wav',
          bpm: 96,
          cifra: cifra,
          obraId: rua,
          acordes: _acordes,
          cliquePlayer: _SemClique(),
          criarEngine: (_) => player,
          stems: _stems,
          consumirSeparacaoInterrompida: () async => false,
        ),
      );
      player
        ..publicarDuracao(const Duration(seconds: 214))
        ..publicarPosicao(const Duration(seconds: 47));
      await assentar(tester);
      await foto('estudo');
      final ouvir = find.byKey(const Key('estudo-foco'));
      if (ouvir.evaluate().isNotEmpty) {
        await tocar(tester, ouvir);
        await foto('estudo-ouvir');
      }

      await empurrar(importarDeMentira(cifra, desktop: false));
      await tocar(tester, find.text(l10n.audioImportPick));
      final avancar = find.byKey(const Key('fluxo-avancar'));
      await tocar(tester, avancar);
      await foto('importar-resultado');
      await tocar(tester, avancar);
      await tocar(tester, find.byKey(const Key('import-sem-letra')));
      await tocar(tester, avancar);
      await foto('importar-cifra');

      await empurrar(
        PartituraPage(
          id: 'rua-da-estacao',
          titulo: _tituloRua,
          ler: (_) async => partituraDeAmostra(
            titulo: _tituloRua,
            voz: _textos?.voz ?? 'Voz',
            baixo: _textos?.baixo ?? 'Baixo',
          ),
          raizDosAjustes: raiz.path,
        ),
      );
      await tester.pump(const Duration(seconds: 2));
      await assentar(tester);
      // Na tela larga a pauta sai miúda para uma vitrine: aproxima.
      if (tamanho.width > 600) {
        for (var i = 0; i < 3; i++) {
          final aproximar = find.byIcon(Icons.zoom_in);
          if (aproximar.evaluate().isEmpty) break;
          await tocar(tester, aproximar.first);
        }
        await tester.pump(const Duration(seconds: 2));
        await assentar(tester);
      }
      await foto('partitura');

      await abrir(
        BandaPage(
          banda: _banda(),
          lerQr: (_) async => null,
          cameraDisponivel: false,
          nomeDoAparelhoPadrao: _aparelhos.first,
        ),
        banda: _banda(),
      );
      await foto('banda');
      final convidar = find.byKey(const Key('banda-gerar-convite'));
      if (convidar.evaluate().isNotEmpty) {
        await tester.ensureVisible(convidar);
        await tocar(tester, convidar);
        await foto('banda-convite');
      }

      await empurrar(
        EventoDaAgendaPage(
          evento: evento,
          todosOsEventos: eventos,
          raiz: raiz.path,
          diretorioBase: acervo,
          relogio: relogio,
        ),
      );
      await foto('evento');

      await abrir(AgendaPage(diretorioBase: acervo, relogio: relogio));
      await foto('agenda');

      await empurrar(
        const ChordDictionaryPage(acordes: <String>['G', 'D/F#', 'Em', 'C']),
      );
      await foto('dicionario');

      await abrir(const LibraryPage());
      await foto('biblioteca');

      await abrir(HomePage(diretorioBase: acervo, relogio: relogio));
      await foto('inicio');
    }

    await tester.pumpWidget(const SizedBox.shrink());
    debugDisableShadows = semSombra;
    tester.view.reset();
    await binding.setSurfaceSize(null);
    raiz.deleteSync(recursive: true);
  }, skip: formatos.isEmpty);
}
