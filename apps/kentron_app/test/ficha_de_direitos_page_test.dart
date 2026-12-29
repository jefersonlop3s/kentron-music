import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/main.dart';
import 'package:kentron_app/src/rust/ficha_direitos.dart';
import 'package:kentron_app/src/stage/ficha_de_direitos_page.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  FichaDeDireitos vazia() => const FichaDeDireitos(publica: false);

  Future<List<DadosDaFichaDeDireitos>> abrir(
    WidgetTester tester, {
    FichaDeDireitos? inicial,
    Future<FichaDeDireitos> Function({
      required String baseDir,
      required String id,
      required int anoCorrente,
    })?
    carregar,
    Future<FichaDeDireitos> Function({
      required String baseDir,
      required String id,
      required DadosDaFichaDeDireitos dados,
      required int anoCorrente,
    })?
    salvar,
    Size tamanho = const Size(393, 851),
  }) async {
    final recebidos = <DadosDaFichaDeDireitos>[];
    tester.view.physicalSize = tamanho;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      KentronApp(
        locale: const Locale('pt'),
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                key: const Key('abrir-ficha'),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<bool>(
                    builder: (_) => FichaDeDireitosPage(
                      titulo: 'Santo',
                      id: 'santo',
                      diretorioBase: '/tmp/biblioteca',
                      relogio: () => DateTime(2026, 12, 29),
                      carregar:
                          carregar ??
                          ({
                            required baseDir,
                            required id,
                            required anoCorrente,
                          }) async => inicial ?? vazia(),
                      salvar:
                          salvar ??
                          ({
                            required baseDir,
                            required id,
                            required dados,
                            required anoCorrente,
                          }) async {
                            recebidos.add(dados);
                            return FichaDeDireitos(
                              autor: dados.autor,
                              anoObra: dados.anoObra,
                              autorMorte: dados.autorMorte,
                              adaptador: dados.adaptador,
                              adaptadorMorte: dados.adaptadorMorte,
                              obraOriginal: dados.obraOriginal,
                              base: dados.base,
                              veredito: 'domínio público',
                              publica: true,
                            );
                          },
                    ),
                  ),
                ),
                child: const Text('abrir'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const Key('abrir-ficha')));
    await tester.pumpAndSettle();
    return recebidos;
  }

  Finder campo(String chave) => find.byKey(Key(chave));
  final salvar = find.byKey(const Key('direitos-salvar'));

  testWidgets('abre com a ficha salva, mostra o veredito e grava o que mudou', (
    tester,
  ) async {
    final recebidos = await abrir(
      tester,
      inicial: const FichaDeDireitos(
        autor: 'John Newton',
        anoObra: 1779,
        autorMorte: 1807,
        base: 'hinário',
        veredito: 'domínio público (vida de John Newton (1807) + 70 anos)',
        publica: true,
      ),
    );
    expect(find.text('Ficha de direitos'), findsOneWidget);
    expect(find.text('Santo'), findsOneWidget);
    expect(
      find.text('domínio público (vida de John Newton (1807) + 70 anos)'),
      findsOneWidget,
    );
    expect(
      tester.widget<FilledButton>(salvar).onPressed,
      isNull,
      reason: 'nada mudou',
    );
    expect(find.byKey(const Key('direitos-adaptacao')), findsOneWidget);

    await tester.enterText(campo('direitos-autor'), 'Outro autor');
    await tester.pumpAndSettle();
    expect(tester.widget<FilledButton>(salvar).onPressed, isNotNull);
    await tester.ensureVisible(salvar);
    await tester.tap(salvar);
    await tester.pumpAndSettle();
    expect(recebidos, hasLength(1));
    expect(recebidos.single.autor, 'Outro autor');
    expect(recebidos.single.anoObra, 1779);
    expect(recebidos.single.autorMorte, 1807);
    expect(recebidos.single.base, 'hinário');
    expect(find.byKey(const Key('direitos-autor')), findsNothing);
  });

  testWidgets('ano zero aparece no campo e segura o Salvar', (tester) async {
    await abrir(tester);
    await tester.enterText(campo('direitos-ano-obra'), '0');
    await tester.pumpAndSettle();
    expect(find.text('Ano inválido.'), findsOneWidget);
    expect(tester.widget<FilledButton>(salvar).onPressed, isNull);
    await tester.enterText(campo('direitos-ano-obra'), '1990');
    await tester.pumpAndSettle();
    expect(find.text('Ano inválido.'), findsNothing);
    expect(tester.widget<FilledButton>(salvar).onPressed, isNotNull);
  });

  testWidgets('falha ao salvar fica na tela e preserva o que foi digitado', (
    tester,
  ) async {
    await abrir(
      tester,
      salvar:
          ({
            required baseDir,
            required id,
            required dados,
            required anoCorrente,
          }) async => throw StateError('disco cheio'),
    );
    await tester.enterText(campo('direitos-autor'), 'Fulano');
    await tester.pumpAndSettle();
    await tester.ensureVisible(salvar);
    await tester.tap(salvar);
    await tester.pumpAndSettle();
    expect(find.text('Não foi possível salvar a ficha.'), findsOneWidget);
    expect(
      tester.widget<TextField>(campo('direitos-autor')).controller!.text,
      'Fulano',
    );
    expect(find.byKey(const Key('direitos-autor')), findsOneWidget);
  });

  testWidgets('falha ao carregar aparece e o Tentar novamente recarrega', (
    tester,
  ) async {
    var tentativas = 0;
    await abrir(
      tester,
      carregar: ({required baseDir, required id, required anoCorrente}) async {
        tentativas++;
        if (tentativas == 1) throw StateError('ficha corrompida');
        return const FichaDeDireitos(
          autor: 'John Newton',
          anoObra: 1779,
          autorMorte: 1807,
          base: 'hinário',
          publica: true,
        );
      },
    );
    expect(
      find.text('Não foi possível abrir a ficha de direitos.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Tentar novamente'));
    await tester.pumpAndSettle();
    expect(tentativas, 2);
    expect(
      tester.widget<TextField>(campo('direitos-autor')).controller!.text,
      'John Newton',
    );
  });

  testWidgets('sair com mudança pergunta e Descartar fecha a ficha', (
    tester,
  ) async {
    await abrir(tester);
    await tester.enterText(campo('direitos-autor'), 'Fulano');
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Salvar a ficha antes de sair?'), findsOneWidget);
    await tester.tap(find.byKey(const Key('sair-descartar')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('direitos-autor')), findsNothing);
  });

  testWidgets('cabe no menor celular com teclado e letra em 200%', (
    tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await abrir(tester, tamanho: const Size(375, 667));
    expect(tester.getRect(salvar).bottom, lessThanOrEqualTo(667));
    expect(tester.takeException(), isNull);
  });
}
