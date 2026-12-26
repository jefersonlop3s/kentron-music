import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/stage/ajuste_local.dart';
import 'package:kentron_app/src/stage/ultimas_abertas.dart';

void main() {
  late Directory raiz;
  setUp(() => raiz = Directory.systemTemp.createTempSync('kentron-abertas'));
  tearDown(() => raiz.deleteSync(recursive: true));

  test('continuam depois de fechar, sem repetir, com onde parou', () {
    gravarAjuste('idioma', 'es', raiz: raiz.path);
    UltimasAbertas(raiz: raiz.path)
      ..abriu('a', quando: DateTime(2026, 12, 1))
      ..abriu('b', quando: DateTime(2026, 12, 2))
      ..abriu(
        'a',
        quando: DateTime(2026, 12, 3),
        estudoEm: const Duration(minutes: 1, seconds: 12),
      );
    final lidas = UltimasAbertas(raiz: raiz.path).lista;
    expect(lidas.map((a) => a.id), <String>['a', 'b']);
    expect(lidas.first.estudoEm, const Duration(seconds: 72));
    expect(lidas.first.quando, DateTime(2026, 12, 3));
    expect(lidas.last.estudoEm, isNull);
    expect(lerAjuste('idioma', raiz: raiz.path), 'es');
  });

  test('guarda só as últimas dez', () {
    final abertas = UltimasAbertas(raiz: raiz.path);
    for (var i = 0; i < 14; i++) {
      abertas.abriu('m$i');
    }
    expect(abertas.lista, hasLength(10));
    expect(abertas.lista.first.id, 'm13');
  });

  test('registro estragado vira lista vazia', () {
    gravarAjuste('ultimas_abertas', <Object?>[
      3,
      <String, Object?>{'id': 'a'},
    ], raiz: raiz.path);
    expect(UltimasAbertas(raiz: raiz.path).lista, isEmpty);
  });

  test('sem raiz, não grava em lugar nenhum', () {
    UltimasAbertas().abriu('a');
    expect(UltimasAbertas().lista, isEmpty);
  });
}
