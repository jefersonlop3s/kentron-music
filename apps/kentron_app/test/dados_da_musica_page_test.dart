import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/main.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/dados_da_musica_page.dart';
import 'package:material_ui/material_ui.dart';

/// “Editar dados” em tela própria (E-016 F0.13, DAD-1). Antes era uma janela de
/// altura fixa: estourava 185 px no iPhone 8 e 285 px com o teclado aberto.
const _dados = DadosDaObra(
  titulo: 'Rua da Estação',
  artista: 'Banda Quintal',
  album: 'Ensaios',
  ano: 2024,
  faixa: 3,
  tomPreferido: 'G',
  idioma: 'pt-BR',
);

const _nomes = <String>[
  'Título',
  'Artista',
  'Tom preferido',
  'Álbum',
  'Ano',
  'Faixa',
  'Idioma da letra',
  'Adaptador / tradutor',
  'Obra original',
];

void main() {
  late List<DadosDaObra> gravados;
  late List<bool?> voltas;
  Object? falha;

  setUp(() {
    gravados = <DadosDaObra>[];
    voltas = <bool?>[];
    falha = null;
  });

  Future<void> abrir(
    WidgetTester tester, {
    Size tamanho = const Size(375, 667),
    double teclado = 0,
    double escala = 1,
    String? caminho,
    DadosDaObra dados = _dados,
    bool maisDados = true,
  }) async {
    tester.view.physicalSize = tamanho;
    tester.view.devicePixelRatio = 1;
    tester.view.viewInsets = FakeViewPadding(bottom: teclado);
    tester.platformDispatcher.textScaleFactorTestValue = escala;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await tester.pumpWidget(
      KentronApp(
        locale: const Locale('pt'),
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async => voltas.add(
              await Navigator.of(context).push<bool>(
                MaterialPageRoute<bool>(
                  builder: (_) => DadosDaMusicaPage(
                    dados: dados,
                    caminhoDaGravacao: caminho,
                    salvar: (novos) async {
                      if (falha != null) throw falha!;
                      gravados.add(novos);
                    },
                  ),
                ),
              ),
            ),
            child: const Text('abrir'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();
    if (!maisDados) return;
    await tester.ensureVisible(find.text('Mais dados'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mais dados'));
    await tester.pumpAndSettle();
  }

  Finder campo(String nome) => find.widgetWithText(TextField, nome);
  final salvar = find.byKey(const Key('dados-salvar'));
  final pergunta = find.text('Salvar os dados antes de sair?');

  // O que sobra da tela para os campos: abaixo da barra e acima do Salvar.
  for (final (caso, tamanho, teclado, escala)
      in <(String, Size, double, double)>[
        ('iPhone 8', const Size(375, 667), 0, 1),
        ('iPhone 8 com teclado', const Size(375, 667), 260, 1),
        ('iPhone 8 com teclado e letra a 200%', const Size(375, 667), 260, 2),
        ('360 de largura', const Size(360, 640), 0, 1),
        ('notebook', const Size(1440, 900), 0, 1),
      ]) {
    testWidgets('$caso: os nove campos se alcançam e o Salvar fica à vista', (
      tester,
    ) async {
      await abrir(tester, tamanho: tamanho, teclado: teclado, escala: escala);
      final chao = tamanho.height - teclado;
      expect(tester.getRect(salvar).bottom, lessThanOrEqualTo(chao));
      for (final nome in _nomes) {
        expect(campo(nome), findsOneWidget);
        await tester.showKeyboard(campo(nome));
        await tester.pumpAndSettle();
        final area = tester.getRect(campo(nome));
        expect(
          area.top,
          greaterThanOrEqualTo(tester.getRect(find.byType(AppBar)).bottom),
          reason: '$nome subiu para baixo da barra',
        );
        expect(
          area.bottom,
          lessThanOrEqualTo(tester.getRect(salvar).top),
          reason: '$nome ficou atrás do Salvar',
        );
      }
    });
  }

  testWidgets('o que se usa mais vem primeiro', (tester) async {
    await abrir(tester);
    final topos = <double>[
      for (final n in _nomes) tester.getTopLeft(campo(n)).dy,
    ];
    expect(topos, <double>[...topos]..sort());
  });

  testWidgets(
    'grava o que mudou, tira o que ficou em branco e avisa quem abriu',
    (tester) async {
      await abrir(tester);
      expect(
        tester.widget<FilledButton>(salvar).onPressed,
        isNull,
        reason: 'nada mudou',
      );
      await tester.enterText(campo('Artista'), '  Quintal  ');
      await tester.enterText(campo('Álbum'), '   ');
      await tester.enterText(campo('Ano'), 'cerca de 1998');
      await tester.pump();
      await tester.tap(salvar);
      await tester.pumpAndSettle();
      expect(gravados, const <DadosDaObra>[
        DadosDaObra(
          titulo: 'Rua da Estação',
          artista: 'Quintal',
          ano: 1998,
          faixa: 3,
          tomPreferido: 'G',
          idioma: 'pt-BR',
        ),
      ]);
      expect(voltas, <bool?>[true]);
    },
  );

  testWidgets('sem título não grava, e diz por quê', (tester) async {
    await abrir(tester);
    await tester.enterText(campo('Título'), ' ');
    await tester.pump();
    expect(find.text('Escreva o título da música.'), findsOneWidget);
    expect(tester.widget<FilledButton>(salvar).onPressed, isNull);

    // Nem pela pergunta de saída.
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('sair-salvar')));
    await tester.pumpAndSettle();
    expect(gravados, isEmpty);
    expect(find.byType(DadosDaMusicaPage), findsOneWidget);
  });

  group('sair com mudança pergunta', () {
    for (final (nome, sair) in <(String, Future<void> Function(WidgetTester))>[
      ('pela seta', (t) => t.tap(find.byType(BackButton))),
      ('pelo Voltar do Android', (t) => t.binding.handlePopRoute()),
    ]) {
      testWidgets(nome, (tester) async {
        await abrir(tester);
        await tester.enterText(campo('Título'), 'Outra');
        await tester.pump();
        await sair(tester);
        await tester.pumpAndSettle();
        expect(pergunta, findsOneWidget);
        await tester.tap(find.byKey(const Key('sair-continuar')));
        await tester.pumpAndSettle();
        expect(find.text('Outra'), findsOneWidget);

        await sair(tester);
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('sair-descartar')));
        await tester.pumpAndSettle();
        expect(gravados, isEmpty);
        expect(voltas, <bool?>[null]);
      });
    }

    testWidgets('e salvar ali mesmo grava', (tester) async {
      await abrir(tester);
      await tester.enterText(campo('Título'), 'Outra');
      await tester.pump();
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('sair-salvar')));
      await tester.pumpAndSettle();
      expect(gravados.single.titulo, 'Outra');
      expect(voltas, <bool?>[true]);
    });

    testWidgets('sem mudança, sai direto', (tester) async {
      await abrir(tester);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(pergunta, findsNothing);
      expect(voltas, <bool?>[null]);
    });
  });

  testWidgets('falha ao gravar fica na tela, com o que foi digitado', (
    tester,
  ) async {
    falha = StateError('disco cheio');
    await abrir(tester);
    await tester.enterText(campo('Título'), 'Outra');
    await tester.pump();
    await tester.tap(salvar);
    await tester.pumpAndSettle();
    expect(
      find.textContaining('O que você digitou continua aqui'),
      findsOneWidget,
    );
    expect(
      find.textContaining('disco cheio').hitTestable(),
      findsNothing,
      reason: 'o texto técnico fica recolhido',
    );
    expect(find.text('Outra'), findsOneWidget);

    falha = null;
    await tester.tap(salvar);
    await tester.pumpAndSettle();
    expect(gravados.single.titulo, 'Outra');
  });

  testWidgets('o raro começa recolhido e diz o que já está preenchido', (
    tester,
  ) async {
    await abrir(tester, maisDados: false);
    expect(campo('Tom preferido').hitTestable(), findsOneWidget);
    expect(campo('Álbum').hitTestable(), findsNothing);
    expect(find.text('Ensaios · 2024 · 3 · pt-BR'), findsOneWidget);
  });

  group('os dados do arquivo', () {
    const arquivo = '/x/Bia Farias - Varanda.mp3';

    testWidgets('sem gravação não há oferta', (tester) async {
      await abrir(tester, maisDados: false);
      expect(find.text('Completar'), findsNothing);
      expect(find.text('Usar estes'), findsNothing);
    });

    testWidgets('Completar só preenche o vazio, e diz o que mudou', (
      tester,
    ) async {
      await abrir(
        tester,
        caminho: arquivo,
        dados: const DadosDaObra(titulo: 'Minha Varanda'),
        maisDados: false,
      );
      expect(
        find.text('Artista. Só preenche o que está vazio.'),
        findsOneWidget,
      );
      await tester.tap(find.text('Completar'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(TextField, 'Minha Varanda'), findsOneWidget);
      expect(find.widgetWithText(TextField, 'Bia Farias'), findsOneWidget);
      expect(find.text('Preenchido agora: Artista.'), findsOneWidget);
      expect(find.text('Completar'), findsNothing);
    });

    testWidgets('título e artista trocados: só mudam no toque que diz isso', (
      tester,
    ) async {
      await abrir(
        tester,
        caminho: arquivo,
        dados: const DadosDaObra(titulo: 'Bia Farias', artista: 'Varanda'),
        maisDados: false,
      );
      expect(find.text('“Varanda”, de Bia Farias'), findsOneWidget);
      await tester.tap(find.text('Usar estes'));
      await tester.pumpAndSettle();
      await tester.tap(salvar);
      await tester.pumpAndSettle();
      expect(gravados.single.titulo, 'Varanda');
      expect(gravados.single.artista, 'Bia Farias');
    });
  });
}
