import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:path_provider/path_provider.dart';

/// Diretório da biblioteca local no sistema de arquivos.
///
/// É também onde a agenda vive (`<base>/setlists/*.json`) e onde ficam os
/// `analises/<sha256>.json` (F1.3) e os `stems/<sha256>/` (F2), então as telas
/// usam o mesmo caminho em vez de repetir a regra. Vive num arquivo próprio para
/// a `library_page` e a `audio_import_page` compartilharem sem depender uma da outra.
String? _bibliotecaDirCache;

/// Inicializa o diretório real da biblioteca (path_provider). Chamado uma vez no
/// `main()`; sem isso, cai no fallback de ambiente (testes herméticos).
Future<void> inicializarBibliotecaDir() async {
  if (kIsWeb) return;
  final documentos = await getApplicationDocumentsDirectory();
  final dir = '${documentos.path}/.kentron/library';
  _bibliotecaDirCache = dir;
  // Primeira execução: cria o diretório e o **índice vazio** — senão a agenda e
  // a biblioteca mostram "não foi possível carregar" em vez de "nada ainda"
  // (achado da prova em dispositivo de 2026-12-01).
  await garantirBiblioteca(baseDir: dir);
}

/// O diretório da biblioteca (real, ou o fallback de ambiente).
String bibliotecaDir() {
  if (kIsWeb) return '/tmp/kentron-library';
  final cache = _bibliotecaDirCache;
  if (cache != null) return cache;
  return '${Platform.environment['HOME'] ?? '/tmp'}/.kentron/library';
}
