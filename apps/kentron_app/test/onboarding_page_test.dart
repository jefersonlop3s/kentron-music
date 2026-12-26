//! O primeiro uso (ADR-0023): 3 passos reais — importar repertório, criar
//! evento e declarar a licença —, a persistência no `ajustes.json` e a decisão
//! de abrir o onboarding só quando ainda não foi concluído e a biblioteca está
//! vazia.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/main.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/rust/revisoes.dart';
import 'package:kentron_app/src/stage/importar_cifra.dart';
import 'package:kentron_app/src/stage/onboarding_page.dart';
import 'package:kentron_app/src/stage/primeiro_uso.dart';
import 'package:kentron_app/src/stage/sistemas_de_notacao.dart';
import 'package:kentron_app/src/stage/tela_inicial.dart';
import 'package:material_ui/material_ui.dart';

import 'apoio_de_erro.dart';
import 'suporte/leitor_de_cifra_falso.dart';
import 'suporte/resultado_da_cifra.dart';

OnboardingPage _pagina({
  Future<void> Function()? salvarConcluido,
  Future<void> Function(bool)? salvarLicenca,
  Future<bool> Function()? carregarLicencaInicial,
  Future<void> Function(SistemaDeNotacao)? salvarSistema,
  Future<Widget> Function()? destino,
  Future<List<SongSummary>> Function({required String baseDir})? listar,
  Future<ArquivoDeCifraEscolhido?> Function()? escolherArquivo,
  Future<String> Function(String caminho)? lerArquivo,
  Future<String> Function(String texto, {required bool musicXml})? tituloDe,
  Future<ResultadoDaCifra> Function({
    required String baseDir,
    required String id,
    required String chordpro,
    OrigemDaCifra? origem,
  })?
  salvarCifra,
  Widget Function()? abrirImportarAudio,
  Widget Function()? abrirImportarExport,
  Widget Function()? abrirNovoEvento,
}) => OnboardingPage(
  diretorioBase: '/tmp/kentron-onboarding-teste',
  carregarSistemaInicial: () async => SistemaDeNotacao.common,
  carregarLicencaInicial: carregarLicencaInicial ?? () async => false,
  salvarSistemaEscolhido: salvarSistema ?? (_) async {},
  salvarLicenca: salvarLicenca ?? (_) async {},
  salvarConcluido: salvarConcluido ?? () async {},
  construirDestino:
      destino ?? () async => const Scaffold(body: Text('tela depois')),
  listar: listar ?? ({required String baseDir}) async => const <SongSummary>[],
  escolherArquivo: escolherArquivo ?? () async => null,
  lerArquivo: lerArquivo ?? (_) async => '',
  leitor: leitorFalso(),
  tituloDe: tituloDe ?? (_, {required bool musicXml}) async => 'Santo',
  salvarCifra:
      salvarCifra ??
      ({
        required String baseDir,
        required String id,
        required String chordpro,
        OrigemDaCifra? origem,
      }) async => resultadoDaPrimeira(id),
  salvarMusicXml:
      ({
        required String baseDir,
        required String id,
        required String fonte,
      }) async => resultadoDaPrimeira(id),
  abrirImportarAudio: abrirImportarAudio,
  abrirImportarExport: abrirImportarExport,
  abrirNovoEvento: abrirNovoEvento,
);

Widget _app(Widget home, {Locale locale = const Locale('pt')}) =>
    KentronApp(locale: locale, home: home);

