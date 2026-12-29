import 'dart:async';

import 'package:core_l10n/core_l10n.dart';
import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:kentron_app/src/design/kentron_widgets.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:file_selector/file_selector.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/rust/revisoes.dart';
import 'package:kentron_app/src/stage/afinacoes.dart';
import 'package:kentron_app/src/stage/aviso_da_cifra.dart';
import 'package:kentron_app/src/stage/editor_de_cifra.dart';
import 'package:kentron_app/src/stage/biblioteca_dir.dart';
import 'package:kentron_app/src/stage/chord_dictionary_page.dart';
import 'package:kentron_app/src/stage/discordancia_de_compasso.dart';
import 'package:kentron_app/src/stage/cifra_renderizada.dart';
import 'package:kentron_app/src/stage/enviar_a_banda.dart';
import 'package:kentron_app/src/stage/estado_da_cifra.dart';
import 'package:kentron_app/src/stage/partitura_da_banda.dart';
import 'package:kentron_app/src/stage/perfil_vocal.dart';
import 'package:kentron_app/src/stage/tela_acesa.dart';
import 'package:kentron_app/src/stage/voz_sem_texto.dart';
import 'package:kentron_app/src/stage/sistemas_de_notacao.dart';
import 'package:kentron_app/src/stage/erro_do_nucleo.dart';
import 'package:kentron_app/src/stage/gate_vocal.dart';
import 'package:kentron_app/src/stage/grupos_de_stems.dart';
import 'package:kentron_app/src/stage/grafia.dart';
import 'package:kentron_app/src/stage/home_page.dart';
import 'package:kentron_app/src/stage/material_da_gravacao.dart';
import 'package:kentron_app/src/stage/modelo_do_whisper.dart';
import 'package:kentron_app/src/stage/modelo_do_cohere.dart';
import 'package:kentron_app/src/stage/transcricao_cohere.dart';
import 'package:kentron_app/src/stage/pesos_do_separador.dart';
import 'package:kentron_app/src/stage/previa_de_compasso.dart';
import 'package:kentron_app/src/stage/registro_de_compasso.dart';
import 'package:kentron_app/src/stage/separacao_de_stems.dart';
import 'package:kentron_app/src/stage/linha_do_baixo_page.dart';
import 'package:kentron_app/src/stage/player_do_estudo.dart'
    show minutosESegundos;
import 'package:kentron_app/src/stage/score_page.dart';
import 'package:kentron_app/src/stage/song_reader_page.dart';
import 'package:kentron_app/src/stage/study_page.dart';
import 'package:kentron_app/src/stage/titulo_da_gravacao.dart';
import 'package:kentron_app/src/stage/transcricao_experimental.dart';
import 'package:material_ui/material_ui.dart';

/// Escolhe um arquivo de áudio pelo pacote **oficial** do Flutter (E-005 F1.2).
///
/// Devolve o caminho escolhido, ou `null` se o usuário cancelar. Existe como
/// função de topo para a tela receber um dublê nos testes herméticos — o app
/// real usa o `file_selector`; o web fica fora de F1–F3 (sem caminho).
Future<String?> escolherAudio() async {
  const tipoDeAudio = XTypeGroup(
    label: 'Áudio',
    extensions: <String>['wav', 'mp3', 'm4a', 'aac', 'flac', 'ogg', 'opus'],
    uniformTypeIdentifiers: <String>['public.audio'],
  );
  final arquivo = await openFile(
    acceptedTypeGroups: const <XTypeGroup>[tipoDeAudio],
  );
  return arquivo?.path;
}

/// A análise do motor em streaming. Existe como função de topo para a tela poder
/// receber um dublê nos testes — o default é a ponte de verdade (F1.1b).
Stream<ProgressoAnalise> analisarAudio(String caminho) async* {
  // A preferência de acidentes é lida no momento de analisar: vale para a
  // próxima análise, sem reiniciar o app.
  final acidentes = await carregarAcidentes();
  yield* analisarAudioComProgressoComGrafia(
    caminho: caminho,
    acidentes: acidentes.chave,
  );
}

/// Salva a análise (chave = **hash do conteúdo**, ADR-0025). Função de topo para
/// a tela receber um dublê nos testes.
Future<void> salvarAnaliseNaBiblioteca(String caminho, ResumoAnalise resumo) =>
    salvarAnalise(
      baseDir: bibliotecaDir(),
      caminhoAudio: caminho,
      resumo: resumo,
    );

/// Salva a **gravação importada** como versão da biblioteca — mesmo sem stems e
/// sem notação (ADR-0025 §5). É o que faz o import **sobreviver a fechar o app**;
/// antes, só a análise (cache por hash) era gravada e a biblioteca continuava
/// vazia, então não dava para montar agenda nem retomar o estudo.
Future<SongSummary> salvarGravacaoImportada(
  String caminho, {
  String titulo = '',
  String? tom,
  String? rotulo,
}) => salvarGravacaoNaBiblioteca(
  baseDir: bibliotecaDir(),
  caminhoAudio: caminho,
  titulo: titulo,
  tom: tom,
  rotulo: rotulo,
);

/// Edita os **dados da obra** (título, artista, álbum, ano) — a composição do
/// título de exibição fica no núcleo.
Future<SongSummary> editarDadosDaObraNaBiblioteca(
  String id, {
  required String titulo,
  String? artista,
  String? album,
  int? ano,
  int? faixa,
  String? tomPreferido,
}) => editarObra(
  baseDir: bibliotecaDir(),
  id: id,
  titulo: titulo,
  artista: artista,
  album: album,
  ano: ano,
  faixa: faixa,
  tomPreferido: tomPreferido,
);

/// Lê o ChordPro e devolve a cifra estruturada que a tela desenha. Função de
/// topo para os testes injetarem um dublê (o default passa pela ponte).
Future<SongDetail> lerCifraDaObra(String chordpro) => readSong(input: chordpro);

/// Salva na obra a **cifra de acordes** que a análise já produziu, para o import
/// não deixar uma obra sem notação (o dono: "cadê a cifra?", 2026-12-02).
Future<SongSummary> salvarCifraDaAnaliseNaBiblioteca(
  String id,
  ResumoAnalise resumo,
) async => (await salvarCifraDaAnalise(
  baseDir: bibliotecaDir(),
  id: id,
  resumo: resumo,
)).resumo;

/// Anexa a gravação a uma **versão** (o bundle) — o vínculo áudio↔notação da
/// ADR-0025. Função de topo para a tela receber um dublê nos testes.
Future<void> anexarGravacaoNaBiblioteca(String versaoId, String caminho) =>
    anexarGravacao(
      baseDir: bibliotecaDir(),
      versaoId: versaoId,
      caminho: caminho,
    );

