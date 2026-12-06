import 'dart:io';

import 'package:kentron_app/src/stage/grafia.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory temp;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('kentron-grafia');
  });

  tearDown(() async {
    if (temp.existsSync()) await temp.delete(recursive: true);
  });

  test('sem arquivo, a preferência é bemóis', () async {
    expect(await carregarAcidentes(raiz: temp.path), Acidentes.bemoides);
  });

  test('salvar sustenidos e ler de volta', () async {
    await salvarAcidentes(Acidentes.sustenidos, raiz: temp.path);
    expect(await carregarAcidentes(raiz: temp.path), Acidentes.sustenidos);
  });

  test('salvar preserva as outras chaves do ajuste', () async {
    final arquivo = File('${temp.path}/ajustes.json');
    await arquivo.writeAsString('{"idioma":"pt"}');
    await salvarAcidentes(Acidentes.sustenidos, raiz: temp.path);
    final texto = await arquivo.readAsString();
    expect(texto, contains('"idioma"'));
    expect(await carregarAcidentes(raiz: temp.path), Acidentes.sustenidos);
  });

  test('arquivo corrompido não derruba: cai em bemóis', () async {
    await File('${temp.path}/ajustes.json').writeAsString('{{{');
    expect(await carregarAcidentes(raiz: temp.path), Acidentes.bemoides);
  });
}
