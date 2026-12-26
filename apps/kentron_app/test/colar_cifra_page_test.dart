//! Colar a cifra do jeito que veio (E-016 F2.3): a tela diz o que entendeu, deixa
//! corrigir, e pergunta antes de gravar quando o título já existe.
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/main.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/colar_cifra_page.dart';
import 'package:material_ui/material_ui.dart';

import 'suporte/leitor_de_cifra_falso.dart';
import 'suporte/resultado_da_cifra.dart';

const _cifra = '{title: Rua da Estação}\n[G]Eu deixei a ja[D]nela aberta\n';

void main() {
  late CifraConferida? devolvida;
  late bool fechou;

  setUp(() {
    devolvida = null;
    fechou = false;
  });

  Future<void> abrir(
    WidgetTester tester, {
    List<SongSummary> musicas = const <SongSummary>[],
    LeitorDeCifra? leitor,
  }) async {
    await tester.pumpWidget(
      KentronApp(
        locale: const Locale('pt'),
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                devolvida = await Navigator.of(context).push<CifraConferida>(
                  MaterialPageRoute<CifraConferida>(
                    builder: (_) => ColarCifraPage(
                      musicas: musicas,
                      leitor: leitor ?? leitorFalso(),
                    ),
                  ),
                );
                fechou = true;
              },
              child: const Text('abrir'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();
  }

  Future<void> escrever(WidgetTester tester, String texto) async {
    await tester.enterText(find.byKey(const Key('colar-texto')), texto);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
  }

  bool podeSalvar(WidgetTester tester) =>
      tester
          .widget<FilledButton>(find.byKey(const Key('colar-salvar')))
          .onPressed !=
      null;

  Future<void> salvar(WidgetTester tester) async {
    await tester.tap(find.byKey(const Key('colar-salvar')));
    await tester.pumpAndSettle();
  }

  Future<void> escolher(WidgetTester tester, String chave) async {
    await tester.ensureVisible(find.byKey(Key(chave)));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(Key(chave)));
    await tester.pumpAndSettle();
  }

  testWidgets('diz o que reconheceu, preenche os campos e mostra a prévia', (
    tester,
  ) async {
    await abrir(tester, leitor: leitorFalso(tomDosAcordes: 'G'));
    expect(find.byKey(const Key('colar-salvar')), findsNothing);
    await escrever(tester, _cifra);

    expect(find.text('Reconheci 2 acordes, tom provável G'), findsOneWidget);
    expect(find.widgetWithText(TextField, 'Rua da Estação'), findsOneWidget);
    expect(find.text('Vai ficar assim'), findsOneWidget);

    await salvar(tester);
    expect(devolvida?.titulo, 'Rua da Estação');
    expect(devolvida?.trocarA, isNull);
    expect(devolvida?.chordpro, contains('{key: G}'));
  });

  testWidgets('o botão Colar traz o texto da área de transferência', (
    tester,
  ) async {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (chamada) async => chamada.method == 'Clipboard.getData'
          ? <String, Object?>{'text': _cifra}
          : null,
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await abrir(tester);
    await tester.tap(find.byKey(const Key('colar-area')));
    await tester.pumpAndSettle();
    expect(find.text('Reconheci 2 acordes'), findsOneWidget);
  });

  testWidgets('sem acorde avisa, e sem título não salva', (tester) async {
    await abrir(tester);
    await escrever(tester, 'só uma linha de letra\n');
    expect(
      find.text('Não achei acordes. Vai entrar só a letra.'),
      findsOneWidget,
    );
    expect(find.text('Escreva o título da música.'), findsOneWidget);
    expect(podeSalvar(tester), isFalse);

    await tester.enterText(find.byKey(const Key('colar-titulo')), 'Quintal');
    await tester.pumpAndSettle();
    expect(podeSalvar(tester), isTrue);
  });

  testWidgets('o que a pessoa digitou não é trocado quando o texto muda', (
    tester,
  ) async {
    await abrir(tester);
    await escrever(tester, _cifra);
    await tester.enterText(find.byKey(const Key('colar-titulo')), 'Meu nome');
    await escrever(tester, '$_cifra[C]mais uma\n');
    expect(find.widgetWithText(TextField, 'Meu nome'), findsOneWidget);
    expect(find.text('Reconheci 3 acordes'), findsOneWidget);
  });

  group('título que já existe', () {
    // Sem acento e em outra caixa: para quem toca é o mesmo nome.
    final musicas = <SongSummary>[obraDeTeste('rua', 'RUA DA ESTACAO')];

    testWidgets('pergunta antes de gravar', (tester) async {
      await abrir(tester, musicas: musicas);
      await escrever(tester, _cifra);
      expect(find.text('Você já tem “RUA DA ESTACAO”'), findsOneWidget);
      expect(podeSalvar(tester), isFalse);
      expect(find.text('Diga se é a mesma música ou outra.'), findsOneWidget);
    });

    testWidgets('a mesma música: devolve o id dela', (tester) async {
      await abrir(tester, musicas: musicas);
      await escrever(tester, _cifra);
      await escolher(tester, 'colar-mesma');
      await salvar(tester);
      expect(devolvida?.trocarA, 'rua');
    });

    testWidgets('outra música: não toca na que existe', (tester) async {
      await abrir(tester, musicas: musicas);
      await escrever(tester, _cifra);
      await escolher(tester, 'colar-outra');
      await salvar(tester);
      expect(devolvida, isNotNull);
      expect(devolvida?.trocarA, isNull);
    });
  });

  testWidgets('sair com texto colado pergunta; sem texto, só fecha', (
    tester,
  ) async {
    await abrir(tester);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(fechou, isTrue);

    fechou = false;
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();
    await escrever(tester, _cifra);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('Salvar a cifra antes de sair?'), findsOneWidget);
    await tester.tap(find.byKey(const Key('sair-descartar')));
    await tester.pumpAndSettle();
    expect(fechou, isTrue);
    expect(devolvida, isNull);
  });
}
