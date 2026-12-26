//! O registro local do par "o que o motor mostrou × o que o músico escolheu" para o
//! compasso: desligado por padrão, só neste aparelho, sem identificar o arquivo,
//! sem repetir a mesma decisão, apagável. Nenhum teste toca a pasta real do usuário.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/main.dart';
import 'package:kentron_app/src/rust/bridge.dart' show CompassoResumo;
import 'package:kentron_app/src/stage/ajustes_page.dart';
import 'package:kentron_app/src/stage/idioma.dart';
import 'package:kentron_app/src/stage/registro_de_compasso.dart';
import 'package:kentron_app/src/stage/sistemas_de_notacao.dart';
import 'package:material_ui/material_ui.dart';

const CompassoResumo _empate = CompassoResumo(
  batidas: 0,
  compassoS: 1.9,
  confiavel: false,
  alternativas: <String>['3/4', '6/8'],
  margem: 0.031,
  confianca: 0.42,
  margemDobra: 0.017,
  inicioS: 1.5,
);

const String _hash =
    'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';

void main() {
  group('o registro das escolhas de compasso', () {
    late Directory raiz;

    setUp(() async {
      raiz = await Directory.systemTemp.createTemp('registro-compasso-');
    });

    tearDown(() async {
      await raiz.delete(recursive: true);
    });

    Future<bool> registrar({
      String audio = _hash,
      String escolha = '6/8',
      bool viu = true,
      DateTime? agora,
    }) => registrarEscolhaDeCompasso(
      audio: audio,
      motor: _empate,
      escolha: escolha,
      viuOMotor: viu,
      raiz: raiz.path,
      agora: agora ?? DateTime.utc(2026, 12, 19, 12),
    );

    List<Map<String, dynamic>> linhas() {
      final arquivo = arquivoDoRegistroDeCompasso(raiz: raiz.path);
      if (!arquivo.existsSync()) return <Map<String, dynamic>>[];
      return arquivo
          .readAsLinesSync()
          .where((l) => l.trim().isNotEmpty)
          .map((l) => jsonDecode(l) as Map<String, dynamic>)
          .toList();
    }

    test('vem desligado: sem a opção ligada, nada é gravado', () async {
      expect(await carregarRegistroDeCompasso(raiz: raiz.path), isFalse);

      expect(await registrar(), isFalse);

      expect(
        arquivoDoRegistroDeCompasso(raiz: raiz.path).existsSync(),
        isFalse,
      );
    });

    test('ligado, grava uma linha com o que o motor disse e o que foi '
        'escolhido', () async {
      await salvarRegistroDeCompasso(true, raiz: raiz.path);

      expect(await registrar(), isTrue);

      final l = linhas().single;
      expect(l['v'], versaoDoRegistroDeCompasso);
      expect(l['em'], '2026-12-19T12:00:00.000Z');
      expect(l['audio'], _hash);
      expect(l['escolha'], '6/8');
      expect(l['viu_o_motor'], isTrue);
      final motor = l['motor'] as Map<String, dynamic>;
      expect(motor['batidas'], 0);
      expect(motor['nome'], isNull);
      expect(motor['alternativas'], <String>['3/4', '6/8']);
      expect(motor['confiavel'], isFalse);
      // A margem numérica é o que a calibração precisa e o `confiavel` esconde.
      expect(motor['margem'], closeTo(0.031, 1e-6));
      expect(motor['confianca'], closeTo(0.42, 1e-6));
      expect(motor['margem_dobra'], closeTo(0.017, 1e-6));
      expect(motor['nivel_ambiguo'], isNull);
    });

    test('a linha diz se o músico escolheu antes de ver o motor', () async {
      await salvarRegistroDeCompasso(true, raiz: raiz.path);

      await registrar(escolha: '6/8', viu: false);
      await registrar(escolha: '3/4', viu: true);

      expect(linhas().map((l) => l['viu_o_motor']), <bool>[false, true]);
    });

    test('a linha não identifica o arquivo: só o hash do áudio', () async {
      await salvarRegistroDeCompasso(true, raiz: raiz.path);
      await registrar();

      final l = linhas().single;
      expect(l.keys.toSet(), <String>{
        'v',
        'em',
        'audio',
        'escolha',
        'viu_o_motor',
        'motor',
      });
      final texto = arquivoDoRegistroDeCompasso(
        raiz: raiz.path,
      ).readAsStringSync();
      expect(texto, isNot(contains(raiz.path)), reason: 'nenhum caminho');
      expect(texto, isNot(contains('/tmp')));
      expect(texto, isNot(contains('.wav')));
    });

    test('a mesma decisão logo em seguida não repete a linha', () async {
      await salvarRegistroDeCompasso(true, raiz: raiz.path);

      expect(await registrar(), isTrue);
      expect(await registrar(), isFalse);
      expect(linhas(), hasLength(1));
    });

    test(
      'mudar a escolha, o caminho (viu ou não) ou a música acrescenta',
      () async {
        await salvarRegistroDeCompasso(true, raiz: raiz.path);

        expect(await registrar(escolha: '6/8'), isTrue);
        expect(await registrar(escolha: '3/4'), isTrue);
        expect(await registrar(escolha: '3/4', viu: false), isTrue);
        expect(
          await registrar(escolha: '3/4', viu: false, audio: 'b' * 64),
          isTrue,
        );
        // Voltar à primeira é uma decisão nova, não um toque repetido.
        expect(await registrar(escolha: '6/8', audio: 'b' * 64), isTrue);

        expect(linhas().map((l) => l['escolha']), <String>[
          '6/8',
          '3/4',
          '3/4',
          '3/4',
          '6/8',
        ]);
      },
    );

    test('sem escolha ou sem hash do áudio, não há o que registrar', () async {
      await salvarRegistroDeCompasso(true, raiz: raiz.path);

      expect(await registrar(escolha: ''), isFalse);
      expect(await registrar(audio: ''), isFalse);
      expect(linhas(), isEmpty);
    });

    test('desligar vale na hora', () async {
      await salvarRegistroDeCompasso(true, raiz: raiz.path);
      expect(await registrar(escolha: '6/8'), isTrue);

      await salvarRegistroDeCompasso(false, raiz: raiz.path);
      expect(await registrar(escolha: '3/4'), isFalse);

      expect(linhas(), hasLength(1));
    });

    test('a última linha ilegível não impede a próxima', () async {
      await salvarRegistroDeCompasso(true, raiz: raiz.path);
      final arquivo = arquivoDoRegistroDeCompasso(raiz: raiz.path)
        ..parent.createSync(recursive: true)
        ..writeAsStringSync('{ quebrado\n');

      expect(await registrar(), isTrue);

      expect(arquivo.readAsLinesSync(), hasLength(2));
    });

    test('se o disco falha, devolve false em vez de estourar', () async {
      await salvarRegistroDeCompasso(true, raiz: raiz.path);
      // `feedback` é um ARQUIVO: criar a pasta falha.
      File('${raiz.path}/feedback').writeAsStringSync('não sou uma pasta');

      expect(await registrar(), isFalse);
    });

    test('a opção grava sem apagar as outras chaves do ajustes.json', () async {
      await salvarIdioma(const Locale('en'), raiz: raiz.path);
      await salvarSistema(SistemaDeNotacao.latin, raiz: raiz.path);

      await salvarRegistroDeCompasso(true, raiz: raiz.path);

      expect(await carregarRegistroDeCompasso(raiz: raiz.path), isTrue);
      expect(await carregarIdioma(raiz: raiz.path), const Locale('en'));
      expect(await carregarSistema(raiz: raiz.path), SistemaDeNotacao.latin);
    });

    test('um ajustes.json que não diz "true" deixa desligado', () async {
      File('${raiz.path}/ajustes.json').writeAsStringSync(
        jsonEncode(<String, Object?>{chaveDoRegistroDeCompasso: 'sim'}),
      );
      expect(await carregarRegistroDeCompasso(raiz: raiz.path), isFalse);

      File('${raiz.path}/ajustes.json').writeAsStringSync('{ quebrado');
      expect(await carregarRegistroDeCompasso(raiz: raiz.path), isFalse);
    });

    test('conta e apaga: devolve o que havia, some o arquivo, a opção '
        'continua', () async {
      await salvarRegistroDeCompasso(true, raiz: raiz.path);
      await registrar(escolha: '6/8');
      await registrar(escolha: '3/4');
      expect(await contarEscolhasDeCompasso(raiz: raiz.path), 2);

      expect(
        await apagarEscolhasDeCompasso(raiz: raiz.path),
        contains(_hash),
        reason: 'devolve o que havia, para o “Desfazer”',
      );

      expect(await contarEscolhasDeCompasso(raiz: raiz.path), 0);
      expect(
        arquivoDoRegistroDeCompasso(raiz: raiz.path).existsSync(),
        isFalse,
      );
      expect(await carregarRegistroDeCompasso(raiz: raiz.path), isTrue);
      expect(await apagarEscolhasDeCompasso(raiz: raiz.path), isEmpty);
    });

    test('o arquivo mora fora da biblioteca, então o Backup não o leva', () {
      final registro = arquivoDoRegistroDeCompasso(raiz: raiz.path).path;
      expect(registro, startsWith(raiz.path));
      expect(registro, isNot(startsWith('${raiz.path}/library')));
    });
  });

  group('a tela de Ajustes e o registro', () {
    late Directory raiz;

    setUp(() async {
      raiz = Directory.systemTemp.createTempSync('registro-ajustes-');
    });

    tearDown(() async {
      await raiz.delete(recursive: true);
    });

    Future<void> montar(WidgetTester tester) async {
      tester.view.physicalSize = const Size(800, 3000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        KentronApp(
          locale: const Locale('pt'),
          home: AjustesPage(
            raiz: raiz.path,
            carregarSistemaDeNotacao: () async => SistemaDeNotacao.common,
            salvarSistemaDeNotacao: (_) async {},
            carregarAceitaAtualizacaoDaBanda: () async => false,
            salvarAceitaAtualizacaoDaBanda: (_) async {},
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    const chave = Key('ajustes-compasso-registrar');
    bool ligado(WidgetTester tester) =>
        tester.widget<SwitchListTile>(find.byKey(chave)).value;

    testWidgets('começa desligada, diz o que faz e não há nada a apagar', (
      tester,
    ) async {
      await montar(tester);

      expect(find.text('Guardar minhas escolhas de compasso'), findsOneWidget);
      expect(find.textContaining('só neste aparelho'), findsOneWidget);
      expect(ligado(tester), isFalse);
      expect(find.text('Nenhuma escolha guardada'), findsOneWidget);
      expect(
        tester
            .widget<TextButton>(
              find.byKey(const Key('ajustes-compasso-apagar')),
            )
            .onPressed,
        isNull,
      );
    });

    testWidgets('um toque liga e grava no ajustes.json da raiz', (
      tester,
    ) async {
      await montar(tester);

      await tester.tap(find.byKey(chave));
      await tester.pumpAndSettle();

      expect(ligado(tester), isTrue);
      expect(await carregarRegistroDeCompasso(raiz: raiz.path), isTrue);
    });

    testWidgets('mostra o que está guardado e o botão apaga', (tester) async {
      await salvarRegistroDeCompasso(true, raiz: raiz.path);
      await registrarEscolhaDeCompasso(
        audio: _hash,
        motor: _empate,
        escolha: '6/8',
        viuOMotor: true,
        raiz: raiz.path,
      );
      await registrarEscolhaDeCompasso(
        audio: _hash,
        motor: _empate,
        escolha: '3/4',
        viuOMotor: true,
        raiz: raiz.path,
      );
      await montar(tester);

      expect(ligado(tester), isTrue);
      expect(find.text('2 escolhas guardadas'), findsOneWidget);

      await tester.tap(find.byKey(const Key('ajustes-compasso-apagar')));
      await tester.pumpAndSettle();

      expect(find.text('Nenhuma escolha guardada'), findsOneWidget);
      expect(find.text('Escolhas apagadas.'), findsOneWidget);
      expect(await contarEscolhasDeCompasso(raiz: raiz.path), 0);
      expect(
        ligado(tester),
        isTrue,
        reason: 'apagar o que foi guardado não desliga a opção',
      );

      await tester.tap(find.text('Desfazer'));
      await tester.pumpAndSettle();
      expect(find.text('2 escolhas guardadas'), findsOneWidget);
      expect(await contarEscolhasDeCompasso(raiz: raiz.path), 2);
    });
  });
}
