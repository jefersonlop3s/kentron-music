//! E-012 B1 no aparelho: a tabela de funções, “Sou eu” e o Palco pela função, com
//! o núcleo, o disco e as telas de verdade. As pessoas e a cifra são inventadas, e
//! tudo fica numa pasta temporária.
//!
//!   flutter test integration_test/funcoes_e_palco_plataforma_test.dart -d <id>
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kentron_app/main.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/rust/comunidade.dart';
import 'package:kentron_app/src/rust/frb_generated.dart';
import 'package:kentron_app/src/stage/agenda_page.dart';
import 'package:kentron_app/src/stage/comunidade_page.dart';
import 'package:kentron_app/src/stage/funcao_no_palco.dart';
import 'package:kentron_app/src/stage/preferencias_do_palco.dart';
import 'package:kentron_app/src/stage/quem_sou.dart';
import 'package:kentron_app/src/stage/song_reader_page.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  late Directory pasta;
  late String base;

  setUpAll(() async {
    await RustLib.init();
    pasta = await Directory.systemTemp.createTemp('kentron-funcoes-e2e');
    base = '${pasta.path}/library';
    for (final id in <String>['a', 'b']) {
      await salvarNaBiblioteca(
        baseDir: base,
        id: id,
        chordpro:
            '{title: Rua $id}\n{key: G}\n\n[Verso]\n'
            '[G7]Uma linha inventada\n[Cmaj7]Outra linha inventada\n',
      );
    }
    for (final (nome, funcoes) in <(String, List<String>)>[
      ('Ana', <String>['voz', 'violão']),
      ('Bruno', <String>['violão']),
    ]) {
      await salvarPessoa(
        baseDir: base,
        nome: nome,
        telefones: const <String>[],
        emails: const <String>[],
        funcoes: funcoes,
        lider: false,
        administrador: false,
      );
    }
  });
  tearDownAll(() => pasta.delete(recursive: true));

  Future<void> abrir(WidgetTester tester, Widget tela) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(KentronApp(locale: const Locale('pt'), home: tela));
  }

  Future<void> esperar(WidgetTester tester, Finder alvo) async {
    for (var i = 0; i < 100 && alvo.evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pumpAndSettle();
    expect(alvo, findsWidgets);
  }

  Future<void> tocar(WidgetTester tester, String chave) async {
    final alvo = find.byKey(Key(chave));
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
    await tester.pumpAndSettle();
  }

  testWidgets('cadastra uma função e diz quem usa o aparelho', (tester) async {
    await abrir(
      tester,
      ComunidadePage(diretorioBase: base, raiz: pasta.path, contatos: false),
    );
    await esperar(tester, find.text('Ana'));
    await tester.tap(find.text('Funções'));
    await tester.pumpAndSettle();
    await tocar(tester, 'comunidade-adicionar-funcao');
    await tester.enterText(find.byKey(const Key('funcao-nome')), 'solista');
    await tester.pumpAndSettle();
    await tocar(tester, 'funcao-so-canta');
    await tocar(tester, 'funcao-salvar');
    await esperar(tester, find.text('solista'));

    await tester.tap(find.textContaining('Pessoas ·'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ana'));
    await tester.pumpAndSettle();
    await tocar(tester, 'pessoa-sou-eu');
    await tocar(tester, 'pessoa-salvar');
    await esperar(tester, find.textContaining('Você'));

    final vista = await listarComunidade(baseDir: base);
    expect(vista.funcoes!.last, const Funcao(nome: 'solista', canta: true));
    expect(quemSouEntre(<String>['Ana', 'Bruno'], raiz: pasta.path), 'Ana');
    expect(tester.takeException(), isNull);
  });

  testWidgets('o Palco abre na letra quando ela canta e na cifra quando toca', (
    tester,
  ) async {
    guardarQuemSou('Ana', raiz: pasta.path);
    final evento = await salvarEventoAgenda(
      baseDir: base,
      id: 'culto',
      nome: 'Culto',
      execucoes: const <EntradaAgenda>[
        EntradaAgenda(songId: 'a', atribuicoes: <AtribuicaoAgenda>[]),
        EntradaAgenda(
          songId: 'b',
          atribuicoes: <AtribuicaoAgenda>[
            AtribuicaoAgenda(papel: 'violão', nomes: <String>['Ana']),
          ],
        ),
      ],
      participantes: const <ParticipanteAgenda>[
        // No dia ela só canta; na segunda música, toca.
        ParticipanteAgenda(nome: 'Ana', papeis: <String>['voz']),
        ParticipanteAgenda(nome: 'Bruno', papeis: <String>['violão']),
      ],
    );
    await abrir(
      tester,
      abrirEventoNoPalco(
        (
          ids,
          diretorio,
          tons, {
          capos = const [],
          bpms = const [],
          compassos = const [],
        }) => SongReaderPage(
          input: '',
          idsBiblioteca: ids,
          diretorioBase: diretorio,
          tonsDoEvento: tons,
          carregarPreferencias: () async => const PreferenciasDoPalco(),
          salvarPreferencias: (_) async {},
          lerContagemDeCue: () async => false,
          lerOndeSoCanto: (l10n, d, e) async => ondeSoCanto(
            l10n: l10n,
            vista: await listarComunidade(baseDir: d),
            evento: e,
            raiz: pasta.path,
          ),
        ),
        evento,
        base,
      ),
    );
    final acorde = find.textContaining('G7', findRichText: true);
    await esperar(tester, find.text('Uma linha inventada'));
    expect(acorde, findsNothing);
    await tocar(tester, 'leitura-letra-ou-cifra');
    expect(acorde, findsWidgets);
    await tocar(tester, 'leitura-letra-ou-cifra');
    expect(acorde, findsNothing);

    await tocar(tester, 'leitura-proxima');
    await esperar(tester, acorde);
    expect(tester.takeException(), isNull);
  });
}
