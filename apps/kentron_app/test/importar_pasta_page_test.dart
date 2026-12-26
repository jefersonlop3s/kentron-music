import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/main.dart';
import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:kentron_app/src/rust/acervo.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/importar_pasta_page.dart';
import 'package:material_ui/material_ui.dart';

import 'apoio_de_erro.dart';
import 'suporte/ponte_real.dart';

/// E-016 F4.5 (PAS-1 a 3): nenhum caminho nem palavra de máquina na tela, conta
/// quantos faltam, para mantendo o que entrou e diz o que fazer com a falha.
ResumoDaImportacao _resumo({
  int importadas = 0,
  int repetidas = 0,
  List<ArquivoComFalha> erros = const <ArquivoComFalha>[],
  int total = 0,
  bool parada = false,
}) => ResumoDaImportacao(
  pastaPadrao: '/tmp/kentron-app/acervo',
  importadas: importadas,
  repetidas: repetidas,
  copiadas: 0,
  movidas: 0,
  falhas: erros.length,
  erros: erros,
  total: total,
  parada: parada,
);

ProgressoDaImportacao _passo(int atual, int total, String nome) =>
    ProgressoDaImportacao(atual: atual, total: total, nome: nome);

ProgressoDaImportacao _fim(ResumoDaImportacao resumo) =>
    ProgressoDaImportacao(atual: 0, total: resumo.total, nome: '', resumo: resumo);

class _Nucleo {
  _Nucleo({this.audios = 49});

  final int audios;
  final StreamController<ProgressoDaImportacao> passos =
      StreamController<ProgressoDaImportacao>();
  final List<(String, ModoDeImportacao, String)> pedidos =
      <(String, ModoDeImportacao, String)>[];
  final List<String> parados = <String>[];
}

