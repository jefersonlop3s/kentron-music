import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/stage/preferencias_da_partitura.dart';

void main() {
  late Directory raiz;
  setUp(() {
    raiz = Directory.systemTemp.createTempSync('kentron-prefs-partitura-');
  });
  tearDown(() {
    if (raiz.existsSync()) raiz.deleteSync(recursive: true);
  });

  File arquivo() => File('${raiz.path}/ajustes.json');

  test('sem arquivo devolve 1×', () {
    expect(carregarVelocidadeDaPartitura(raiz: raiz.path), 1.0);
  });

  test('grava e lê a velocidade preservando as outras chaves', () {
    arquivo().writeAsStringSync(
      jsonEncode(<String, Object?>{'idioma': 'pt', 'estudo_visao': 'teclado'}),
    );
    salvarVelocidadeDaPartitura(0.75, raiz: raiz.path);

    expect(carregarVelocidadeDaPartitura(raiz: raiz.path), 0.75);
    final json =
        jsonDecode(arquivo().readAsStringSync()) as Map<String, dynamic>;
    expect(json['idioma'], 'pt');
    expect(json['estudo_visao'], 'teclado');
    expect(json[chaveVelocidadeDaPartitura], 0.75);
  });

  test('valores inválidos caem em 1× e o válido sobrevive', () {
    arquivo().writeAsStringSync(
      jsonEncode(<String, Object?>{chaveVelocidadeDaPartitura: 3.0}),
    );
    expect(carregarVelocidadeDaPartitura(raiz: raiz.path), 1.0);

    arquivo().writeAsStringSync(
      jsonEncode(<String, Object?>{chaveVelocidadeDaPartitura: 'rápido'}),
    );
    expect(carregarVelocidadeDaPartitura(raiz: raiz.path), 1.0);

    arquivo().writeAsStringSync('{');
    expect(carregarVelocidadeDaPartitura(raiz: raiz.path), 1.0);

    arquivo().writeAsStringSync(
      jsonEncode(<String, Object?>{chaveVelocidadeDaPartitura: 0.5}),
    );
    expect(carregarVelocidadeDaPartitura(raiz: raiz.path), 0.5);
  });
}
