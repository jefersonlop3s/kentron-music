//! Os quatro sistemas de notação: conversão de exibição, sem tocar na cifra.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/stage/sistemas_de_notacao.dart';

void main() {
  test('Common fica como está', () {
    expect(nomeDoAcorde('C#m7', SistemaDeNotacao.common), 'C#m7');
  });

  test('Latino troca a letra e mantém qualidade e acidente', () {
    expect(nomeDoAcorde('C', SistemaDeNotacao.latin), 'Dó');
    expect(nomeDoAcorde('F#m7', SistemaDeNotacao.latin), 'Fá#m7');
    expect(nomeDoAcorde('Bb', SistemaDeNotacao.latin), 'Sib');
  });

  test('Alemão: Si natural vira H e Si bemol vira B', () {
    expect(nomeDoAcorde('B', SistemaDeNotacao.german), 'H');
    expect(nomeDoAcorde('Bb', SistemaDeNotacao.german), 'B');
    expect(nomeDoAcorde('Bm7', SistemaDeNotacao.german), 'Hm7');
    expect(nomeDoAcorde('C', SistemaDeNotacao.german), 'C');
  });

  test('Nashville usa o tom da obra', () {
    expect(nomeDoAcorde('C', SistemaDeNotacao.nashville, tom: 'C'), '1');
    expect(nomeDoAcorde('F', SistemaDeNotacao.nashville, tom: 'C'), '4');
    expect(nomeDoAcorde('G7', SistemaDeNotacao.nashville, tom: 'C'), '57');
    expect(nomeDoAcorde('F#m', SistemaDeNotacao.nashville, tom: 'D'), '3m');
  });

  test('Nashville sem tom não inventa: devolve o nome original', () {
    expect(nomeDoAcorde('C', SistemaDeNotacao.nashville), 'C');
  });

  test('o baixo também é convertido', () {
    expect(nomeDoAcorde('C/E', SistemaDeNotacao.latin), 'Dó/Mi');
    expect(nomeDoAcorde('G/B', SistemaDeNotacao.nashville, tom: 'C'), '5/7');
  });

  test('texto que não é acorde volta como veio', () {
    expect(nomeDoAcorde('(instrumental)', SistemaDeNotacao.latin), '(instrumental)');
  });

  test('grava e lê preservando as outras chaves', () async {
    final raiz = await Directory.systemTemp.createTemp('kentron-sistema');
    addTearDown(() => raiz.delete(recursive: true));
    await File('${raiz.path}/ajustes.json').writeAsString('{"idioma":"pt"}');
    await salvarSistema(SistemaDeNotacao.german, raiz: raiz.path);
    expect(await carregarSistema(raiz: raiz.path), SistemaDeNotacao.german);
    final json = await File('${raiz.path}/ajustes.json').readAsString();
    expect(json, contains('"idioma"'), reason: 'idioma preservado');
  });
}
