import 'dart:async';

import 'package:core_l10n/core_l10n.dart';
import 'package:file_selector/file_selector.dart';
import 'package:kentron_app/src/rust/bridge.dart';

import 'package:kentron_app/src/stage/biblioteca_dir.dart';
import 'package:kentron_app/src/stage/erro_do_nucleo.dart';
import 'package:kentron_app/src/stage/foco_de_escuta.dart';
import 'package:kentron_app/src/stage/study_page.dart';
import 'package:kentron_app/src/stage/ultimas_abertas.dart';
import 'package:material_ui/material_ui.dart';

/// O caminho de volta: uma **obra com gravação** salva na biblioteca reabre no
/// Estudo depois de fechar o app.
///
/// Desde 2026-12-02 o Estudo toca **só a gravação** (o mixer de stems saiu — GAP
/// aberto sobre a separação automática). Aqui ficam as operações do núcleo:
/// gravação vinculada, relocalizar e renomear.

/// A gravação vinculada à versão (`null` = obra só de cifra).
Future<GravacaoDaVersao?> gravacaoDaObra(String id) =>
    gravacaoDaVersao(baseDir: bibliotecaDir(), versaoId: id);

/// Diz se a gravação da obra está neste aparelho e pode tocar agora. Sem
/// conseguir ler, responde que não: a pessoa ainda ouve pelos serviços.
Future<bool> temGravacaoNoAparelho(
  String id, {
  Future<GravacaoDaVersao?> Function(String id) ler = gravacaoDaObra,
}) async {
  try {
    return (await ler(id))?.existe ?? false;
  } on Object {
    return false;
  }
}

/// Relocaliza a gravação depois de o arquivo mudar de lugar.
///
/// O núcleo **recusa** arquivo com sha256 diferente: relocalizar não é trocar a
/// gravação, é dizer onde ela está.
Future<GravacaoDaVersao> relocalizarGravacaoDaObra(String id, String caminho) =>
    relocalizarGravacao(
      baseDir: bibliotecaDir(),
      versaoId: id,
      novoCaminho: caminho,
    );

/// Renomeia a obra. O `id` (identidade que a agenda grava) **não muda**.
Future<SongSummary> renomearObraNaBiblioteca(String id, String titulo) =>
    renomearObra(baseDir: bibliotecaDir(), id: id, titulo: titulo);

/// Os dados editáveis da obra (cru: título da música, artista, álbum, ano).
Future<DadosDaObra> carregarDadosDaObra(String id) =>
    dadosDaObra(baseDir: bibliotecaDir(), id: id);

/// Edita os dados da obra; o título de exibição é recomposto pelo núcleo.
///
/// Os campos de identidade da versão (idioma oficial, adaptador e obra
/// original — E-006 F4.2 / E-007 A2) vão na segunda escrita, que preserva a
/// cifra e a versão.
Future<SongSummary> editarDadosDaObra(
  String id, {
  required String titulo,
  String? artista,
  String? album,
  int? ano,
  int? faixa,
  String? tomPreferido,
  String? idioma,
  String? adaptador,
  String? obraOriginal,
}) async {
  await editarObra(
    baseDir: bibliotecaDir(),
    id: id,
    titulo: titulo,
    artista: artista,
    album: album,
    ano: ano,
    faixa: faixa,
    tomPreferido: tomPreferido,
  );
  return definirCamposDaObra(
    baseDir: bibliotecaDir(),
    id: id,
    idioma: idioma,
    adaptador: adaptador,
    obraOriginal: obraOriginal,
  );
}

/// Escolhe o arquivo de áudio para relocalizar. Função de topo para os testes
/// injetarem um dublê.
Future<String?> escolherAudioParaRelocalizar() async {
  const tipo = XTypeGroup(
    label: 'áudio',
    extensions: <String>['wav', 'mp3', 'm4a', 'aac', 'flac', 'ogg', 'opus'],
    uniformTypeIdentifiers: <String>['public.audio'],
  );
  final arquivo = await openFile(acceptedTypeGroups: const <XTypeGroup>[tipo]);
  return arquivo?.path;
}

