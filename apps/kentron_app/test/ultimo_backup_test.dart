//! A frase do último backup, igual nas três telas que a mostram.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/main.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/ajustes_page.dart';
import 'package:kentron_app/src/stage/home_page.dart';
import 'package:kentron_app/src/stage/ultimo_backup.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  late Directory raiz;
  setUp(() {
    raiz = Directory.systemTemp.createTempSync('kentron-ultimo-backup');
    Directory('${raiz.path}/backups').createSync();
  });
  tearDown(() => raiz.deleteSync(recursive: true));

  void guardar(DateTime quando) {
    String d(int n) => n.toString().padLeft(2, '0');
    File(
      '${raiz.path}/backups/backup-${quando.year}-${d(quando.month)}'
      '-${d(quando.day)}-120000.zip',
    ).writeAsStringSync('zip');
  }

  test('vale o mais novo, e só ele diz se saiu do aparelho', () {
    final pasta = pastaDeBackupsDe('${raiz.path}/library');
    expect(lerUltimoBackup(pasta), isNull);
    guardar(DateTime(2026, 12, 1));
    anotarCopiaFora(pasta, '$pasta/backup-2026-12-01-120000.zip');
    expect(lerUltimoBackup(pasta), (
      quando: DateTime(2026, 12, 1, 12),
      saiu: true,
    ));
    guardar(DateTime(2026, 12, 20));
    expect(lerUltimoBackup(pasta), (
      quando: DateTime(2026, 12, 20, 12),
      saiu: false,
    ));
  });

  test('pasta que não existe é “nenhum”, sem erro', () {
    expect(lerUltimoBackup('${raiz.path}/nada'), isNull);
  });

  testWidgets('Ajustes diz quando foi', (tester) async {
    guardar(DateTime.now());
    await tester.pumpWidget(
      KentronApp(
        locale: const Locale('pt'),
        home: AjustesPage(
          raiz: raiz.path,
          diagnosticoDeMemoria: () async => throw StateError('sem núcleo'),
          informacoesDoSeparador: () async => throw StateError('sem núcleo'),
          informacoesDaPolifonia: () async => throw StateError('sem núcleo'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Último backup hoje, só neste aparelho'), findsOneWidget);
  });

  testWidgets('o Início diz quando foi e leva ao Backup', (tester) async {
    guardar(DateTime(2026, 12, 3));
    await tester.pumpWidget(
      KentronApp(
        locale: const Locale('pt'),
        home: HomePage(
          diretorioBase: '${raiz.path}/library',
          relogio: () => DateTime(2026, 12, 26),
          carregarBiblioteca: ({required String baseDir}) async =>
              <SongSummary>[
                const SongSummary(
                  id: 'a',
                  title: 'Rua da Estação',
                  titulo: 'Rua da Estação',
                  sections: 1,
                  chords: <String>[],
                  core: '',
                  temGravacao: false,
                ),
              ],
          carregarAgenda: ({required String baseDir}) async =>
              <EventoAgenda>[],
          abrirBackup: () => const Scaffold(body: Text('tela de backup')),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final linha = find.text('Último backup há 23 dias, só neste aparelho');
    await tester.ensureVisible(linha);
    await tester.tap(linha);
    await tester.pumpAndSettle();
    expect(find.text('tela de backup'), findsOneWidget);
  });
}
