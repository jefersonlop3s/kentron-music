//! Pessoas e formações na ponte real: cadastrar com um toque ou com o nome.
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/main.dart';
import 'package:kentron_app/src/rust/banda.dart' show MembroVisto;
import 'package:kentron_app/src/rust/comunidade.dart';
import 'package:kentron_app/src/stage/banda_scope.dart';
import 'package:kentron_app/src/stage/comunidade_page.dart';
import 'package:kentron_app/src/stage/integracao_do_aparelho.dart';
import 'package:material_ui/material_ui.dart';

import 'suporte/banda_falsa.dart';
import 'suporte/ponte_real.dart';

final _chave = 'ab' * 32;

void main() {
  late Directory pasta;
  setUpAll(abrirPonteReal);
  setUp(() => pasta = Directory.systemTemp.createTempSync('kentron-pessoas-'));
  tearDown(() => pasta.deleteSync(recursive: true));

  /// Deixa o disco responder, que o relógio do teste não faz andar.
  ///
  /// Enquanto a lista carrega, a roda gira e nada assenta: com a máquina cheia o
  /// disco passa dos 20 ms, então quem manda é a tela, não o relógio.
  Future<void> esperar(WidgetTester tester) async {
    final carregando = find.byType(CircularProgressIndicator);
    for (var i = 0; i < 4 || (i < 250 && carregando.evaluate().isNotEmpty); i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
    }
    await tester.pumpAndSettle();
  }

  Future<ComunidadeVista> lerDoDisco(WidgetTester tester) async =>
      (await tester.runAsync(() => listarComunidade(baseDir: pasta.path)))!;

  Future<void> cadastrar(WidgetTester tester, List<String> nomes) =>
      tester.runAsync(() async {
        for (final nome in nomes) {
          await salvarPessoa(
            baseDir: pasta.path,
            nome: nome,
            telefones: const <String>[],
            emails: const <String>[],
            funcoes: const <String>[],
            lider: false,
            administrador: false,
          );
        }
      });

  Future<void> abrir(
    WidgetTester tester, {
    List<ContatoDoAparelho?> contatos = const <ContatoDoAparelho?>[],
    BandaFalsa? banda,
  }) async {
    final fila = contatos.toList();
    await tester.pumpWidget(
      BandaScope(
        banda: banda ?? BandaFalsa(),
        child: KentronApp(
          locale: const Locale('pt'),
          home: ComunidadePage(
            diretorioBase: pasta.path,
            contatos: true,
            escolherContato: () async => fila.removeAt(0),
          ),
        ),
      ),
    );
    await esperar(tester);
  }

  Future<void> tocar(WidgetTester tester, String chave) async {
    final alvo = find.byKey(Key(chave));
    await tester.ensureVisible(alvo);
    await tester.pumpAndSettle();
    await tester.tap(alvo);
    await esperar(tester);
  }

  testWidgets('um contato vira pessoa na hora, e não entra duas vezes', (
    tester,
  ) async {
    const ana = ContatoDoAparelho(nome: 'Ana', telefones: <String>['9999']);
    await abrir(tester, contatos: <ContatoDoAparelho?>[ana, ana, null]);

    await tocar(tester, 'comunidade-trazer-contatos');
    expect(find.text('Ana entrou na lista.'), findsOneWidget);
    var vista = await lerDoDisco(tester);
    expect(vista.pessoas.single.nome, 'Ana');
    expect(vista.pessoas.single.telefones, <String>['9999']);

    await tocar(tester, 'comunidade-trazer-contatos');
    // Desistir na lista de contatos não muda nada.
    await tocar(tester, 'comunidade-trazer-contatos');
    vista = await lerDoDisco(tester);
    expect(vista.pessoas, hasLength(1));
  });

  testWidgets('só o nome basta; o que toca é etiqueta', (tester) async {
    await abrir(tester);
    await tocar(tester, 'comunidade-adicionar-pessoa');

    FilledButton salvar() =>
        tester.widget(find.byKey(const Key('pessoa-salvar')));
    expect(salvar().onPressed, isNull, reason: 'sem nome não há o que salvar');
    expect(find.byKey(const Key('pessoa-telefones')), findsNothing);

    await tester.enterText(find.byKey(const Key('pessoa-nome')), 'Bruno');
    await tester.pump();
    await tocar(tester, 'pessoa-salvar');
    expect((await lerDoDisco(tester)).pessoas.single.funcoes, isEmpty);

    await tester.tap(find.text('Bruno'));
    await esperar(tester);
    await tocar(tester, 'pessoa-funcao-violão');
    await tocar(tester, 'pessoa-outra-funcao');
    await tester.enterText(
      find.byKey(const Key('pessoa-funcao-nova')),
      'Percussão',
    );
    await tester.tap(find.text('Adicionar'));
    await esperar(tester);
    await tocar(tester, 'pessoa-salvar');

    expect((await lerDoDisco(tester)).pessoas.single.funcoes, <String>[
      'violão',
      'Percussão',
    ]);
    expect(find.text('violão · Percussão'), findsOneWidget);
  });

  testWidgets('“Mais” guarda contato, função principal e permissões', (
    tester,
  ) async {
    await cadastrar(tester, <String>['Ana', 'Bruno']);
    await abrir(tester);
    await tester.tap(find.text('Bruno'));
    await esperar(tester);
    await tocar(tester, 'pessoa-funcao-voz');
    await tocar(tester, 'pessoa-funcao-baixo');
    await tocar(tester, 'pessoa-mais');
    expect(
      find.text('Tem a palavra final sobre o que a banda toca.'),
      findsOneWidget,
    );
    await tester.enterText(
      find.byKey(const Key('pessoa-telefones')),
      '1111\n2222',
    );
    await tocar(tester, 'pessoa-principal-baixo');
    await tocar(tester, 'pessoa-lider');
    await tocar(tester, 'pessoa-salvar');

    final bruno = (await lerDoDisco(tester)).pessoas.last;
    expect(bruno.telefones, <String>['1111', '2222']);
    expect(bruno.principal, 'baixo');
    expect(bruno.lider, isTrue);
    expect(bruno.administrador, isFalse);
    expect(find.text('baixo · voz · Líder'), findsOneWidget);
  });

  testWidgets('voltar com mudança pergunta antes', (tester) async {
    await abrir(tester);
    await tocar(tester, 'comunidade-adicionar-pessoa');
    await tester.enterText(find.byKey(const Key('pessoa-nome')), 'Bruno');
    await tester.pump();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Sair sem salvar esta pessoa?'), findsOneWidget);
    await tester.tap(find.byKey(const Key('sair-continuar')));
    await tester.pumpAndSettle();
    expect(find.text('Bruno'), findsWidgets);
  });

  testWidgets('a formação não mostra código de banda', (tester) async {
    await cadastrar(tester, <String>['Ana', 'Bruno', 'Carla']);
    await abrir(tester);
    await tester.tap(find.text('Formações · 0'));
    await tester.pumpAndSettle();
    await tocar(tester, 'comunidade-adicionar-formacao');
    expect(find.text('local'), findsNothing);
    expect(find.byType(TextField), findsOneWidget);
    await tester.enterText(find.byKey(const Key('formacao-nome')), 'Domingo');
    await tester.tap(find.text('Ana'));
    await tester.tap(find.text('Carla'));
    await tester.pump();
    await tocar(tester, 'formacao-salvar');

    expect(find.text('Formações · 1'), findsOneWidget);
    expect(find.text('Ana · Carla'), findsOneWidget);
    expect((await lerDoDisco(tester)).formacoes.single.bandaId, 'local');

    await tester.tap(find.text('Domingo'));
    await esperar(tester);
    await tocar(tester, 'formacao-excluir');
    await tester.tap(find.text('Excluir'));
    await esperar(tester);
    expect((await lerDoDisco(tester)).formacoes, isEmpty);
  });

  testWidgets('o aparelho se liga dentro da pessoa', (tester) async {
    await cadastrar(tester, <String>['Ana', 'Bruno']);
    await abrir(
      tester,
      banda: BandaFalsa()
        ..membros = <MembroVisto>[membroDe(_chave, 'Redmi do Bruno')],
    );
    await tester.tap(find.text('Bruno'));
    await esperar(tester);
    await tocar(tester, 'pessoa-ligar-$_chave');
    final vinculo = (await lerDoDisco(tester)).dispositivos.single;
    expect(vinculo.nomeAparelho, 'Redmi do Bruno');
    expect(find.byKey(Key('pessoa-ligar-$_chave')), findsNothing);

    await tocar(tester, 'pessoa-desligar-$_chave');
    expect((await lerDoDisco(tester)).dispositivos, isEmpty);
  });
}
