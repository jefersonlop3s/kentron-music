//! O histórico da cifra (ADR-0040, incluindo a decisão (a)) na **plataforma**,
//! com a ponte Rust real, disco temporário e capturas para a análise visual da
//! aparência das telas novas em Android/iOS.
//!
//! Roda com `flutter drive ..., integration_test/revisoes_da_cifra_plataforma_test.dart -d <device>`
//! (as capturas saem em `build/screenshots/` pelo `test_driver/integration_test.dart`).
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kentron_app/main.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/rust/frb_generated.dart';
import 'package:kentron_app/src/rust/revisoes.dart';
import 'package:kentron_app/src/stage/biblioteca_dir.dart';
import 'package:kentron_app/src/stage/revisoes_da_cifra_page.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

const _minha = '{title: Santo}\n{key: C}\n\n[C]Santo, santo\n';
const _daBanda = '{title: Santo}\n{key: D}\n\n[D]Santo, santo\n';
const _autorDaBanda = 'chave-beto';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  late Directory temp;
  late String emUso;
  late String pendente;

  setUpAll(() async {
    await RustLib.init();
    temp = await getTemporaryDirectory();
    final base = '${temp.path}/kentron-revisoes-plataforma';
    final dir = Directory(base);
    if (dir.existsSync()) await dir.delete(recursive: true);
    definirBibliotecaDirParaTeste(base);

    // Uma obra com uma cifra do músico e uma pendente que a banda mandou,
    // declarando a do músico como pai (é uma atualização).
    final salva = await salvarNaBiblioteca(
      baseDir: base,
      id: 'santo',
      chordpro: _minha,
      origem: OrigemDaCifra.colada,
    );
    emUso = salva.rev!;
    final recebida = await receberCifraDaBanda(
      baseDir: base,
      id: 'santo',
      chordpro: _daBanda,
      autor: _autorDaBanda,
      pai: emUso,
      aceitarAtualizacao: false,
    );
    expect(recebida.classe, ClasseDaRecebida.atualizacao);
    expect(recebida.emUso, isFalse);
    pendente = recebida.rev;
  });

  tearDownAll(() async {
    definirBibliotecaDirParaTeste(null);
    final dir = Directory('${temp.path}/kentron-revisoes-plataforma');
    if (dir.existsSync()) await dir.delete(recursive: true);
  });

  Future<void> esperar(WidgetTester tester, Finder procurado) async {
    for (var i = 0; i < 300; i++) {
      await tester.pump();
      if (procurado.evaluate().isNotEmpty) return;
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 25)),
      );
    }
    fail('não apareceu: $procurado');
  }

  testWidgets('histórico mostra a pendente e mantém a minha', (tester) async {
    final binding = IntegrationTestWidgetsFlutterBinding.instance;
    await tester.pumpWidget(
      const KentronApp(
        locale: Locale('pt'),
        home: RevisoesDaCifraPage(obraId: 'santo', titulo: 'Santo'),
      ),
    );
    await esperar(tester, find.text('2 de 20 revisões guardadas'));
    expect(find.text('Da banda, esperando você'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(ValueKey<String>('revisao-$emUso')),
        matching: find.text('Em uso'),
      ),
      findsOneWidget,
    );

    if (Platform.isAndroid) {
      // Documentação do integration_test: no Android é preciso converter a
      // superfície do Flutter em imagem antes da primeira captura.
      await binding.convertFlutterSurfaceToImage();
      await tester.pumpAndSettle();
    }
    await binding.takeScreenshot('revisoes-01-lista');

    // O menu da pendente oferece "Manter a minha", "Usar esta" e comparar.
    await tester.tap(find.byKey(ValueKey<String>('acoes-$pendente')));
    await tester.pumpAndSettle();
    expect(find.text('Manter a minha'), findsOneWidget);
    expect(find.text('Usar esta'), findsOneWidget);
    await binding.takeScreenshot('revisoes-02-menu-pendente');

    // O menu está aberto: "Manter a minha" tira a etiqueta de pendente, sem
    // trocar a em uso.
    await tester.tap(find.text('Manter a minha'));
    await esperar(
      tester,
      find.text('Mantive a sua. A da banda continua no histórico.'),
    );
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
    expect(find.text('Da banda, esperando você'), findsNothing);
    expect(
      find.descendant(
        of: find.byKey(ValueKey<String>('revisao-$emUso')),
        matching: find.text('Em uso'),
      ),
      findsOneWidget,
    );
    await binding.takeScreenshot('revisoes-03-mantida');

    // O disco confirma: a pendente foi decidida e a em uso não mudou.
    final historico = await tester.runAsync(
      () => listarRevisoesDaCifra(baseDir: bibliotecaDir(), id: 'santo'),
    );
    expect(historico!.emUso, emUso);
    final decidida = historico.revisoes.firstWhere((r) => r.rev == pendente);
    expect(decidida.pendente, isFalse);
  });
}
