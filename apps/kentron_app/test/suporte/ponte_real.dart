//! Abre a **ponte real** (ADR-0007) nos testes que usam dado do núcleo.
//!
//! O `cdylib` é construído quando falta ou está mais velho que o código Rust —
//! um artefato velho contra bindings novos falha no decode com "Value not in
//! range", que mente sobre a causa (2026-12-03).

import 'dart:io';

import 'package:flutter_rust_bridge/flutter_rust_bridge_for_generated_io.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/rust/frb_generated.dart';

/// Nome do `cdylib` no `target/debug` do workspace, por plataforma.
String _nomeDaBiblioteca() => Platform.isMacOS
    ? 'libkentron_ffi.dylib'
    : Platform.isWindows
    ? 'kentron_ffi.dll'
    : 'libkentron_ffi.so';

/// A raiz do repositório, vista de `apps/kentron_app`.
final _raiz = Directory('../../').absolute;

DateTime _codigoMaisNovo() {
  final fontes = <File>[
    ...Directory('${_raiz.path}/crates')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.rs') || f.path.endsWith('Cargo.toml')),
    File('${_raiz.path}/Cargo.toml'),
    File('${_raiz.path}/Cargo.lock'),
  ].where((f) => f.existsSync());
  return fontes
      .map((f) => f.lastModifiedSync())
      .reduce((a, b) => a.isAfter(b) ? a : b);
}

/// Caminho do `cdylib` do workspace.
String caminhoDaPonte() =>
    '${_raiz.path}/target/debug/${_nomeDaBiblioteca()}';

/// Constrói o `cdylib` **se** falta ou está mais velho que o código Rust.
Future<void> garantirCdylib() async {
  final lib = File(caminhoDaPonte());
  if (lib.existsSync() && lib.lastModifiedSync().isAfter(_codigoMaisNovo())) {
    return;
  }
  // O ambiente do filho é declarado: um `CARGO_TARGET_DIR` do executor mandaria
  // o artefato para outro lugar e o teste leria um caminho que não existe.
  final build = await Process.run(
    'cargo',
    ['build', '-p', 'kentron_ffi'],
    workingDirectory: _raiz.path,
    environment: {'CARGO_TARGET_DIR': '${_raiz.path}/target'},
  );
  if (build.exitCode != 0) {
    fail(
      'cargo build -p kentron_ffi falhou (${build.exitCode}):\n'
      '${build.stdout}\n${build.stderr}',
    );
  }
  if (!lib.existsSync()) {
    fail('cargo build terminou sem ${lib.path}');
  }
}

/// Inicializa a ponte real (constrói o `cdylib` se preciso).
Future<void> abrirPonteReal() async {
  await garantirCdylib();
  await RustLib.init(
    externalLibrary: ExternalLibrary.open(caminhoDaPonte()),
  );
}
