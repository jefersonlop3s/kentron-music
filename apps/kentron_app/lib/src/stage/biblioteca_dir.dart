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

/// Fixa o diretório da biblioteca nos **testes** (sem tocar em `~/.kentron`).
@visibleForTesting
void definirBibliotecaDirParaTeste(String? dir) {
  _bibliotecaDirCache = dir;
}
String? _raizDoAppCache;

/// A **raiz de dados do app**, no lugar que cada sistema espera:
///
/// - **macOS/Linux:** `~/.kentron` — fora de `/tmp` (que o sistema apaga) e fora
///   de `~/Documents`, que é do usuário;
/// - **Windows:** `%APPDATA%\kentron` (com `%LOCALAPPDATA%` e `%USERPROFILE%`
///   como recuo, nessa ordem);
/// - **mobile (Android/iOS):** `<documentos do app>/.kentron`, que é o diretório
///   privado que o sistema entrega ao app — é o "padrão de dados de aplicativo"
///   de cada plataforma;
/// - **web:** `/tmp` (o alvo web não persiste; ver a decisão de escopo).
///
/// **Desktop mudou de lugar em 2026-12-01:** antes era
/// `<documentos>/.kentron`, e o dono apontou que o correto no Unix é `~/.kentron`.
/// A migração em [`inicializarBibliotecaDir`] move o que existir, sem perder o
/// acervo.
String raizDoApp() {
  if (kIsWeb) return '/tmp/kentron';
  final cache = _raizDoAppCache;
  if (cache != null) return cache;
  return _raizPara(Platform.environment, documentos: null);
}

/// A regra pura (testável) da raiz, dado o ambiente e o diretório de documentos.
String _raizPara(Map<String, String> ambiente, {required String? documentos}) {
  if (Platform.isMacOS || Platform.isLinux) {
    final home = ambiente['HOME'];
    if (home != null && home.isNotEmpty) return '$home/.kentron';
    return '/tmp/kentron';
  }
  if (Platform.isWindows) {
    final base =
        ambiente['APPDATA'] ?? ambiente['LOCALAPPDATA'] ?? ambiente['USERPROFILE'];
    if (base != null && base.isNotEmpty) return '$base\\kentron';
    return r'C:\kentron';
  }
  // Mobile: o diretório privado do app.
  if (documentos != null) return '$documentos/.kentron';
  return '/tmp/kentron';
}

/// Inicializa a raiz e a biblioteca (path_provider). Chamado uma vez no
/// `main()`; sem isso, cai no fallback de ambiente (testes herméticos).
Future<void> inicializarBibliotecaDir() async {
  if (kIsWeb) return;
  final documentos = await getApplicationDocumentsDirectory();
  final raiz = _raizPara(Platform.environment, documentos: documentos.path);
  _raizDoAppCache = raiz;

  // Migração do lugar antigo (desktop): `<documentos>/.kentron/library` →
  // `~/.kentron/library`. **A biblioteca**, não a raiz: `~/.kentron` já existia
  // antes (guarda a keystore de assinatura do Android), e a primeira versão
  // desta migração não rodou por isso — medido no uso real de 2026-12-01.
  //
  // Move **entrada por entrada**, sem sobrescrever o que já existe no destino;
  // `rename` no mesmo volume é instantâneo. No fim, remove o diretório antigo se
  // ficou vazio (não apaga dado nenhum).
  final antiga = '${documentos.path}/.kentron';
  if ((Platform.isMacOS || Platform.isLinux || Platform.isWindows) &&
      antiga != raiz) {
    final antigaBiblioteca = Directory('$antiga/library');
    final novaBiblioteca = Directory('$raiz/library');
    if (antigaBiblioteca.existsSync()) {
      await novaBiblioteca.create(recursive: true);
      for (final entrada in antigaBiblioteca.listSync()) {
        final nome = entrada.uri.pathSegments.last;
        final destino = '${novaBiblioteca.path}/$nome';
        if (FileSystemEntity.typeSync(destino) !=
            FileSystemEntityType.notFound) {
          continue; // o destino já tem o dado; não sobrescreve
        }
        try {
          await entrada.rename(destino);
        } on Object {
          // Volume diferente: o acervo antigo fica onde está, visível.
        }
      }
      try {
        if (antigaBiblioteca.listSync().isEmpty) {
          await antigaBiblioteca.delete();
        }
        if (Directory(antiga).existsSync() &&
            Directory(antiga).listSync().isEmpty) {
          await Directory(antiga).delete();
        }
      } on Object {
        // Sobrou algo: não apaga.
      }
    }
  }

  final dir = '$raiz/library';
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
  return '${raizDoApp()}/library';
}
