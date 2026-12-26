import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/main.dart';
import 'package:kentron_app/src/stage/identidade_do_link.dart';
import 'package:kentron_app/src/stage/referencias_de_musica.dart';
import 'package:kentron_app/src/stage/referencias_por_link_page.dart';
import 'package:material_ui/material_ui.dart';

IdentidadeDaObraPorLink _identidade({
  String id = 'dQw4w9WgXcQ',
  String titulo = 'Santo (Ao Vivo)',
  String artista = 'Banda X',
  int duracao = 253,
  String? versao = 'Ao Vivo',
}) => IdentidadeDaObraPorLink(
  provedor: ProvedorDeLink.youtube,
  id: id,
  urlCanonica: Uri.parse('https://www.youtube.com/watch?v=$id'),
  titulo: titulo,
  artista: artista,
  duracaoSegundos: duracao,
  versao: versao,
  fonte: 'YouTube Data API v3',
);


/// Avança quadros sem `pumpAndSettle`: o campo de texto focado mantém o
/// cursor piscando, e o `pumpAndSettle` esperaria para sempre.
Future<void> assentar(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 120));
  }
}

void main() {
  late Directory tmp;

  setUp(() => tmp = Directory.systemTemp.createTempSync('kentron-ref-ui-'));
  tearDown(() => tmp.deleteSync(recursive: true));

  late List<ReferenciaDeMusica> banco;

  Future<void> montar(
    WidgetTester tester, {
    required Future<IdentidadeDaObraPorLink> Function(String) resolver,
    Future<bool> Function(Uri)? abrir,
    List<ReferenciaDeMusica>? iniciais,
    Future<List<ReferenciaDeMusica>> Function({String? raiz})? carregar,
  }) async {
    banco = <ReferenciaDeMusica>[...?iniciais];
    tester.view.physicalSize = const Size(600, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      KentronApp(
        locale: const Locale('pt'),
        home: ReferenciasPorLinkPage(
          raiz: tmp.path,
          resolver: resolver,
          abrir: abrir ?? (_) async => true,
          carregar: carregar ?? ({raiz}) async => <ReferenciaDeMusica>[...banco],
          salvar: (lista, {raiz}) async {
            banco = <ReferenciaDeMusica>[...lista];
          },
        ),
      ),
    );
    await assentar(tester);
  }

  testWidgets('cola um link, resolve a identidade e grava a referência', (
    tester,
  ) async {
    await montar(tester, resolver: (_) async => _identidade());
    expect(find.byKey(const Key('referencias-vazia')), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('referencias-campo')),
      'https://youtu.be/dQw4w9WgXcQ',
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('referencias-adicionar')));
    await assentar(tester);

    expect(find.text('Santo (Ao Vivo)'), findsOneWidget);
    expect(find.text('Banda X · 4:13 · Ao Vivo'), findsOneWidget);
    expect(find.byKey(const Key('referencias-vazia')), findsNothing);
    expect(
      find.text('Referência adicionada: Santo (Ao Vivo) — Banda X'),
      findsOneWidget,
    );
    expect(banco, hasLength(1));
    expect(banco.single.id, 'dQw4w9WgXcQ');
    expect(banco.single.titulo, 'Santo (Ao Vivo)');
  });

  testWidgets('o mesmo link não duplica; atualiza a identidade no lugar', (
    tester,
  ) async {
    var chamadas = 0;
    await montar(
      tester,
      resolver: (_) async {
        chamadas++;
        return chamadas == 1
            ? _identidade(titulo: 'Santo', versao: null)
            : _identidade(titulo: 'Santo (Ao Vivo)');
      },
    );
    for (var i = 0; i < 2; i++) {
      await tester.enterText(
        find.byKey(const Key('referencias-campo')),
        'https://youtu.be/dQw4w9WgXcQ',
      );
      await tester.pump();
      await tester.tap(find.byKey(const Key('referencias-adicionar')));
      await assentar(tester);
    }
    expect(find.text('Santo (Ao Vivo)'), findsOneWidget);
    expect(find.text('Santo'), findsNothing);
    expect(
      find.text('Esse link já estava na lista; a identidade foi atualizada.'),
      findsOneWidget,
    );
    expect(banco, hasLength(1));
    expect(banco.single.titulo, 'Santo (Ao Vivo)');
  });

  testWidgets('resolver falha alto e não grava referência', (tester) async {
    await montar(
      tester,
      resolver: (_) async => throw const ErroDeLink('link não reconhecido'),
    );
    await tester.enterText(
      find.byKey(const Key('referencias-campo')),
      'não é link',
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('referencias-adicionar')));
    await assentar(tester);

    expect(find.byKey(const Key('referencias-erro')), findsOneWidget);
    expect(find.text('Não foi possível resolver este link'), findsOneWidget);
    expect(banco, isEmpty);
  });

  testWidgets('remover oferece Desfazer e o arquivo acompanha', (tester) async {
    final r = ReferenciaDeMusica.daIdentidade(_identidade());
    await montar(
      tester,
      resolver: (_) async => _identidade(),
      iniciais: <ReferenciaDeMusica>[r],
    );
    expect(find.text('Santo (Ao Vivo)'), findsOneWidget);

    await tester.tap(find.byKey(Key('referencias-menu-${r.chave}')));
    await assentar(tester);
    await tester.tap(find.text('Remover referência'));
    await assentar(tester);

    expect(find.text('Santo (Ao Vivo)'), findsNothing);
    expect(find.byKey(const Key('referencias-vazia')), findsOneWidget);
    expect(banco, isEmpty);

    await tester.tap(find.text('Desfazer'));
    await assentar(tester);
    expect(find.text('Santo (Ao Vivo)'), findsOneWidget);
    expect(banco, hasLength(1));
  });

  testWidgets('mover para baixo troca a ordem e persiste', (tester) async {
    final a = ReferenciaDeMusica.daIdentidade(_identidade());
    final b = ReferenciaDeMusica.daIdentidade(
      _identidade(
        id: 'abcdefghijk',
        titulo: 'Outra',
        artista: 'Banda Y',
        duracao: 100,
        versao: null,
      ),
    );
    await montar(
      tester,
      resolver: (_) async => _identidade(),
      iniciais: <ReferenciaDeMusica>[a, b],
    );

    await tester.tap(find.byKey(Key('referencias-menu-${a.chave}')));
    await assentar(tester);
    await tester.tap(find.text('Mover para baixo'));
    await assentar(tester);

    expect(banco.map((r) => r.id).toList(), <String>[
      'abcdefghijk',
      'dQw4w9WgXcQ',
    ]);
  });

  testWidgets('abrir no YouTube chama o abridor externo com a URL canônica', (
    tester,
  ) async {
    final a = ReferenciaDeMusica.daIdentidade(_identidade());
    Uri? aberta;
    await montar(
      tester,
      resolver: (_) async => _identidade(),
      iniciais: <ReferenciaDeMusica>[a],
      abrir: (url) async {
        aberta = url;
        return true;
      },
    );
    await tester.tap(find.byKey(Key('referencias-menu-${a.chave}')));
    await assentar(tester);
    await tester.tap(find.text('Abrir no YouTube'));
    await assentar(tester);
    expect(aberta.toString(), 'https://www.youtube.com/watch?v=dQw4w9WgXcQ');
  });

  testWidgets('falha ao carregar mostra erro e não finge playlist vazia', (
    tester,
  ) async {
    await montar(
      tester,
      resolver: (_) async => _identidade(),
      carregar: ({raiz}) async => throw const FormatException('quebrado'),
    );
    expect(
      find.text('Não foi possível carregar as referências'),
      findsOneWidget,
    );
    expect(find.byKey(const Key('referencias-vazia')), findsNothing);
  });
}