/// Gera a trilha de click (metrônomo, F3.3) no compasso do motor. Função de topo
/// para a tela receber um dublê nos testes.
Future<String> gerarClickNaBiblioteca(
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

/// Mede a aderência da **letra do usuário** à **transcrição** (F4.2). Função de
/// topo para a tela receber um dublê nos testes.
Future<AderenciaResumo> medirAderenciaDaLetra(
  String letra,
  String transcricao,
  String fonte,
) => medirAderencia(letra: letra, transcricao: transcricao, fonte: fonte);

/// Gera a **cifra com as barras traçadas** (F4.1). Função de topo para a tela
/// receber um dublê nos testes.
Future<String> cifraComGradeDaLetra(
  String caminho,
  String letra,
  String titulo, {
  String? compasso,
  List<PalavraTempo> palavras = const <PalavraTempo>[],
}) async {
  // A **mesma** preferência de acidentes da análise: sem isto a cifra gerada
  // reanalisava com o padrão (bemóis) e escrevia `Db5` num tom de G com o
  // usuário em sustenidos (aparelho, 2026-12-06).
  final acidentes = await carregarAcidentes();
  return cifraComGrade(
    // Onde ficam os stems e o leitor de notas, que revisam os acordes.
    baseDir: bibliotecaDir(),
    caminho: caminho,
    letra: letra,
    titulo: titulo,
    compasso: compasso,
    acidentes: acidentes.chave,
    palavras: palavras,
  );
}

/// Salva na obra o **ChordPro gerado com a letra** — a notação que o leitor e o
/// Estudo desenham. É uma cifra **gerada** (ADR-0040): numa obra que já tem a cifra
/// do músico, ela fica guardada ao lado em vez de trocá-la.
Future<ResultadoDaCifra> salvarCifraTextoNaBiblioteca(
  String id,
  String chordpro,
) => salvarCifraTexto(
  baseDir: bibliotecaDir(),
  id: id,
  chordpro: chordpro,
  origem: OrigemDaCifra.gerada,
);

/// Salva a cifra que o músico **corrigiu à mão**. É digitada, não gerada: extrair de
/// novo não pode passar por cima dela (ADR-0040).
Future<ResultadoDaCifra> salvarCorrecaoNaBiblioteca(
  String id,
  String chordpro,
) => salvarCifraTexto(
  baseDir: bibliotecaDir(),
  id: id,
  chordpro: chordpro,
  origem: OrigemDaCifra.digitada,
);

/// Mede a **afinação** da gravação contra as cordas-alvo (F5.1, ADR-0026).
/// Função de topo para a tela receber um dublê nos testes.
Future<AfinacaoResumo> medirAfinacaoDaGravacao(
  String caminho,
  List<double> alvos,
) => medirAfinacao(caminho: caminho, alvosHz: alvos);

/// O estado do **peso do separador** (ADR-0027). Função de topo para a tela
/// receber um dublê nos testes — o default é a ponte.
Future<PesosInfo> carregarInformacoesDosPesos() =>
    informacoesDosPesosNaBiblioteca();

/// Baixa e instala o peso (ADR-0027). Função de topo para a tela receber um
/// dublê nos testes — o default é o download com retomada + a ponte.
Future<PesosInfo> baixarPesoDoSeparador(
  void Function(ProgressoDoDownload) aoProgredir,
) => baixarEInstalarPesosNaBiblioteca(aoProgredir: aoProgredir);

/// Escolhe um `.onnx` do disco para o caminho "instalar de arquivo" (sem rede).
Future<String?> escolherArquivoDePesos() async {
  const tipoDeModelo = XTypeGroup(
    label: 'Modelo ONNX',
    extensions: <String>['onnx'],
    // UTI dinâmico no iOS; `public.data` é o tipo-base que o aceita.
    uniformTypeIdentifiers: <String>['public.data'],
  );
  final arquivo = await openFile(
    acceptedTypeGroups: const <XTypeGroup>[tipoDeModelo],
  );
  return arquivo?.path;
}

/// Instala um peso já presente no disco — a ponte confere o sha256 e promove.
Future<PesosInfo> instalarPesoEscolhido(String caminho) =>
    instalarPesosDoArquivo(caminho);

/// O aviso de memória do aparelho (E-005; ADR-0062). Função de topo para a tela receber
/// um dublê nos testes — o default é a leitura real do sistema.
Future<MemoriaParaSeparar> carregarDiagnosticoDeMemoria() =>
    diagnosticoDeMemoriaDoAparelho();

/// Escolhe o **pacote de stems** feito no host: os seis WAV + o manifesto, numa
/// seleção múltipla (o formato está na ADR-0029). Devolve os caminhos ou `null`.
Future<List<String>?> escolherPacoteDeStems() async {
  const tipo = XTypeGroup(
    label: 'Pacote de stems',
    extensions: <String>['wav', 'json'],
    uniformTypeIdentifiers: <String>['public.audio', 'public.json'],
  );
  final arquivos = await openFiles(
    acceptedTypeGroups: const <XTypeGroup>[tipo],
  );
  if (arquivos.isEmpty) return null;
  return arquivos.map((a) => a.path).toList();
}

/// Importa o pacote escolhido — a ponte confere os hashes e registra no cache.
Future<Stems> importarPacoteDeStems(
  String caminhoAudio,
  List<String> arquivos,
) => importarStems(
  baseDir: bibliotecaDir(),
  caminhoAudio: caminhoAudio,
  arquivos: arquivos,
);

/// Importação de áudio: escolhe um arquivo e mostra o que o motor MIR lê.
///
/// Os números vêm do **relatório do motor** (nunca de fixture) e a **abstenção**
/// aparece onde ele não decide (F1, critérios de saída). Quando [versaoId] é dado,
/// a gravação é **anexada** à versão (ADR-0025) — é o que acende o badge na
/// biblioteca; sem ele, a análise fica **avulsa** (permitido, mas sem vínculo).
/// Os compassos que o seletor da etapa do arquivo oferece, além do automático.
///
/// O motor só **lê** sozinho `3/4`, `4/4` e `6/8` (e declara `2/4`/`5/4` no nome da
/// leitura); os outros valem como **escolha do músico**: `forcar_compasso` aceita
/// qualquer `N/D` e a grade e o `{time:}` seguem. Não mexe na leitura automática.
const List<String> compassosDoSeletor = <String>[
  '2/4',
  '3/4',
  '4/4',
  '5/4',
  '6/8',
  '12/8',
];

/// Destino padrão do botão **Finalizar**: a tela inicial (Início).
Widget abrirInicioPadrao() => const HomePage();

/// O que fazer com a letra na importação (E-016, IMP-3).
enum CaminhoDaLetra { colar, depois, transcrever }

class AudioImportPage extends StatefulWidget {
  const AudioImportPage({
    super.key,
    this.versaoId,
    this.titulo,
    this.emEtapas = true,
    this.escolher = escolherAudio,
    this.analisar = analisarAudio,
    this.salvar = salvarAnaliseNaBiblioteca,
    this.anexar = anexarGravacaoNaBiblioteca,
    this.salvarGravacao = salvarGravacaoImportada,
    this.salvarCifra = salvarCifraDaAnaliseNaBiblioteca,
    this.editarDados = editarDadosDaObraNaBiblioteca,
    this.separar = separarStemsNaBiblioteca,
    this.separarComProgresso = separarStemsComProgressoNaBiblioteca,
    this.consumirSeparacaoInterrompida =
        consumirSeparacaoInterrompidaNaBiblioteca,
    this.excluirStems = excluirStemsNaBiblioteca,
    this.agrupar = agruparStemsNaBiblioteca,
    this.gerarClick = gerarClickNaBiblioteca,
    this.ouvirPrevia = ouvirPreviaDoCompasso,
    this.pararPrevia = pararPreviaDoCompasso,
    this.medir = medirAderenciaDaLetra,
    this.cifraComGrade = cifraComGradeDaLetra,
    this.trocarOitava = andamentoNaOitava,
    this.lerCifra = lerCifraDaObra,
    this.abrirEditor = abrirEditorDaCifra,
    this.salvarCifraTexto = salvarCifraTextoNaBiblioteca,
    this.salvarCorrecao = salvarCorrecaoNaBiblioteca,
    this.usarRevisao = usarRevisaoDaCifra,
    this.medirAfinacao = medirAfinacaoDaGravacao,
    this.transcrever = transcreverComWhisper,
    this.avaliarVoz = avaliarVozDoStems,
    this.verWhisper = whisperDisponivel,
    this.ehDesktop = ehPlataformaDesktop,
    this.informacoesPesos = carregarInformacoesDosPesos,
    this.baixarPesos = baixarPesoDoSeparador,
    this.escolherPesos = escolherArquivoDePesos,
    this.instalarPesos = instalarPesoEscolhido,
    this.diagnosticoMemoria = carregarDiagnosticoDeMemoria,
    this.modelosWhisper = modelosDoWhisper,
    this.baixarModeloWhisper = baixarModeloDoWhisper,
    this.carregarModelo = carregarModeloEscolhido,
    this.salvarModelo = salvarModeloEscolhido,
    this.removerModelo = removerModeloDoWhisper,
    this.arquivosCohere = arquivosDoCohereNano,
    this.baixarCohere = baixarModeloCohereNano,
    this.removerCohere = apagarModeloCohereNano,
    this.transcreverCohere = transcreverComCohere,
    this.arquivosCohere2B = arquivosDoCohere2B,
    this.baixarCohere2B = baixarModeloCohere2B,
    this.removerCohere2B = apagarModeloCohere2B,
    this.transcreverCohere2B = transcreverComCohere2B,
    this.escolherStems = escolherPacoteDeStems,
    this.importarStems = importarPacoteDeStems,
    this.classificar = classificarMaterialDaGravacao,
    this.triagem = triagemDeMix,
    this.registrarCompasso = registrarCompassoNoDisco,
    this.abrirInicio = abrirInicioPadrao,
  });

  /// A versão (bundle) a que a gravação será anexada, quando houver.
  final String? versaoId;

  /// O nome da música de [versaoId], para a tela não mostrar um identificador.
  final String? titulo;

  /// O fluxo em 5 etapas (Arquivo → Resultado → Letra → Cifra → Pronto), com as
  /// travas do insight de 2026-12-10. `false` mantém a tela corrida de antes,
  /// usada pelos testes de conteúdo das seções; o produto usa o fluxo.
  final bool emEtapas;

  /// Seleção do arquivo. Default: `file_selector`; os testes injetam um dublê.
  final Future<String?> Function() escolher;

  /// A análise em streaming. Default: a ponte; os testes injetam um dublê.
  final Stream<ProgressoAnalise> Function(String caminho) analisar;

  /// Persistência da análise (content-addressed). Default: a ponte (F1.3).
  final Future<void> Function(String caminho, ResumoAnalise resumo) salvar;

  /// Anexa a gravação à versão. Default: a ponte (ADR-0025).
  final Future<void> Function(String versaoId, String caminho) anexar;

  /// Salva a gravação **avulsa** como versão da biblioteca. Default: a ponte.
  final Future<SongSummary> Function(
    String caminho, {
    String titulo,
    String? tom,
    String? rotulo,
  })
  salvarGravacao;

  /// Salva a **cifra de acordes** da análise na obra. Default: a ponte.
  final Future<SongSummary> Function(String id, ResumoAnalise resumo)
  salvarCifra;

  /// Edita os dados da obra (título, artista, álbum, ano). Default: a ponte.
  final Future<SongSummary> Function(
    String id, {
    required String titulo,
    String? artista,
    String? album,
    int? ano,
    int? faixa,
    String? tomPreferido,
  })
  editarDados;

  /// Separação de stems. Default: a ponte (F2.1); os testes injetam um dublê.
  final Future<Stems> Function(String caminho) separar;

  /// Separa os stems emitindo o progresso real por chunk (`0.0` a `1.0`).
  /// É o caminho da tela; [separar] veio para os dublês antigos.
  final Stream<ProgressoStems> Function(String caminho) separarComProgresso;

  /// Lê e consome o marcador de separação interrompida (LMK/OOM). Injetável
  /// nos testes; o default lê `<biblioteca>/.separacao_em_andamento`.
  final Future<bool> Function() consumirSeparacaoInterrompida;

  /// Exclui os stems guardados em cache para a gravação (para refazer do zero).
  /// Default: a ponte; os testes injetam um dublê.
  final Future<bool> Function(String caminho) excluirStems;

  /// Agrupa os seis stems nos cinco do produto (ADR-0033).
  final Future<Grupos> Function(Stems) agrupar;

  /// Gera a trilha de click (metrônomo, F3.3). Default: a ponte.
  final Future<String> Function(
    String id,
    double compassoS,
    int batidas,
    double duracaoS,
  )
  gerarClick;

  /// A prévia do compasso (música + click na grade da alternativa) e o botão de
  /// parar. Default: a ponte e o `just_audio`; os testes injetam dublês.
  final OuvirPrevia ouvirPrevia;
  final Future<void> Function() pararPrevia;

  /// Mede a aderência da letra à transcrição (F4.2). Default: a ponte.
  final Future<AderenciaResumo> Function(
    String letra,
    String transcricao,
    String fonte,
  )
  medir;

  /// Gera a cifra com as barras (F4.1). Default: a ponte.
  final Future<String> Function(
    String caminho,
    String letra,
    String titulo, {
    String? compasso,
    List<PalavraTempo> palavras,
  })
  cifraComGrade;

  /// A leitura contada pelo dobro ou pela metade (ADR-0075). Default: a ponte.
  final ResumoAnalise Function({
    required ResumoAnalise resumo,
    required bool dobrar,
  })
  trocarOitava;

  /// Lê o ChordPro gerado e devolve a cifra estruturada. Default: a ponte.
  final Future<SongDetail> Function(String chordpro) lerCifra;

  /// O editor nativo de cifras (ADR-0057); injetável para o teste ser hermético.
  final AbrirEditorDeCifra abrirEditor;

  /// Salva o ChordPro gerado como notação da obra. Default: a ponte. O resultado
  /// diz se a gerada passou a ser a cifra em uso ou ficou guardada ao lado da do
  /// músico (ADR-0040).
  final Future<ResultadoDaCifra> Function(String id, String chordpro)
  salvarCifraTexto;

  /// Salva a cifra corrigida à mão. Default: a ponte, como cifra digitada.
  final Future<ResultadoDaCifra> Function(String id, String chordpro)
  salvarCorrecao;

  /// Passa a usar a cifra gerada que ficou ao lado. Default: a ponte.
  final UsarRevisaoDaCifra usarRevisao;

  /// Mede a afinação contra as cordas-alvo (F5.1). Default: a ponte.
  final Future<AfinacaoResumo> Function(String caminho, List<double> alvos)
  medirAfinacao;

  /// Roda a transcrição **experimental** (F4.3). Default: `whisper-cli` local.
  final Future<ResultadoTranscricao> Function(
    String caminhoAudio, {
    String? caminhoModelo,
    PerfilVocal? perfilVocal,
  })
  transcrever;

  /// Decide se há voz para transcrever (gate por razão vocal/mix). Default: o
  /// mixdown do Estudo + o vocal do `htdemucs_ft` já instalado.
  final Future<ResultadoGate> Function(Stems, String) avaliarVoz;

  /// Diz se o `whisper-cli` está disponível. Default: o caminho do runbook.
  final bool Function() verWhisper;

  /// Diz se a plataforma é desktop (onde o `whisper-cli` roda).
  final bool Function() ehDesktop;

  /// O estado do peso do separador (ADR-0027). Default: a ponte.
  final Future<PesosInfo> Function() informacoesPesos;

  /// Baixa e instala o peso, com progresso. Default: download + ponte.
  final Future<PesosInfo> Function(
    void Function(ProgressoDoDownload) aoProgredir,
  )
  baixarPesos;

  /// Escolhe um `.onnx` do disco. Default: `file_selector`.
  final Future<String?> Function() escolherPesos;

  /// Instala um peso vindo do disco. Default: a ponte (confere o sha256).
  final Future<PesosInfo> Function(String caminho) instalarPesos;

  /// O aviso de memória do aparelho. Default: a ponte (lê o sistema).
  final Future<MemoriaParaSeparar> Function() diagnosticoMemoria;

  /// O catálogo de modelos da transcrição. Default: a ponte.
  final Future<List<ModeloWhisper>> Function() modelosWhisper;

  /// Baixa o modelo escolhido. Default: o serviço com retomada + sha256.
  final Future<ModeloWhisper> Function(
    ModeloWhisper modelo, {
    void Function(ProgressoDoModelo)? aoProgredir,
  })
  baixarModeloWhisper;

  /// O catálogo do Cohere Nano (ADR-0072), com estado de cada arquivo.
  final Future<List<ArquivoCohere>> Function() arquivosCohere;

  /// Baixa os arquivos que faltam do Cohere Nano (com progresso em bytes).
  final Future<void> Function({
    void Function(int recebidos, int total)? aoProgredir,
  })
  baixarCohere;

  /// Remove os arquivos do Cohere Nano da pasta de dados do app.
  final Future<void> Function() removerCohere;

  /// Transcreve com o Cohere Nano local (texto + palavras com tempo + avisos).
  final Future<({String texto, List<PalavraTempo> palavras, List<String> avisos})>
  Function(String caminhoAudio, {String idioma})
  transcreverCohere;

  /// O catálogo do Cohere 2B (opcional desktop), com estado de cada arquivo.
  final Future<List<ArquivoCohere>> Function() arquivosCohere2B;

  /// Baixa os arquivos que faltam do Cohere 2B (com progresso em bytes).
  final Future<void> Function({
    void Function(int recebidos, int total)? aoProgredir,
  })
  baixarCohere2B;

  /// Remove os arquivos do Cohere 2B da pasta de dados do app.
  final Future<void> Function() removerCohere2B;

  /// Transcreve com o Cohere 2B local (opcional desktop).
  final Future<({String texto, List<PalavraTempo> palavras, List<String> avisos})>
  Function(String caminhoAudio, {String idioma})
  transcreverCohere2B;

  /// Lê/grava/remove o **modelo em uso** (persistido no `ajustes.json`).
  final Future<String?> Function() carregarModelo;
  final Future<void> Function(String?) salvarModelo;
  final Future<void> Function(ModeloWhisper modelo) removerModelo;

  /// Escolha do pacote de stems (multi-seleção). Default: `file_selector`.
  final Future<List<String>?> Function() escolherStems;

  /// Importa o pacote — a ponte confere os hashes. Default: a ponte.
  final Future<Stems> Function(String caminhoAudio, List<String> arquivos)
  importarStems;

  /// Identifica o **material** (piano/violão/guitarra) sob demanda. Default:
  /// carrega os ONNX empacotados e chama a ponte; os testes injetam um dublê.
  final Future<MaterialResumo> Function(String caminho) classificar;
  final Future<TriagemDeMix> Function({
    required String baseDir,
    required String caminho,
  })
  triagem;

  /// Registra, **se o músico ligou a opção em Ajustes**, o par que o motor
  /// mostrou × o que o músico escolheu para o compasso (ver
  /// [registrarEscolhaDeCompasso]). Recebe o resumo **da análise, como a tela o
  /// mostrou** — antes de `forcar_compasso` reescrever a leitura —, a escolha e se
  /// o músico a fez **depois** de ver o motor. Os testes injetam um dublê.
  final Future<void> Function(
    ResumoAnalise resumo,
    String escolha, {
    required bool viuOMotor,
  })
  registrarCompasso;

  /// Tela de destino do botão **Finalizar** (default: [HomePage], a Início).
  /// Injetável para o teste de navegação não chamar a ponte real.
  final Widget Function() abrirInicio;

  @override
  State<AudioImportPage> createState() => _AudioImportPageState();
}

class _AudioImportPageState extends State<AudioImportPage> {
  ProgressoAnalise? _progresso;
  ResumoAnalise? _resumo;

  /// A leitura como o motor a mediu, e quantas vezes o músico a dobrou (`1`),
  /// dividiu (`-1`) ou deixou (`0`).
  ResumoAnalise? _resumoMedido;
  int _oitava = 0;
  SistemaDeNotacao _sistema = SistemaDeNotacao.common;
  String? _erro;
  bool _rodando = false;
  String? _caminho;
  String? _erroSalvar;
  bool _anexouOk = false;
  String? _erroAnexar;
  SongSummary? _gravacaoSalva;
  String? _erroGravacao;
  bool _separando = false;
  EtapaSeparacao _etapaSeparacao = EtapaSeparacao.preparando;
  double _progressoSeparacao = 0;
  Stems? _stems;
  Grupos? _grupos;
  bool _agrupando = false;
  String? _erroGrupos;
  String? _erroStems;
  final GlobalKey _chaveGrupos = GlobalKey();
  MaterialResumo? _material;
  String? _erroMaterial;
  String? _motivoMix;
  bool _classificando = false;
  final TextEditingController _letra = TextEditingController();
  final TextEditingController _transcricao = TextEditingController();
  bool _medindo = false;
  AderenciaResumo? _aderencia;
  String? _erroAderencia;
  bool _gerandoCifra = false;
  String? _cifra;
  SongDetail? _cifraDetalhe;
  bool _salvouCifra = false;

  /// O que gerou a cifra na tela: se a letra ou o compasso mudar, ela é refeita ao
  /// chegar na etapa.
  (String, String?, int)? _entradaDaCifra;

  /// O músico mexeu na cifra: dali em diante ela se salva como digitada.
  bool _corrigida = false;
  bool _salvandoCifra = false;
  String? _erroSalvarCifra;

  /// A revisão da cifra gerada quando ela ficou **guardada ao lado** da do músico
  /// (não é a em uso); vazio quando passou a ser a em uso.
  String? _geradaAoLado;

  /// `null` = o motor decide; senão "3/4", "4/4", "6/8" (GAP do compasso).
  String? _compassoEscolhido;

  /// A alternativa cuja prévia está tocando (`null` = nenhuma).
  String? _ouvindo;

  /// A escolha do compasso foi feita **depois** de a tela mostrar o que o motor
  /// leu (os chips do cartão), e não antes (o seletor da etapa do arquivo)? O
  /// registro guarda isso: escolher vendo a sugestão pode ancorar a escolha.
  bool _escolheuVendoOMotor = false;
  String? _erroCifra;
  bool _medindoAfinacao = false;
  AfinacaoResumo? _afinacao;
  String? _erroAfinacao;
  int _afinacaoEscolhida = 0;
  bool _transcrevendo = false;
  String? _erroTranscricao;

  /// A gravação é instrumental: não é falha, é a resposta.
  bool _semVozNaGravacao = false;

  /// Onde o gate viu voz e a transcrição não trouxe palavra (mm:ss no aviso).
  List<TrechoSemTexto> _trechosSemTexto = const <TrechoSemTexto>[];
  List<ModeloWhisper> _modelosWhisper = <ModeloWhisper>[];
  String? _modeloEscolhido;
  String? _modeloTranscritor;
  List<PalavraTempo> _palavrasTranscritas = const <PalavraTempo>[];
  List<ArquivoCohere> _arquivosCohere = const <ArquivoCohere>[];
  bool _baixandoCohere = false;
  ({int recebidos, int total})? _progressoCohere;
  String? _erroCohere;
  List<ArquivoCohere> _arquivosCohere2B = const <ArquivoCohere>[];
  bool _baixandoCohere2B = false;
  ({int recebidos, int total})? _progressoCohere2B;
  String? _erroCohere2B;
  List<String> _avisosTranscricao = const <String>[];
  bool _baixandoModelo = false;
  ProgressoDoModelo? _progressoModelo;
  String? _erroModelo;
  PesosInfo? _pesos;
  String? _erroPesos;
  bool _baixandoPesos = false;
  ProgressoDoDownload? _progressoPesos;
  MemoriaParaSeparar? _memoria;
  bool _importandoStems = false;
  String? _erroImportacao;
  int _etapa = 0;
  late CaminhoDaLetra _escolha = widget.emEtapas
      ? CaminhoDaLetra.depois
      : CaminhoDaLetra.colar;
  bool _cifraEmRevisao = false;
  late final bool _desktop = widget.ehDesktop();
  late final bool _binarioWhisper = widget.verWhisper();

  /// O modelo **em uso**: o escolhido, quando está instalado. Sem escolha
  /// instalada, a transcrição fica desligada — o app não troca de modelo por
  /// conta própria.
  ModeloWhisper? get _modeloEmUso {
    for (final m in _modelosWhisper) {
      if (m.id == _modeloEscolhido && m.instalado) return m;
    }
    return null;
  }

  bool get _whisperDisponivel => _binarioWhisper && _modeloEmUso != null;

  /// O Cohere Nano está pronto quando os oito arquivos do catálogo estão
  /// instalados (hash conferido). Com ele pronto, é o transcritor usado; o
  /// Whisper fica como fallback até os sete estarem presentes.
  bool get _coherePronto =>
      _arquivosCohere.isNotEmpty && _arquivosCohere.every((a) => a.instalado);

  /// O 2B só existe no desktop; pronto quando os oito arquivos estão
  /// instalados. Instalado, ele é o transcritor escolhido (opcional desktop da
  /// ADR-0072), acima do Nano.
  bool get _cohere2BPronto =>
      _desktop &&
      _arquivosCohere2B.isNotEmpty &&
      _arquivosCohere2B.every((a) => a.instalado);

  bool get _cohereEmUso => _cohere2BPronto || _coherePronto;

  /// O modelo do Whisper só está **em uso** quando o Cohere não o substitui.
  bool get _whisperEmUso => !_cohereEmUso && _modeloEmUso != null;

  /// Há transcritor local disponível: Cohere 2B/Nano pronto ou Whisper com
  /// binário e modelo em uso.
  bool get _transcritorDisponivel =>
      _cohere2BPronto || _coherePronto || _whisperDisponivel;

  int get _totalCohereMb =>
      (_arquivosCohere.fold<int>(0, (soma, a) => soma + a.bytes.toInt()) /
              1000000)
          .round();

  int get _totalCohere2BMb =>
      (_arquivosCohere2B.fold<int>(0, (soma, a) => soma + a.bytes.toInt()) /
              1000000)
          .round();

  /// O que falta para transcrever, sem culpar o `whisper-cli` quando o Cohere
  /// só precisa ser baixado.
  String _semTranscritor(CoreL10n l10n) =>
      _binarioWhisper || _arquivosCohere.isNotEmpty
      ? l10n.transcricaoSemModelo
      : l10n.transcricaoSemWhisper;

  @override
  void initState() {
    super.initState();
    _letra.addListener(_aoMudarLetra);
    _transcricao.addListener(_aoMudarLetra);
    carregarSistema().then((valor) {
      if (mounted) setState(() => _sistema = valor);
    });
    if (_desktop) {
      unawaited(_carregarModelos());
      unawaited(_carregarArquivosCohere2B());
    }
    if (!kIsWeb) unawaited(_carregarArquivosCohere());
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_verificarSeparacaoInterrompida());
    });
  }

  Future<void> _carregarModelos() async {
    try {
      final modelos = await widget.modelosWhisper();
      if (modelos.isEmpty) return;
      final salvo = await widget.carregarModelo();
      if (!mounted) return;
      final instalados = modelos.where((m) => m.instalado).toList();
      String escolhido;
      if (salvo != null && instalados.any((m) => m.id == salvo)) {
        escolhido = salvo;
      } else if (instalados.isNotEmpty) {
        escolhido = instalados.first.id;
      } else {
        escolhido = modelos
            .firstWhere((m) => m.padrao, orElse: () => modelos.first)
            .id;
      }
      setState(() {
        _modelosWhisper = modelos;
        _modeloEscolhido = escolhido;
      });
    } on Object {
      // Sem catálogo a tela segue sem a seção; a transcrição falha alto.
    }
  }

  Future<void> _carregarArquivosCohere() async {
    try {
      final arquivos = await widget.arquivosCohere();
      if (!mounted) return;
      setState(() => _arquivosCohere = arquivos);
    } on Object {
      if (mounted) setState(() => _arquivosCohere = const <ArquivoCohere>[]);
    }
  }

  /// Baixa os arquivos que faltam do Cohere Nano, com progresso em bytes. A
  /// ponte confere o sha256 de cada arquivo antes de promovê-lo.
  Future<void> _baixarCohere() async {
    if (_baixandoCohere) return;
    setState(() {
      _baixandoCohere = true;
      _erroCohere = null;
      _progressoCohere = null;
    });
    try {
      await widget.baixarCohere(
        aoProgredir: (recebidos, total) {
          if (mounted) {
            setState(() => _progressoCohere = (
              recebidos: recebidos,
              total: total,
            ));
          }
        },
      );
      await _carregarArquivosCohere();
    } on Object catch (erro) {
      if (mounted) setState(() => _erroCohere = '$erro');
    } finally {
      if (mounted) setState(() => _baixandoCohere = false);
    }
  }

  /// Remove os arquivos do Cohere Nano, com confirmação — são 699 MB.
  Future<void> _removerCohere() async {
    if (!_coherePronto) return;
    final l10n = CoreL10n.of(context);
    final confirmou = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.modeloWhisperRemover),
        content: Text(
          l10n.modeloWhisperRemoverConfirmar(l10n.modeloCohereRotulo),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.acaoCancelar),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.modeloWhisperRemover),
          ),
        ],
      ),
    );
    if (confirmou != true || !mounted) return;
    try {
      await widget.removerCohere();
      await _carregarArquivosCohere();
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l10n.modeloWhisperRemovido)));
      }
    } on Object catch (erro) {
      if (mounted) setState(() => _erroCohere = '$erro');
    }
  }

  Future<void> _carregarArquivosCohere2B() async {
    try {
      final arquivos = await widget.arquivosCohere2B();
      if (!mounted) return;
      setState(() => _arquivosCohere2B = arquivos);
    } on Object {
      if (mounted) setState(() => _arquivosCohere2B = const <ArquivoCohere>[]);
    }
  }

  Future<void> _baixarCohere2B() async {
    if (_baixandoCohere2B) return;
    setState(() {
      _baixandoCohere2B = true;
      _erroCohere2B = null;
      _progressoCohere2B = null;
    });
    try {
      await widget.baixarCohere2B(
        aoProgredir: (recebidos, total) {
          if (mounted) {
            setState(() => _progressoCohere2B = (
              recebidos: recebidos,
              total: total,
            ));
          }
        },
      );
      await _carregarArquivosCohere2B();
    } on Object catch (erro) {
      if (mounted) setState(() => _erroCohere2B = '$erro');
    } finally {
      if (mounted) setState(() => _baixandoCohere2B = false);
    }
  }

  Future<void> _removerCohere2B() async {
    if (!_cohere2BPronto) return;
    final l10n = CoreL10n.of(context);
    final confirmou = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.modeloWhisperRemover),
        content: Text(
          l10n.modeloWhisperRemoverConfirmar(l10n.modeloCohere2bRotulo),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.acaoCancelar),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.modeloWhisperRemover),
          ),
        ],
      ),
    );
    if (confirmou != true || !mounted) return;
    try {
      await widget.removerCohere2B();
      await _carregarArquivosCohere2B();
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l10n.modeloWhisperRemovido)));
      }
    } on Object catch (erro) {
      if (mounted) setState(() => _erroCohere2B = '$erro');
    }
  }

  /// Troca o modelo em uso e **persiste** (a próxima abertura usa o mesmo).
  Future<void> _escolherModelo(String? id) async {
    if (id == null) return;
    setState(() => _modeloEscolhido = id);
    try {
      await widget.salvarModelo(id);
    } on Object catch (erro) {
      if (mounted) setState(() => _erroModelo = '$erro');
    }
  }

  /// Remove o modelo em uso, com confirmação — apagar 181 MB–1,5 GB não é
  /// acidente que se desfaça com um toque.
  Future<void> _removerModelo() async {
    final modelo = _modeloEmUso;
    if (modelo == null) return;
    final l10n = CoreL10n.of(context);
    final confirmou = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.modeloWhisperRemover),
        content: Text(l10n.modeloWhisperRemoverConfirmar(modelo.rotulo)),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.acaoCancelar),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.modeloWhisperRemover),
          ),
        ],
      ),
    );
    if (confirmou != true || !mounted) return;
    try {
      await widget.removerModelo(modelo);
      await _carregarModelos();
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l10n.modeloWhisperRemovido)));
      }
    } on Object catch (erro) {
      if (mounted) setState(() => _erroModelo = '$erro');
    }
  }

  Future<void> _baixarModelo(ModeloWhisper modelo) async {
    setState(() {
      _baixandoModelo = true;
      _erroModelo = null;
      _progressoModelo = null;
    });
    try {
      await widget.baixarModeloWhisper(
        modelo,
        aoProgredir: (p) {
          if (mounted) setState(() => _progressoModelo = p);
        },
      );
      await _carregarModelos();
    } on Object catch (erro) {
      if (mounted) setState(() => _erroModelo = '$erro');
    } finally {
      if (mounted) setState(() => _baixandoModelo = false);
    }
  }

  void _aoMudarLetra() {
    if (mounted) setState(() {});
  }

  /// A letra que vai para a cifra: “deixar para depois” não leva a que ficou
  /// digitada.
  String get _letraEmUso =>
      _escolha == CaminhoDaLetra.depois ? '' : _letra.text;

  List<PalavraTempo> get _palavrasEmUso => _escolha == CaminhoDaLetra.depois
      ? const <PalavraTempo>[]
      : _palavrasTranscritas;

  bool get _letraDecidida =>
      _escolha == CaminhoDaLetra.depois ||
      _letra.text.trim().isNotEmpty ||
      (_escolha == CaminhoDaLetra.transcrever && _semVozNaGravacao);

  /// A música que recebe a cifra: a que a gravação criou, ou a que já existia.
  String? get _idDaObra => _gravacaoSalva?.id ?? widget.versaoId;

  String _nomeDaObra(CoreL10n l10n) {
    final titulo = _gravacaoSalva?.titulo ?? '';
    return titulo.isNotEmpty
        ? titulo
        : (_gravacaoSalva?.title ??
              widget.titulo ??
              l10n.audioImportNoVersion);
  }

  Future<SongDetail?> _ler(String chordpro) async {
    try {
      return await widget.lerCifra(chordpro);
    } on Object {
      return null;
    }
  }

  /// Vai a uma etapa. A da cifra a escreve ao abrir, se ainda não há uma ou se a
  /// letra mudou: o músico vê antes de salvar (ADR-0054, emenda 2).
  void _irPara(int etapa) {
    setState(() => _etapa = etapa);
    final entrada = (
      _letraEmUso,
      _compassoEscolhido,
      _palavrasEmUso.length,
    );
    if (etapa == 3 && !_gerandoCifra && _entradaDaCifra != entrada) {
      unawaited(_gerarCifra());
    }
  }

  @override
  void dispose() {
    if (_ouvindo != null) unawaited(widget.pararPrevia().catchError((Object _) {}));
    _letra.removeListener(_aoMudarLetra);
    _transcricao.removeListener(_aoMudarLetra);
    _letra.dispose();
    _transcricao.dispose();
    super.dispose();
  }

  /// Toca (ou, se já está tocando, para) a prévia de uma alternativa do compasso.
  Future<void> _ouvirPrevia(String nome) async {
    final caminho = _caminho;
    final resumo = _resumo;
    if (caminho == null || resumo == null) return;
    final l10n = CoreL10n.of(context);
    final mensageiro = ScaffoldMessenger.of(context);
    if (_ouvindo == nome) {
      setState(() => _ouvindo = null);
      unawaited(widget.pararPrevia().catchError((Object _) {}));
      return;
    }
    setState(() => _ouvindo = nome);
    try {
      await widget.ouvirPrevia(
        caminho: caminho,
        compasso: nome,
        bpm: resumo.bpm,
        inicioS: resumo.compasso.inicioS,
      );
    } on Object {
      if (!mounted) return;
      setState(() => _ouvindo = null);
      mensageiro.showSnackBar(
        SnackBar(content: Text(l10n.audioImportCompassoOuvirFalhou)),
      );
    }
  }

  /// Mede a afinação da gravação contra a afinação escolhida (F5.1, ADR-0026).
  Future<void> _medirAfinacao() async {
    final caminho = _caminho;
    if (caminho == null) return;
    final alvos = kAfinacoes[_afinacaoEscolhida].cordas
        .map((CordaAlvo corda) => corda.hz)
        .toList();
    setState(() {
      _medindoAfinacao = true;
      _afinacao = null;
      _erroAfinacao = null;
    });
    try {
      final resultado = await widget.medirAfinacao(caminho, alvos);
      if (!mounted) return;
      setState(() => _afinacao = resultado);
    } on Object catch (erro) {
      if (!mounted) return;
      setState(() => _erroAfinacao = '$erro');
    } finally {
      if (mounted) setState(() => _medindoAfinacao = false);
    }
  }

  /// Mede a aderência da letra (do usuário) à transcrição (F4.2).
  Future<void> _medirAderencia(String fonte) async {
    setState(() {
      _medindo = true;
      _aderencia = null;
      _erroAderencia = null;
    });
    try {
      final resultado = await widget.medir(
        _letra.text,
        _transcricao.text,
        fonte,
      );
      if (!mounted) return;
      setState(() => _aderencia = resultado);
    } on Object catch (erro) {
      if (!mounted) return;
      setState(() => _erroAderencia = '$erro');
    } finally {
      if (mounted) setState(() => _medindo = false);
    }
  }

  /// Pede a confirmação da transcrição **experimental** (F4.3, termo §7.6):
  /// sem garantia, pode errar sem avisar, tempo declarado e conferência humana
  /// obrigatória. Devolve `true` só quando o músico aceita.
  Future<bool> _confirmarTranscricao() async {
    final l10n = CoreL10n.of(context);
    final confirmou = await showDialog<bool>(
      context: context,
      builder: (BuildContext contexto) => AlertDialog(
        title: Text(l10n.transcricaoTitle),
        content: Text(l10n.transcricaoWarning),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(contexto).pop(false),
            child: Text(l10n.transcricaoCancelar),
          ),
          FilledButton(
            onPressed: () => Navigator.of(contexto).pop(true),
            child: Text(l10n.transcricaoContinuar),
          ),
        ],
      ),
    );
    return confirmou ?? false;
  }

  /// Roda a transcrição experimental e preenche o campo (F4.3). Com o Cohere
  /// Nano instalado (ADR-0072), é ele o transcritor; sem ele, o Whisper.
  Future<void> _transcrever() async {
    final caminho = _caminho;
    if (caminho == null) return;
    final confirmado = await _confirmarTranscricao();
    if (!confirmado || !mounted) return;
    final l10n = CoreL10n.of(context);
    setState(() {
      _transcrevendo = true;
      _erroTranscricao = null;
      _semVozNaGravacao = false;
      _trechosSemTexto = const <TrechoSemTexto>[];
      _avisosTranscricao = const <String>[];
      _modeloTranscritor = null;
    });
    try {
      final stems = _stems;
      PerfilVocal? perfilVocal;
      if (stems != null) {
        final gate = await widget.avaliarVoz(stems, caminho);
        perfilVocal = gate.perfil;
        if (!gate.presente) {
          if (!mounted) return;
          setState(() => _semVozNaGravacao = true);
          return;
        }
      }
      if (_cohere2BPronto || _coherePronto) {
        final resultado = _cohere2BPronto
            ? await widget.transcreverCohere2B(caminho, idioma: 'auto')
            : await widget.transcreverCohere(caminho, idioma: 'auto');
        if (!mounted) return;
        if (_letra.text.trim().isEmpty) _letra.text = resultado.texto;
        _transcricao.text = resultado.texto;
        _transcricao.selection = TextSelection.collapsed(
          offset: resultado.texto.length,
        );
        setState(() {
          _modeloTranscritor = _cohere2BPronto
              ? l10n.modeloCohere2bRotulo
              : l10n.modeloCohereRotulo;
          _palavrasTranscritas = resultado.palavras;
          _avisosTranscricao = resultado.avisos;
          _trechosSemTexto = perfilVocal == null
              ? const <TrechoSemTexto>[]
              : trechosComVozSemTexto(perfilVocal, resultado.palavras);
        });
        debugPrint(
          'cohere: ${_cohere2BPronto ? l10n.modeloCohere2bRotulo : l10n.modeloCohereRotulo}',
        );
        return;
      }
      final modelo = _modeloEmUso;
      // A escolha explícita manda; o `whisper-cli` recebe o caminho, não deixa
      // o núcleo escolher "o primeiro da pasta".
      final resultado = await widget.transcrever(
        caminho,
        caminhoModelo: modelo?.caminho,
        perfilVocal: perfilVocal,
      );
      if (!mounted) return;
      // Sem letra colada, a transcrição é o rascunho dela, para conferir.
      if (_letra.text.trim().isEmpty) _letra.text = resultado.texto;
      _transcricao.text = resultado.texto;
      _transcricao.selection = TextSelection.collapsed(
        offset: resultado.texto.length,
      );
      setState(() {
        _modeloTranscritor = modelo?.rotulo;
        // O tempo das palavras cantadas segue para a geração da cifra.
        _palavrasTranscritas = resultado.palavras;
        _trechosSemTexto = perfilVocal == null
            ? const <TrechoSemTexto>[]
            : trechosComVozSemTexto(perfilVocal, resultado.palavras);
      });
      // O log do host diz qual modelo produziu o texto (atribuição do erro).
      debugPrint(
        'whisper: ${modelo?.rotulo ?? 'modelo padrão'} (${modelo?.caminho ?? 'disco'})',
      );
    } on Object catch (erro) {
      if (!mounted) return;
      setState(() => _erroTranscricao = '$erro');
    } finally {
      if (mounted) setState(() => _transcrevendo = false);
    }
  }

  /// O músico escolheu o compasso entre as **alternativas do motor** (ou tirou a
  /// escolha, voltando ao automático). A escolha é a mesma do seletor da etapa
  /// do arquivo: vai para `cifraComGrade` → `forcar_compasso`. Se a cifra já
  /// estava gerada, ela refaz com o compasso novo — senão o `{time: …}` na tela
  /// diria uma coisa e a cifra mostrada, outra.
  void _escolherCompasso(String? nome) {
    setState(() {
      _compassoEscolhido = nome;
      _escolheuVendoOMotor = nome != null;
    });
    if (_cifra != null && !_gerandoCifra) {
      unawaited(_gerarCifra());
    }
  }

  /// O músico conta o dobro ou a metade: nas músicas lentas o áudio admite as
  /// duas contagens. A escolha fica na análise, que a cifra e a partitura leem.
  Future<void> _contarAndamento(int passo) async {
    final medido = _resumoMedido;
    final caminho = _caminho;
    final oitava = (_oitava + passo).clamp(-1, 1);
    if (medido == null || caminho == null || oitava == _oitava) return;
    final resumo = oitava == 0
        ? medido
        : widget.trocarOitava(resumo: medido, dobrar: oitava > 0);
    setState(() {
      _oitava = oitava;
      _resumo = resumo;
    });
    try {
      await widget.salvar(caminho, resumo);
      if (mounted) setState(() => _erroSalvar = null);
    } on Object catch (erro) {
      if (mounted) setState(() => _erroSalvar = '$erro');
      return;
    }
    // A cifra já escrita mudou de grade: é escrita de novo.
    if (mounted && _cifra != null && !_gerandoCifra) await _gerarCifra();
  }

  /// Gera a **cifra com as barras** (F4.1) a partir do áudio + da letra do usuário.
  Future<void> _gerarCifra() async {
    final caminho = _caminho;
    if (caminho == null) return;
    setState(() {
      _gerandoCifra = true;
      _erroCifra = null;
    });
    // O par motor × escolha entra no registro **antes** de a cifra ser gerada:
    // `cifra_com_grade` reanalisa o áudio e força o compasso, e a leitura que o
    // músico viu na tela é a de `_resumo`, que a geração não toca.
    final resumoVisto = _resumo;
    final escolhido = _compassoEscolhido;
    if (resumoVisto != null && escolhido != null) {
      unawaited(
        widget
            .registrarCompasso(
              resumoVisto,
              escolhido,
              viuOMotor: _escolheuVendoOMotor,
            )
            .catchError((Object _) {
              // registrar é secundário: nunca derruba a geração da cifra
            }),
      );
    }
    try {
      final entrada = (
        _letraEmUso,
        _compassoEscolhido,
        _palavrasEmUso.length,
      );
      final titulo = _gravacaoSalva?.titulo ?? '';
      final cifra = await widget.cifraComGrade(
        caminho,
        _letraEmUso,
        titulo.isNotEmpty
            ? titulo
            : (widget.titulo ?? widget.versaoId ?? 'obra'),
        compasso: _compassoEscolhido,
        palavras: _palavrasEmUso,
      );
      // O ChordPro é **lido** e desenhado como o músico lê (acorde na sílaba),
      // não despejado como texto cru na tela (dono, 2026-12-02).
      final detalhe = await _ler(cifra);
      if (!mounted) return;
      setState(() {
        _cifra = cifra;
        _cifraDetalhe = detalhe;
        _entradaDaCifra = entrada;
        _salvouCifra = false;
        _corrigida = false;
        _cifraEmRevisao = false;
        _geradaAoLado = null;
        _erroSalvarCifra = null;
      });
    } on Object catch (erro) {
      if (!mounted) return;
      setState(() => _erroCifra = '$erro');
    } finally {
      if (mounted) setState(() => _gerandoCifra = false);
    }
  }

  /// Salva a cifra que está na tela e vai ao Pronto. “Em revisão” grava a marca no
  /// próprio ChordPro, e ela viaja com a cifra para a biblioteca e para a banda.
  Future<void> _salvarCifra({required bool emRevisao}) async {
    final texto = _cifra;
    final resumo = _resumo;
    final caminho = _caminho;
    if (texto == null || resumo == null || caminho == null) return;
    if (_gerandoCifra || _salvandoCifra) return;
    final desejado = definirEstadoDaCifra(texto, emRevisao: emRevisao);
    if (_salvouCifra && desejado == texto) return _irPara(4);
    setState(() {
      _salvandoCifra = true;
      _erroSalvarCifra = null;
    });
    try {
      // A gravação que não entrou na biblioteca ganha outra chance aqui.
      if (_idDaObra == null) await _salvarGravacao(caminho, resumo);
      final id = _idDaObra;
      if (id == null) throw StateError(_erroGravacao ?? 'sem obra');
      final salvar = _corrigida ? widget.salvarCorrecao : widget.salvarCifraTexto;
      final resultado = await salvar(id, desejado);
      final detalhe = await _ler(desejado);
      if (!mounted) return;
      final aviso = avisoDaGravacao(resultado);
      setState(() {
        _cifra = desejado;
        _cifraDetalhe = detalhe;
        _salvouCifra = true;
        _cifraEmRevisao = emRevisao;
        _geradaAoLado = aviso.situacao == SituacaoDaGravacao.aoLado
            ? aviso.alvo
            : null;
        _etapa = 4;
      });
      // A oferta de enviar à banda segue a cifra em uso: a que ficou ao lado não é
      // cifra nova da música. Só numa banda.
      if (aviso.situacao == SituacaoDaGravacao.primeira ||
          aviso.situacao == SituacaoDaGravacao.trocada) {
        oferecerEnvioDaEmUso(context, CoreL10n.of(context).obraCifraGerada, id);
      }
    } on Object catch (erro) {
      if (mounted) setState(() => _erroSalvarCifra = '$erro');
    } finally {
      if (mounted) setState(() => _salvandoCifra = false);
    }
  }

  /// Passa a usar a cifra gerada que ficou ao lado; a do músico continua no
  /// histórico da obra.
  Future<void> _usarAGerada() async {
    final id = _idDaObra;
    final rev = _geradaAoLado;
    if (id == null || rev == null) return;
    final l10n = CoreL10n.of(context);
    final mensageiro = ScaffoldMessenger.of(context);
    try {
      await widget.usarRevisao(baseDir: bibliotecaDir(), id: id, rev: rev);
      if (!mounted) return;
      setState(() => _geradaAoLado = null);
      // Passar a usar a gerada deixa uma cifra nova em uso: a oferta vem junto.
      dizerEOferecerEnvio(context, l10n.revisaoUsandoGerada, id);
    } on Object catch (erro) {
      avisarErro(mensageiro, l10n.comumNaoDeuCerto, erro);
    }
  }

  /// Corrige a cifra no editor nativo (ADR-0057, fatia 3). A correção vira a revisão
  /// `digitada` em uso (ADR-0040 §4): extrair de novo não passa por cima dela.
  Future<void> _corrigirCifra() async {
    final id = _idDaObra;
    final texto = _cifra;
    if (id == null || texto == null || _gerandoCifra) return;
    final l10n = CoreL10n.of(context);
    final titulo = _nomeDaObra(l10n);
    final editada = await widget.abrirEditor(
      context,
      id: id,
      titulo: titulo,
      textoInicial: texto,
      salvar: (chordpro) => widget.salvarCorrecao(id, chordpro),
    );
    if (!mounted || editada == null) return;
    final detalhe = await _ler(editada.texto);
    if (!mounted) return;
    final aviso = avisoDaGravacao(editada.resultado);
    setState(() {
      _cifra = editada.texto;
      _cifraDetalhe = detalhe;
      _salvouCifra = true;
      _corrigida = true;
      _cifraEmRevisao = textoDaCifraEmRevisao(editada.texto);
      _geradaAoLado = aviso.situacao == SituacaoDaGravacao.aoLado
          ? aviso.alvo
          : null;
    });
    final avisou = mostrarAvisoDaGravacao(
      context,
      resultado: editada.resultado,
      id: id,
      titulo: titulo,
      aoMudar: () => _recarregarCifraDaObra(id),
      usar: widget.usarRevisao,
    );
    if (!avisou) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.cifraSalvaNaObra)));
    }
  }

  Future<void> _recarregarCifraDaObra(String id) async {
    try {
      final texto = await carregarDaBiblioteca(
        baseDir: bibliotecaDir(),
        id: id,
      );
      final detalhe = await _ler(texto);
      if (!mounted) return;
      setState(() {
        _cifra = texto;
        _cifraDetalhe = detalhe;
        _salvouCifra = true;
        _cifraEmRevisao = textoDaCifraEmRevisao(texto);
        _geradaAoLado = null;
      });
    } on Object {
      // O toque pode chegar depois de a tela ter fechado: não derruba.
    }
  }

  Future<void> _importar() async {
    final caminho = await widget.escolher();
    if (caminho == null) return; // o usuário cancelou: nada a fazer
    // Nada da gravação anterior passa para esta.
    _letra.clear();
    _transcricao.clear();
    setState(() {
      _rodando = true;
      _etapa = 0;
      if (_caminho != null) _compassoEscolhido = null;
      if (widget.emEtapas) _escolha = CaminhoDaLetra.depois;
      _cifraEmRevisao = false;
      _cifra = null;
      _cifraDetalhe = null;
      _entradaDaCifra = null;
      _salvouCifra = false;
      _corrigida = false;
      _geradaAoLado = null;
      _erroCifra = null;
      _erroSalvarCifra = null;
      _palavrasTranscritas = const <PalavraTempo>[];
      _trechosSemTexto = const <TrechoSemTexto>[];
      _semVozNaGravacao = false;
      _erroTranscricao = null;
      _modeloTranscritor = null;
      _aderencia = null;
      _erroAderencia = null;
      _afinacao = null;
      _erroAfinacao = null;
      _resumo = null;
      _resumoMedido = null;
      _oitava = 0;
      _erro = null;
      _progresso = null;
      _caminho = caminho;
      _erroSalvar = null;
      _anexouOk = false;
      _erroAnexar = null;
      _gravacaoSalva = null;
      _erroGravacao = null;
      _stems = null;
      _grupos = null;
      _agrupando = false;
      _erroGrupos = null;
      _erroStems = null;
      _pesos = null;
      _erroPesos = null;
      _progressoPesos = null;
      _material = null;
      _erroMaterial = null;
      _motivoMix = null;
      _classificando = false;
    });
    await for (final evento in widget.analisar(caminho)) {
      if (!mounted) return;
      setState(() {
        _progresso = evento;
        if (evento.etapa == EtapaAnalise.concluida) {
          _rodando = false;
          // O evento final carrega o resumo OU o erro — nunca os dois.
          _resumo = evento.resumo;
          _resumoMedido = evento.resumo;
          _oitava = 0;
          _erro = evento.erro;
        }
      });
    }
    final resumo = _resumo;
    if (resumo != null) {
      await _persistir(caminho, resumo);
      // O peso do separador só importa depois da análise: é quando separar
      // passa a ser uma opção na tela (ADR-0027).
      await _carregarPesos();
    }
  }

  /// Identifica o material sob demanda (9,6 MB de pesos + dois ONNX): a
  /// análise musical não espera por ele, e a falha não invalida a importação.
  Future<void> _identificarMaterial() async {
    final caminho = _caminho;
    if (caminho == null || _classificando) return;
    setState(() {
      _classificando = true;
      _erroMaterial = null;
      _motivoMix = null;
      _material = null;
    });
    try {
      final triagem = await widget.triagem(
        baseDir: bibliotecaDir(),
        caminho: caminho,
      );
      if (triagem.rotulo == 'mix' || triagem.rotulo == 'suspeita') {
        if (mounted) setState(() => _motivoMix = triagem.razao);
        return;
      }
      final resultado = await widget.classificar(caminho);
      if (mounted) setState(() => _material = resultado);
    } on Object catch (erro) {
      if (mounted) setState(() => _erroMaterial = '$erro');
    } finally {
      if (mounted) setState(() => _classificando = false);
    }
  }

  /// Salva a análise (por conteúdo) e, quando há versão, **anexa a gravação**.
  Future<void> _persistir(String caminho, ResumoAnalise resumo) async {
    try {
      await widget.salvar(caminho, resumo);
      if (mounted) {
        setState(() {
          _erroSalvar = null;
        });
      }
    } on Object catch (erro) {
      if (mounted) {
        setState(() {
          _erroSalvar = '$erro';
        });
      }
    }
    final versaoId = widget.versaoId;
    if (versaoId == null) {
      // Sem versão: a gravação vira uma **versão nova** na biblioteca. Sem isso
      // o import morria no cache da análise e o dono perdia tudo ao fechar o app
      // (medido em 2026-12-01).
      await _salvarGravacao(caminho, resumo);
      return;
    }
    try {
      await widget.anexar(versaoId, caminho);
      if (mounted) {
        setState(() {
          _anexouOk = true;
          _erroAnexar = null;
        });
      }
    } on Object catch (erro) {
      if (mounted) {
        setState(() {
          _anexouOk = false;
          _erroAnexar = '$erro';
        });
      }
    }
  }

  /// Salva a gravação na biblioteca (avulsa). O título vem do arquivo; o tom, só
  /// quando o motor **decidiu** — a tela não inventa.
  Future<void> _salvarGravacao(String caminho, ResumoAnalise resumo) async {
    // O **ciclo** (presença de I/IV/V) é o melhor estimador medido; o perfil é
    // a reserva. A tela não escolhe por conta própria.
    final tom =
        resumo.fundida?.nome ?? resumo.ciclo?.nome ?? resumo.tonalidade.nome;
    try {
      final partes = partesDaGravacao(
        metadados: resumo.metadados,
        caminho: caminho,
      );
      final salva = await widget.salvarGravacao(
        caminho,
        // Título **cru** (sem "Artista,"): a composição é do núcleo.
        titulo: partes.vazia ? 'Gravação' : partes.titulo,
        tom: tom == '—' ? null : tom,
      );
      // Os dados da obra (título/artista/álbum/ano) vão para o metadado: é o que
      // permite editar depois e compor `Artista, Música (Álbum, Ano)`.
      SongSummary comDados = salva;
      try {
        comDados = await widget.editarDados(
          salva.id,
          titulo: partes.vazia ? 'Gravação' : partes.titulo,
          artista: partes.artista,
          album: partes.album,
          ano: partes.ano,
          faixa: partes.faixa,
        );
      } on Object {
        comDados = salva;
      }
      // A obra nasce **com notação**: a cifra vem dos acordes que o motor já
      // leu. Sem isto o import salvava a gravação e a biblioteca abria vazia.
      SongSummary comCifra = comDados;
      try {
        comCifra = await widget.salvarCifra(salva.id, resumo);
      } on Object {
        // A gravação já está salva; a cifra pode ser gerada depois pela biblioteca.
        comCifra = comDados;
      }
      if (mounted) {
        setState(() {
          _gravacaoSalva = comCifra;
          _erroGravacao = null;
        });
      }
    } on Object catch (erro) {
      if (mounted) setState(() => _erroGravacao = '$erro');
    }
  }

  /// Confirmação antes de apagar os stems guardados da gravação.
  Future<bool> _confirmarExclusaoDeStems(CoreL10n l10n) async {
    final resposta = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.stemsExcluirTitulo),
        content: Text(l10n.stemsExcluirMensagem),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(l10n.comumCancelar),
          ),
          FilledButton(
            key: const Key('confirmar-excluir-stems'),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(l10n.comumExcluir),
          ),
        ],
      ),
    );
    return resposta ?? false;
  }

  /// Apaga os stems guardados e deixa a tela pronta para separar/importar de
  /// novo (sem apagar a mix, a análise ou a cifra da obra).
  Future<void> _excluirStems() async {
    final caminho = _caminho;
    if (caminho == null) return;
    final l10n = CoreL10n.of(context);
    if (!await _confirmarExclusaoDeStems(l10n)) return;
    if (!mounted) return;
    setState(() {
      _erroStems = null;
      _erroImportacao = null;
    });
    try {
      await widget.excluirStems(caminho);
      if (!mounted) return;
      setState(() {
        _stems = null;
        _grupos = null;
        _agrupando = false;
        _erroGrupos = null;
      });
    } on Object catch (erro) {
      if (mounted) setState(() => _erroStems = '$erro');
    }
  }

  /// Apaga os stems guardados **e** separa de novo com o separador local.
  Future<void> _separarNovamente() async {
    final caminho = _caminho;
    if (caminho == null) return;
    final l10n = CoreL10n.of(context);
    if (!await _confirmarExclusaoDeStems(l10n)) return;
    if (!mounted) return;
    setState(() {
      _erroStems = null;
      _erroImportacao = null;
    });
    try {
      await widget.excluirStems(caminho);
      if (!mounted) return;
      setState(() {
        _stems = null;
        _grupos = null;
        _agrupando = false;
        _erroGrupos = null;
      });
      await _separar(caminho);
    } on Object catch (erro) {
      if (mounted) setState(() => _erroStems = '$erro');
    }
  }

  /// Rola até o cartão dos cinco stems depois que ele entra na lista — na
  /// tela estreita o painel nasce abaixo do botão e sem isto o toque parecia
  /// não ter feito nada.
  void _revelarGrupos() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final ctx = _chaveGrupos.currentContext;
      if (ctx == null) return;
      unawaited(
        Scrollable.ensureVisible(
          ctx,
          alignment: 0.05,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        ),
      );
    });
  }

  /// Agrupa os seis stems nos cinco do produto (ADR-0033), sob demanda.
  Future<void> _agrupar() async {
    if (_agrupando) return;
    if (_grupos != null) {
      _revelarGrupos();
      return;
    }
    final stems = _stems;
    if (stems == null) return;
    setState(() {
      _agrupando = true;
      _erroGrupos = null;
    });
    try {
      final grupos = await widget.agrupar(stems);
      if (!mounted || !identical(_stems, stems)) return;
      setState(() {
        _grupos = grupos;
        _agrupando = false;
        _erroGrupos = null;
      });
      _revelarGrupos();
    } catch (erro) {
      if (!mounted) return;
      setState(() {
        _agrupando = false;
        _erroGrupos = '$erro';
      });
    }
  }

  /// Avisa uma vez, ao abrir a tela, que a tentativa anterior foi interrompida
  /// pelo sistema (o marcador só existe se o processo morreu no meio).
  Future<void> _verificarSeparacaoInterrompida() async {
    final interrompida = await widget.consumirSeparacaoInterrompida();
    if (!interrompida || !mounted) return;
    await alertarSeparacaoInterrompida(context, CoreL10n.of(context));
  }

  /// Separa os stems (F2.1) — o motor separa uma vez e serve do cache depois.
  /// O progresso exibido é a fração real de chunks concluídos vinda da ponte.
  Future<void> _separar(String caminho) async {
    final l10n = CoreL10n.of(context);
    final memoria = _memoria;
    if (memoria != null &&
        !await confirmarSeparacaoComPoucaMemoria(context, l10n, memoria)) {
      return;
    }
    if (!mounted) return;
    setState(() {
      _separando = true;
      _etapaSeparacao = EtapaSeparacao.preparando;
      _progressoSeparacao = 0;
      _stems = null;
      _grupos = null;
      _agrupando = false;
      _erroGrupos = null;
      _erroStems = null;
    });
    String? falha;
    final soltarTela = segurarTelaAcesa();
    try {
      await for (final evento in widget.separarComProgresso(caminho)) {
        if (!mounted) return;
        if (evento.erro != null) {
          falha = evento.erro;
        } else if (evento.stems != null) {
          setState(() {
            _stems = evento.stems;
            _etapaSeparacao = EtapaSeparacao.concluida;
            _progressoSeparacao = 1;
          });
        } else {
          setState(() {
            _etapaSeparacao = evento.etapa;
            _progressoSeparacao = evento.fracao.clamp(0.0, 1.0).toDouble();
          });
        }
      }
      if (falha == null && _stems == null) {
        falha = l10n.separacaoFalhouSemMotivo;
      }
    } on Object catch (erro) {
      falha = '$erro';
    } finally {
      soltarTela();
    }
    if (!mounted) return;
    setState(() {
      _separando = false;
      if (falha != null) _erroStems = falha;
    });
    if (falha != null && mounted) {
      await alertarFalhaSeparacao(context, l10n, falha);
    }
  }

  /// Carrega o estado do peso do separador (ADR-0027) — só depois de haver
  /// análise, porque é aí que a separação vira uma opção de verdade.
  Future<void> _carregarPesos() async {
    try {
      final info = await widget.informacoesPesos();
      if (mounted) {
        setState(() {
          _pesos = info;
          _erroPesos = null;
        });
      }
    } on Object catch (erro) {
      if (mounted) setState(() => _erroPesos = '$erro');
    }
    try {
      final memoria = await widget.diagnosticoMemoria();
      if (mounted) setState(() => _memoria = memoria);
    } on Object {
      // Sem leitura da memória, não se bloqueia a separação: o aviso é só
      // informativo e o usuário pode tentar (ADR-0062).
    }
  }

  /// Relê a memória: o aviso é do **momento** (apps abertos), não do aparelho.
  Future<void> _verificarMemoria() async {
    try {
      final memoria = await widget.diagnosticoMemoria();
      if (mounted) setState(() => _memoria = memoria);
    } on Object catch (erro) {
      if (mounted) setState(() => _erroPesos = '$erro');
    }
  }

  /// Baixa o peso com progresso **e** o instala (a ponte confere o sha256).
  Future<void> _baixarPesos() async {
    setState(() {
      _baixandoPesos = true;
      _erroPesos = null;
      _progressoPesos = null;
    });
    try {
      final info = await widget.baixarPesos((progresso) {
        if (mounted) setState(() => _progressoPesos = progresso);
      });
      if (mounted) setState(() => _pesos = info);
    } on Object catch (erro) {
      if (mounted) setState(() => _erroPesos = '$erro');
    } finally {
      if (mounted) setState(() => _baixandoPesos = false);
    }
  }

  /// Instala um peso que o usuário já tem — o caminho sem rede.
  Future<void> _instalarPesosDeArquivo() async {
    final caminho = await widget.escolherPesos();
    if (caminho == null) return; // cancelou: nada a fazer
    setState(() {
      _baixandoPesos = true;
      _erroPesos = null;
      _progressoPesos = null;
    });
    try {
      final info = await widget.instalarPesos(caminho);
      if (mounted) setState(() => _pesos = info);
    } on Object catch (erro) {
      if (mounted) setState(() => _erroPesos = '$erro');
    } finally {
      if (mounted) setState(() => _baixandoPesos = false);
    }
  }

  /// Importa os stems feitos no host (E-005): o caminho alternativo para quem
  /// prefere separar no computador ou foi avisado da memória baixa.
  Future<void> _importarStems() async {
    final caminho = _caminho;
    if (caminho == null) return;
    final arquivos = await widget.escolherStems();
    if (arquivos == null) return; // cancelou
    setState(() {
      _importandoStems = true;
      _erroImportacao = null;
      _erroStems = null;
    });
    try {
      final stems = await widget.importarStems(caminho, arquivos);
      if (mounted) {
        setState(() {
          _stems = stems;
          _grupos = null;
          _agrupando = false;
          _erroGrupos = null;
        });
      }
    } on Object catch (erro) {
      if (mounted) setState(() => _erroImportacao = '$erro');
    } finally {
      if (mounted) setState(() => _importandoStems = false);
    }
  }

  /// Botão **Finalizar** do Pronto: sai do fluxo e abre a tela inicial (Início).
  void _finalizarImportacao() {
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => widget.abrirInicio()),
      (route) => false,
    );
  }

  /// Abre o Estudo com a **gravação**. O mixer de stems saiu em 2026-12-02 (GAP
  /// da separação automática): o Estudo toca o áudio, com velocidade e loop.
  Future<void> _abrirEstudo(CoreL10n l10n) async {
    final caminho = _caminho;
    if (caminho == null) return;
    final resumo = _resumo;
    // A cifra vai para o Estudo — é o que o músico espera ler enquanto ouve.
    SongDetail? cifra;
    final id = _idDaObra;
    if (id != null) {
      try {
        cifra = await widget.lerCifra(
          await carregarDaBiblioteca(baseDir: bibliotecaDir(), id: id),
        );
      } on Object {
        cifra = null;
      }
    }
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => StudyPage(
          titulo: _nomeDaObra(l10n),
          mix: caminho,
          bpm: resumo?.bpm,
          cifra: cifra,
          obraId: id,
          acordes: resumo?.acordes ?? const <TrechoAcorde>[],
          stems: _stems,
        ),
      ),
    );
  }

  /// Abre a música no Palco. Voltar dali sai da importação, que já acabou.
  void _abrirNoPalco(SongSummary obra) =>
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => SongReaderPage(
            input: '',
            biblioteca: <SongSummary>[obra],
            indiceNaBiblioteca: 0,
            diretorioBase: bibliotecaDir(),
          ),
        ),
      );

  /// Etapa 1: o arquivo, a duração e o compasso, que é decisão de leitura e fica
  /// junto da escolha do arquivo (dono, 2026-12-06).
  List<Widget> _etapaArquivo(CoreL10n l10n) {
    final caminho = _caminho;
    final duracao = _resumo?.duracaoS;
    return <Widget>[
      if (caminho != null)
        KentronCard(
          child: Row(
            spacing: 12,
            children: <Widget>[
              const Icon(Icons.audio_file_outlined),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      nomeDoArquivo(caminho),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    if (duracao != null) Text(_duracao(duracao)),
                  ],
                ),
              ),
              TextButton(
                key: const Key('import-trocar'),
                onPressed: _rodando ? null : _importar,
                child: Text(l10n.audioImportTrocar),
              ),
            ],
          ),
        ),
      if (!widget.emEtapas)
        FilledButton.icon(
          onPressed: _rodando ? null : _importar,
          icon: const Icon(Icons.audio_file_outlined),
          label: Text(l10n.audioImportPick),
        ),
      const SizedBox(height: 12),
      Row(
        spacing: 12,
        children: <Widget>[
          Text(l10n.audioImportTime),
          Expanded(
            child: DropdownButton<String?>(
            isExpanded: true,
            value: _compassoEscolhido,
            onChanged: _rodando
                ? null
                : (valor) => setState(() {
                    _compassoEscolhido = valor;
                    _escolheuVendoOMotor = false;
                  }),
            items: <DropdownMenuItem<String?>>[
              // `null` é a escolha automática, não a abstenção do motor.
              DropdownMenuItem<String?>(
                value: null,
                child: Text(l10n.audioImportCompassoAuto),
              ),
              for (final nome in compassosDoSeletor)
                DropdownMenuItem<String?>(value: nome, child: Text(nome)),
            ],
            ),
          ),
        ],
      ),
      const SizedBox(height: 8),
      Text(l10n.audioImportHint),
      const SizedBox(height: 16),
      if (_rodando) _ProgressoDeAnalise(evento: _progresso, l10n: l10n),
      if (_erro != null)
        AreaDeErro(
          mensagem: l10n.audioImportFailed,
          detalheTecnico: _erro!,
          onTentarNovamente: _importar,
        ),
    ];
  }

  /// O que é de poucos fica atrás de um toque, com o nome do que há ali dentro.
  Widget _maisFerramentas(String onde, String oQue, List<Widget> filhos) =>
      Padding(
        padding: const EdgeInsets.only(top: 16),
        child: ExpansionTile(
          // Guarda o aberto quando entra uma linha acima e quando a lista rola
          // para longe.
          key: PageStorageKey<String>('import-ferramentas-$onde-aberto'),
          initiallyExpanded: !widget.emEtapas,
          tilePadding: EdgeInsets.zero,
          childrenPadding: const EdgeInsets.only(bottom: 8),
          expandedCrossAxisAlignment: CrossAxisAlignment.start,
          title: Text(CoreL10n.of(context).audioImportMaisFerramentas),
          subtitle: Text(oQue),
          children: <Widget>[
            // O campo de texto guarda a rolagem no mesmo `PageStorage`. Sem um
            // lugar próprio, ele lê o “aberto” do bloco como posição e a tela
            // quebra.
            KeyedSubtree(
              key: PageStorageKey<String>('import-ferramentas-$onde-conteudo'),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: filhos,
              ),
            ),
          ],
        ),
      );

  /// Etapa 2: tom, andamento e compasso. O resto fica em “Mais ferramentas”.
  List<Widget> _etapaResultado(CoreL10n l10n) {
    final cores = Theme.of(context).colorScheme;
    final resumo = _resumo;
    return <Widget>[
      if (resumo != null)
        _ResumoDaAnalise(
          resumo: resumo,
          l10n: l10n,
          compassoEscolhido: _compassoEscolhido,
          aoEscolherCompasso: _escolherCompasso,
          oitava: _oitava,
          aoContarAndamento: _contarAndamento,
          ouvindo: _ouvindo,
          aoOuvirCompasso: kIsWeb ? null : _ouvirPrevia,
        ),
      if (_gravacaoSalva != null)
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Text(l10n.audioImportNaBiblioteca(_gravacaoSalva!.title)),
        ),
      if (_anexouOk)
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Text(l10n.audioImportAttached),
        ),
      if (_erroGravacao != null)
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: FraseDeErro(
            l10n.audioImportNaBibliotecaFalhou,
            detalhe: _erroGravacao!,
          ),
        ),
      if (_erroSalvar != null)
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: FraseDeErro(
            l10n.audioImportSaveFailed,
            detalhe: _erroSalvar!,
          ),
        ),
      if (_erroAnexar != null)
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: FraseDeErro(
            l10n.audioImportAttachFailed,
            detalhe: _erroAnexar!,
          ),
        ),
      if (resumo != null && _caminho != null) ...<Widget>[
        if (_separando)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: ProgressoDaSeparacao(
              etapa: _etapaSeparacao,
              fracao: _progressoSeparacao,
              l10n: l10n,
            ),
          ),
        if (_erroStems != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: FraseDeErro(
              l10n.audioImportSeparateFailed,
              detalhe: _erroStems!,
            ),
          ),
        if (_stems != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              _stems!.cacheado
                  ? l10n.audioImportStemsProntosDeAntes
                  : l10n.audioImportStemsProntosAgora,
            ),
          ),
        _maisFerramentas(
          'resultado',
          l10n.audioImportFerramentasDoResultado,
          <Widget>[
            _PesosDoSeparador(
              pesos: _pesos,
              erro: _erroPesos,
              baixando: _baixandoPesos,
              progresso: _progressoPesos,
              l10n: l10n,
              onBaixar: _baixarPesos,
              onInstalarDeArquivo: _instalarPesosDeArquivo,
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: <Widget>[
                OutlinedButton.icon(
                  // O separador de stems **não** é limitado pela memória: abaixo do
                  // recomendado a tela avisa e o usuário confirma se quer tentar
                  // (ADR-0062).
                  onPressed: (_separando || (_pesos != null && !_pesos!.instalado))
                      ? null
                      : () => _separar(_caminho!),
                  icon: const Icon(Icons.graphic_eq, size: 18),
                  label: Text(l10n.audioImportSeparate),
                ),
                IconButton(
                  key: const Key('audio-import-separacao-info'),
                  tooltip: l10n.separacaoInfoTitulo,
                  onPressed: () => mostrarInfoSeparacao(context, l10n),
                  icon: const Icon(Icons.info_outline, size: 20),
                ),
              ],
            ),
            // O aviso é da **separação local**, não do download: o cartão do
            // peso acima continua sempre liberado (baixar 136 MB não precisa de
            // RAM). Ficava lá e o dono leu como "não posso baixar" (2026-12-06).
            // Abaixo do recomendado é só aviso; o botão acima segue acionável.
            if (_memoria != null && !_memoria!.pode)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      l10n.separacaoIncompativelLocal,
                      style: TextStyle(color: cores.tertiary),
                    ),
                    if (_memoria!.motivo != null)
                      Text(
                        _memoria!.motivo!,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    TextButton(
                      onPressed: _verificarMemoria,
                      child: Text(l10n.separacaoVerificarDeNovo),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: _importandoStems ? null : _importarStems,
              icon: const Icon(Icons.folder_open_outlined, size: 18),
              label: Text(l10n.stemsImportar),
            ),
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                l10n.stemsImportarDica,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
            if (_importandoStems)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: LinearProgressIndicator(),
              ),
            if (_erroImportacao != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: FraseDeErro(
                  fraseDoNucleo(l10n, _erroImportacao!, l10n.stemsImportarFalhou),
                  detalhe: _erroImportacao!,
                ),
              ),
            if (_stems != null && _erroImportacao == null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(l10n.stemsImportados),
              ),
            if (_stems != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: <Widget>[
                    OutlinedButton.icon(
                      key: const Key('audio-import-ver-cinco'),
                      icon: _agrupando
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.layers),
                      label: Text(l10n.stemsVerCinco),
                      onPressed: _agrupando ? null : _agrupar,
                    ),
                    OutlinedButton.icon(
                      key: const Key('audio-import-separar-novamente'),
                      icon: const Icon(Icons.refresh, size: 18),
                      label: Text(l10n.stemsExcluirESeparar),
                      onPressed:
                          (_separando ||
                              _importandoStems ||
                              (_pesos != null && !_pesos!.instalado))
                          ? null
                          : _separarNovamente,
                    ),
                    TextButton.icon(
                      key: const Key('audio-import-excluir-stems'),
                      icon: const Icon(Icons.delete_outline, size: 18),
                      label: Text(l10n.stemsExcluir),
                      onPressed: (_separando || _importandoStems)
                          ? null
                          : _excluirStems,
                    ),
                  ],
                ),
              ),
            if (_erroGrupos != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: FraseDeErro(
                  l10n.stemsCincoFalhou,
                  key: const Key('audio-import-cinco-erro'),
                  detalhe: _erroGrupos!,
                ),
              ),
            if (_grupos != null)
              Padding(
                key: _chaveGrupos,
                padding: const EdgeInsets.only(top: 12),
                child: GruposDeStems(grupos: _grupos!),
              ),
            SecaoMaterial(
              material: _material,
              classificando: _classificando,
              erro: _erroMaterial,
              motivoMix: _motivoMix,
              onIdentificar: _identificarMaterial,
              l10n: l10n,
            ),
            _LeiturasDeQuemEstuda(
              resumo: resumo,
              l10n: l10n,
              caminho: _caminho,
              separada: _stems != null,
              idDaMusica: () async {
                final caminho = _caminho;
                if (_idDaObra == null && caminho != null) {
                  await _salvarGravacao(caminho, resumo);
                }
                return _idDaObra;
              },
            ),
          ],
        ),
      ],
    ];
  }

  /// Etapa 3: a letra, em três caminhos.
  List<Widget> _etapaLetra(CoreL10n l10n) {
    final cores = Theme.of(context).colorScheme;
    final lista = !widget.emEtapas;
    final podeTranscrever =
        _coherePronto ||
        _cohere2BPronto ||
        (_desktop && _binarioWhisper) ||
        _arquivosCohere.isNotEmpty;
    final transcrever = _escolha == CaminhoDaLetra.transcrever;
    return <Widget>[
      if (lista)
        const SizedBox(height: 24)
      else ...<Widget>[
        Text(
          l10n.audioImportLetraPergunta,
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 8),
        RadioGroup<CaminhoDaLetra>(
          groupValue: _escolha,
          onChanged: (escolha) {
            if (escolha != null) setState(() => _escolha = escolha);
          },
          child: Column(
            children: <Widget>[
              RadioListTile<CaminhoDaLetra>(
                key: const Key('import-colar-letra'),
                contentPadding: EdgeInsets.zero,
                value: CaminhoDaLetra.colar,
                title: Text(l10n.audioImportLetraColar),
                subtitle: Text(l10n.audioImportLetraColarDica),
              ),
              RadioListTile<CaminhoDaLetra>(
                key: const Key('import-sem-letra'),
                contentPadding: EdgeInsets.zero,
                value: CaminhoDaLetra.depois,
                title: Text(l10n.audioImportSemLetra),
                subtitle: Text(l10n.audioImportSemLetraDica),
              ),
              RadioListTile<CaminhoDaLetra>(
                key: const Key('import-transcrever-letra'),
                contentPadding: EdgeInsets.zero,
                enabled: podeTranscrever,
                value: CaminhoDaLetra.transcrever,
                title: Text(l10n.audioImportLetraTranscrever),
                subtitle: Text(
                  !_desktop && !_coherePronto && _arquivosCohere.isEmpty
                      ? l10n.transcricaoDesktopOnly
                      : podeTranscrever
                      ? l10n.audioImportLetraTranscreverDica
                      : _semTranscritor(l10n),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
      ],
      if (lista || transcrever) ...<Widget>[
        // Os **modelos da transcrição** (F4.3, ADR-0072): o Cohere Nano é
        // usado quando os oito arquivos estão instalados; o Whisper fica como
        // reserva, com o small como padrão — o de melhor erro medido. Os pesos
        // vão para a pasta de dados do app, não para /tmp.
        if (_arquivosCohere.isNotEmpty ||
            (_desktop &&
                (_modelosWhisper.isNotEmpty || _arquivosCohere2B.isNotEmpty))) ...<Widget>[
          KentronSectionTitle(l10n.modeloWhisperTitulo),
          const SizedBox(height: 4),
          if (_arquivosCohere.isNotEmpty) ...<Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        l10n.modeloCohereRotulo,
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _coherePronto
                            ? _cohere2BPronto
                                  ? l10n.modeloWhisperInstalado
                                  : '${l10n.modeloWhisperInstalado} · ${l10n.modeloWhisperEmUso}'
                            : l10n.modeloCohereDica,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                if (_coherePronto)
                  TextButton.icon(
                    key: const Key('cohere-remover'),
                    onPressed: _baixandoCohere ? null : _removerCohere,
                    icon: const Icon(Icons.delete_outline, size: 18),
                    label: Text(l10n.modeloWhisperRemover),
                  ),
              ],
            ),
            if (_baixandoCohere) ...<Widget>[
              const SizedBox(height: 6),
              LinearProgressIndicator(
                value:
                    _progressoCohere == null || _progressoCohere!.total <= 0
                    ? null
                    : (_progressoCohere!.recebidos / _progressoCohere!.total)
                          .clamp(0.0, 1.0),
              ),
              if (_progressoCohere != null)
                Text(
                  l10n.modeloWhisperBaixando(
                    (_progressoCohere!.recebidos / 1000000).round(),
                    (_progressoCohere!.total / 1000000).round(),
                  ),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
            ] else if (!_coherePronto) ...<Widget>[
              const SizedBox(height: 6),
              OutlinedButton.icon(
                key: const Key('cohere-baixar'),
                onPressed: _baixarCohere,
                icon: const Icon(Icons.download_outlined, size: 18),
                label: Text(l10n.modeloWhisperBaixar(_totalCohereMb)),
              ),
            ],
            if (_erroCohere != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: FraseDeErro(
                  l10n.modeloWhisperFalhou,
                  detalhe: _erroCohere!,
                ),
              ),
          ],
          if (_desktop && _arquivosCohere2B.isNotEmpty) ...<Widget>[
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        l10n.modeloCohere2bRotulo,
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _cohere2BPronto
                            ? '${l10n.modeloWhisperInstalado} · ${l10n.modeloWhisperEmUso}'
                            : l10n.modeloCohere2bDica,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                if (_cohere2BPronto)
                  TextButton.icon(
                    key: const Key('cohere2b-remover'),
                    onPressed: _baixandoCohere2B ? null : _removerCohere2B,
                    icon: const Icon(Icons.delete_outline, size: 18),
                    label: Text(l10n.modeloWhisperRemover),
                  ),
              ],
            ),
            if (_baixandoCohere2B) ...<Widget>[
              const SizedBox(height: 6),
              LinearProgressIndicator(
                value:
                    _progressoCohere2B == null ||
                        _progressoCohere2B!.total <= 0
                    ? null
                    : (_progressoCohere2B!.recebidos /
                              _progressoCohere2B!.total)
                          .clamp(0.0, 1.0),
              ),
              if (_progressoCohere2B != null)
                Text(
                  l10n.modeloWhisperBaixando(
                    (_progressoCohere2B!.recebidos / 1000000).round(),
                    (_progressoCohere2B!.total / 1000000).round(),
                  ),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
            ] else if (!_cohere2BPronto) ...<Widget>[
              const SizedBox(height: 6),
              OutlinedButton.icon(
                key: const Key('cohere2b-baixar'),
                onPressed: _baixarCohere2B,
                icon: const Icon(Icons.download_outlined, size: 18),
                label: Text(l10n.modeloWhisperBaixar(_totalCohere2BMb)),
              ),
            ],
            if (_erroCohere2B != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: FraseDeErro(
                  l10n.modeloWhisperFalhou,
                  detalhe: _erroCohere2B!,
                ),
              ),
          ],
          if (_desktop &&
              (_arquivosCohere.isNotEmpty || _arquivosCohere2B.isNotEmpty) &&
              _modelosWhisper.isNotEmpty)
            const SizedBox(height: 12),
          if (_desktop && _modelosWhisper.isNotEmpty) ...<Widget>[
            DropdownButtonFormField<String>(
              initialValue: _modeloEscolhido,
              isExpanded: true,
              decoration: InputDecoration(
                isDense: true,
                helperText: _cohereEmUso
                    ? l10n.modeloWhisperEscolhaDicaReserva
                    : l10n.modeloWhisperEscolhaDica,
                helperMaxLines: 2,
              ),
              items: <DropdownMenuItem<String>>[
                for (final m in _modelosWhisper)
                  DropdownMenuItem<String>(
                    value: m.id,
                    child: Text(
                      '${m.rotulo} · ${(m.bytes.toInt() / 1000000).round()} MB'
                      '${m.instalado ? ' · ${l10n.modeloWhisperInstalado}' : ''}'
                      '${m.id == _modeloEmUso?.id && !_cohereEmUso ? ' · ${l10n.modeloWhisperEmUso}' : ''}',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: _baixandoModelo ? null : _escolherModelo,
            ),
            if (_baixandoModelo) ...<Widget>[
              const SizedBox(height: 6),
              LinearProgressIndicator(value: _progressoModelo?.fracao),
              if (_progressoModelo != null)
                Text(
                  l10n.modeloWhisperBaixando(
                    (_progressoModelo!.recebidos / 1000000).round(),
                    (_progressoModelo!.total / 1000000).round(),
                  ),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
            ] else if (_modeloEmUso == null) ...<Widget>[
              const SizedBox(height: 6),
              OutlinedButton.icon(
                onPressed: () {
                  final escolhido = _modelosWhisper.firstWhere(
                    (m) => m.id == _modeloEscolhido,
                    orElse: () => _modelosWhisper.first,
                  );
                  _baixarModelo(escolhido);
                },
                icon: const Icon(Icons.download_outlined, size: 18),
                label: Text(
                  l10n.modeloWhisperBaixar(
                    ((_modelosWhisper
                                .firstWhere(
                                  (m) => m.id == _modeloEscolhido,
                                  orElse: () => _modelosWhisper.first,
                                )
                                .bytes
                                .toInt()) /
                            1000000)
                        .round(),
                  ),
                ),
              ),
            ] else ...<Widget>[
              Row(
                children: <Widget>[
                  Icon(
                    Icons.check_circle_outline,
                    size: 16,
                    color: cores.primary,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    _whisperEmUso
                        ? l10n.modeloWhisperEmUso
                        : l10n.modeloWhisperInstalado,
                  ),
                  const Spacer(),
                  TextButton.icon(
                    key: const Key('whisper-remover'),
                    onPressed: _removerModelo,
                    icon: const Icon(Icons.delete_outline, size: 18),
                    label: Text(l10n.modeloWhisperRemover),
                  ),
                ],
              ),
            ],
            if (_erroModelo != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: FraseDeErro(
                  l10n.modeloWhisperFalhou,
                  detalhe: _erroModelo!,
                ),
              ),
          ],
        ],
        const SizedBox(height: 8),
        // A transcrição experimental (F4.3): só desktop, com `whisper-cli`
        // local e o aviso do termo §7.6. Sem o binário ou sem modelo, o
        // botão diz o que falta.
        OutlinedButton.icon(
          onPressed:
              _transcrevendo ||
                  _caminho == null ||
                  !_transcritorDisponivel
              ? null
              : _transcrever,
          icon: const Icon(Icons.record_voice_over),
          label: Text(l10n.transcricaoButton),
        ),
        if (!_desktop && !_coherePronto && _arquivosCohere.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              l10n.transcricaoDesktopOnly,
              style: TextStyle(color: cores.onSurfaceVariant, fontSize: 12),
            ),
          )
        else if (!_transcritorDisponivel)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              // A mensagem diz **o que falta**: sem o binário é uma coisa;
              // com o binário e o modelo ainda baixando é outra (o dono viu
              // "whisper-cli não encontrado" com o binário no lugar e o
              // modelo em 277/1625 MB, 2026-12-07). Com o Cohere em jogo, diz
              // para baixar o modelo, sem culpar o `whisper-cli`.
              _semTranscritor(l10n),
              style: TextStyle(color: cores.onSurfaceVariant, fontSize: 12),
            ),
          ),
        if (_transcrevendo)
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: LinearProgressIndicator(),
          ),
        if (_semVozNaGravacao)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(l10n.audioImportInstrumental),
          ),
        if (_erroTranscricao != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: FraseDeErro(
              l10n.transcricaoFalhou,
              detalhe: _erroTranscricao!,
            ),
          ),
        if (_avisosTranscricao.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const Padding(
                  padding: EdgeInsets.only(top: 2),
                  child: Icon(
                    Icons.info_outline,
                    size: 16,
                    color: KentronColors.secondary,
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    l10n.modeloCohereAvisoAlinhamento,
                    key: const Key('aviso-alinhamento-cohere'),
                    style: const TextStyle(
                      color: KentronColors.secondary,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),
          ),
        if (_trechosSemTexto.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              l10n.audioImportVozSemTexto(descreverTrechos(_trechosSemTexto)),
              key: const Key('aviso-voz-sem-texto'),
              style: TextStyle(color: cores.error),
            ),
          ),
        const SizedBox(height: 12),
      ],
      if (lista ||
          _escolha == CaminhoDaLetra.colar ||
          (transcrever && _letra.text.isNotEmpty))
        TextField(
          key: const Key('import-letra'),
          controller: _letra,
          minLines: 4,
          maxLines: 10,
          decoration: InputDecoration(
            labelText: l10n.aderenciaLyrics,
            alignLabelWithHint: true,
            border: const OutlineInputBorder(),
          ),
        ),
      if (_escolha != CaminhoDaLetra.depois)
        _maisFerramentas(
          'letra',
          l10n.audioImportFerramentasDaLetra,
          <Widget>[
            KentronSectionTitle(l10n.aderenciaTitle),
            const SizedBox(height: 8),
            // Copiar a letra para a transcrição em **um clique**: é o caminho
            // para medir a aderência quando a fonte é a própria letra (dono,
            // 2026-12-06).
            ValueListenableBuilder<TextEditingValue>(
              valueListenable: _letra,
              builder: (context, valor, _) => Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  // O botão nasce desabilitado; **digitar** na letra precisa
                  // reabilitá-lo — sem a escuta, ele ficava morto até outro
                  // rebuild (achado pelo teste, 2026-12-06).
                  onPressed: valor.text.trim().isEmpty
                      ? null
                      : () {
                          final texto = _letra.text;
                          setState(() {
                            _transcricao.text = texto;
                            _transcricao.selection = TextSelection.collapsed(
                              offset: texto.length,
                            );
                          });
                        },
                  icon: const Icon(Icons.content_copy, size: 18),
                  label: Text(l10n.aderenciaCopiarLetra),
                ),
              ),
            ),
            TextField(
              controller: _transcricao,
              minLines: 1,
              maxLines: 4,
              decoration: InputDecoration(
                labelText: l10n.aderenciaTranscription,
                border: const OutlineInputBorder(),
              ),
            ),
            if (_modeloTranscritor != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(l10n.modeloWhisperUsado(_modeloTranscritor!)),
              ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _medindo ? null : () => _medirAderencia('voz'),
              icon: const Icon(Icons.rule),
              label: Text(l10n.aderenciaMeasure),
            ),
            if (_aderencia != null)
              _ResultadoAderencia(aderencia: _aderencia!, l10n: l10n),
            if (_erroAderencia != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: FraseDeErro(
                  l10n.aderenciaFalhou,
                  detalhe: _erroAderencia!,
                ),
              ),
          ],
        ),
    ];
  }

  /// Etapa 4: a cifra inteira, antes de salvar (ADR-0054, emenda 2).
  List<Widget> _etapaCifra(CoreL10n l10n) {
    final cores = Theme.of(context).colorScheme;
    final detalhe = _cifraDetalhe;
    return <Widget>[
      if (_gerandoCifra) ...<Widget>[
        Text(l10n.audioImportFazendoCifra),
        const SizedBox(height: 8),
        const LinearProgressIndicator(),
        const SizedBox(height: 12),
      ],
      if (_erroCifra != null)
        FraseDeErro(l10n.obraCifraFalhou, detalhe: _erroCifra!),
      if (_erroSalvarCifra != null)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: FraseDeErro(
            fraseDoNucleo(
              l10n,
              _erroSalvarCifra!,
              l10n.audioImportCifraNaoSalva,
            ),
            detalhe: _erroSalvarCifra!,
          ),
        ),
      if (_cifra != null && !_gerandoCifra) ...<Widget>[
        Text(
          l10n.audioImportConferir,
          style: Theme.of(context).textTheme.titleMedium,
        ),
        Wrap(
          spacing: 4,
          children: <Widget>[
            if (_idDaObra != null)
              TextButton.icon(
                key: const Key('corrigir-cifra'),
                onPressed: _corrigirCifra,
                icon: const Icon(Icons.edit_outlined, size: 18),
                label: Text(l10n.cifraCorrigir),
              ),
            TextButton.icon(
              key: const Key('extrair-novamente-cifra'),
              onPressed: _gerarCifra,
              icon: const Icon(Icons.refresh, size: 18),
              label: Text(l10n.cifraExtrairNovamente),
            ),
          ],
        ),
        if (_idDaObra == null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              l10n.audioImportSemObra,
              style: TextStyle(color: cores.tertiary),
            ),
          ),
        KentronCard(
          key: const Key('import-cifra'),
          child: SizedBox(
            width: double.infinity,
            child: detalhe == null
                ? SelectableText(_cifra!)
                : CifraRenderizada(
                    cifra: detalhe,
                    sistema: _sistema,
                    comTitulo: false,
                  ),
          ),
        ),
      ],
      if (!widget.emEtapas) _acoesDaCifra(l10n),
      _maisFerramentas(
        'cifra',
        l10n.audioImportFerramentasDaCifra,
        <Widget>[
          KentronSectionTitle(l10n.afinacaoTitle),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              for (var i = 0; i < kAfinacoes.length; i++)
                ChoiceChip(
                  label: Text(_nomeDaAfinacao(l10n, kAfinacoes[i].id)),
                  selected: _afinacaoEscolhida == i,
                  onSelected: (_) => setState(() {
                    _afinacaoEscolhida = i;
                    _afinacao = null;
                  }),
                ),
            ],
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _medindoAfinacao || _caminho == null ? null : _medirAfinacao,
            icon: const Icon(Icons.tune),
            label: Text(l10n.afinacaoMeasure),
          ),
          if (_medindoAfinacao)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: LinearProgressIndicator(),
            ),
          if (_afinacao != null)
            _ResultadoAfinacao(
              afinacao: _afinacao!,
              cordas: kAfinacoes[_afinacaoEscolhida].cordas,
              l10n: l10n,
            ),
          if (_erroAfinacao != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: FraseDeErro(l10n.afinacaoFalhou, detalhe: _erroAfinacao!),
            ),
          if (_acordesDaAnalise.isNotEmpty) ...<Widget>[
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: _abrirDicionario,
              icon: const Icon(Icons.piano),
              label: Text(l10n.dicionarioOpen),
            ),
          ],
        ],
      ),
    ];
  }

  /// Os dois botões da cifra quando a tela é uma lista só (`emEtapas: false`).
  Widget _acoesDaCifra(CoreL10n l10n) => Wrap(
    spacing: 8,
    children: <Widget>[
      if (_cifra == null)
        OutlinedButton(
          key: const Key('escrever-cifra'),
          onPressed: _gerandoCifra || _caminho == null ? null : _gerarCifra,
          child: Text(l10n.cifraExtrairNovamente),
        )
      else
        FilledButton(
          key: const Key('salvar-cifra'),
          onPressed: _salvandoCifra
              ? null
              : () => _salvarCifra(emRevisao: false),
          child: Text(l10n.cifraSalvar),
        ),
    ],
  );

  /// Etapa 5: o que ficou pronto e o que falta, cada um com o toque que resolve.
  List<Widget> _etapaPronto(CoreL10n l10n) {
    final resumo = _resumo;
    final guardada =
        _gravacaoSalva != null || (widget.versaoId != null && _anexouOk);
    final comLetra = _salvouCifra && _letraEmUso.trim().isNotEmpty;
    return <Widget>[
      Text(
        _salvouCifra ? l10n.audioImportParabens : l10n.audioImportFalta,
        key: Key(_salvouCifra ? 'import-parabens' : 'import-falta'),
        style: Theme.of(context).textTheme.titleMedium,
      ),
      if (guardada)
        Text(l10n.audioImportNaBiblioteca(_nomeDaObra(l10n))),
      const SizedBox(height: 12),
      KentronCard(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
        child: Column(
          children: <Widget>[
            if (_geradaAoLado != null)
              _ItemDoPronto(
                feito: true,
                titulo: l10n.revisaoGeradaAoLado,
                acao: l10n.revisaoAcaoUsarGerada,
                chaveDaAcao: const Key('usar-a-gerada'),
                aoTocar: _usarAGerada,
              )
            else
              _ItemDoPronto(
                feito: _salvouCifra,
                titulo: _salvouCifra
                    ? l10n.audioImportProntoCifra
                    : l10n.audioImportProntoSemCifra,
                detalhe: _salvouCifra && _cifraEmRevisao
                    ? l10n.audioImportCifraEmRevisaoMarcada
                    : null,
                acao: _salvouCifra ? null : l10n.audioImportConferirAgora,
                chaveDaAcao: const Key('import-conferir-cifra'),
                aoTocar: () => _irPara(3),
              ),
            _ItemDoPronto(
              feito: guardada,
              falhou: !guardada,
              titulo: guardada
                  ? l10n.audioImportProntoGravacao
                  : l10n.audioImportProntoSemGravacao,
              detalhe: resumo == null
                  ? null
                  : _duracao(resumo.duracaoS),
            ),
            _ItemDoPronto(
              feito: comLetra,
              titulo: comLetra
                  ? l10n.audioImportProntoLetra
                  : l10n.audioImportProntoSemLetra,
              acao: comLetra ? null : l10n.bibliotecaAcrescentar,
              chaveDaAcao: const Key('import-adicionar-letra'),
              aoTocar: () {
                _escolha = CaminhoDaLetra.colar;
                _irPara(2);
              },
            ),
            _ItemDoPronto(
              feito: _stems != null,
              falhou: _stems == null && _erroStems != null,
              titulo: _stems != null
                  ? l10n.audioImportStemsReady
                  : _erroStems != null
                  ? l10n.audioImportProntoStemsFalhou
                  : l10n.audioImportProntoSemStems,
            ),
          ],
        ),
      ),
      const SizedBox(height: 16),
      _botaoDoEstudo(l10n),
      const SizedBox(height: 4),
      TextButton(
        key: const Key('import-outra'),
        onPressed: _importar,
        child: Text(l10n.audioImportOutra),
      ),
    ];
  }

  // O Estudo toca a mix completa sem stems: não separar não barra o caminho
  // (decisão do dono, 2026-12-20).
  Widget _botaoDoEstudo(CoreL10n l10n) => OutlinedButton.icon(
    key: const Key('import-ir-estudo'),
    icon: const Icon(Icons.queue_music),
    label: Text(l10n.studyGo),
    onPressed: () => _abrirEstudo(l10n),
  );

  @override
  Widget build(BuildContext context) {
    final CoreL10n l10n = CoreL10n.of(context);
    // Voltar volta um passo; só a primeira etapa sai da importação.
    return PopScope(
      canPop: !widget.emEtapas || _etapa == 0,
      onPopInvokedWithResult: (saiu, _) {
        if (!saiu) _irPara(_etapa - 1);
      },
      child: Scaffold(
        appBar: KentronAppBar(titulo: l10n.audioImportTitle),
        bottomNavigationBar: widget.emEtapas ? _botoesDaEtapa(l10n) : null,
        body: widget.emEtapas
            ? _fluxoEmEtapas(l10n)
            : ListView(
                padding: const EdgeInsets.all(16),
                children: <Widget>[
                  ..._etapaArquivo(l10n),
                  ..._etapaResultado(l10n),
                  _botaoDoEstudo(l10n),
                  ..._etapaLetra(l10n),
                  ..._etapaCifra(l10n),
                ],
              ),
      ),
    );
  }

  /// Um botão cheio por etapa, com o verbo dela, e no máximo outra saída ao lado.
  Widget _botoesDaEtapa(CoreL10n l10n) {
    final obra = _gravacaoSalva;
    final (
      String verbo,
      VoidCallback? avancar,
      Widget? outra,
    ) = switch (_etapa) {
      0 when _resumo == null => (
        l10n.audioImportPick,
        _rodando ? null : _importar,
        null,
      ),
      0 || 1 => (
        l10n.onboardingContinue,
        _rodando || _resumo == null ? null : () => _irPara(_etapa + 1),
        null,
      ),
      2 => (
        l10n.onboardingContinue,
        _letraDecidida && !_transcrevendo ? () => _irPara(3) : null,
        null,
      ),
      3 when _cifra == null => (
        l10n.cifraExtrairNovamente,
        _gerandoCifra ? null : _gerarCifra,
        TextButton(
          key: const Key('import-sem-cifra'),
          onPressed: _gerandoCifra ? null : () => _irPara(4),
          child: Text(l10n.audioImportSemCifra),
        ),
      ),
      3 => (
        l10n.cifraSalvar,
        _gerandoCifra || _salvandoCifra
            ? null
            : () => _salvarCifra(emRevisao: false),
        Tooltip(
          message: l10n.audioImportCifraEmRevisaoDica,
          child: OutlinedButton(
            key: const Key('import-revisao-cifra'),
            onPressed: _gerandoCifra || _salvandoCifra
                ? null
                : () => _salvarCifra(emRevisao: true),
            child: Text(l10n.audioImportCifraEmRevisao),
          ),
        ),
      ),
      _ when _salvouCifra && obra != null => (
        l10n.agendaOpenInStage,
        () => _abrirNoPalco(obra),
        OutlinedButton(
          key: const Key('import-finalizar'),
          onPressed: _finalizarImportacao,
          child: Text(l10n.audioImportFinalizar),
        ),
      ),
      _ => (l10n.audioImportFinalizar, _finalizarImportacao, null),
    };
    return BotoesDoFluxo(verbo: verbo, aoAvancar: avancar, outra: outra);
  }

  Widget _fluxoEmEtapas(CoreL10n l10n) => PassosDeFluxo(
    rotulos: <String>[
      l10n.audioImportEtapaArquivo,
      l10n.audioImportEtapaSeparacao,
      l10n.audioImportEtapaLetra,
      l10n.audioImportEtapaCifra,
      l10n.audioImportEtapaPronto,
    ],
    atual: _etapa,
    child: ListView(
      // Cada etapa começa do alto.
      key: ValueKey<int>(_etapa),
      padding: const EdgeInsets.all(16),
      children: switch (_etapa) {
        0 => _etapaArquivo(l10n),
        1 => _etapaResultado(l10n),
        2 => _etapaLetra(l10n),
        3 => _etapaCifra(l10n),
        _ => _etapaPronto(l10n),
      },
    ),
  );

  /// Os acordes **distintos** da análise, na ordem em que aparecem na cifra.
  List<String> get _acordesDaAnalise {
    final resumo = _resumo;
    if (resumo == null) return const <String>[];
    final vistos = <String>{};
    return <String>[
      for (final trecho in resumo.acordes)
        if (vistos.add(trecho.acorde)) trecho.acorde,
    ];
  }

  /// Abre o **dicionário de acordes** na afinação escolhida (F5.2).
  Future<void> _abrirDicionario() async {
    final acordes = _acordesDaAnalise;
    if (acordes.isEmpty) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ChordDictionaryPage(
          acordes: acordes,
          titulo: switch (_resumo) {
            final resumo? => _tituloDaGravacao(resumo, _caminho),
            null => null,
          },
        ),
      ),
    );
  }

  /// O nome (no idioma do app) da afinação `id`, resolvido no ARB.
  String _nomeDaAfinacao(CoreL10n l10n, String id) => switch (id) {
    'eb' => l10n.afinacaoMeioTom,
    'drop_d' => l10n.afinacaoDropD,
    'dadgad' => l10n.afinacaoDadgad,
    _ => l10n.afinacaoEStandard,
  };
}

