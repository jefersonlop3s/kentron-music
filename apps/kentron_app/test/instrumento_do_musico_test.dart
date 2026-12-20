import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/stage/instrumento_do_musico.dart';

void main() {
  test('grava o Seu instrumento preservando as outras chaves dos ajustes', () {
    final raiz = Directory.systemTemp.createTempSync('kentron-instrumento-');
    addTearDown(() => raiz.deleteSync(recursive: true));
    final arquivo = File('${raiz.path}/ajustes.json')
      ..writeAsStringSync(
        jsonEncode(<String, Object?>{'idioma': 'en', 'estudo_capo': 2}),
      );

    salvarInstrumentoDoMusico(
      InstrumentoDoMusico.contrabaixo,
      raiz: raiz.path,
    );

    expect(
      carregarInstrumentoDoMusico(raiz: raiz.path),
      InstrumentoDoMusico.contrabaixo,
    );
    final json = jsonDecode(arquivo.readAsStringSync()) as Map<String, dynamic>;
    expect(json['idioma'], 'en');
    expect(json['estudo_capo'], 2);
    expect(json[chaveInstrumentoDoMusico], 'contrabaixo');
  });

  test('arquivo ausente, corrompido ou id desconhecido devolve null', () {
    final raiz = Directory.systemTemp.createTempSync('kentron-instrumento-');
    addTearDown(() => raiz.deleteSync(recursive: true));
    expect(carregarInstrumentoDoMusico(raiz: raiz.path), isNull);
    File('${raiz.path}/ajustes.json').writeAsStringSync('{quebrado');
    expect(carregarInstrumentoDoMusico(raiz: raiz.path), isNull);
    File(
      '${raiz.path}/ajustes.json',
    ).writeAsStringSync(jsonEncode(<String, Object?>{'instrumento_do_musico': 'x'}));
    expect(carregarInstrumentoDoMusico(raiz: raiz.path), isNull);
  });
}
