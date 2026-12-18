import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/biblioteca_dir.dart';
import 'package:kentron_app/src/stage/home_page.dart';
import 'package:kentron_app/src/stage/library_page.dart' show LibraryPage;
import 'package:kentron_app/src/stage/primeiro_uso.dart';
import 'package:material_ui/material_ui.dart';

/// Decide a tela inicial **depois** do onboarding: Biblioteca (se há dados) ou
/// Início (vazio). Existia no `main.dart`; ganhou arquivo próprio porque o
/// onboarding também precisa dela ao concluir.
Future<Widget> telaInicialComRestauracao({String? diretorioBase}) async {
  try {
    final musicas = await listarBiblioteca(
      baseDir: diretorioBase ?? bibliotecaDir(),
    );
    if (musicas.isNotEmpty) {
      return const LibraryPage();
    }
  } on Object {
    // Falha ao listar: mostra a HomePage mesmo.
  }
  return const HomePage();
}

/// Se o primeiro uso deve abrir o onboarding (3 telas: importar · criar agenda ·
/// declarar licença): ainda não concluído/pulado **e** biblioteca vazia.
///
/// Biblioteca com acervo (ex.: restaurada de backup) entra direto no app sem
/// repetir o onboarding; falha ao ler o ajuste ou a biblioteca não bloqueia a
/// entrada — segue o caminho normal do app.
Future<bool> deveMostrarOnboarding({
  String? raiz,
  String? diretorioBase,
  Future<bool> Function({String? raiz}) carregarConcluido =
      carregarOnboardingConcluido,
  Future<List<SongSummary>> Function({required String baseDir}) listar =
      listarBiblioteca,
}) async {
  try {
    if (await carregarConcluido(raiz: raiz)) return false;
  } on Object {
    return false;
  }
  try {
    final musicas = await listar(baseDir: diretorioBase ?? bibliotecaDir());
    return musicas.isEmpty;
  } on Object {
    return false;
  }
}