/// O resultado do **afinador**: o desvio global e a leitura por corda, com a
/// **abstenção** onde o motor não mediu (mix não isola cordas — ADR-0026).
class _ResultadoAfinacao extends StatelessWidget {
  const _ResultadoAfinacao({
    required this.afinacao,
    required this.cordas,
    required this.l10n,
  });

  final AfinacaoResumo afinacao;
  final List<CordaAlvo> cordas;
  final CoreL10n l10n;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            '${l10n.afinacaoGlobal}: '
            '${afinacao.globalCents.toStringAsFixed(1)} ${l10n.afinacaoCents}',
          ),
          const SizedBox(height: 6),
          for (var i = 0; i < afinacao.cordas.length; i++)
            _LinhaCorda(
              rotulo: i < cordas.length ? cordas[i].rotulo : '${i + 1}',
              corda: afinacao.cordas[i],
              l10n: l10n,
            ),
        ],
      ),
    );
  }
}

/// Uma linha do pitch monitor: a corda, o Hz medido e os cents — ou a abstenção.
class _LinhaCorda extends StatelessWidget {
  const _LinhaCorda({
    required this.rotulo,
    required this.corda,
    required this.l10n,
  });

  final String rotulo;
  final CordaAfinada corda;
  final CoreL10n l10n;