void main() {
  Future<_Nucleo> abrir(WidgetTester tester, {int audios = 49}) async {
    final nucleo = _Nucleo(audios: audios);
    tester.view.physicalSize = const Size(393, 851);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      KentronApp(
        locale: const Locale('pt'),
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => ImportarPastaPage(
                    diretorioBase: '/tmp/kentron-app/library',
                    escolherPasta: () async => '/Users/alguem/Ensaios 2026',
                    contar: ({required String origem}) async => nucleo.audios,
                    importar:
                        ({
                          required String baseDir,
                          required String origem,
                          required ModoDeImportacao modo,
                          required String pedido,
                        }) {
                          nucleo.pedidos.add((origem, modo, pedido));
                          return nucleo.passos.stream;
                        },
                    parar: ({required String pedido}) async =>
                        nucleo.parados.add(pedido),
                  ),
                ),
              ),
              child: const Text('abrir'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('importar-pasta-escolher')));
    await tester.pumpAndSettle();
    return nucleo;
  }

  Future<void> iniciar(WidgetTester tester) async {
    await tester.tap(find.byKey(const Key('importar-pasta-iniciar')));
    await tester.pump();
    await tester.pump();
  }

  Future<void> chega(WidgetTester tester, _Nucleo n, ProgressoDaImportacao p) async {
    n.passos.add(p);
    await tester.pump();
    await tester.pump();
  }

  testWidgets('diz o nome da pasta e quantos áudios há, sem caminho', (
    tester,
  ) async {
    await abrir(tester);
    expect(find.text('Ensaios 2026'), findsOneWidget);
    expect(find.text('49 áudios'), findsOneWidget);
    expect(find.text('Importar 49 áudios'), findsOneWidget);
    expect(find.text('Os arquivos ficam onde estão'), findsOneWidget);
    for (final proibido in <String>['/Users', 'hash', 'acervo', 'metadados']) {
      expect(find.textContaining(proibido), findsNothing, reason: proibido);
    }
  });

  testWidgets('pasta sem áudio diz isso e não deixa importar', (tester) async {
    await abrir(tester, audios: 0);
    expect(find.text('Nenhum áudio nesta pasta'), findsOneWidget);
    expect(
      tester
          .widget<FilledButton>(find.byKey(const Key('importar-pasta-iniciar')))
          .onPressed,
      isNull,
    );
  });

  testWidgets('conta cada música e “Parar” mantém o que já entrou', (
    tester,
  ) async {
    final nucleo = await abrir(tester);
    await iniciar(tester);
    expect(nucleo.pedidos.single.$2, ModoDeImportacao.manter);
    await chega(tester, nucleo, _passo(18, 49, 'Rio de Quinta'));
    expect(find.text('18 de 49 · Rio de Quinta'), findsOneWidget);
    expect(
      tester
          .widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator))
          .value,
      closeTo(18 / 49, 0.001),
    );
    expect(
      Theme.of(
        tester.element(find.byType(LinearProgressIndicator)),
      ).progressIndicatorTheme.linearTrackColor,
      KentronColors.surfaceContainerHighest,
      reason: 'dourado é acorde e valor musical, nunca progresso',
    );

    await tester.tap(find.byKey(const Key('importar-pasta-parar')));
    await tester.pump();
    expect(nucleo.parados, <String>[nucleo.pedidos.single.$3]);
    expect(find.text('Parando…'), findsOneWidget);

    await chega(
      tester,
      nucleo,
      _fim(_resumo(importadas: 15, repetidas: 3, total: 49, parada: true)),
    );
    await nucleo.passos.close();
    await tester.pumpAndSettle();
    expect(find.text('15 músicas novas'), findsOneWidget);
    expect(find.text('3 você já tinha'), findsOneWidget);
    expect(find.text('Você parou em 18 de 49'), findsOneWidget);
    expect(find.textContaining('O que já entrou ficou'), findsOneWidget);
  });

  testWidgets('voltar no meio para a importação em vez de sair calado', (
    tester,
  ) async {
    final nucleo = await abrir(tester);
    await iniciar(tester);
    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(nucleo.parados, hasLength(1));
    expect(find.byType(ImportarPastaPage), findsOneWidget);
    await chega(
      tester,
      nucleo,
      _fim(_resumo(importadas: 1, total: 49, parada: true)),
    );
    await nucleo.passos.close();
    await tester.pumpAndSettle();
    expect(find.text('1 música nova'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(ImportarPastaPage), findsNothing);
  });

  testWidgets('a falha diz qual arquivo e o que fazer', (tester) async {
    final nucleo = await abrir(tester);
    await iniciar(tester);
    await chega(
      tester,
      nucleo,
      _fim(
        _resumo(
          importadas: 47,
          total: 49,
          erros: const <ArquivoComFalha>[
            ArquivoComFalha(
              nome: 'Faixa 07.opus',
              formatoRecusado: true,
              motivo: 'Opus não é suportado (ADR-0016)',
            ),
            ArquivoComFalha(
              nome: 'Tema.wav',
              formatoRecusado: false,
              motivo: 'cabeçalho RIFF ausente',
            ),
          ],
        ),
      ),
    );
    await nucleo.passos.close();
    await tester.pumpAndSettle();
    expect(find.text('2 não entraram'), findsOneWidget);
    expect(find.text('Faixa 07.opus, Tema.wav'), findsOneWidget);
    await tester.tap(find.text('Ver'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Converta para MP3'), findsOneWidget);
    expect(find.textContaining('ADR'), findsNothing);
    await esperarDetalheDoErro(tester, 'RIFF');
  });

  testWidgets('copiar e mover ficam em “Mudar” e pedem confirmação', (
    tester,
  ) async {
    final nucleo = await abrir(tester);
    await tester.tap(find.text('Mudar'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('importar-modo-mover')));
    await tester.pumpAndSettle();
    expect(find.text('Os arquivos são movidos para o app'), findsOneWidget);

    await tester.tap(find.byKey(const Key('importar-pasta-iniciar')));
    await tester.pumpAndSettle();
    expect(find.textContaining('saem da pasta'), findsOneWidget);
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(nucleo.pedidos, isEmpty);

    await tester.tap(find.byKey(const Key('importar-pasta-iniciar')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('importar-pasta-confirmar')));
    await tester.pump();
    await tester.pump();
    expect(nucleo.pedidos.single.$2, ModoDeImportacao.mover);
    await nucleo.passos.close();
  });

  group('com o núcleo de verdade', () {
    setUpAll(abrirPonteReal);

    test('conta, avisa cada arquivo e para no pedido certo', () async {
      final raiz = Directory.systemTemp.createTempSync('kentron-pasta-');
      addTearDown(() => raiz.deleteSync(recursive: true));
      final base = Directory('${raiz.path}/library')..createSync();
      final origem = Directory('${raiz.path}/Ensaios')..createSync();
      for (final nome in <String>['a', 'b', 'c']) {
        File('${origem.path}/$nome.mp3').writeAsStringSync(nome);
      }
      await garantirBiblioteca(baseDir: base.path);
      expect(await contarAudiosNoNucleo(origem: origem.path), 3);

      // O “parar” chega antes de começar: não se perde.
      await pararImportacaoNoNucleo(pedido: 'p1');
      final parada = await importarPastaNoAcervo(
        baseDir: base.path,
        origem: origem.path,
        modo: ModoDeImportacao.manter,
        pedido: 'p1',
      ).toList();
      expect(parada.last.resumo!.parada, isTrue);
      expect(parada.last.resumo!.importadas, 0);

      final inteira = await importarPastaNoAcervo(
        baseDir: base.path,
        origem: origem.path,
        modo: ModoDeImportacao.manter,
        pedido: 'p1',
      ).toList();
      expect(
        inteira.where((p) => p.resumo == null).map((p) => (p.atual, p.nome)),
        <(int, String)>[(1, 'a'), (2, 'b'), (3, 'c')],
      );
      expect(inteira.last.resumo!.importadas, 3);
      expect(inteira.last.resumo!.parada, isFalse);
    });
  });
}
