//! A tela de Backup/Restaurar, hermética: as quatro operações do núcleo são
//! injetadas (a ponte de verdade é provada no `bridge_test`) e o disco é um
//! diretório temporário. O que se prova aqui é o que o usuário vê e decide.
import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/main.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/backup_arquivo.dart';
import 'package:kentron_app/src/stage/backup_page.dart';
import 'package:material_ui/material_ui.dart';

import 'apoio_de_erro.dart';

ItemDeBackupVisto _item(
  String categoria,
  String caminho,
  int bytes, {
  String? nome,
}) => ItemDeBackupVisto(
  categoria: categoria,
  nome: nome ?? caminho,
  caminho: caminho,
  bytes: BigInt.from(bytes),
);

/// Agrupa os caminhos da prévia de teste como o núcleo real faz (obra, evento,
/// stem, áudio): assim os testes existentes ganham os itens sem repetir fixture.
List<ItemDaRestauracaoVisto> _itensDosCaminhos(Iterable<String> caminhos) {
  final porChave = <String, List<String>>{};
  String chaveDe(String caminho) {
    if (caminho.startsWith('setlists/')) {
      final nome = caminho.split('/').last;
      final stem = nome.contains('.')
          ? nome.substring(0, nome.lastIndexOf('.'))
          : nome;
      return 'agenda:$stem';
    }
    if (caminho.startsWith('stems/')) {
      return 'stem:${caminho.split('/')[1]}';
    }
    if (caminho.startsWith('audio/')) {
      return 'audio:${caminho.split('/')[1]}';
    }
    return 'obra:${caminho.split('/').first}';
  }

  String categoriaDe(String chave) {
    if (chave.startsWith('agenda:')) return 'agenda';
    if (chave.startsWith('stem:')) return 'stem';
    if (chave.startsWith('audio:')) return 'audio';
    return 'texto';
  }

  for (final caminho in caminhos) {
    porChave.putIfAbsent(chaveDe(caminho), () => <String>[]).add(caminho);
  }
  return <ItemDaRestauracaoVisto>[
    for (final entry in porChave.entries)
      ItemDaRestauracaoVisto(
        categoria: categoriaDe(entry.key),
        chave: entry.key,
        nome: entry.key.split(':').last,
        caminhos: entry.value,
        bytes: BigInt.from(entry.value.length * 10),
      ),
  ];
}

PreviaDaRestauracaoVista _previa({
  List<String> novos = const <String>[],
  List<String> iguais = const <String>[],
  List<ConflitoVisto> conflitos = const <ConflitoVisto>[],
  List<String> corrompidos = const <String>[],
  List<ObraRecusadaVista> obrasRecusadas = const <ObraRecusadaVista>[],
  List<ItemDaRestauracaoVisto>? itens,
}) => PreviaDaRestauracaoVista(
  total: novos.length + iguais.length + conflitos.length,
  itens:
      itens ??
      _itensDosCaminhos(<String>[
        ...novos,
        ...iguais,
        ...conflitos.map((c) => c.caminho),
      ]),
  novos: novos,
  iguais: iguais,
  conflitos: conflitos,
  corrompidos: corrompidos,
  obrasRecusadas: obrasRecusadas,
  podeAplicar: corrompidos.isEmpty,
);