  @override
  Widget build(BuildContext context) {
    final cores = Theme.of(context).colorScheme;
    final medido = corda.medidoHz;
    if (medido == null) {
      return Text(
        '$rotulo · ${l10n.afinacaoAbstain}',
        style: TextStyle(color: cores.onSurfaceVariant),
      );
    }
    final cents = corda.cents ?? 0;
    final afinada = cents.abs() <= 5.0;
    return Text(
      '$rotulo · ${medido.toStringAsFixed(1)} Hz · '
      '${cents.toStringAsFixed(1)} ${l10n.afinacaoCents}',
      style: TextStyle(color: afinada ? cores.primary : cores.error),
    );
  }
}

/// O resultado da aderência: a métrica **dupla** e o aviso, como o motor mediu.
class _ResultadoAderencia extends StatelessWidget {
  const _ResultadoAderencia({required this.aderencia, required this.l10n});

  final AderenciaResumo aderencia;
  final CoreL10n l10n;

  @override
  Widget build(BuildContext context) {
    final cores = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            '${l10n.aderenciaCoverage}: '
            '${(aderencia.cobertura * 100).toStringAsFixed(0)}%',
          ),
          Text('${l10n.aderenciaDropped}: ${aderencia.linhasDerrubadas}'),
          Text(
            l10n.aderenciaForaDaLetra(
              aderencia.foraDaLetra,
              aderencia.foraDaLetraEmBloco,
            ),
          ),
          // O **diagnóstico** (E-001 F2): "incompleta" sozinho não diz o que
          // fazer. Cada causa tem a sua redação.
          const SizedBox(height: 8),
          _AvisoDaLetra(aderencia: aderencia, l10n: l10n, cores: cores),
        ],
      ),
    );
  }
}

