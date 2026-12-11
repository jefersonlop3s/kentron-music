//! A tela de Backup/Restaurar, hermética: as quatro operações do núcleo são
//! injetadas (a ponte de verdade é provada no `bridge_test`) e o disco é um
//! diretório temporário. O que se prova aqui é o que o usuário vê e decide.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/main.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/backup_page.dart';
import 'package:material_ui/material_ui.dart';

ItemDeBackupVisto _item(String categoria, String caminho, int bytes) =>
    ItemDeBackupVisto(
      categoria: categoria,
      nome: caminho,
      caminho: caminho,
      bytes: BigInt.from(bytes),
    );

PreviaDaRestauracaoVista _previa({
  List<String> novos = const <String>[],
  List<String> iguais = const <String>[],
  List<ConflitoVisto> conflitos = const <ConflitoVisto>[],
  List<String> corrompidos = const <String>[],
}) => PreviaDaRestauracaoVista(
  total: novos.length + iguais.length + conflitos.length,
  novos: novos,
  iguais: iguais,
  conflitos: conflitos,
  corrompidos: corrompidos,
  podeAplicar: corrompidos.isEmpty,
);

void main() {
  late Directory temp;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('kentron-backup-tela');
  });

  tearDown(() async {
    if (temp.existsSync()) await temp.delete(recursive: true);
  });

  Future<void> montar(
    WidgetTester tester, {
    required Future<List<ItemDeBackupVisto>> Function({required String baseDir})
    selecionar,
    Future<ResumoDoBackupVisto> Function({
      required String baseDir,
      required String destino,
      required List<String> marcados,
    })?
    criar,
    Future<PreviaDaRestauracaoVista> Function({
      required String baseDir,
      required String arquivo,
    })?
    conferir,
    Future<ResultadoDaRestauracaoVisto> Function({
      required String baseDir,
      required String arquivo,
      required List<String> substituir,
    })?
    aplicar,
  }) async {
    tester.view.physicalSize = const Size(1000, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      KentronApp(
        locale: const Locale('pt'),
        home: BackupPage(
          selecionar: selecionar,
          criar:
              criar ??
              ({
                required String baseDir,
                required String destino,
                required List<String> marcados,
              }) async => ResumoDoBackupVisto(
                arquivos: marcados.length,
                bytes: BigInt.zero,
                criadoEm: '2026-12-11T00:00:00Z',
              ),
          conferir:
              conferir ??
              ({required String baseDir, required String arquivo}) async =>
                  _previa(),
          aplicar:
              aplicar ??
              ({
                required String baseDir,
                required String arquivo,
                required List<String> substituir,
              }) async => const ResultadoDaRestauracaoVisto(
                escritos: <String>[],
                mantidos: <String>[],
                iguais: 0,
                religados: <String>[],
                naoReligados: <String>[],
              ),
          dirDaBiblioteca: temp.path,
          pastaDeBackups: temp.path,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('o padrão marca texto e agenda; stems e áudio ficam de fora', (
    tester,
  ) async {
    await montar(
      tester,
      selecionar: ({required String baseDir}) async => <ItemDeBackupVisto>[
        _item('texto', 'obra-a', 100),
        _item('agenda', 'setlists/culto.json', 200),
        _item('stem', 'stems/h1', 3_000),
      ],
    );

    expect(find.text('Obras e cifras'), findsOneWidget);
    expect(find.text('Stems'), findsOneWidget);
    expect(find.text('Total estimado: 300 B'), findsOneWidget);
  });

  testWidgets('marcar o stem atualiza o total estimado', (tester) async {
    await montar(
      tester,
      selecionar: ({required String baseDir}) async => <ItemDeBackupVisto>[
        _item('texto', 'obra-a', 100),
        _item('stem', 'stems/h1', 3_000),
      ],
    );

    await tester.tap(find.text('stems/h1'));
    await tester.pumpAndSettle();
    expect(find.text('Total estimado: 3 KB'), findsOneWidget);
  });

  testWidgets('sem nada marcado o botão de backup fica desabilitado', (
    tester,
  ) async {
    await montar(
      tester,
      selecionar: ({required String baseDir}) async => <ItemDeBackupVisto>[
        _item('texto', 'obra-a', 100),
      ],
    );

    FilledButton botao() => tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Backup'),
    );
    expect(botao().onPressed, isNotNull);

    await tester.tap(find.text('obra-a'));
    await tester.pumpAndSettle();
    expect(botao().onPressed, isNull);
  });

  testWidgets('o backup é criado com o recorte marcado', (tester) async {
    List<String>? enviados;
    await montar(
      tester,
      selecionar: ({required String baseDir}) async => <ItemDeBackupVisto>[
        _item('texto', 'obra-a', 100),
        _item('agenda', 'setlists/culto.json', 200),
        _item('stem', 'stems/h1', 3_000),
      ],
      criar:
          ({
            required String baseDir,
            required String destino,
            required List<String> marcados,
          }) async {
            enviados = marcados;
            return ResumoDoBackupVisto(
              arquivos: marcados.length,
              bytes: BigInt.from(300),
              criadoEm: '2026-12-11T00:00:00Z',
            );
          },
    );

    await tester.tap(find.widgetWithText(FilledButton, 'Backup'));
    await tester.pumpAndSettle();

    expect(enviados, isNotNull);
    expect(enviados!.toSet(), <String>{'obra-a', 'setlists/culto.json'});
    expect(find.textContaining('Backup criado:'), findsOneWidget);
  });

  testWidgets('o conflito pergunta e a escolha chega ao núcleo', (
    tester,
  ) async {
    final arquivo = File('${temp.path}/backup-2026.zip')
      ..writeAsStringSync('zip');
    List<String>? substituirEnviado;

    await montar(
      tester,
      selecionar: ({required String baseDir}) async => <ItemDeBackupVisto>[
        _item('texto', 'obra-a', 100),
      ],
      conferir: ({required String baseDir, required String arquivo}) async =>
          _previa(
            novos: const <String>['obra-b/meta.json', 'obra-b/song.cho'],
            iguais: const <String>['obra-a/meta.json'],
            conflitos: const <ConflitoVisto>[
              ConflitoVisto(
                caminho: 'obra-a/song.cho',
                sha256Local: 'local',
                sha256Recebido: 'recebido',
              ),
            ],
          ),
      aplicar:
          ({
            required String baseDir,
            required String arquivo,
            required List<String> substituir,
          }) async {
            substituirEnviado = substituir;
            return const ResultadoDaRestauracaoVisto(
              escritos: <String>['obra-b/meta.json'],
              mantidos: <String>[],
              iguais: 1,
              religados: <String>['obra-a'],
              naoReligados: <String>[],
            );
          },
    );

    expect(
      find.text(arquivo.path.split(Platform.pathSeparator).last),
      findsOneWidget,
    );
    await tester.tap(find.widgetWithText(TextButton, 'Conferir'));
    await tester.pumpAndSettle();

    expect(find.text('2 novos · 1 iguais · 1 conflitos'), findsOneWidget);
    expect(find.text('Manter local'), findsOneWidget);

    await tester.tap(find.byType(SwitchListTile));
    await tester.pumpAndSettle();
    expect(find.text('Substituir pela versão do backup'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'Restaurar'));
    await tester.pumpAndSettle();

    expect(substituirEnviado, <String>['obra-a/song.cho']);
    expect(find.textContaining('1 arquivo(s) restaurado(s).'), findsOneWidget);
    expect(find.textContaining('1 gravação(ões) religada(s)'), findsOneWidget);
  });

  testWidgets('backup danificado não deixa restaurar', (tester) async {
    File('${temp.path}/ruim.zip').writeAsStringSync('zip');
    await montar(
      tester,
      selecionar: ({required String baseDir}) async => <ItemDeBackupVisto>[
        _item('texto', 'obra-a', 100),
      ],
      conferir: ({required String baseDir, required String arquivo}) async =>
          _previa(corrompidos: const <String>['obra-a/song.cho']),
    );

    await tester.tap(find.widgetWithText(TextButton, 'Conferir'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Backup danificado'), findsOneWidget);
    final botao = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Restaurar'),
    );
    expect(botao.onPressed, isNull);
  });
}
