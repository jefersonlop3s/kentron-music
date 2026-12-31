//! Recebe as capturas de `integration_test/loja_capturas_test.dart` e grava em
//! `build/loja/<sistema>/<formato>/<tela>.png`.
library;

import 'dart:convert';
import 'dart:io';

import 'package:integration_test/integration_test_driver.dart';

Future<void> main() => integrationDriver(
  timeout: const Duration(minutes: 20),
  responseDataCallback: (dados) async {
    final sistema = Platform.environment['LOJA_SISTEMA'] ?? 'android';
    for (final MapEntry(:key, :value) in (dados ?? const {}).entries) {
      final arquivo = File('build/loja/$sistema/$key.png');
      arquivo.parent.createSync(recursive: true);
      arquivo.writeAsBytesSync(base64Decode(value as String));
      stdout.writeln('LOJA ${arquivo.path}');
    }
  },
);
