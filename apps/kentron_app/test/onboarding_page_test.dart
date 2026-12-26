//! O primeiro uso (ADR-0070, emendas 1 e 2): o que a pessoa veio fazer, como ela
//! lê os acordes, a persistência no `ajustes.json` e a decisão de perguntar só
//! quando ainda não foi concluído e a biblioteca está vazia.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/main.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/banda_no_app.dart';
import 'package:kentron_app/src/stage/leitor_de_qr.dart';
import 'package:kentron_app/src/stage/linha_da_cifra.dart';
import 'package:kentron_app/src/stage/onboarding_page.dart';
import 'package:kentron_app/src/stage/origens_da_musica.dart';
import 'package:kentron_app/src/stage/pareamento_da_banda.dart';
import 'package:kentron_app/src/stage/primeiro_uso.dart';
import 'package:kentron_app/src/stage/sistemas_de_notacao.dart';
import 'package:kentron_app/src/stage/tela_inicial.dart';
import 'package:material_ui/material_ui.dart';

import 'apoio_de_erro.dart';
import 'suporte/banda_falsa.dart';
import 'suporte/palco_de_teste.dart' show carregarFontesDoPalco;
import 'suporte/resultado_da_cifra.dart';

OnboardingPage _pagina({
  Future<void> Function()? salvarConcluido,
  Future<SistemaDeNotacao> Function()? carregarSistema,
  Future<void> Function(SistemaDeNotacao)? salvarSistema,
  void Function(VeioPara? resposta)? aoSair,
  BandaDaTela? banda,
  LeitorDeQr? lerQr,
  bool camera = true,
  Widget Function()? abrirBackup,
  Future<List<SongSummary>> Function({required String baseDir})? listar,
  bool voltarAoConcluir = false,
}) => OnboardingPage(
  diretorioBase: '/tmp/kentron-onboarding-teste',
  banda: banda ?? BandaFalsa(),
  lerQr: lerQr ?? (_) async => null,
  cameraDisponivel: camera,
  deQueBanda: (_) => 'Banda Quintal',
  nomeSugerido: 'Ana',
  lembrarNome: (_) {},
  carregarSistemaInicial:
      carregarSistema ?? () async => SistemaDeNotacao.common,
  salvarSistemaEscolhido: salvarSistema ?? (_) async {},
  salvarConcluido: salvarConcluido ?? () async {},
  listar: listar ?? ({required String baseDir}) async => const <SongSummary>[],
  abrirBackup: abrirBackup,
  construirDestino: (resposta) async {
    aoSair?.call(resposta);
    return const Scaffold(body: Text('tela depois'));
  },
  voltarAoConcluir: voltarAoConcluir,
);

Widget _app(Widget home, {Locale locale = const Locale('pt')}) =>
    KentronApp(locale: locale, home: home);

Finder _chave(String nome) =>
    find.byKey(ValueKey<String>('onboarding-$nome'));

