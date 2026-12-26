//! E-016, Fase 5 e F3.1 no aparelho, com o núcleo real e o disco do app: o
//! primeiro uso até a biblioteca, liberar stems parados, ler o que a banda tocou e
//! pôr no próximo evento uma música parada. Tudo numa pasta própria, apagada no
//! fim.
//!
//!   flutter test integration_test/acabamento_fase5_plataforma_test.dart -d <device>
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kentron_app/main.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/rust/frb_generated.dart';
import 'package:kentron_app/src/stage/agenda_editor_page.dart';
import 'package:kentron_app/src/stage/library_page.dart';
import 'package:kentron_app/src/stage/onboarding_page.dart';
import 'package:kentron_app/src/stage/stems_page.dart';
import 'package:kentron_app/src/stage/uso_dos_stems.dart';
import 'package:kentron_app/src/stage/uso_page.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(RustLib.init);

  late Directory raiz;
  late String biblioteca;

  setUp(() async {
    final docs = await getApplicationDocumentsDirectory();
    raiz = Directory(
      '${docs.path}/prova-fase5-${DateTime.now().microsecondsSinceEpoch}',
    )..createSync(recursive: true);
    biblioteca = (Directory('${raiz.path}/library')..createSync()).path;
    await garantirBiblioteca(baseDir: biblioteca);
    definirBibliotecaDirParaTeste(biblioteca);
    addTearDown(() {
      definirBibliotecaDirParaTeste(null);
      raiz.deleteSync(recursive: true);
    });
  });

  Future<void> abrir(WidgetTester tester, Widget tela) async {
    await tester.pumpWidget(
      KentronApp(key: UniqueKey(), locale: const Locale('pt'), home: tela),
    );
    await tester.pumpAndSettle();
  }

  /// O núcleo responde fora do relógio do teste: espera o que se quer ver.
  Future<void> esperar(WidgetTester tester, Finder alvo) async {
    final fim = DateTime.now().add(const Duration(seconds: 20));
    while (alvo.evaluate().isEmpty) {
      if (DateTime.now().isAfter(fim)) {
        final naTela = find
            .byType(Text)
            .evaluate()
            .map((e) => (e.widget as Text).data);
        fail('não apareceu: $alvo\nna tela: ${naTela.join(' | ')}');
      }
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pumpAndSettle();
  }

  Future<void> tocar(WidgetTester tester, Finder alvo) async {
    await esperar(tester, alvo);
    await tester.ensureVisible(alvo);
    await tester.pumpAndSettle();
    await tester.tap(alvo);
    await tester.pumpAndSettle();
  }

  Finder valor(String chave) => find.byKey(ValueKey<String>(chave));

  /// Três músicas inventadas, tocadas em dias diferentes, e um evento por vir.
  Future<void> encher() async {
    for (final (id, nome) in const <(String, String)>[
      ('mare', 'Maré de Terra'),
      ('porto', 'Porto do Sul'),
      ('rio', 'Rio de Quinta'),
    ]) {
      await salvarNaBiblioteca(
        baseDir: biblioteca,
        id: id,
        chordpro:
            '{title: $nome}\n{artist: Banda Inventada}\n{key: G}\n'
            '[G]Uma linha [D]de exemplo\n',
      );
    }
    for (final (id, data, musicas) in const <(String, String, List<String>)>[
      ('outubro', '2026-10-04', <String>['mare', 'porto']),
      ('dezembro', '2026-12-20', <String>['mare']),
      ('proximo', '2026-12-27', <String>['rio']),
    ]) {
      await salvarEventoAgenda(
        baseDir: biblioteca,
        id: id,
        nome: 'Evento de $id',
        data: data,
        execucoes: <EntradaAgenda>[
          for (final musica in musicas)
            EntradaAgenda(
              songId: musica,
              atribuicoes: const <AtribuicaoAgenda>[],
            ),
        ],
        participantes: const <ParticipanteAgenda>[],
      );
    }
  }

  testWidgets('o primeiro uso chega à biblioteca, e não volta a perguntar', (
    tester,
  ) async {
    await encher();
    var concluiu = false;
    await abrir(
      tester,
      OnboardingPage(
        raiz: raiz.path,
        diretorioBase: biblioteca,
        salvarConcluido: () async => concluiu = true,
        construirDestino: (_) async => LibraryPage(raiz: raiz.path),
      ),
    );
    expect(find.text('Como você quer começar?'), findsOneWidget);
    await tocar(tester, valor('onboarding-pular'));
    expect(concluiu, isTrue);
    await esperar(tester, find.text('Maré de Terra'));
    // Celular em pé: a lista inteira, sem o painel da tela grande.
    if (tester.view.physicalSize.width / tester.view.devicePixelRatio < 1000) {
      expect(find.byKey(const Key('biblioteca-lado')), findsNothing);
    }
  });

  testWidgets('a cifra do disco aparece ao lado da lista', (tester) async {
    await encher();
    // A mesma tela, com a largura de um tablet.
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await abrir(tester, LibraryPage(raiz: raiz.path));
    await tocar(tester, find.byKey(const Key('biblioteca-musica-porto')));
    await esperar(tester, find.byKey(const Key('biblioteca-lado-cifra')));
    expect(
      tester.widget<Text>(find.byKey(const Key('biblioteca-lado-nome'))).data,
      'Porto do Sul',
    );
  });

  testWidgets('liberar os stems parados apaga as pastas certas', (
    tester,
  ) async {
    for (final (hash, kb) in const <(String, int)>[('h1', 900), ('h2', 400)]) {
      final pasta = Directory('$biblioteca/stems/$hash')
        ..createSync(recursive: true);
      File('${pasta.path}/bass.wav').writeAsBytesSync(Uint8List(kb * 1024));
      File('${pasta.path}/manifest.json').writeAsStringSync('{}');
    }
    // O app anota desde setembro; h2 foi ouvido ontem.
    var agora = DateTime.now().subtract(const Duration(days: 100));
    final uso = UsoDosStems(raiz: raiz.path, agora: () => agora);
    agora = DateTime.now().subtract(const Duration(days: 1));
    uso.usou('h2');
    agora = DateTime.now();
    for (final hash in <String>['h1', 'h2']) {
      File('$biblioteca/stems/$hash/manifest.json').setLastModifiedSync(
        DateTime.now().subtract(const Duration(days: 100)),
      );
    }
    await abrir(tester, StemsPage(dirDaBiblioteca: biblioteca, uso: uso));
    await tocar(tester, find.byKey(const Key('stems-liberar')));
    await tocar(tester, find.byKey(const Key('stems-confirmar-excluir')));
    await esperar(tester, find.textContaining('liberado'));
    expect(Directory('$biblioteca/stems/h1').existsSync(), isFalse);
    expect(Directory('$biblioteca/stems/h2').existsSync(), isTrue);
  });

  testWidgets('do que a banda tocou para o próximo evento', (tester) async {
    await encher();
    await abrir(
      tester,
      UsoPage(
        diretorioBase: biblioteca,
        relogio: () => DateTime(2026, 12, 26, 9),
      ),
    );
    await esperar(tester, find.text('2× · 20/12'));
    expect(find.text('última vez em 4 de outubro'), findsOneWidget);
    // “Rio de Quinta” só está no evento que ainda vem.
    expect(find.text('Rio de Quinta'), findsNothing);

    await tocar(tester, valor('uso-por-porto'));
    await esperar(tester, find.byType(AgendaEditorPage));
    await tocar(tester, find.byKey(const Key('agenda-salvar')));
    await esperar(tester, find.byType(UsoPage));
    final proximo = (await listarAgenda(
      baseDir: biblioteca,
    )).firstWhere((evento) => evento.id == 'proximo');
    expect(
      <String>[for (final e in proximo.execucoes) e.songId],
      <String>['rio', 'porto'],
    );
    expect(valor('uso-parada-porto'), findsNothing);
  });
}
