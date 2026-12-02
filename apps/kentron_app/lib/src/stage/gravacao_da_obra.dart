import 'dart:async';

import 'package:core_l10n/core_l10n.dart';
import 'package:file_selector/file_selector.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/biblioteca_dir.dart';
import 'package:kentron_app/src/stage/pesos_do_separador.dart';
import 'package:kentron_app/src/stage/study_page.dart';
import 'package:material_ui/material_ui.dart';

/// O caminho de volta: uma **obra com gravação** salva na biblioteca reabre no
/// Estudo depois de fechar o app.
///
/// Até 2026-12-02 o import persistia (ADR-0025 §5), mas o Estudo só era
/// construído a partir da tela de importação — a obra sobrevivia e não havia
/// como retomá-la. Aqui ficam as operações do núcleo (gravação vinculada,
/// relocalizar, renomear) e a abertura do Estudo com os stems do cache.

/// A gravação vinculada à versão (`null` = obra só de cifra).
Future<GravacaoDaVersao?> gravacaoDaObra(String id) =>
    gravacaoDaVersao(baseDir: bibliotecaDir(), versaoId: id);

/// Relocaliza a gravação depois de o arquivo mudar de lugar.
///
/// O núcleo **recusa** arquivo com sha256 diferente: relocalizar não é trocar a
/// gravação, é dizer onde ela está.
Future<GravacaoDaVersao> relocalizarGravacaoDaObra(
  String id,
  String caminho,
) => relocalizarGravacao(baseDir: bibliotecaDir(), versaoId: id, novoCaminho: caminho);

/// Renomeia a obra. O `id` (identidade que a agenda grava) **não muda**.
Future<SongSummary> renomearObraNaBiblioteca(String id, String titulo) =>
    renomearObra(baseDir: bibliotecaDir(), id: id, titulo: titulo);

/// Escolhe o arquivo de áudio para relocalizar. Função de topo para os testes
/// injetarem um dublê.
Future<String?> escolherAudioParaRelocalizar() async {
  const tipo = XTypeGroup(
    label: 'áudio',
    extensions: <String>['wav', 'mp3', 'm4a', 'aac', 'flac', 'ogg', 'opus'],
  );
  final arquivo = await openFile(acceptedTypeGroups: const <XTypeGroup>[tipo]);
  return arquivo?.path;
}

/// Os canais do mixer do Estudo a partir dos stems. O **click** entra mudo: é
/// ferramenta, não material.
List<({String nome, String caminho, bool mudo})> canaisDoEstudo(
  CoreL10n l10n,
  Stems stems, {
  String? click,
}) => <({String nome, String caminho, bool mudo})>[
  (nome: l10n.stemVocals, caminho: stems.voz, mudo: false),
  (nome: l10n.stemDrums, caminho: stems.bateria, mudo: false),
  (nome: l10n.stemBass, caminho: stems.baixo, mudo: false),
  (nome: l10n.stemGuitar, caminho: stems.guitarra, mudo: false),
  (nome: l10n.stemPiano, caminho: stems.piano, mudo: false),
  (nome: l10n.stemOther, caminho: stems.outros, mudo: false),
  if (click != null) (nome: l10n.stemClick, caminho: click, mudo: true),
];

/// Abre o **Estudo** de uma obra já salva, com o mix e os stems (do cache por
/// hash; separa se ainda não houver).
///
/// A tela mostra **em que pé está** (relocalizar, ler a análise, separar) em vez
/// de parecer travada — a separação pode levar minutos.
Future<void> abrirEstudoDaObra(
  BuildContext context, {
  required String id,
  required String titulo,
  Future<GravacaoDaVersao?> Function(String id) lerGravacao = gravacaoDaObra,
  Future<GravacaoDaVersao> Function(String id, String caminho) relocalizar =
      relocalizarGravacaoDaObra,
  Future<String?> Function() escolherArquivo = escolherAudioParaRelocalizar,
  Future<ResumoAnalise?> Function(String hash)? lerAnalise,
  Future<Stems> Function(String caminho) separar = separarStemsNaBiblioteca,
  Future<String> Function(String id, double compassoS, int batidas, double duracao)?
  gerarClick,
  List<({String nome, String caminho, bool mudo})> Function(CoreL10n, Stems, String?)?
  canais,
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
      mensageiro.showSnackBar(
        SnackBar(content: Text('${l10n.estudoRelocalizarFalhou}: $erro')),
      );
      return;
    }
  }

  // A análise salva dá compasso, andamento e baixo à tela (e o click).
  ResumoAnalise? resumo;
  try {
    resumo = await (lerAnalise ?? _lerAnaliseDaBiblioteca)(gravacao.hash);
  } on Object {
    resumo = null; // sem análise a tela abre; o motor abstém, não inventa
  }

  final Stems stems;
  try {
    stems = await _comProgresso(
      navigator,
      l10n.estudoSeparando,
      () => separar(caminho),
    );
  } on Object catch (erro) {
    mensageiro.showSnackBar(
      SnackBar(content: Text('${l10n.estudoSepararFalhou}: $erro')),
    );
    return;
  }

  final compassoS = resumo?.compasso.compassoS;
  final batidas = resumo?.compasso.batidas;
  String? click;
  if (resumo != null &&
      compassoS != null &&
      batidas != null &&
      batidas > 0 &&
      compassoS > 0) {
    try {
      final gerar = gerarClick ?? _gerarClickDaBiblioteca;
      click = await gerar(id, compassoS, batidas, resumo.duracaoS);
    } on Object {
      click = null; // sem click o estudo segue; ele já entra mudo
    }
  }

  if (!navigator.mounted) return;
  await navigator.push(
    MaterialPageRoute<void>(
      builder: (_) => StudyPage(
        titulo: titulo,
        mix: caminho,
        stems: (canais ?? _canaisPadrao)(l10n, stems, click),
        compassoS: compassoS,
        batidas: batidas,
        baixo: resumo?.baixo ?? const <BaixoTrecho>[],
        caminhoDaBateria: stems.bateria,
      ),
    ),
  );
}

List<({String nome, String caminho, bool mudo})> _canaisPadrao(
  CoreL10n l10n,
  Stems stems,
  String? click,
) => canaisDoEstudo(l10n, stems, click: click);

Future<ResumoAnalise?> _lerAnaliseDaBiblioteca(String hash) async {
  final salva = await lerAnalise(baseDir: bibliotecaDir(), hash: hash);
  return salva?.resumo;
}

Future<String> _gerarClickDaBiblioteca(
  String id,
  double compassoS,
  int batidas,
  double duracaoS,
) => gerarClick(
  baseDir: bibliotecaDir(),
  id: id,
  compassoS: compassoS,
  batidas: batidas,
  duracaoS: duracaoS,
);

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