Future<void> _tocar(WidgetTester tester, String nome) async {
  await tester.ensureVisible(_chave(nome));
  await tester.pumpAndSettle();
  await tester.tap(_chave(nome));
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() async {
    await carregarFontesDoPalco();
    await (FontLoader('IBMPlexSerif')..addFont(
          rootBundle.load('assets/fonts/IBMPlexSerif-Bold.ttf'),
        ))
        .load();
  });

  testWidgets('quem tem convite chega à câmera em 1 toque e entra na banda', (
    tester,
  ) async {
    var camera = 0;
    VeioPara? saiu;
    final banda = BandaFalsa();
    await tester.pumpWidget(
      _app(
        _pagina(
          banda: banda,
          lerQr: (_) async {
            camera++;
            return 'kentron://banda/1/abc';
          },
          aoSair: (r) => saiu = r,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await _tocar(tester, 'entrarNaBanda');
    expect(camera, 1);
    expect(find.text('Banda Quintal'), findsOneWidget);
    await tester.tap(find.byKey(const Key('banda-entrar-confirmar')));
    await tester.pumpAndSettle();
    expect(banda.chamadas, <String>['entrar(kentron://banda/1/abc|Ana)']);

    // Dentro da banda, falta só como ela lê os acordes.
    expect(find.text('Como você lê os acordes?'), findsOneWidget);
    await _tocar(tester, 'entrar');
    expect(saiu, VeioPara.entrarNaBanda);
    expect(find.text('tela depois'), findsOneWidget);
  });

  testWidgets('fechar a câmera sem ler volta para a pergunta', (tester) async {
    await tester.pumpWidget(_app(_pagina()));
    await tester.pumpAndSettle();
    await _tocar(tester, 'entrarNaBanda');
    expect(find.text('Como você quer começar?'), findsOneWidget);
    expect(find.text('Como você lê os acordes?'), findsNothing);
  });

  testWidgets('cancelar o pedido volta para a pergunta', (tester) async {
    final banda = BandaQueEspera();
    await tester.pumpWidget(
      _app(
        _pagina(
          banda: banda,
          lerQr: (_) async => 'kentron://banda/1/abc',
        ),
      ),
    );
    await tester.pumpAndSettle();
    await _tocar(tester, 'entrarNaBanda');
    await tester.tap(find.byKey(const Key('banda-entrar-confirmar')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('banda-cancelar-pedido')));
    await tester.pumpAndSettle();
    expect(find.text('Como você quer começar?'), findsOneWidget);
    expect(find.text('Como você lê os acordes?'), findsNothing);
  });

  testWidgets('sair da espera deixa o pedido valendo e segue', (tester) async {
    final banda = BandaFalsa();
    await tester.pumpWidget(
      _app(
        _pagina(
          banda: banda,
          lerQr: (_) async => 'kentron://banda/1/abc',
        ),
      ),
    );
    await tester.pumpAndSettle();
    await _tocar(tester, 'entrarNaBanda');
    banda.mudar(() => banda.entrada = const EntradaEmCurso(codigo: '123 456'));
    tester.state<NavigatorState>(find.byType(Navigator).first).pop();
    await tester.pumpAndSettle();
    expect(find.text('Como você lê os acordes?'), findsOneWidget);
  });

  testWidgets('montar o repertório pergunta a notação e abre a Biblioteca', (
    tester,
  ) async {
    var concluiu = 0;
    VeioPara? saiu;
    await tester.pumpWidget(
      _app(
        _pagina(
          salvarConcluido: () async => concluiu++,
          aoSair: (r) => saiu = r,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await _tocar(tester, 'montarRepertorio');
    expect(concluiu, 0);
    await _tocar(tester, 'entrar');
    expect(concluiu, 1);
    expect(saiu, VeioPara.montarRepertorio);
  });

  testWidgets('criar a banda segue; a falha diz e fica na pergunta', (
    tester,
  ) async {
    final banda = BandaFalsa()
      ..falharCom = const ErroDePareamento(
        'sem rede',
        falha: FalhaDaBanda.semRede,
      );
    await tester.pumpWidget(_app(_pagina(banda: banda)));
    await tester.pumpAndSettle();
    Future<void> criar() async {
      await _tocar(tester, 'criarBanda');
      await tester.enterText(
        find.byKey(const Key('banda-campo-nome-da-banda')),
        'Quintal',
      );
      await tester.pump();
      await tester.tap(find.byKey(const Key('banda-criar-confirmar')));
      await tester.pumpAndSettle();
    }

    await criar();
    expect(find.text('Como você quer começar?'), findsOneWidget);
    await criar();
    expect(find.text('Como você lê os acordes?'), findsOneWidget);
    expect(banda.chamadas.last, 'criar(Quintal|Ana)');
  });

  testWidgets('o backup só segue quando trouxe música, com os ajustes dele', (
    tester,
  ) async {
    var trouxe = false;
    await tester.pumpWidget(
      _app(
        _pagina(
          abrirBackup: () => Scaffold(appBar: AppBar()),
          listar: ({required String baseDir}) async => <SongSummary>[
            if (trouxe) obraDeTeste('santo', 'Santo'),
          ],
          carregarSistema: () async =>
              trouxe ? SistemaDeNotacao.latin : SistemaDeNotacao.common,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await _tocar(tester, 'trazerBackup');
    tester.state<NavigatorState>(find.byType(Navigator).first).pop();
    await tester.pumpAndSettle();
    expect(find.text('Como você quer começar?'), findsOneWidget);

    await _tocar(tester, 'trazerBackup');
    trouxe = true;
    tester.state<NavigatorState>(find.byType(Navigator).first).pop();
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<RadioGroup<SistemaDeNotacao>>(
            find.byType(RadioGroup<SistemaDeNotacao>),
          )
          .groupValue,
      SistemaDeNotacao.latin,
    );
  });

  testWidgets('“Pular” está nos dois passos, grava e entra no app', (
    tester,
  ) async {
    for (final passo in <int>[1, 2]) {
      var concluiu = 0;
      await tester.pumpWidget(
        _app(
          KeyedSubtree(
            key: ValueKey<int>(passo),
            child: _pagina(salvarConcluido: () async => concluiu++),
          ),
        ),
      );
      await tester.pumpAndSettle();
      if (passo == 2) await _tocar(tester, 'montarRepertorio');
      await _tocar(tester, 'pular');
      expect(concluiu, 1, reason: 'passo $passo');
      expect(find.text('tela depois'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    }
  });

  testWidgets('voltar no segundo passo volta à pergunta, pelo botão e pelo '
      'Voltar do aparelho', (tester) async {
    await tester.pumpWidget(_app(_pagina()));
    await tester.pumpAndSettle();
    await _tocar(tester, 'montarRepertorio');
    await _tocar(tester, 'voltar');
    expect(find.text('Como você quer começar?'), findsOneWidget);

    await _tocar(tester, 'montarRepertorio');
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Como você quer começar?'), findsOneWidget);
  });

  testWidgets('refeito pelos Ajustes: pular volta para quem abriu', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => _pagina(voltarAoConcluir: true),
                ),
              ),
              child: const Text('abrir'),
            ),
          ),
        ),
      ),
    );
    for (final segundo in <bool>[false, true]) {
      await tester.tap(find.text('abrir'));
      await tester.pumpAndSettle();
      if (segundo) await _tocar(tester, 'montarRepertorio');
      if (segundo) await _tocar(tester, 'voltar');
      await _tocar(tester, 'pular');
      expect(find.text('abrir'), findsOneWidget);
    }
  });

  testWidgets('o exemplo muda na hora com a notação escolhida', (tester) async {
    await tester.pumpWidget(_app(_pagina()));
    await tester.pumpAndSettle();
    await _tocar(tester, 'montarRepertorio');
    LinhasDaCifra exemplo() => tester.widget(_chave('exemplo'));
    final acordes = exemplo().linhas.single.chords.map((c) => c.chord);
    expect(acordes, <String>['G', 'Bm', 'C', 'D']);
    expect(exemplo().linhas.single.text, 'A banda chegou na praça pra tocar');
    expect(find.text('Dó  Ré  Mi'), findsOneWidget);
    expect(find.text('1  2  3'), findsOneWidget);
    expect(find.text('C  D  E  H'), findsOneWidget);
    await _tocar(tester, 'notacao-german');
    expect(exemplo().sistema, SistemaDeNotacao.german);
  });

  testWidgets('a notação escolhida é salva e a falha reverte com aviso', (
    tester,
  ) async {
    final salvas = <SistemaDeNotacao>[];
    var falhar = false;
    await tester.pumpWidget(
      _app(
        _pagina(
          salvarSistema: (valor) async {
            if (falhar) throw StateError('disco cheio');
            salvas.add(valor);
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    await _tocar(tester, 'montarRepertorio');
    await _tocar(tester, 'notacao-latin');
    expect(salvas, <SistemaDeNotacao>[SistemaDeNotacao.latin]);

    falhar = true;
    await _tocar(tester, 'notacao-nashville');
    final grupo = tester.widget<RadioGroup<SistemaDeNotacao>>(
      find.byType(RadioGroup<SistemaDeNotacao>),
    );
    expect(grupo.groupValue, SistemaDeNotacao.latin);
    await esperarDetalheDoErro(tester, 'disco cheio');
  });

  testWidgets('as quatro respostas cabem em 375×667 nos três idiomas', (
    tester,
  ) async {
    tester.view
      ..physicalSize = const Size(375, 667)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    for (final idioma in <String>['pt', 'en', 'es']) {
      await tester.pumpWidget(_app(_pagina(), locale: Locale(idioma)));
      await tester.pumpAndSettle();
      final rolagem = tester.state<ScrollableState>(find.byType(Scrollable));
      expect(rolagem.position.maxScrollExtent, 0, reason: idioma);
      for (final resposta in VeioPara.values) {
        expect(_chave(resposta.name).hitTestable(), findsOneWidget);
      }
    }
  });

  testWidgets('cabe com a letra em 200%', (tester) async {
    tester.view
      ..physicalSize = const Size(360, 667)
      ..devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(_app(_pagina()));
    await tester.pumpAndSettle();
    await tester.ensureVisible(_chave('montarRepertorio'));
    await tester.pumpAndSettle();
    await _tocar(tester, 'montarRepertorio');
    expect(tester.takeException(), isNull);
  });

  group('declaração de licença, junto da primeira importação', () {
    late Directory temp;
    setUp(() => temp = Directory.systemTemp.createTempSync('kentron-licenca'));
    tearDown(() => temp.deleteSync(recursive: true));

    Widget lista(ValueChanged<OrigemDaMusica> aoEscolher) => _app(
      Scaffold(
        body: SingleChildScrollView(
          child: ListaDeOrigens(
            key: UniqueKey(),
            raiz: temp.path,
            aoEscolher: aoEscolher,
          ),
        ),
      ),
    );

    testWidgets('é uma caixa, grava e some da vez seguinte', (tester) async {
      await tester.pumpWidget(lista((_) {}));
      final caixa = find.byKey(const Key('origem-licenca'));
      await tester.tap(caixa);
      await tester.pumpAndSettle();
      expect(tester.widget<CheckboxListTile>(caixa).value, isTrue);
      expect(licencaJaDeclarada(raiz: temp.path), isTrue);

      await tester.pumpWidget(lista((_) {}));
      expect(caixa, findsNothing);
    });

    testWidgets('não impede trazer a música', (tester) async {
      OrigemDaMusica? origem;
      await tester.pumpWidget(lista((o) => origem = o));
      await tester.tap(find.byKey(const Key('origem-audio')));
      expect(origem, OrigemDaMusica.audio);
    });
  });

  group('persistência no ajustes.json', () {
    late Directory temp;

    setUp(() async {
      temp = await Directory.systemTemp.createTemp('kentron-primeiro-uso');
    });

    tearDown(() async {
      if (temp.existsSync()) await temp.delete(recursive: true);
    });

    test('concluir e declarar licença preservam as outras chaves', () async {
      final arquivo = File('${temp.path}/ajustes.json');
      await arquivo.writeAsString(
        jsonEncode(<String, Object>{'idioma': 'pt', 'estudo_visao': 'teclado'}),
      );

      expect(await carregarOnboardingConcluido(raiz: temp.path), isFalse);
      expect(licencaJaDeclarada(raiz: temp.path), isFalse);

      await concluirOnboarding(raiz: temp.path);
      salvarLicencaDeclarada(true, raiz: temp.path);

      expect(await carregarOnboardingConcluido(raiz: temp.path), isTrue);
      expect(licencaJaDeclarada(raiz: temp.path), isTrue);
      final lido = jsonDecode(await arquivo.readAsString());
      expect(lido, isA<Map<String, dynamic>>());
      expect((lido as Map<String, dynamic>)['idioma'], 'pt');
      expect(lido['estudo_visao'], 'teclado');
      expect(lido[chaveOnboardingConcluido], isTrue);
      expect(lido[chaveLicencaDeclarada], isTrue);
    });

    test('ajustes ausente ou corrompido devolve o padrão', () async {
      expect(await carregarOnboardingConcluido(raiz: temp.path), isFalse);
      await File('${temp.path}/ajustes.json').writeAsString('{não é json');
      expect(await carregarOnboardingConcluido(raiz: temp.path), isFalse);
      expect(licencaJaDeclarada(raiz: temp.path), isFalse);
    });
  });

  group('deveMostrarOnboarding', () {
    Future<bool> decidir({
      required bool concluido,
      required List<SongSummary> musicas,
      bool falharLista = false,
    }) => deveMostrarOnboarding(
      raiz: '/tmp/x',
      diretorioBase: '/tmp/y',
      carregarConcluido: ({String? raiz}) async => concluido,
      listar: ({required String baseDir}) async {
        if (falharLista) throw StateError('sem disco');
        return musicas;
      },
    );

    test('primeiro uso (não concluído e biblioteca vazia) abre', () async {
      expect(
        await decidir(concluido: false, musicas: const <SongSummary>[]),
        isTrue,
      );
    });

    test('concluído ou com acervo não reabre', () async {
      expect(
        await decidir(concluido: true, musicas: const <SongSummary>[]),
        isFalse,
      );
      expect(
        await decidir(
          concluido: false,
          musicas: <SongSummary>[obraDeTeste('a', 'A')],
        ),
        isFalse,
      );
    });

    test('falha ao listar não bloqueia a entrada', () async {
      expect(
        await decidir(
          concluido: false,
          musicas: const <SongSummary>[],
          falharLista: true,
        ),
        isFalse,
      );
    });
  });
}