/// A redação do diagnóstico da letra (E-001 F2).
class _AvisoDaLetra extends StatelessWidget {
  const _AvisoDaLetra({
    required this.aderencia,
    required this.l10n,
    required this.cores,
  });

  final AderenciaResumo aderencia;
  final CoreL10n l10n;
  final ColorScheme cores;

  @override
  Widget build(BuildContext context) {
    final cobertura = '${(aderencia.cobertura * 100).toStringAsFixed(0)}%';
    final (texto, cor) = switch (aderencia.diagnostico) {
      'fecha' => (l10n.aderenciaFecha, cores.primary),
      'conteudo_fora' => (
        l10n.aderenciaConteudoFora(aderencia.foraDaLetraEmBloco),
        cores.tertiary,
      ),
      'cobertura_baixa' => (
        l10n.aderenciaCoberturaBaixa(cobertura),
        cores.tertiary,
      ),
      _ => (
        l10n.aderenciaAmbos(cobertura, aderencia.foraDaLetraEmBloco),
        cores.error,
      ),
    };
    return Text(texto, style: TextStyle(color: cor, fontSize: 13));
  }
}

/// A barra de progresso com a etapa corrente.
class _ProgressoDeAnalise extends StatelessWidget {
  const _ProgressoDeAnalise({required this.evento, required this.l10n});

