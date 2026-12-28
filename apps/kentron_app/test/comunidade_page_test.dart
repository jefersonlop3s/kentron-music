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
import 'package:kentron_app/src/stage/quem_sou.dart';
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
            raiz: pasta.path,
            escolherContato: () async => fila.removeAt(0),
          ),
        ),
      ),
    );
    await esperar(tester);
  }

  Future<void> tocar(WidgetTester tester, String chave) async {
    final alvo = find.byKey(Key(chave));
    // A lista só monta o que está perto da tela.
    if (alvo.evaluate().isEmpty) {
      await tester.scrollUntilVisible(
        alvo,
        200,
        scrollable: find.byType(Scrollable).first,
      );
    }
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
      find.byKey(const Key('funcao-nome')),
      'Percussão',
    );
    await tester.pump();
    await tester.tap(find.text('Adicionar'));
    await esperar(tester);
    await tocar(tester, 'pessoa-salvar');

    // A que já está na tabela é escolhida, e não repetida com outra grafia.
    final vista = await lerDoDisco(tester);
    expect(vista.pessoas.single.funcoes, <String>['violão', 'percussão']);
    expect(vista.funcoes, isNull, reason: 'nada novo na tabela');
    expect(find.text('violão · percussão'), findsOneWidget);
  });

  testWidgets('a função nova da pessoa entra na tabela da banda', (
    tester,
  ) async {
    await cadastrar(tester, <String>['Ana', 'Bruno']);
    await abrir(tester);
    await tester.tap(find.text('Bruno'));
    await esperar(tester);
    await tocar(tester, 'pessoa-outra-funcao');
    await tester.enterText(find.byKey(const Key('funcao-nome')), 'solista');
    await tester.tap(find.byKey(const Key('funcao-so-canta')));
    await tester.pump();
    await tocar(tester, 'funcao-salvar');
    await tocar(tester, 'pessoa-salvar');

    final vista = await lerDoDisco(tester);
    expect(vista.pessoas.last.principal, 'solista');
    expect(vista.funcoes!.last, const Funcao(nome: 'solista', canta: true));
    expect(vista.funcoes, hasLength(21), reason: 'as 20 prontas ficam');
  });

  testWidgets('“Sou eu” marca quem usa o aparelho, e desligar desfaz', (
    tester,
  ) async {
    await cadastrar(tester, <String>['Ana', 'Bruno']);
    await abrir(tester);
    Future<void> alternar(String quem) async {
      await tester.tap(find.text(quem));
      await esperar(tester);
      await tocar(tester, 'pessoa-sou-eu');
      await tocar(tester, 'pessoa-salvar');
    }

    await alternar('Bruno');
    expect(quemSouEntre(<String>['Ana', 'Bruno'], raiz: pasta.path), 'Bruno');
    expect(find.textContaining('Você'), findsOneWidget);
    // O aparelho é de uma pessoa só.
    await alternar('Ana');
    expect(quemSouEntre(<String>['Bruno'], raiz: pasta.path), isNull);
    expect(find.textContaining('Você'), findsOneWidget);
    await alternar('Ana');
    expect(ultimoNomeDito(raiz: pasta.path), isEmpty);
    expect(find.textContaining('Você'), findsNothing);
  });

  testWidgets('a tabela cadastra, renomeia, exclui e desfaz', (tester) async {
    await cadastrar(tester, <String>['Ana']);
    await tester.runAsync(
      () => salvarPessoa(
        baseDir: pasta.path,
        nome: 'Bruno',
        telefones: const <String>[],
        emails: const <String>[],
        funcoes: const <String>['zabumba'],
        lider: false,
        administrador: false,
      ),
    );
    await abrir(tester);
    await tester.tap(find.text('Funções'));
    await tester.pumpAndSettle();
    Future<List<String>> nomes() async => <String>[
      for (final f in (await lerDoDisco(tester)).funcoes!) f.nome,
    ];

    await tocar(tester, 'comunidade-adicionar-funcao');
    await tester.enterText(find.byKey(const Key('funcao-nome')), 'VIOLÃO');
    await tester.pump();
    expect(find.text('Já existe uma função com esse nome.'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('funcao-nome')), 'cavaquinho');
    await tester.pump();
    await tocar(tester, 'funcao-salvar');
    expect(await nomes(), containsAll(<String>['zabumba', 'cavaquinho']));

    await tocar(tester, 'funcao-cavaquinho');
    await tocar(tester, 'funcao-excluir');
    expect(await nomes(), isNot(contains('cavaquinho')));
    expect(find.text('cavaquinho saiu das funções.'), findsOneWidget);
    await tester.tap(find.text('Desfazer'));
    await esperar(tester);
    expect(await nomes(), contains('cavaquinho'));

    // Em uso não se exclui, e o nome novo vale para quem a tem.
    await tocar(tester, 'funcao-zabumba');
    expect(find.byKey(const Key('funcao-excluir')), findsNothing);
    expect(find.textContaining('Em uso por Bruno'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('funcao-nome')), 'Zabumba');
    await tester.pump();
    await tocar(tester, 'funcao-salvar');
    expect((await lerDoDisco(tester)).pessoas.last.funcoes, <String>['Zabumba']);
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
