//! O hook de build precisa passar ao cargo o piso do iOS: sem ele o Rust usa
//! iOS 10.0 e o link do **aparelho** falha (`___chkstk_darwin` indefinido nos
//! objetos do ONNX Runtime). O número fica em dois lugares — o hook e o projeto
//! Xcode —, então este teste trava a igualdade: mexer num sem o outro reprova.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('o hook repassa ao cargo o mesmo piso de iOS do projeto Xcode', () {
    final hook = File('hook/build.dart').readAsStringSync();
    final noHook = RegExp(r"_pisoDoIos = '([0-9.]+)'").firstMatch(hook);
    expect(noHook, isNotNull, reason: 'constante _pisoDoIos ausente do hook');
    expect(
      hook,
      contains("'IPHONEOS_DEPLOYMENT_TARGET': _pisoDoIos"),
      reason: 'o hook não repassa o piso ao cargo',
    );

    final projeto = File(
      'ios/Runner.xcodeproj/project.pbxproj',
    ).readAsStringSync();
    final pisos = RegExp(
      r'IPHONEOS_DEPLOYMENT_TARGET = ([0-9.]+);',
    ).allMatches(projeto).map((m) => m.group(1)).toSet();
    expect(pisos, {
      noHook!.group(1),
    }, reason: 'o piso do hook difere do projeto Xcode');
  });
}