  final ProgressoAnalise? evento;
  final CoreL10n l10n;

  @override
  Widget build(BuildContext context) {
    final int etapa = evento?.etapa.index ?? 0;
    const int etapas = 2; // decodificar, analisar
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        LinearProgressIndicator(
          value: evento == null ? null : (etapa / etapas).clamp(0.0, 1.0),
        ),
        const SizedBox(height: 8),
        Text(
          evento == null
              ? l10n.audioImportRunning
              : _rotuloDaEtapa(l10n, evento!.etapa),
        ),
      ],
    );
  }
}

String _rotuloDaEtapa(CoreL10n l10n, EtapaAnalise etapa) {
  switch (etapa) {
    case EtapaAnalise.decodificar:
      return l10n.audioImportStageDecode;
    case EtapaAnalise.analisar:
      return l10n.audioImportStageAnalyse;
    case EtapaAnalise.concluida:
      return l10n.audioImportStageDone;
  }
}

/// Tom, andamento e compasso: o que o músico procura primeiro. O que ficou em
/// dúvida leva “?” e a frase que diz o que fazer.
class _ResumoDaAnalise extends StatelessWidget {
  const _ResumoDaAnalise({
    required this.resumo,
    required this.l10n,
    this.compassoEscolhido,
    this.aoEscolherCompasso,
    this.oitava = 0,
    this.aoContarAndamento,
    this.ouvindo,
    this.aoOuvirCompasso,
  });

