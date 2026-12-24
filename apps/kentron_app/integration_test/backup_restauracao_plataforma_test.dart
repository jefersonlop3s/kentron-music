//! O **Backup e Restaurar** (ADR-0034/ADR-0040) no disco real do aparelho:
//! gera o `.zip` no armazenamento do app, restaura num diretório novo e prova
//! que a biblioteca reabre com as obras e o histórico; depois exercita conflito.
//!
//!   flutter test integration_test/backup_restauracao_plataforma_test.dart -d <device>
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/rust/frb_generated.dart';
import 'package:kentron_app/src/rust/revisoes.dart';
import 'package:kentron_app/main.dart';
import 'package:kentron_app/src/stage/backup_page.dart';
import 'package:kentron_app/src/stage/backup_selecao.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(abrirPonteDeTeste);

  testWidgets('backup e restauração reais no disco do aparelho', (
    tester,
  ) async {
    final docs = await getApplicationDocumentsDirectory();
    final raiz = Directory(
      '${docs.path}/prova-backup-${DateTime.now().microsecondsSinceEpoch}',
    );
    raiz.createSync(recursive: true);
    addTearDown(() {
      if (raiz.existsSync()) raiz.deleteSync(recursive: true);
    });
    final origem = '${raiz.path}/origem';
    final novo = '${raiz.path}/aparelho-novo';
    final backups = '${raiz.path}/backups';

    // A obra com duas revisões (histórico) e uma segunda obra.
    await salvarNaBiblioteca(
      baseDir: origem,
      id: 'santo',
      chordpro: '{title: Santo}\n{key: C}\n\n[Verso]\n[C]Santo\n',
      origem: OrigemDaCifra.colada,
    );
    await salvarNaBiblioteca(
      baseDir: origem,
      id: 'santo',
      chordpro: '{title: Santo}\n{key: D}\n\n[Verso]\n[D]Santo\n',
      origem: OrigemDaCifra.digitada,
    );
    await salvarNaBiblioteca(
      baseDir: origem,
      id: 'outra',
      chordpro: '{title: Outra}\n{key: G}\n\n[Verso]\n[G]Outra\n',
      origem: OrigemDaCifra.arquivo,
    );

    final itens = await backupSelecionar(baseDir: origem);
    expect(
      itens.map((i) => i.caminho),
      containsAll(<String>['santo', 'outra']),
    );
    final marcados = itens.map((i) => i.caminho).toList();
    Directory(backups).createSync(recursive: true);
    final zip = '$backups/${nomeDoBackup(DateTime.now())}';

    final resumo = await backupCriar(
      baseDir: origem,
      destino: zip,
      marcados: marcados,
    );
    final arquivo = File(zip);
    expect(arquivo.existsSync(), isTrue);
    expect(arquivo.lengthSync(), greaterThan(0));
    expect(resumo.arquivos, greaterThanOrEqualTo(2));
    expect(resumo.bytes.toInt(), greaterThan(0));

    final previa = await backupConferir(baseDir: novo, arquivo: zip);
    expect(previa.podeAplicar, isTrue);
    expect(previa.corrompidos, isEmpty);
    expect(previa.novos, isNotEmpty);
    expect(previa.obrasRecusadas, isEmpty);
    expect(
      previa.itens.map((i) => i.chave),
      containsAll(<String>['obra:santo', 'obra:outra']),
    );

    // Restauração parcial: num aparelho novo, só uma obra escolhida entra; a
    // outra fica fora do disco e do índice.
    final parcial = '${raiz.path}/aparelho-parcial';
    final parcialResultado = await backupAplicar(
      baseDir: parcial,
      arquivo: zip,
      selecionar: const <String>['obra:santo'],
      substituir: const <String>[],
    );
    expect(parcialResultado.escritos.any((c) => c.startsWith('santo/')), isTrue);
    expect(parcialResultado.escritos.any((c) => c.startsWith('outra/')), isFalse);
    expect(Directory('$parcial/outra').existsSync(), isFalse);
    final listaParcial = await listarBiblioteca(baseDir: parcial);
    expect(listaParcial.map((o) => o.id), <String>['santo']);
    expect(
      (await listarRevisoesDaCifra(baseDir: parcial, id: 'santo'))
          .revisoes
          .length,
      2,
    );

    final restaurado = await backupAplicar(
      baseDir: novo,
      arquivo: zip,
      substituir: const <String>[],
    );
    expect(restaurado.recusadas, isEmpty);
    expect(restaurado.foraDoIndice, isEmpty);
    expect(restaurado.indexadas, containsAll(<String>['santo', 'outra']));

    final lista = await listarBiblioteca(baseDir: novo);
    expect(lista.map((o) => o.id).toSet(), <String>{'santo', 'outra'});
    final revisoes = await listarRevisoesDaCifra(baseDir: novo, id: 'santo');
    expect(revisoes.revisoes, hasLength(2));

    // Conflito real: uma obra local difere do backup; sem "substituir" o local
    // fica, e a prévia mostra o conflito antes de aplicar.
    final conflitoDir = '${raiz.path}/com-conflito';
    await salvarNaBiblioteca(
      baseDir: conflitoDir,
      id: 'santo',
      chordpro: '{title: Santo}\n{key: E}\n\n[Verso]\n[E]Santo\n',
      origem: OrigemDaCifra.digitada,
    );
    final previaConflito = await backupConferir(
      baseDir: conflitoDir,
      arquivo: zip,
    );
    expect(previaConflito.podeAplicar, isTrue);
    expect(
      previaConflito.conflitos.map((c) => c.caminho),
      containsAll(<String>['santo/meta.json', 'santo/song.cho']),
    );
    final semSubstituir = await backupAplicar(
      baseDir: conflitoDir,
      arquivo: zip,
      substituir: const <String>[],
    );
    expect(
      semSubstituir.mantidos,
      containsAll(<String>['santo/meta.json', 'santo/song.cho']),
    );
    final letraLocal = File('$conflitoDir/santo/song.cho').readAsStringSync();
    expect(letraLocal, contains('{key: E}'));
  });

  testWidgets('tela restaura de um arquivo local só os itens marcados', (
    tester,
  ) async {
    final docs = await getApplicationDocumentsDirectory();
    final raiz = Directory(
      '${docs.path}/prova-backup-local-${DateTime.now().microsecondsSinceEpoch}',
    )..createSync(recursive: true);
    addTearDown(() {
      if (raiz.existsSync()) raiz.deleteSync(recursive: true);
    });
    final origem = '${raiz.path}/origem';
    final novo = '${raiz.path}/aparelho-novo';
    final pastaBackups = '${raiz.path}/backups';
    final pastaLocal = Directory('${raiz.path}/downloads')..createSync();
    await salvarNaBiblioteca(
      baseDir: origem,
      id: 'santo',
      chordpro: '{title: Santo}\n{key: C}\n\n[Verso]\n[C]Santo\n',
      origem: OrigemDaCifra.colada,
    );
    await salvarNaBiblioteca(
      baseDir: origem,
      id: 'outra',
      chordpro: '{title: Outra}\n{key: G}\n\n[Verso]\n[G]Outra\n',
      origem: OrigemDaCifra.digitada,
    );
    final zip = '${pastaLocal.path}/backup-do-outro-aparelho.zip';
    await backupCriar(
      baseDir: origem,
      destino: zip,
      marcados: const <String>['santo', 'outra'],
    );

    await tester.pumpWidget(
      KentronApp(
        locale: const Locale('pt'),
        home: BackupPage(
          dirDaBiblioteca: novo,
          pastaDeBackups: pastaBackups,
          escolherArquivo: () async => zip,
          salvarCopia: ({required String arquivo, required String nome}) async =>
              arquivo,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.text('Nenhum backup criado neste aparelho ainda.'),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('backup-escolher-arquivo')));
    await tester.pumpAndSettle();
    expect(find.text('O que restaurar deste backup'), findsOneWidget);
    expect(
      find.byKey(const Key('backup-restaurar-item-obra:outra')),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('backup-restaurar-item-obra:outra')));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Restaurar'));
    await tester.pumpAndSettle();

    expect(Directory('$novo/santo').existsSync(), isTrue);
    expect(Directory('$novo/outra').existsSync(), isFalse);
    final lista = await listarBiblioteca(baseDir: novo);
    expect(lista.map((o) => o.id), <String>['santo']);
    // ignore: avoid_print
    print('BACKUP_LOCAL_PARCIAL_OK obra=santo outra=fora');
  });
}

/// Garante que o `cdylib` está atualizado antes de inicializar a ponte real.
Future<void> abrirPonteDeTeste() async {
  await RustLib.init();
}
