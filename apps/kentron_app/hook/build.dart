import 'dart:io';

import 'package:flutter_rust_bridge_hooks/flutter_rust_bridge_hooks.dart';

/// A raiz do workspace, achada **pelo conteúdo** (não pelo cwd).
///
/// O hook roda com um diretório de trabalho que depende de quem chamou o
/// Flutter; um `../../target` relativo aponta para lugares diferentes em cada
/// contexto. Procurar o `Cargo.toml` + `crates/kentron_ffi` subindo a árvore é
/// independente de quem chamou.
String _raizDoWorkspace() {
  var dir = Directory.current;
  for (var i = 0; i < 8; i++) {
    final temWorkspace = File('${dir.path}/Cargo.toml').existsSync() &&
        Directory('${dir.path}/crates/kentron_ffi').existsSync();
    if (temWorkspace) {
      return dir.path;
    }
    if (dir.path == dir.parent.path) {
      break;
    }
    dir = dir.parent;
  }
  throw StateError(
    'workspace não encontrado a partir de ${Directory.current.path}',
  );
}

/// O piso do iOS que o hook repassa ao cargo — igual ao
/// `IPHONEOS_DEPLOYMENT_TARGET` do `ios/Runner.xcodeproj` (o teste
/// `test/hook_ios_test.dart` trava a igualdade).
///
/// Sem ele o Rust usa o piso padrão do alvo (iOS 10.0) e o link do **aparelho**
/// falha: `___chkstk_darwin` (da libSystem do iOS 13+) fica indefinido nos
/// objetos do ONNX Runtime, compilados para iOS 15.1. Medido em 2026-12-14:
/// `flutter build ios --release --no-codesign` reprovava no `HEAD` (cópia limpa
/// e este checkout) e passa com a variável; o `cargo build` direto idem. O
/// simulador arm64 já linkava sem ela (docs/CONCLUSION.md, 2026-12-02).
const _pisoDoIos = '15.0';

void main(List<String> args) async {
  // O **ambiente do cargo é declarado**: sem `CARGO_TARGET_DIR` explícito, um
  // `CARGO_TARGET_DIR` do executor (hook de outra sessão, IDE, CI) manda o
  // artefato para fora do workspace — o build até funciona (o caminho vem do
  // JSON do cargo), mas polui o ambiente de quem roda e sai do lugar onde o
  // resto do workspace constrói.
  final alvo = '${_raizDoWorkspace()}/target';
  await build(args, (input, output) async {
    await FlutterRustBridgeNativeAssetsBuilder(
      cratePath: '../../crates/kentron_ffi',
      extraCargoEnvironmentVariables: {
        'CARGO_TARGET_DIR': alvo,
        'IPHONEOS_DEPLOYMENT_TARGET': _pisoDoIos,
      },
    ).run(input: input, output: output);
  });
}
