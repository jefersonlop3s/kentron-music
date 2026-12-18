//! F5.1: a caixa de cifras da âncora em disco — retrato JSON, leitura
//! defensiva e ida-e-volta do arquivo.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/stage/caixa_da_banda_em_disco.dart';
import 'package:kentron_app/src/stage/cifras_da_banda.dart';

void main() {
  group('CaixaDeCifras JSON (F5.1)', () {
    test('ida e volta preserva id, numeração, conteúdo, hash e pai', () {
      final entrada = CaixaDeCifras();
      final r = entrada.guardar(
        autor: 'chave-a',
        tipo: TipoDeEnvio.obra,
        id: 'santo',
        conteudo: '[C]Santo\n',
        hash: 'a' * 64,
        pai: 'b' * 64,
      );
      expect(r.ok, isTrue);
      final json = jsonDecode(jsonEncode(entrada.paraJson()));
      final volta = CaixaDeCifras.deJson(
        Map<String, Object?>.from(json as Map),
      );
      expect(volta, isNotNull);
      expect(volta!.id, entrada.id);
      expect(volta.ultimo, entrada.ultimo);
      expect(volta.entradas, 1);
      final item = volta.desde(0).single;
      expect(item.id, 'santo');
      expect(item.conteudo, '[C]Santo\n');
      expect(item.hash, 'a' * 64);
      expect(item.pai, 'b' * 64);
    });

    test('JSON corrompido devolve null em vez de lançar', () {
      for (final bruto in <Object?>[
        <String, Object?>{},
        <String, Object?>{'v': 2, 'id': 'x', 'itens': <Object?>[]},
        <String, Object?>{'v': 1, 'id': '', 'itens': <Object?>[]},
        <String, Object?>{'v': 1, 'id': 'x', 'itens': 'não é lista'},
        <String, Object?>{
          'v': 1,
          'id': 'x',
          'itens': <Object?>['não é mapa'],
        },
        <String, Object?>{
          'v': 1,
          'id': 'x',
          'itens': <Object?>[
            <String, Object?>{
              'n': 1,
              'tipo': 1,
              'id': 'santo',
              'autor': 'a',
              'em': 1,
              'cho': '[C]Santo',
            },
            <String, Object?>{
              'n': 1,
              'tipo': 1,
              'id': 'santo',
              'autor': 'b',
              'em': 2,
              'cho': '[D]Santo',
            },
          ],
        },
      ]) {
        expect(
          CaixaDeCifras.deJson(Map<String, Object?>.from(bruto! as Map)),
          isNull,
          reason: 'forma inválida: $bruto',
        );
      }
    });
  });

  group('arquivo em disco (F5.1)', () {
    late Directory raiz;
    setUp(() async {
      raiz = await Directory.systemTemp.createTemp('caixa-da-banda-');
    });
    tearDown(() async {
      await raiz.delete(recursive: true);
    });

    test('ausente devolve null; gravada, volta com o mesmo conteúdo', () {
      final caminho = '${raiz.path}/sub/.banda_caixa.json';
      expect(carregarCaixaDeCifrasDoDisco(caminho), isNull);

      final caixa = CaixaDeCifras();
      caixa.guardar(
        autor: 'a',
        tipo: TipoDeEnvio.obra,
        id: 'santo',
        conteudo: '[C]Santo\n',
      );
      expect(gravarCaixaDeCifrasNoDisco(caminho, caixa), isTrue);
      final lida = carregarCaixaDeCifrasDoDisco(caminho);
      expect(lida, isNotNull);
      expect(lida!.id, caixa.id);
      expect(lida.ultimo, caixa.ultimo);
      expect(lida.desde(0).single.conteudo, '[C]Santo\n');
    });

    test('arquivo corrompido/truncado devolve null e não derruba', () {
      final caminho = '${raiz.path}/.banda_caixa.json';
      File(caminho).writeAsStringSync('{isto não é json');
      expect(carregarCaixaDeCifrasDoDisco(caminho), isNull);
      File(caminho).writeAsStringSync('{"v":1,"id":"x","itens":[]}');
      final lida = carregarCaixaDeCifrasDoDisco(caminho);
      expect(lida, isNotNull);
      expect(lida!.entradas, 0);
    });
  });
}