ResultadoDaRestauracaoVisto _resultado({
  List<String> escritos = const <String>[],
  List<ObraRecusadaVista> recusadas = const <ObraRecusadaVista>[],
  List<ObraRecusadaVista> foraDoIndice = const <ObraRecusadaVista>[],
}) => ResultadoDaRestauracaoVisto(
  escritos: escritos,
  mantidos: const <String>[],
  iguais: 0,
  religados: const <String>[],
  naoReligados: const <String>[],
  recusadas: recusadas,
  indexadas: const <String>[],
  foraDoIndice: foraDoIndice,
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
    Size tamanho = const Size(1000, 2000),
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
      List<String>? selecionar,
      required List<String> substituir,
    })?
    aplicar,
    Future<bool> Function({required String baseDir, required String caminho})?
    excluir,
    Future<String?> Function()? escolherArquivo,
    SalvarCopiaDeBackup? salvarCopia,
    bool focarRestaurar = false,
  }) async {
    tester.view.physicalSize = tamanho;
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
                List<String>? selecionar,
                required List<String> substituir,
              }) async => _resultado(),
          excluir:
              excluir ??
              ({required String baseDir, required String caminho}) async =>
                  true,
          escolherArquivo: escolherArquivo ?? () async => null,
          salvarCopia:
              salvarCopia ??
              ({required String arquivo, required String nome}) async => null,
          dirDaBiblioteca: temp.path,
          pastaDeBackups: temp.path,
          focarRestaurar: focarRestaurar,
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

  testWidgets('mostra título e artista no lugar de id e hash', (tester) async {
    await montar(
      tester,
      selecionar: ({required String baseDir}) async => <ItemDeBackupVisto>[
        _item(
          'texto',
          'faz-chover-7997077e',
          100,
          nome: 'Faz Chover — Fernandinho',
        ),
        _item(
          'audio',
          'audio/faz-chover-7997077e/faixachover.mp3',
          200,
          nome: 'Faz Chover (Ao Vivo) — Fernandinho',
        ),
        _item('stem', 'stems/h1', 300, nome: 'Faz Chover — Fernandinho'),
      ],
    );

    expect(find.text('Faz Chover — Fernandinho'), findsNWidgets(2));
    expect(find.text('Faz Chover (Ao Vivo) — Fernandinho'), findsOneWidget);
    expect(find.text('stems/h1'), findsNothing);
    expect(find.text('faz-chover-7997077e'), findsNothing);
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
    expect(find.byKey(const Key('backup-gerado')), findsOneWidget);
  });

  group('o backup termina em “Salvar em…”', () {
    Future<void> gerar(WidgetTester tester, SalvarCopiaDeBackup salvar) async {
      await montar(
        tester,
        selecionar: ({required String baseDir}) async => <ItemDeBackupVisto>[
          _item('texto', 'obra-a', 100),
        ],
        salvarCopia: salvar,
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Backup'));
      await tester.pumpAndSettle();
    }

    testWidgets('a folha abre sozinha, e o cartão diz onde a cópia ficou', (
      tester,
    ) async {
      final pedidos = <String>[];
      await gerar(tester, ({
        required String arquivo,
        required String nome,
      }) async {
        pedidos.add(nome);
        return (caminho: '/fora/copia.zip');
      });
      expect(pedidos, hasLength(1));
      expect(pedidos.single, startsWith('backup-'));
      expect(find.text('Backup feito'), findsOneWidget);
      expect(find.text('Cópia salva em fora/copia.zip'), findsOneWidget);
      expect(find.byKey(const Key('backup-salvar-em')), findsNothing);
    });

    testWidgets('entregue a outro app, não afirma que ele guardou', (
      tester,
    ) async {
      await gerar(
        tester,
        ({required String arquivo, required String nome}) async =>
            (caminho: null),
      );
      expect(
        find.textContaining('Confira lá se ela chegou'),
        findsOneWidget,
      );
    });

    testWidgets('cancelou: diz que está só neste aparelho e deixa tentar', (
      tester,
    ) async {
      var vezes = 0;
      await gerar(tester, ({
        required String arquivo,
        required String nome,
      }) async => ++vezes == 1 ? null : (caminho: '/fora/copia.zip'));
      expect(find.text('Backup feito, só neste aparelho'), findsOneWidget);

      await tester.tap(find.byKey(const Key('backup-salvar-em')));
      await tester.pumpAndSettle();
      expect(vezes, 2);
      expect(find.text('Backup feito, só neste aparelho'), findsNothing);
      expect(find.text('Cópia salva em fora/copia.zip'), findsOneWidget);
    });

    testWidgets('a cópia falhou: o backup existe, e isso não vira “falhou”', (
      tester,
    ) async {
      await gerar(
        tester,
        ({required String arquivo, required String nome}) async =>
            throw const FileSystemException('sem espaço'),
      );
      expect(find.text('Backup feito, só neste aparelho'), findsOneWidget);
      expect(
        find.textContaining('Não foi possível salvar a cópia'),
        findsOneWidget,
      );
      expect(find.textContaining('criar o backup'), findsNothing);
    });
  });

  testWidgets('pessoas têm nome de gente na lista e no conflito', (
    tester,
  ) async {
    await montar(
      tester,
      selecionar: ({required String baseDir}) async => <ItemDeBackupVisto>[
        _item('pessoas', 'comunidade.json', 100, nome: 'Ana, Beto'),
      ],
      escolherArquivo: () async => '/x/backup.zip',
      conferir: ({required String baseDir, required String arquivo}) async =>
          _previa(
            itens: <ItemDaRestauracaoVisto>[
              ItemDaRestauracaoVisto(
                categoria: 'pessoas',
                chave: 'pessoas',
                nome: 'Ana',
                caminhos: const <String>['comunidade.json'],
                bytes: BigInt.from(90),
              ),
            ],
            conflitos: const <ConflitoVisto>[
              ConflitoVisto(
                caminho: 'comunidade.json',
                sha256Local: 'a',
                sha256Recebido: 'b',
              ),
            ],
          ),
    );
    expect(find.text('Pessoas, contatos e formações'), findsOneWidget);
    expect(
      tester.widget<CheckboxListTile>(find.byType(CheckboxListTile)).value,
      isTrue,
    );
    await tester.tap(find.byKey(const Key('backup-escolher-arquivo')));
    await tester.pumpAndSettle();
    expect(find.text('comunidade.json'), findsNothing);
    // O grupo e o conflito.
    expect(find.text('Pessoas, contatos e formações'), findsNWidgets(2));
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
            List<String>? selecionar,
            required List<String> substituir,
          }) async {
            substituirEnviado = substituir;
            return const ResultadoDaRestauracaoVisto(
              escritos: <String>['obra-b/meta.json'],
              mantidos: <String>[],
              iguais: 1,
              religados: <String>['obra-a'],
              naoReligados: <String>[],
              recusadas: <ObraRecusadaVista>[],
              indexadas: <String>['obra-b'],
              foraDoIndice: <ObraRecusadaVista>[],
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
    // Nada foi recusado: a tela não inventa aviso.
    expect(find.textContaining('não foram restauradas'), findsNothing);
    expect(find.textContaining('ficaram de fora da biblioteca'), findsNothing);
  });

  testWidgets('a prévia diz, antes de restaurar, quais obras o app não abriria', (
    tester,
  ) async {
    File('${temp.path}/de-outra-pessoa.zip').writeAsStringSync('zip');
    await montar(
      tester,
      selecionar: ({required String baseDir}) async => <ItemDeBackupVisto>[
        _item('texto', 'obra-a', 100),
      ],
      conferir: ({required String baseDir, required String arquivo}) async =>
          _previa(
            novos: const <String>['santo/meta.json', 'quebrada/meta.json'],
            obrasRecusadas: const <ObraRecusadaVista>[
              ObraRecusadaVista(obra: 'quebrada', motivo: 'meta.json ilegível'),
              ObraRecusadaVista(obra: 'torta', motivo: 'song.cho ilegível'),
            ],
          ),
    );

    await tester.tap(find.widgetWithText(TextButton, 'Conferir'));
    await tester.pumpAndSettle();

    expect(
      find.textContaining(
        'não podem ser abertas pelo app e não serão restauradas: quebrada, torta.',
      ),
      findsOneWidget,
    );
    // O resto do backup continua restaurável: a obra ruim não trava as boas.
    final botao = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Restaurar'),
    );
    expect(botao.onPressed, isNotNull);
  });

  testWidgets('sem obra recusada a prévia não avisa nada', (tester) async {
    File('${temp.path}/boa.zip').writeAsStringSync('zip');
    await montar(
      tester,
      selecionar: ({required String baseDir}) async => <ItemDeBackupVisto>[
        _item('texto', 'obra-a', 100),
      ],
      conferir: ({required String baseDir, required String arquivo}) async =>
          _previa(novos: const <String>['santo/meta.json']),
    );

    await tester.tap(find.widgetWithText(TextButton, 'Conferir'));
    await tester.pumpAndSettle();

    expect(find.textContaining('não podem ser abertas'), findsNothing);
  });

  testWidgets('depois de restaurar, o que ficou de fora é dito', (
    tester,
  ) async {
    File('${temp.path}/de-outra-pessoa.zip').writeAsStringSync('zip');
    await montar(
      tester,
      selecionar: ({required String baseDir}) async => <ItemDeBackupVisto>[
        _item('texto', 'obra-a', 100),
      ],
      conferir: ({required String baseDir, required String arquivo}) async =>
          _previa(novos: const <String>['santo/meta.json']),
      aplicar:
          ({
            required String baseDir,
            required String arquivo,
            List<String>? selecionar,
            required List<String> substituir,
          }) async => _resultado(
            escritos: const <String>['santo/meta.json'],
            recusadas: const <ObraRecusadaVista>[
              ObraRecusadaVista(obra: 'quebrada', motivo: 'x'),
              ObraRecusadaVista(obra: 'torta', motivo: 'y'),
            ],
            foraDoIndice: const <ObraRecusadaVista>[
              ObraRecusadaVista(obra: 'antiga', motivo: 'z'),
            ],
          ),
    );

    await tester.tap(find.widgetWithText(TextButton, 'Conferir'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Restaurar'));
    await tester.pumpAndSettle();

    expect(
      find.textContaining(
        '2 obra(s) não foram restauradas porque o app não consegue abri-las.',
      ),
      findsOneWidget,
    );
    expect(
      find.textContaining(
        '1 obra(s) deste aparelho não abrem e ficaram de fora da biblioteca.',
      ),
      findsOneWidget,
    );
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

  testWidgets('Conferir mostra progresso e rola até a prévia no aparelho', (
    tester,
  ) async {
    final zip = File('${temp.path}/backup-2026.zip')..writeAsStringSync('zip');
    final controlador = Completer<PreviaDaRestauracaoVista>();
    var chamadas = 0;
    final itens = <ItemDeBackupVisto>[
      for (var i = 0; i < 14; i++)
        _item('texto', 'obra-$i', 100, nome: 'Obra $i — Artista'),
    ];
    await montar(
      tester,
      tamanho: const Size(390, 844),
      selecionar: ({required String baseDir}) async => itens,
      conferir: ({required String baseDir, required String arquivo}) {
        chamadas++;
        return controlador.future;
      },
    );
    await tester.scrollUntilVisible(
      find.widgetWithText(TextButton, 'Conferir'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Conferir'));
    await tester.pump();
    expect(find.text('Conferindo…'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(chamadas, 1);
    // Toque duplicado durante a conferência não dispara outra leitura.
    await tester.tap(find.byType(CircularProgressIndicator));
    await tester.pump();
    expect(chamadas, 1);

    controlador.complete(_previa(novos: const <String>['obra-0/meta.json']));
    await tester.pumpAndSettle();
    expect(find.text('1 novos · 0 iguais · 0 conflitos'), findsOneWidget);
    expect(
      find.text('1 novos · 0 iguais · 0 conflitos').hitTestable(),
      findsOneWidget,
    );
    expect(zip.existsSync(), isTrue);
  });

  testWidgets('a lixeira aparece só nos stems, não em obras nem no áudio', (
    tester,
  ) async {
    await montar(
      tester,
      selecionar: ({required String baseDir}) async => <ItemDeBackupVisto>[
        _item('texto', 'obra-a', 100),
        _item('audio', 'audio/h1/mix.mp3', 500),
        _item('stem', 'stems/h1', 3_000, nome: 'Faz Chover — Fernandinho'),
      ],
    );

    expect(find.byKey(const Key('backup-excluir-stems/h1')), findsOneWidget);
    expect(find.byKey(const Key('backup-excluir-obra-a')), findsNothing);
    expect(
      find.byKey(const Key('backup-excluir-audio/h1/mix.mp3')),
      findsNothing,
    );
  });

  testWidgets('a lixeira confirma, exclui o stem e atualiza lista e total', (
    tester,
  ) async {
    final chamadas = <Map<String, String>>[];
    await montar(
      tester,
      selecionar: ({required String baseDir}) async => <ItemDeBackupVisto>[
        _item('texto', 'obra-a', 100),
        _item('stem', 'stems/h1', 3_000, nome: 'Faz Chover — Fernandinho'),
      ],
      excluir: ({required String baseDir, required String caminho}) async {
        chamadas.add(<String, String>{'baseDir': baseDir, 'caminho': caminho});
        return true;
      },
    );

    // Marcar o stem antes prova que ele também sai da seleção do backup.
    await tester.tap(find.text('Faz Chover — Fernandinho'));
    await tester.pumpAndSettle();
    expect(find.text('Total estimado: 3 KB'), findsOneWidget);

    await tester.tap(find.byKey(const Key('backup-excluir-stems/h1')));
    await tester.pumpAndSettle();
    expect(
      find.text('Excluir os stems de Faz Chover — Fernandinho?'),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('backup-confirmar-excluir')));
    await tester.pumpAndSettle();

    expect(chamadas, <Map<String, String>>[
      <String, String>{'baseDir': temp.path, 'caminho': 'stems/h1'},
    ]);
    expect(find.text('Faz Chover — Fernandinho'), findsNothing);
    expect(find.text('Total estimado: 100 B'), findsOneWidget);
    expect(find.textContaining('Stems excluídos:'), findsOneWidget);
  });

  testWidgets('cancelar a lixeira não chama o núcleo', (tester) async {
    var chamadas = 0;
    await montar(
      tester,
      selecionar: ({required String baseDir}) async => <ItemDeBackupVisto>[
        _item('stem', 'stems/h1', 3_000, nome: 'Faz Chover — Fernandinho'),
      ],
      excluir: ({required String baseDir, required String caminho}) async {
        chamadas++;
        return true;
      },
    );

    await tester.tap(find.byKey(const Key('backup-excluir-stems/h1')));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Cancelar'));
    await tester.pumpAndSettle();

    expect(chamadas, 0);
    expect(find.text('Faz Chover — Fernandinho'), findsOneWidget);
  });

  testWidgets('falha ao excluir mantém o stem e mostra o erro', (tester) async {
    await montar(
      tester,
      selecionar: ({required String baseDir}) async => <ItemDeBackupVisto>[
        _item('stem', 'stems/h1', 3_000, nome: 'Faz Chover — Fernandinho'),
      ],
      excluir: ({required String baseDir, required String caminho}) async =>
          throw Exception('sem permissão'),
    );

    await tester.tap(find.byKey(const Key('backup-excluir-stems/h1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('backup-confirmar-excluir')));
    await tester.pumpAndSettle();

    expect(find.text('Faz Chover — Fernandinho'), findsOneWidget);
    expect(
      find.textContaining('Não foi possível excluir os stems.'),
      findsOneWidget,
    );
    await esperarDetalheDoErro(tester, 'sem permissão');
  });
  testWidgets('escolher arquivo local confere e restaura só o que veio dele', (
    tester,
  ) async {
    final pasta = Directory('${temp.path}/fora')..createSync();
    final externo = File('${pasta.path}/backup-do-pc.zip')
      ..writeAsStringSync('zip');
    String? conferido;
    List<String>? selecionarEnviado;
    await montar(
      tester,
      selecionar: ({required String baseDir}) async => <ItemDeBackupVisto>[
        _item('texto', 'obra-a', 100),
      ],
      escolherArquivo: () async => externo.path,
      conferir: ({required String baseDir, required String arquivo}) async {
        conferido = arquivo;
        return _previa(novos: const <String>['obra-b/meta.json']);
      },
      aplicar:
          ({
            required String baseDir,
            required String arquivo,
            List<String>? selecionar,
            required List<String> substituir,
          }) async {
            selecionarEnviado = selecionar;
            return _resultado(escritos: const <String>['obra-b/meta.json']);
          },
    );

    await tester.tap(find.byKey(const Key('backup-escolher-arquivo')));
    await tester.pumpAndSettle();

    expect(conferido, externo.path);
    expect(find.text('backup-do-pc.zip'), findsOneWidget);
    expect(find.text('O que restaurar deste backup'), findsOneWidget);
    expect(find.byKey(const Key('backup-restaurar-item-obra:obra-b')), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'Restaurar'));
    await tester.pumpAndSettle();

    expect(selecionarEnviado, <String>['obra:obra-b']);
    expect(find.textContaining('1 arquivo(s) restaurado(s).'), findsOneWidget);
  });

  testWidgets('cancelar a escolha do arquivo local não confere nada', (
    tester,
  ) async {
    var chamadas = 0;
    await montar(
      tester,
      selecionar: ({required String baseDir}) async => <ItemDeBackupVisto>[],
      escolherArquivo: () async => null,
      conferir: ({required String baseDir, required String arquivo}) async {
        chamadas++;
        return _previa(novos: const <String>['obra-a/meta.json']);
      },
    );

    await tester.tap(find.byKey(const Key('backup-escolher-arquivo')));
    await tester.pumpAndSettle();

    expect(chamadas, 0);
  });

  testWidgets('desmarcar um item reduz a prévia e o Restaurar envia só o marcado', (
    tester,
  ) async {
    File('${temp.path}/backup-2026.zip').writeAsStringSync('zip');
    List<String>? selecionarEnviado;
    List<String>? substituirEnviado;
    await montar(
      tester,
      selecionar: ({required String baseDir}) async => <ItemDeBackupVisto>[
        _item('texto', 'obra-a', 100),
      ],
      conferir: ({required String baseDir, required String arquivo}) async =>
          _previa(
            novos: const <String>['obra-a/meta.json', 'setlists/culto.json'],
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
            List<String>? selecionar,
            required List<String> substituir,
          }) async {
            selecionarEnviado = selecionar;
            substituirEnviado = substituir;
            return _resultado(escritos: const <String>['obra-a/song.cho']);
          },
    );

    await tester.tap(find.widgetWithText(TextButton, 'Conferir'));
    await tester.pumpAndSettle();
    expect(find.text('2 novos · 0 iguais · 1 conflitos'), findsOneWidget);

    // Marca o conflito da obra e desmarca a agenda.
    await tester.tap(find.byType(SwitchListTile));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const Key('backup-restaurar-item-agenda:culto')),
    );
    await tester.pumpAndSettle();

    expect(find.text('1 novos · 0 iguais · 1 conflitos'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'Restaurar'));
    await tester.pumpAndSettle();

    expect(selecionarEnviado, <String>['obra:obra-a']);
    expect(substituirEnviado, <String>['obra-a/song.cho']);
  });

  testWidgets('sem nenhum item marcado o Restaurar fica desabilitado', (
    tester,
  ) async {
    File('${temp.path}/backup-2026.zip').writeAsStringSync('zip');
    await montar(
      tester,
      selecionar: ({required String baseDir}) async => <ItemDeBackupVisto>[
        _item('texto', 'obra-a', 100),
      ],
      conferir: ({required String baseDir, required String arquivo}) async =>
          _previa(novos: const <String>['obra-a/meta.json']),
    );

    await tester.tap(find.widgetWithText(TextButton, 'Conferir'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const Key('backup-restaurar-item-obra:obra-a')),
    );
    await tester.pumpAndSettle();

    expect(find.text('Marque ao menos um item para restaurar.'), findsOneWidget);
    final botao = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Restaurar'),
    );
    expect(botao.onPressed, isNull);
  });

  testWidgets('salvar cópia entrega o arquivo com o nome', (tester) async {
    final zip = File('${temp.path}/backup-2026.zip')
      ..writeAsStringSync('zip');
    String? arquivoEnviado;
    String? nomeEnviado;
    await montar(
      tester,
      selecionar: ({required String baseDir}) async => <ItemDeBackupVisto>[
        _item('texto', 'obra-a', 100),
      ],
      salvarCopia: ({required String arquivo, required String nome}) async {
        arquivoEnviado = arquivo;
        nomeEnviado = nome;
        return (caminho: '/destino/$nome');
      },
    );

    await tester.tap(
      find.byKey(const Key('backup-salvar-backup-2026.zip')),
    );
    await tester.pumpAndSettle();

    expect(arquivoEnviado, zip.path);
    expect(nomeEnviado, 'backup-2026.zip');
    expect(find.text('Cópia salva em destino/backup-2026.zip'), findsOneWidget);
  });

  testWidgets('modo Restaurar mostra a restauração antes da lista de inclusão', (
    tester,
  ) async {
    await montar(
      tester,
      selecionar: ({required String baseDir}) async => <ItemDeBackupVisto>[
        _item('texto', 'obra-a', 100),
      ],
      focarRestaurar: true,
    );

    final yRestaurar = tester.getTopLeft(
      find.byKey(const Key('backup-escolher-arquivo')),
    ).dy;
    final yIncluir = tester.getTopLeft(find.text('Incluir no backup')).dy;
    expect(yRestaurar, lessThan(yIncluir));
  });
  testWidgets('a lista de backups mostra o caminho completo do arquivo', (
    tester,
  ) async {
    final zip = File('${temp.path}/backup-2026.zip')
      ..writeAsStringSync('zip');
    await montar(
      tester,
      selecionar: ({required String baseDir}) async => <ItemDeBackupVisto>[
        _item('texto', 'obra-a', 100),
      ],
    );

    expect(find.text(zip.path), findsOneWidget);
  });
}