  final ResumoAnalise resumo;
  final CoreL10n l10n;

  /// O compasso que o músico escolheu (`null` = automático) e o que fazer
  /// quando ele escolhe entre as alternativas do motor.
  final String? compassoEscolhido;
  final void Function(String? nome)? aoEscolherCompasso;

  /// Quantas vezes o andamento foi dobrado ou dividido, e o que fazer quando o
  /// músico pede outra (`1` dobra, `-1` divide).
  final int oitava;
  final void Function(int passo)? aoContarAndamento;

  /// A prévia com o click de cada alternativa: qual toca agora e o que fazer ao
  /// tocar no botão (`null` = sem prévia, como na web, que não tem arquivo local).
  final String? ouvindo;
  final void Function(String nome)? aoOuvirCompasso;

  /// O tom e se ele ficou em dúvida. A **cobertura com terça** é o teto do que os
  /// acordes podem decidir: sem terça, nenhum método é confiável (medido: 25–27%
  /// no repertório).
  (String, bool) get _tom {
    final fundida = resumo.fundida;
    final ciclo = resumo.ciclo;
    final cadencia = resumo.cadencia;
    if (resumo.consenso && fundida != null) return (fundida.nome, false);
    if (ciclo != null && cadencia != null && ciclo.nome != cadencia.nome) {
      return ('${ciclo.nome} · ${cadencia.nome}?', true);
    }
    final nome = fundida?.nome ?? ciclo?.nome ?? resumo.tonalidade.nome;
    final fragil =
        !resumo.consenso ||
        resumo.tercaCobertura < 0.4 ||
        (fundida == null ? resumo.tonalidade.fragil : fundida.margem < 0.10);
    return (fragil ? '$nome?' : nome, fragil);
  }