/// Abre o **Estudo** de uma obra já salva: resolve a gravação, pede
/// relocalização quando o arquivo sumiu e lê a análise (compasso) para o
/// metrônomo. [comecarEm] é onde a pessoa parou da última vez.
///
/// A separação de stems **não** acontece aqui: o Estudo toca a gravação e o
/// laboratório de stems está fora (GAP de 2026-12-02).
Future<void> abrirEstudoDaObra(
  BuildContext context, {
  required String id,
  required String titulo,
  Future<GravacaoDaVersao?> Function(String id) lerGravacao = gravacaoDaObra,
  Future<GravacaoDaVersao> Function(String id, String caminho) relocalizar =
      relocalizarGravacaoDaObra,
  Future<String?> Function() escolherArquivo = escolherAudioParaRelocalizar,
  Future<ResumoAnalise?> Function(String hash)? lerAnalise,
  Future<SongDetail?> Function(String id)? lerCifra,
  Duration comecarEm = Duration.zero,
}) async {
  final navigator = Navigator.of(context);
  final mensageiro = ScaffoldMessenger.of(context);
  final l10n = CoreL10n.of(context);

  final gravacao = await _comProgresso(
    navigator,
    l10n.estudoAbrindo,
    () => lerGravacao(id),
  );
  if (gravacao == null) {
    mensageiro.showSnackBar(SnackBar(content: Text(l10n.estudoSemGravacao)));
    return;
  }

  var caminho = gravacao.caminho;
  if (!gravacao.existe) {
    // ADR-0025 §3: o vínculo fica inválido e o app **pede relocalização** em vez
    // de fingir que a gravação sumiu.
    final novo = await escolherArquivo();
    if (novo == null) return;
    try {
      final relocalizada = await _comProgresso(
        navigator,
        l10n.estudoRelocalizando,
        () => relocalizar(id, novo),
      );
      caminho = relocalizada.caminho;
    } on Object catch (erro) {
      avisarErro(
        mensageiro,
        fraseDoNucleo(l10n, erro, l10n.estudoRelocalizarFalhou),
        erro,
      );
      return;
    }
  }

  // A análise salva dá compasso e andamento ao metrônomo (sem reanalisar).
  ResumoAnalise? resumo;
  try {
    resumo = await (lerAnalise ?? _lerAnaliseDaBiblioteca)(gravacao.hash);
  } on Object {
    resumo = null; // sem análise a tela abre; o motor abstém, não inventa
  }

  // A **cifra da obra** vai para o Estudo: a tela mostra o que o músico lê.
  SongDetail? cifra;
  try {
    cifra = await (lerCifra ?? _lerCifraDaBiblioteca)(id);
  } on Object {
    cifra = null;
  }

  if (!navigator.mounted) return;
  await navigator.push(
    MaterialPageRoute<void>(
      builder: (_) => StudyPage(
        titulo: titulo,
        mix: caminho,
        bpm: resumo?.bpm,
        cifra: cifra,
        obraId: id,
        acordes: resumo?.acordes ?? const <TrechoAcorde>[],
        stems: lerStemsDoCache(gravacao.hash),
        comecarEm: comecarEm,
        aoFechar: (onde) => ultimasAbertas.abriu(id, estudoEm: onde),
      ),
    ),
  );
}

Future<SongDetail?> _lerCifraDaBiblioteca(String id) async {
  final chordpro = await carregarDaBiblioteca(baseDir: bibliotecaDir(), id: id);
  if (chordpro.trim().isEmpty) return null;
  return readSong(input: chordpro);
}

Future<ResumoAnalise?> _lerAnaliseDaBiblioteca(String hash) async {
  final salva = await lerAnalise(baseDir: bibliotecaDir(), hash: hash);
  return salva?.resumo;
}

/// Executa `acao` com um diálogo de progresso (a tela não parece travada).
Future<T> _comProgresso<T>(
  NavigatorState navigator,
  String mensagem,
  Future<T> Function() acao,
) async {
  if (!navigator.mounted) return acao();
  var fechado = false;
  final dialogo = showDialog<void>(
    context: navigator.context,
    barrierDismissible: false,
    builder: (_) => PopScope(
      canPop: false,
      child: AlertDialog(
        content: Row(
          children: <Widget>[
            const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            const SizedBox(width: 16),
            Expanded(child: Text(mensagem)),
          ],
        ),
      ),
    ),
  );
  try {
    return await acao();
  } finally {
    if (!fechado) {
      fechado = true;
      if (navigator.mounted) navigator.pop();
      unawaited(dialogo);
    }
  }
}
