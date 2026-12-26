import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/agenda_editor_page.dart' show agora;
import 'package:kentron_app/src/stage/biblioteca_dir.dart';
import 'package:kentron_app/src/stage/home_page.dart';
import 'package:kentron_app/src/stage/library_page.dart' show LibraryPage;
import 'package:kentron_app/src/stage/ordem_da_agenda.dart';
import 'package:kentron_app/src/stage/primeiro_uso.dart';
import 'package:material_ui/material_ui.dart';

/// Quantos dias antes de um evento o app abre no Início (ADR-0056, emenda 1).
const int diasAntesDoEvento = 7;

/// Decide a tela inicial **depois** do onboarding. Com evento nos próximos sete
/// dias, o Início, que diz o que falta para ele; fora disso, a Biblioteca. Sem
/// nada, o Início vazio.
///
/// Falha ao ler não segura a entrada: a tela que abrir mostra a sua.
Future<Widget> telaInicialComRestauracao({
  String? diretorioBase,
  Future<List<SongSummary>> Function({required String baseDir}) listarMusicas =
      listarBiblioteca,
  Future<List<EventoAgenda>> Function({required String baseDir}) listarEventos =
      listarAgenda,
  DateTime Function() relogio = agora,
}) async {
  final base = diretorioBase ?? bibliotecaDir();
  try {
    final hoje = relogio();
    final proximo = AgendaEmOrdem(
      await listarEventos(baseDir: base),
      hoje,
    ).proximos.firstOrNull;
    final limite = DateTime(hoje.year, hoje.month, hoje.day + diasAntesDoEvento);
    if (proximo != null && !diaDoEvento(proximo)!.isAfter(limite)) {
      return const HomePage();
    }
  } on Object {
    // Sem a agenda, quem decide é a biblioteca.
  }
  try {
    if ((await listarMusicas(baseDir: base)).isNotEmpty) {
      return const LibraryPage();
    }
  } on Object {
    // O Início mostra a falha, com “Tentar novamente”.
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
