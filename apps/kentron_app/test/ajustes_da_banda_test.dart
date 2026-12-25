//! A opção "aceitar sozinha a atualização da banda" (ADR-0040, fatia 4, ponto 5):
//! desligada por padrão, gravada no `ajustes.json` sem apagar as outras chaves, e
//! mostrada em Ajustes. Nenhum teste toca a pasta real do usuário.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/main.dart';
import 'package:kentron_app/src/stage/aceitar_da_banda.dart';
import 'package:kentron_app/src/stage/ajustes_page.dart';
import 'package:kentron_app/src/stage/idioma.dart';
import 'package:kentron_app/src/stage/sistemas_de_notacao.dart';
import 'package:material_ui/material_ui.dart';

import 'apoio_de_erro.dart';

void main() {
  group('o arquivo de ajustes', () {
    late Directory raiz;

    setUp(() async {
      raiz = await Directory.systemTemp.createTemp('ajustes-banda-');
    });

    tearDown(() async {
      await raiz.delete(recursive: true);
    });

    test('sem arquivo, a opção está desligada', () async {
      expect(await carregarAceitaAtualizacao(raiz: raiz.path), isFalse);
    });

    test('ligar grava e o que foi gravado volta', () async {
      await salvarAceitaAtualizacao(true, raiz: raiz.path);
      expect(await carregarAceitaAtualizacao(raiz: raiz.path), isTrue);
      await salvarAceitaAtualizacao(false, raiz: raiz.path);
      expect(await carregarAceitaAtualizacao(raiz: raiz.path), isFalse);
    });

    test('trocar o idioma não apaga a opção da banda nem as outras', () async {
      await salvarSistema(SistemaDeNotacao.latin, raiz: raiz.path);
      await salvarAceitaAtualizacao(true, raiz: raiz.path);

      await salvarIdioma(const Locale('es'), raiz: raiz.path);

      expect(await carregarAceitaAtualizacao(raiz: raiz.path), isTrue);
      expect(await carregarSistema(raiz: raiz.path), SistemaDeNotacao.latin);
      expect(await carregarIdioma(raiz: raiz.path), const Locale('es'));

      // Voltar a seguir o sistema tira só o idioma.
      await salvarIdioma(null, raiz: raiz.path);
      expect(await carregarIdioma(raiz: raiz.path), isNull);
      expect(await carregarAceitaAtualizacao(raiz: raiz.path), isTrue);
      expect(await carregarSistema(raiz: raiz.path), SistemaDeNotacao.latin);
    });

    test('as outras chaves do arquivo ficam como estavam', () async {
      await salvarIdioma(const Locale('pt'), raiz: raiz.path);
      await salvarSistema(SistemaDeNotacao.latin, raiz: raiz.path);

      await salvarAceitaAtualizacao(true, raiz: raiz.path);

      final json =
          jsonDecode(arquivoDeAjustes(raiz: raiz.path).readAsStringSync())
              as Map<String, dynamic>;
      expect(json['idioma'], 'pt');
      expect(json['sistema'], SistemaDeNotacao.latin.chave);
      expect(json[chaveDeAceitarAtualizacao], true);
    });

    test(
      'arquivo ilegível ou com o tipo errado: na dúvida, desligada',
      () async {
        final arquivo = arquivoDeAjustes(raiz: raiz.path);
        arquivo.parent.createSync(recursive: true);
        arquivo.writeAsStringSync('isto não é json');
        expect(await carregarAceitaAtualizacao(raiz: raiz.path), isFalse);

        arquivo.writeAsStringSync('{"$chaveDeAceitarAtualizacao": "sim"}');
        expect(await carregarAceitaAtualizacao(raiz: raiz.path), isFalse);

        arquivo.writeAsStringSync('[true]');
        expect(await carregarAceitaAtualizacao(raiz: raiz.path), isFalse);
      },
    );

    test('um arquivo corrompido não impede de gravar a opção', () async {
      final arquivo = arquivoDeAjustes(raiz: raiz.path);
      arquivo.parent.createSync(recursive: true);
      arquivo.writeAsStringSync('{ quebrado');
      await salvarAceitaAtualizacao(true, raiz: raiz.path);
      expect(await carregarAceitaAtualizacao(raiz: raiz.path), isTrue);
    });
  });

  group('a tela de Ajustes', () {
    Future<void> montar(
      WidgetTester tester, {
      Future<bool> Function()? carregar,
      Future<void> Function(bool)? salvar,
    }) async {
      tester.view.physicalSize = const Size(800, 3000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final raiz = Directory.systemTemp.createTempSync('kentron-ajustes-');
      addTearDown(() => raiz.deleteSync(recursive: true));
      await tester.pumpWidget(
        KentronApp(
          locale: const Locale('pt'),
          home: AjustesPage(
            raiz: raiz.path,
            carregarSistemaDeNotacao: () async => SistemaDeNotacao.common,
            salvarSistemaDeNotacao: (_) async {},
            carregarAceitaAtualizacaoDaBanda: carregar ?? () async => false,
            salvarAceitaAtualizacaoDaBanda: salvar ?? (_) async {},
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    const chave = Key('ajustes-banda-aceita-atualizacao');

    bool ligado(WidgetTester tester) =>
        tester.widget<SwitchListTile>(find.byKey(chave)).value;

    testWidgets('começa desligada e diz o que faz', (tester) async {
      await montar(tester);
      expect(find.text('Cifras da banda'), findsOneWidget);
      expect(find.text('Aceitar sozinha a atualização da banda'), findsOne);
      expect(ligado(tester), isFalse);
      expect(
        find.textContaining('A que não parte da sua sempre pergunta'),
        findsOne,
      );
    });

    testWidgets('mostra o que está gravado', (tester) async {
      await montar(tester, carregar: () async => true);
      expect(ligado(tester), isTrue);
    });

    testWidgets('um toque liga e grava; outro desliga e grava', (tester) async {
      final gravados = <bool>[];
      await montar(tester, salvar: (v) async => gravados.add(v));

      await tester.tap(find.byKey(chave));
      await tester.pumpAndSettle();
      expect(ligado(tester), isTrue);

      await tester.tap(find.byKey(chave));
      await tester.pumpAndSettle();
      expect(ligado(tester), isFalse);
      expect(gravados, <bool>[true, false]);
    });

    testWidgets('se não grava, a tela diz e o interruptor volta', (
      tester,
    ) async {
      await montar(
        tester,
        salvar: (_) async => throw StateError('disco cheio'),
      );

      await tester.tap(find.byKey(chave));
      await tester.pumpAndSettle();

      expect(
        find.textContaining('Não foi possível guardar esta opção'),
        findsOne,
      );
      await esperarDetalheDoErro(tester, 'disco cheio');
      expect(ligado(tester), isFalse, reason: 'não finge que ligou');
    });

    testWidgets('se a leitura falha, a tela abre com a opção desligada', (
      tester,
    ) async {
      await montar(tester, carregar: () async => throw StateError('ilegível'));
      expect(ligado(tester), isFalse);
    });
  });
}
