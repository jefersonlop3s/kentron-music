//! O **release** Android precisa de rede: o peso do separador (ADR-0027) e os
//! modelos de transcrição são baixados pelo app. O manifesto de debug declara
//! `INTERNET`, o de release não herdava nada — e o download morria só no APK
//! instalado. Este teste lê o manifesto de produção.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('o manifesto de release declara INTERNET', () {
    final manifesto = File('android/app/src/main/AndroidManifest.xml');
    expect(manifesto.existsSync(), isTrue, reason: 'manifesto ausente');
    expect(
      manifesto.readAsStringSync(),
      contains('android.permission.INTERNET'),
      reason: 'sem INTERNET o download do separador falha no release',
    );
  });
}