  @override
  Widget build(BuildContext context) {
    final estilo = Theme.of(context).textTheme;
    final cores = Theme.of(context).colorScheme;
    final compasso = resumo.compasso;
    final (tom, tomEmDuvida) = _tom;
    final grade = resumo.gradeRitmica;
    // Nível métrico ambíguo (2 × 4): a tela mostra "2 ou 4", que é o que se sabe.
    final alternativa = compasso.nivelAmbiguoBatidas;
    // As leituras que a barra medida comporta (`3/4 · 6/8?`). Só com duas ou mais
    // há o que escolher.
    final alternativas = compasso.alternativas;
    final ofereceEscolha = alternativas.length >= 2;
    final decidido = compasso.batidas != 0 && compasso.confiavel
        ? (compasso.nomeSugerido ?? '${compasso.batidas}/4')
        : null;
    final compassoTexto =
        compassoEscolhido ??
        decidido ??
        (alternativa != null
            ? l10n.audioImportCompassoAlternativa(
                '${compasso.batidas}/4',
                '$alternativa/4',
              )
            : (ofereceEscolha
                  ? '${alternativas.join(' · ')}?'
                  : l10n.audioImportNoReading));
    final aOuvir = compassoEscolhido ?? decidido;
    final leituras = <Widget>[
      _Leitura(rotulo: l10n.audioImportKey, valor: tom),
      _Leitura(
        rotulo: l10n.audioImportBpm,
        valor: '${comUmaCasa(resumo.bpm, l10n.localeName)} BPM',
      ),
      _Leitura(rotulo: l10n.audioImportTime, valor: compassoTexto),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 8,
            children: <Widget>[
              for (final leitura in leituras) Expanded(child: leitura),
            ],
          ),
        ),
        if (aoContarAndamento != null && resumo.bpm > 0) ...<Widget>[
          const SizedBox(height: 4),
          Row(
            spacing: 8,
            children: <Widget>[
              Expanded(
                child: Text(
                  l10n.audioImportAndamentoOutro,
                  style: estilo.bodySmall,
                ),
              ),
              for (final (chave, rotulo, dica, passo)
                  in <(String, String, String, int)>[
                    (
                      'andamento-metade',
                      '÷ 2',
                      l10n.audioImportAndamentoMetade,
                      -1,
                    ),
                    (
                      'andamento-dobro',
                      '× 2',
                      l10n.audioImportAndamentoDobro,
                      1,
                    ),
                  ])
                Tooltip(
                  message: dica,
                  child: OutlinedButton(
                    key: Key(chave),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(56, 48),
                    ),
                    onPressed: oitava == passo
                        ? null
                        : () => aoContarAndamento!(passo),
                    child: Text(rotulo),
                  ),
                ),
            ],
          ),
        ],
        if (tomEmDuvida) ...<Widget>[
          const SizedBox(height: 8),
          Text(l10n.audioImportTomEmDuvida, key: const Key('tom-em-duvida')),
        ],
        if (compassoDiscorda(compasso, grade)) ...<Widget>[
          const SizedBox(height: 8),
          Row(
            key: const Key('compasso-discorda'),
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Icon(Icons.info_outline, size: 16, color: cores.secondary),
              const SizedBox(width: 6),
              Expanded(
                child: Text(l10n.audioImportCompassoDiscorda, style: estilo.bodySmall),
              ),
            ],
          ),
        ],
        if (ofereceEscolha && aoEscolherCompasso != null) ...<Widget>[
          const SizedBox(height: 8),
          Text(
            l10n.audioImportCompassoPergunta,
            style: estilo.bodySmall,
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 8,
            children: <Widget>[
              for (final nome in alternativas)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    ChoiceChip(
                      key: Key('compasso-alternativa-$nome'),
                      label: Text(nome),
                      selected: compassoEscolhido == nome,
                      // Tocar na escolhida de novo a **tira**: volta ao automático.
                      onSelected: (marcada) =>
                          aoEscolherCompasso!(marcada ? nome : null),
                    ),
                    if (aoOuvirCompasso != null)
                      IconButton(
                        key: Key('compasso-ouvir-$nome'),
                        icon: Icon(
                          ouvindo == nome ? Icons.stop : Icons.play_arrow,
                        ),
                        tooltip: ouvindo == nome
                            ? l10n.audioImportCompassoParar
                            : l10n.audioImportCompassoOuvir(nome),
                        onPressed: () => aoOuvirCompasso!(nome),
                      ),
                  ],
                ),
            ],
          ),
          if (compassoEscolhido != null && alternativas.contains(compassoEscolhido))
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                l10n.audioImportCompassoEscolhido(compassoEscolhido!),
                style: estilo.bodySmall,
              ),
            ),
        ],
        if (!ofereceEscolha && aOuvir != null && aoOuvirCompasso != null)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: OutlinedButton.icon(
              key: const Key('ouvir-com-clique'),
              onPressed: () => aoOuvirCompasso!(aOuvir),
              icon: Icon(ouvindo == aOuvir ? Icons.stop : Icons.play_arrow),
              label: Text(
                ouvindo == aOuvir
                    ? l10n.audioImportCompassoParar
                    : l10n.audioImportOuvirComClique,
              ),
            ),
          ),
      ],
    );
  }
}

/// O nome da música, quando a gravação o diz; vazio quando não diz.
String _tituloDaGravacao(ResumoAnalise resumo, String? caminho) {
  final partes = partesDaGravacao(
    metadados: resumo.metadados,
    caminho: caminho ?? '',
  );
  return partes.vazia ? '' : partes.titulo;
}

/// As leituras de quem estuda a gravação: ficam em “Mais ferramentas”.
class _LeiturasDeQuemEstuda extends StatelessWidget {
  const _LeiturasDeQuemEstuda({
    required this.resumo,
    required this.l10n,
    required this.caminho,
    required this.separada,
    required this.idDaMusica,
  });

  final ResumoAnalise resumo;
  final CoreL10n l10n;
  final String? caminho;

  /// A gravação já tem os stems: a partitura da banda pode sair.
  final bool separada;

  /// A música que guarda a partitura, salvando a gravação nela se faltar.
  final Future<String?> Function() idDaMusica;

  @override
  Widget build(BuildContext context) {
    final cores = Theme.of(context).colorScheme;
    final grade = resumo.gradeRitmica;
    final ciclo = resumo.ciclo;
    final cadencia = resumo.cadencia;
    // Quantos acordes ficaram **fora do tom** (empréstimo/dominante secundária).
    final foraDoTom = resumo.acordes.where((a) => a.diatonico == false).length;
    Widget linha(String rotulo, String valor) => Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Text('$rotulo: $valor'),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const SizedBox(height: 12),
        if (ciclo != null) linha(l10n.audioImportKeyCycle, ciclo.nome),
        if (cadencia != null) linha(l10n.audioImportKeyCadence, cadencia.nome),
        if (grade != null && grade.batidasPorCompasso > 0)
          linha(
            l10n.audioImportGrade,
            '${comUmaCasa(grade.bpmMediano, l10n.localeName)} BPM · '
            '${grade.batidasPorCompasso}/4'
            '${!grade.confiavel ? ' · ${l10n.audioImportGradeWeak}' : ''}',
          ),
        if (foraDoTom > 0) linha(l10n.audioImportForaDoTom, '$foraDoTom'),
        linha(l10n.audioImportSections, '${resumo.secoes.length}'),
        // **Modo avançado** (ADR-0030): o nome **completo**, as extensões com a
        // evidência de sustentação, o **grau** e a marca de empréstimo. O nome
        // simplificado fica na coluna da esquerda; o avançado ao lado, quando
        // difere. O micro-acorde sai em outra cor e a legenda explica as cores.
        if (resumo.acordes.isNotEmpty)
          ExpansionTile(
            tilePadding: EdgeInsets.zero,
            childrenPadding: const EdgeInsets.only(bottom: 8),
            title: Text(
              l10n.audioImportAvancado,
              style: KentronType.labelSm.copyWith(letterSpacing: 1.4),
            ),
            children: <Widget>[
              for (final a in resumo.acordes)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(
                    children: <Widget>[
                      SizedBox(
                        width: 52,
                        child: Text(
                          _minutoSegundo(a.inicioS),
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                      SizedBox(
                        width: 64,
                        child: Text(
                          a.acorde,
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(
                                color: a.micro ? cores.tertiary : null,
                              ),
                        ),
                      ),
                      Text(
                        a.grau == null ? '—' : _grauRomano(a.grau!),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      if (a.diatonico == false)
                        Padding(
                          padding: const EdgeInsets.only(left: 6),
                          child: Text(
                            '•',
                            style: TextStyle(color: cores.error),
                          ),
                        ),
                      Expanded(
                        child: Wrap(
                          spacing: 6,
                          children: <Widget>[
                            if (a.acordeAvancado.isNotEmpty &&
                                a.acordeAvancado != a.acorde)
                              Text(
                                a.acordeAvancado,
                                style: Theme.of(context).textTheme.bodySmall
                                    ?.copyWith(color: cores.secondary),
                              ),
                            for (final e in a.extensoes)
                              Text(
                                '+${e.grau}',
                                style: Theme.of(context).textTheme.bodySmall
                                    ?.copyWith(
                                      color: e.sobrevive
                                          ? cores.primary
                                          : cores.outline,
                                    ),
                              ),
                            if (a.posicaoCompasso != null)
                              Text(
                                '@${_posicaoNoCompasso(a.posicaoCompasso!)}',
                                style: Theme.of(context).textTheme.bodySmall
                                    ?.copyWith(color: cores.outline),
                              ),
                            if (a.deslocamentoTatum != null &&
                                a.deslocamentoTatum!.abs() >= 0.25)
                              Text(
                                a.deslocamentoTatum! < 0
                                    ? l10n.audioImportOffsetPush(
                                        a.deslocamentoTatum!
                                            .abs()
                                            .toStringAsFixed(2),
                                      )
                                    : l10n.audioImportOffsetLate(
                                        a.deslocamentoTatum!.toStringAsFixed(2),
                                      ),
                                style: Theme.of(context).textTheme.bodySmall
                                    ?.copyWith(color: cores.secondary),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              if (resumo.abstencoes.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 6, left: 52),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        l10n.audioImportAbstencao,
                        style: Theme.of(
                          context,
                        ).textTheme.bodySmall?.copyWith(color: cores.outline),
                      ),
                      for (final a in resumo.abstencoes)
                        Text(
                          '${_minutoSegundo(a.inicioS)}–${_minutoSegundo(a.fimS)}',
                          style: Theme.of(
                            context,
                          ).textTheme.bodySmall?.copyWith(color: cores.outline),
                        ),
                    ],
                  ),
                ),
              Padding(
                padding: const EdgeInsets.only(top: 8, left: 52),
                child: Wrap(
                  spacing: 14,
                  runSpacing: 4,
                  children: <Widget>[
                    _LegendaDaCifra(
                      cor: cores.primary,
                      texto: l10n.audioImportSustentada,
                    ),
                    _LegendaDaCifra(
                      cor: cores.outline,
                      texto: l10n.audioImportOrnamento,
                    ),
                    _LegendaDaCifra(
                      cor: cores.tertiary,
                      texto: l10n.audioImportMicro,
                    ),
                  ],
                ),
              ),
            ],
          ),
        if (resumo.linhaBaixo.isNotEmpty) ...<Widget>[
          const SizedBox(height: 16),
          // A linha do baixo saiu da tela de análise (dono, 2026-12-20): um botão
          // leva à partitura e o outro à linha do baixo, compasso a compasso.
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: <Widget>[
              OutlinedButton.icon(
                key: const Key('audio-import-obter-partitura'),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => ScorePage(
                      caminho: caminho,
                      titulo: _tituloDaGravacao(resumo, caminho),
                    ),
                  ),
                ),
                icon: const Icon(Icons.music_note_outlined, size: 18),
                label: Text(l10n.audioImportObterPartitura),
              ),
              OutlinedButton.icon(
                key: const Key('audio-import-linha-do-baixo'),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => LinhaDoBaixoPage(
                      resumo: resumo,
                      caminho: caminho,
                      titulo: _tituloDaGravacao(resumo, caminho),
                    ),
                  ),
                ),
                icon: const Icon(Icons.format_list_numbered, size: 18),
                label: Text(l10n.linhaDoBaixoTitulo),
              ),
              if (caminho case final musica? when separada)
                BotaoPartituraDaBanda(
                  caminho: musica,
                  titulo: _tituloDaGravacao(resumo, caminho),
                  idDaMusica: idDaMusica,
                ),
            ],
          ),
        ],
      ],
    );
  }
}

/// Uma leitura do motor num cartão pequeno — a "ficha" da gravação.
class _Leitura extends StatelessWidget {
  const _Leitura({required this.rotulo, required this.valor});

  final String rotulo;
  final String valor;

  @override
  Widget build(BuildContext context) {
    return KentronCard(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(rotulo),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              valor,
              maxLines: 1,
              style: KentronType.notationMd.copyWith(
                fontSize: 20,
                color: KentronColors.secondary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Uma linha do Pronto: feito ou não, e o toque que resolve o que falta.
class _ItemDoPronto extends StatelessWidget {
  const _ItemDoPronto({
    required this.feito,
    required this.titulo,
    this.falhou = false,
    this.detalhe,
    this.acao,
    this.chaveDaAcao,
    this.aoTocar,
  });

  final bool feito;
  final bool falhou;
  final String titulo;
  final String? detalhe;
  final String? acao;
  final Key? chaveDaAcao;
  final VoidCallback? aoTocar;

  @override
  Widget build(BuildContext context) {
    final cores = Theme.of(context).colorScheme;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48),
      child: Row(
        spacing: 12,
        children: <Widget>[
          Icon(
            feito
                ? Icons.check_circle
                : falhou
                ? Icons.error_outline
                : Icons.radio_button_unchecked,
            color: feito
                ? cores.primary
                : falhou
                ? cores.error
                : cores.onSurfaceVariant,
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(titulo),
                if (detalhe != null)
                  Text(
                    detalhe!,
                    style: TextStyle(color: cores.onSurfaceVariant),
                  ),
              ],
            ),
          ),
          if (acao != null)
            TextButton(
              key: chaveDaAcao,
              onPressed: aoTocar,
              child: Text(acao!),
            ),
        ],
      ),
    );
  }
}

/// O peso do separador na tela (ADR-0027): estado, download com progresso e o
/// caminho "instalar de arquivo". Não baixa sozinho — só sob comando, dizendo
/// quanto vai baixar; e quando o Rust recusa o arquivo, o motivo aparece aqui.
class _PesosDoSeparador extends StatelessWidget {
  const _PesosDoSeparador({
    required this.pesos,
    required this.erro,
    required this.baixando,
    required this.progresso,
    required this.l10n,
    required this.onBaixar,
    required this.onInstalarDeArquivo,
  });

  final PesosInfo? pesos;
  final String? erro;
  final bool baixando;
  final ProgressoDoDownload? progresso;
  final CoreL10n l10n;
  final Future<void> Function() onBaixar;
  final Future<void> Function() onInstalarDeArquivo;

  /// MB inteiros, em base decimal — é o número que a origem publica.
  static int _mb(int bytes) => (bytes / 1000000).round();

  @override
  Widget build(BuildContext context) {
    final cores = Theme.of(context).colorScheme;
    final info = pesos;
    // Enquanto o estado não chegou, não pisca nada.
    if (info == null && erro == null && !baixando) {
      return const SizedBox.shrink();
    }
    final instalado = info?.instalado ?? false;
    final megas = info == null ? 136 : _mb(info.bytes.toInt());
    final p = progresso;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        KentronSectionTitle(l10n.pesosTitulo),
        const SizedBox(height: 4),
        if (instalado)
          Row(
            children: <Widget>[
              Icon(Icons.check_circle_outline, size: 16, color: cores.primary),
              const SizedBox(width: 6),
              Text(l10n.pesosInstalado),
            ],
          )
        else ...<Widget>[
          if (info != null) Text(l10n.pesosFaltando(megas)),
          if (baixando) ...<Widget>[
            const SizedBox(height: 8),
            LinearProgressIndicator(value: p?.fracao),
            if (p != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(l10n.pesosBaixando(_mb(p.recebidos), _mb(p.total))),
              ),
            if (p != null && p.retomado)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  l10n.pesosRetomando,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
          ],
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              OutlinedButton.icon(
                onPressed: baixando ? null : onBaixar,
                icon: const Icon(Icons.download_outlined, size: 18),
                label: Text(l10n.pesosBaixar(megas)),
              ),
              TextButton(
                onPressed: baixando ? null : onInstalarDeArquivo,
                child: Text(l10n.pesosDeArquivo),
              ),
            ],
          ),
        ],
        if (erro != null)
          // Mesmo caminho do resto: a frase humana fica visível e o texto do
          // núcleo vai para "Detalhes técnicos" (visto no retrato de
          // 2026-12-10 — `Bad state: flutter_rust_bridge…` ocupava a tela).
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: AreaDeErro(
              mensagem: l10n.pesosBaixarFalhou,
              detalheTecnico: erro,
            ),
          ),
      ],
    );
  }
}

/// Uma cor da legenda do modo avançado: o quadrado e o que ele significa.
class _LegendaDaCifra extends StatelessWidget {
  const _LegendaDaCifra({required this.cor, required this.texto});

  final Color cor;
  final String texto;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Container(width: 8, height: 8, color: cor),
        const SizedBox(width: 4),
        Text(texto, style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }
}

String _duracao(double segundos) =>
    minutosESegundos(Duration(milliseconds: (segundos * 1000).round()));

/// O grau em número romano (0 = tônica), com os acidentes do menor/modal.
const _grausRomanos = <String>[
  'I',
  'bII',
  'II',
  'bIII',
  'III',
  'IV',
  'bV',
  'V',
  'bVI',
  'VI',
  'bVII',
  'VII',
];

String _grauRomano(int grau) => _grausRomanos[grau % 12];

/// Posição no compasso em linguagem de cifra: 0 = tempo 1; 0,5 = 1&; 2,5 = 3&.
/// Outras frações mostram o decimal (`3+0.33`) sem inventar subdivisão.
String _posicaoNoCompasso(double posicao) {
  final batida = posicao.floor() + 1;
  final fracao = posicao - posicao.floor();
  if (fracao < 0.125) return '$batida';
  if ((fracao - 0.25).abs() < 0.125) return '${batida}e';
  if ((fracao - 0.5).abs() < 0.125) return '$batida&';
  if ((fracao - 0.75).abs() < 0.125) return '${batida}a';
  return '$batida+$fracao';
}

/// `m:ss` do tempo do acorde.
String _minutoSegundo(double segundos) {
  final total = segundos.round();
  return '${total ~/ 60}:${(total % 60).toString().padLeft(2, '0')}';
}