void main() {
  testWidgets(
    'percorre os 3 passos, importa, cria evento, declara licença e entra',
    (tester) async {
      var concluiu = 0;
      bool? licencaSalva;
      await tester.pumpWidget(
        _app(
          _pagina(
            salvarConcluido: () async => concluiu++,
            salvarLicenca: (valor) async => licencaSalva = valor,
            destino: () async => const Scaffold(body: Text('tela depois')),
            abrirImportarAudio: () => Scaffold(
              appBar: AppBar(),
              body: const Text('importar audio fake'),
            ),
            abrirNovoEvento: () => Scaffold(
              appBar: AppBar(),
              body: const Text('novo evento fake'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Passo 1 — boas-vindas e notação.
      expect(find.text('Passo 1 de 3'), findsOneWidget);
      expect(
        find.text('Precisão acústica no palco e no estúdio.'),
        findsOneWidget,
      );
      expect(find.text('Começar preparação'), findsOneWidget);

      await tester.tap(find.byKey(const Key('onboarding-primario')));
      await tester.pumpAndSettle();

      // Passo 2 — importar repertório pelos caminhos reais.
      expect(find.text('Passo 2 de 3'), findsOneWidget);
      expect(
        find.text('Traga o seu repertório para o Kentron.'),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const Key('onboarding-importar-audio')));
      await tester.pumpAndSettle();
      expect(find.text('importar audio fake'), findsOneWidget);
      tester.state<NavigatorState>(find.byType(Navigator).first).pop();
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('onboarding-primario')));
      await tester.pumpAndSettle();

      // Passo 3 — criar agenda e declarar a licença.
      expect(find.text('Passo 3 de 3'), findsOneWidget);
      expect(find.text('Prepare o próximo culto.'), findsOneWidget);
      await tester.tap(find.byKey(const Key('onboarding-novo-evento')));
      await tester.pumpAndSettle();
      expect(find.text('novo evento fake'), findsOneWidget);
      tester.state<NavigatorState>(find.byType(Navigator).first).pop();
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('onboarding-licenca')));
      await tester.pumpAndSettle();
      expect(licencaSalva, isTrue);

      await tester.tap(find.byKey(const Key('onboarding-primario')));
      await tester.pumpAndSettle();
      expect(concluiu, 1);
      expect(find.text('tela depois'), findsOneWidget);
    },
  );

  testWidgets('pular no primeiro passo grava a conclusão e segue para o app', (
    tester,
  ) async {
    var concluiu = 0;
    await tester.pumpWidget(
      _app(_pagina(salvarConcluido: () async => concluiu++)),
    );
    await tester.pumpAndSettle();
    expect(find.text('Pular'), findsOneWidget);

    await tester.tap(find.byKey(const Key('onboarding-voltar-ou-pular')));
    await tester.pumpAndSettle();
    expect(concluiu, 1);
    expect(find.text('tela depois'), findsOneWidget);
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

    await tester.tap(
      find.byKey(const ValueKey<String>('onboarding-notacao-latin')),
    );
    await tester.pumpAndSettle();
    expect(salvas, <SistemaDeNotacao>[SistemaDeNotacao.latin]);

    falhar = true;
    await tester.tap(
      find.byKey(const ValueKey<String>('onboarding-notacao-german')),
    );
    await tester.pumpAndSettle();
    final grupo = tester.widget<RadioGroup<SistemaDeNotacao>>(
      find.byType(RadioGroup<SistemaDeNotacao>),
    );
    expect(grupo.groupValue, SistemaDeNotacao.latin);
    await esperarDetalheDoErro(tester, 'disco cheio');
  });

  testWidgets('importar cifra de arquivo usa o caminho único e o id único', (
    tester,
  ) async {
    final salvas = <({String id, OrigemDaCifra? origem})>[];
    await tester.pumpWidget(
      _app(
        _pagina(
          listar: ({required String baseDir}) async => <SongSummary>[
            obraDeTeste('santo', 'Santo'),
          ],
          escolherArquivo: () async =>
              (caminho: '/tmp/santo.cho', nome: 'santo.cho'),
          lerArquivo: (_) async => '{title: Santo}\n[C]Santo\n',
          tituloDe: (_, {required bool musicXml}) async => 'Santo',
          salvarCifra:
              ({
                required String baseDir,
                required String id,
                required String chordpro,
                OrigemDaCifra? origem,
              }) async {
                salvas.add((id: id, origem: origem));
                return resultadoDaPrimeira(id);
              },
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('onboarding-primario')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('onboarding-importar-cifra')));
    await tester.pumpAndSettle();

    expect(salvas, hasLength(1));
    expect(salvas.single.id, 'santo-2');
    expect(salvas.single.origem, OrigemDaCifra.arquivo);
    expect(find.text('Santo importada.'), findsOneWidget);
  });

  testWidgets('abre o importador do export .xlsx no passo de importar', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        _pagina(
          abrirImportarExport: () => Scaffold(
            appBar: AppBar(),
            body: const Text('importar export fake'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('onboarding-primario')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('onboarding-importar-export')));
    await tester.pumpAndSettle();
    expect(find.text('importar export fake'), findsOneWidget);
  });

  testWidgets('o onboarding fala os três idiomas', (tester) async {
    const casos = <String, String>{
      'pt': 'Precisão acústica no palco e no estúdio.',
      'en': 'Acoustic precision on stage and in the studio.',
      'es': 'Precisión acústica en el escenario y en el estudio.',
    };
    for (final caso in casos.entries) {
      await tester.pumpWidget(_app(_pagina(), locale: Locale(caso.key)));
      await tester.pumpAndSettle();
      expect(find.text(caso.value), findsOneWidget, reason: caso.key);
    }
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
      expect(await carregarLicencaDeclarada(raiz: temp.path), isFalse);

      await concluirOnboarding(raiz: temp.path);
      await salvarLicencaDeclarada(true, raiz: temp.path);

      expect(await carregarOnboardingConcluido(raiz: temp.path), isTrue);
      expect(await carregarLicencaDeclarada(raiz: temp.path), isTrue);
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
      expect(await carregarLicencaDeclarada(raiz: temp.path), isFalse);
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
