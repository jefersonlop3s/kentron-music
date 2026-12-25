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
import 'package:kentron_app/src/stage/perfil_vocal.dart';
import 'package:kentron_app/src/stage/voz_sem_texto.dart';
import 'package:kentron_app/src/stage/sistemas_de_notacao.dart';
import 'package:kentron_app/src/stage/erro_do_nucleo.dart';
import 'package:kentron_app/src/stage/gate_vocal.dart';
import 'package:kentron_app/src/stage/grupos_de_stems.dart';
import 'package:kentron_app/src/stage/grafia.dart';
import 'package:kentron_app/src/stage/home_page.dart';
import 'package:kentron_app/src/stage/material_da_gravacao.dart';
import 'package:kentron_app/src/stage/modelo_do_whisper.dart';
import 'package:kentron_app/src/stage/pesos_do_separador.dart';
import 'package:kentron_app/src/stage/previa_de_compasso.dart';
import 'package:kentron_app/src/stage/registro_de_compasso.dart';
import 'package:kentron_app/src/stage/separacao_de_stems.dart';
import 'package:kentron_app/src/stage/linha_do_baixo_page.dart';
import 'package:kentron_app/src/stage/score_page.dart';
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

class AudioImportPage extends StatefulWidget {
  const AudioImportPage({
    super.key,
    this.versaoId,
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
    this.lerCifra = lerCifraDaObra,
    this.abrirEditor = abrirEditorDaCifra,
    this.salvarCifraTexto = salvarCifraTextoNaBiblioteca,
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
    this.escolherStems = escolherPacoteDeStems,
    this.importarStems = importarPacoteDeStems,
    this.classificar = classificarMaterialDaGravacao,
    this.triagem = triagemDeMix,
    this.registrarCompasso = registrarCompassoNoDisco,
    this.abrirInicio = abrirInicioPadrao,
  });

  /// A versão (bundle) a que a gravação será anexada, quando houver.
  final String? versaoId;

  /// O fluxo em 5 etapas (Arquivo → Separação → Letra → Cifra → Pronto), com as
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

  /// Lê o ChordPro gerado e devolve a cifra estruturada. Default: a ponte.
  final Future<SongDetail> Function(String chordpro) lerCifra;

  /// O editor nativo de cifras (ADR-0057); injetável para o teste ser hermético.
  final AbrirEditorDeCifra abrirEditor;

  /// Salva o ChordPro gerado como notação da obra. Default: a ponte. O resultado
  /// diz se a gerada passou a ser a cifra em uso ou ficou guardada ao lado da do
  /// músico (ADR-0040).
  final Future<ResultadoDaCifra> Function(String id, String chordpro)
  salvarCifraTexto;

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
  SistemaDeNotacao _sistema = SistemaDeNotacao.common;
  String? _erro;
  bool _rodando = false;
  String? _caminho;
  bool _salvouOk = false;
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

  /// Onde o gate viu voz e a transcrição não trouxe palavra (mm:ss no aviso).
  List<TrechoSemTexto> _trechosSemTexto = const <TrechoSemTexto>[];
  List<ModeloWhisper> _modelosWhisper = <ModeloWhisper>[];
  String? _modeloEscolhido;
  String? _modeloTranscritor;
  List<PalavraTempo> _palavrasTranscritas = const <PalavraTempo>[];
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
  bool _semLetra = false;
  bool _confirmouCifra = false;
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

  @override
  void initState() {
    super.initState();
    _letra.addListener(_aoMudarLetra);
    _transcricao.addListener(_aoMudarLetra);
    carregarSistema().then((valor) {
      if (mounted) setState(() => _sistema = valor);
    });
    if (_desktop) unawaited(_carregarModelos());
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

  /// A etra 3 está decidida quando há letra digitada/transcrita **ou** o
  /// músico declarou "sem letra".
  bool get _letraDecidida =>
      _semLetra ||
      _letra.text.trim().isNotEmpty ||
      _transcricao.text.trim().isNotEmpty;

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

  /// Roda a transcrição experimental e preenche o campo (F4.3).
  Future<void> _transcrever() async {
    final caminho = _caminho;
    if (caminho == null) return;
    final confirmado = await _confirmarTranscricao();
    if (!confirmado || !mounted) return;
    setState(() {
      _transcrevendo = true;
      _erroTranscricao = null;
      _trechosSemTexto = const <TrechoSemTexto>[];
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
          setState(
            () =>
                _erroTranscricao = CoreL10n.of(context).audioImportInstrumental,
          );
          return;
        }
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
      final cifra = await widget.cifraComGrade(
        caminho,
        _letra.text,
        _gravacaoSalva?.titulo.isNotEmpty == true
            ? _gravacaoSalva!.titulo
            : (widget.versaoId ?? 'obra'),
        compasso: _compassoEscolhido,
        palavras: _palavrasTranscritas,
      );
      // O ChordPro é **lido** e desenhado como o músico lê (acorde na sílaba),
      // não despejado como texto cru na tela (dono, 2026-12-02).
      SongDetail? detalhe;
      try {
        detalhe = await widget.lerCifra(cifra);
      } on Object {
        detalhe = null;
      }
      // A cifra gerada **vira a notação da obra**: é o que o leitor e o Estudo
      // desenham (antes ela vivia só nesta tela).
      var salvou = false;
      var emUsoNovo = false;
      String? aoLado;
      final obra = _gravacaoSalva;
      if (obra != null) {
        try {
          final gravavel = _cifraEmRevisao
              ? definirEstadoDaCifra(cifra, emRevisao: true)
              : cifra;
          final resultado = await widget.salvarCifraTexto(obra.id, gravavel);
          salvou = true;
          final aviso = avisoDaGravacao(resultado);
          if (aviso.situacao == SituacaoDaGravacao.aoLado) aoLado = aviso.alvo;
          emUsoNovo =
              aviso.situacao == SituacaoDaGravacao.primeira ||
              aviso.situacao == SituacaoDaGravacao.trocada;
          if (gravavel != cifra) {
            try {
              detalhe = await widget.lerCifra(gravavel);
            } on Object {
              detalhe = null;
            }
          }
        } on Object {
          salvou = false;
        }
      }
      if (!mounted) return;
      setState(() {
        _cifra = salvou && _cifraEmRevisao
            ? definirEstadoDaCifra(cifra, emRevisao: true)
            : cifra;
        _cifraDetalhe = detalhe;
        _salvouCifra = salvou;
        _geradaAoLado = aoLado;
      });
      // A oferta de enviar à banda segue a cifra em uso: a gerada que passou a ser
      // a em uso é cifra nova da obra (a que ficou ao lado não é). Só numa banda.
      if (emUsoNovo && obra != null) {
        oferecerEnvioDaEmUso(
          context,
          CoreL10n.of(context).obraCifraGerada,
          obra.id,
        );
      }
    } on Object catch (erro) {
      if (!mounted) return;
      setState(() => _erroCifra = '$erro');
    } finally {
      if (mounted) setState(() => _gerandoCifra = false);
    }
  }

  /// Abre o **modal de visualização** da cifra com grade. O músico lê antes de
  /// decidir corrigir; a correção mora no rodapé do modal.
  Future<void> _abrirCifraComGrade() async {
    final texto = _cifra;
    if (texto == null) return;
    final detalhe = _cifraDetalhe;
    final obra = _gravacaoSalva;
    final l10n = CoreL10n.of(context);
    final tema = Theme.of(context);
    await showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        key: const Key('cifra-com-grade-dialog'),
        insetPadding: const EdgeInsets.all(16),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720, maxHeight: 640),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        l10n.cifraComGradeTitulo,
                        style: tema.textTheme.titleMedium,
                      ),
                    ),
                    IconButton(
                      tooltip: l10n.acaoFechar,
                      onPressed: () => Navigator.of(ctx).pop(),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
              ),
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: detalhe != null && detalhe.sections.isNotEmpty
                      ? CifraRenderizada(cifra: detalhe, sistema: _sistema)
                      : Text(
                          texto,
                          style: const TextStyle(
                            fontFamily: KentronType.mono,
                            fontSize: 13,
                          ),
                        ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: <Widget>[
                    if (obra != null)
                      TextButton.icon(
                        key: const Key('corrigir-cifra'),
                        onPressed: () {
                          Navigator.of(ctx).pop();
                          unawaited(_corrigirCifra());
                        },
                        icon: const Icon(Icons.edit_note, size: 18),
                        label: Text(l10n.cifraCorrigir),
                      ),
                    const SizedBox(width: 8),
                    FilledButton(
                      key: const Key('fechar-cifra-com-grade'),
                      onPressed: () => Navigator.of(ctx).pop(),
                      child: Text(l10n.acaoFechar),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Passa a usar a cifra gerada que ficou ao lado; a do músico continua no
  /// histórico da obra.
  Future<void> _usarAGerada() async {
    final obra = _gravacaoSalva;
    final rev = _geradaAoLado;
    if (obra == null || rev == null) return;
    final l10n = CoreL10n.of(context);
    final mensageiro = ScaffoldMessenger.of(context);
    try {
      await widget.usarRevisao(baseDir: bibliotecaDir(), id: obra.id, rev: rev);
      if (!mounted) return;
      setState(() => _geradaAoLado = null);
      // Passar a usar a gerada deixa uma cifra nova em uso: a oferta vem junto.
      dizerEOferecerEnvio(context, l10n.revisaoUsandoGerada, obra.id);
    } on Object catch (erro) {
      mensageiro.showSnackBar(SnackBar(content: Text(l10n.comumErro('$erro'))));
    }
  }

  /// Corrige a cifra gerada no editor nativo (ADR-0057, fatia 3). O texto bruto
  /// já entrou no histórico como revisão `gerada`; a correção salva pelo mesmo
  /// `salvarCifraTexto` e vira a revisão `digitada` em uso (ADR-0040 §4).
  Future<void> _corrigirCifra() async {
    final obra = _gravacaoSalva;
    final texto = _cifra;
    if (obra == null || texto == null || _gerandoCifra) return;
    final l10n = CoreL10n.of(context);
    final titulo = obra.titulo.isNotEmpty
        ? obra.titulo
        : (widget.versaoId ?? l10n.audioImportNoVersion);
    final editada = await widget.abrirEditor(
      context,
      id: obra.id,
      titulo: titulo,
      textoInicial: texto,
      salvar: (chordpro) => widget.salvarCifraTexto(obra.id, chordpro),
    );
    if (!mounted || editada == null) return;
    SongDetail? detalhe;
    try {
      detalhe = await widget.lerCifra(editada.texto);
    } on Object {
      detalhe = null;
    }
    if (!mounted) return;
    final aviso = avisoDaGravacao(editada.resultado);
    setState(() {
      _cifra = editada.texto;
      _cifraDetalhe = detalhe;
      _salvouCifra = true;
      _cifraEmRevisao = textoDaCifraEmRevisao(editada.texto);
      _geradaAoLado = aviso.situacao == SituacaoDaGravacao.aoLado
          ? aviso.alvo
          : null;
    });
    final avisou = mostrarAvisoDaGravacao(
      context,
      resultado: editada.resultado,
      id: obra.id,
      titulo: titulo,
      aoMudar: () => _recarregarCifraDaObra(obra.id),
      usar: widget.usarRevisao,
    );
    if (!avisou) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.cifraSalvaNaObra)));
    }
  }

  /// Avança da etapa Cifra para Pronto, gravando a marca "em revisão" no
  /// próprio ChordPro quando o músico escolheu avançar sem confirmar. A marca
  /// viaja com a cifra para a biblioteca e para a banda.
  Future<void> _avancarDaCifra() async {
    final obra = _gravacaoSalva;
    final texto = _cifra;
    if (obra != null && texto != null && !_gerandoCifra) {
      final desejado = definirEstadoDaCifra(
        texto,
        emRevisao: _cifraEmRevisao,
      );
      if (desejado != texto) {
        final l10n = CoreL10n.of(context);
        final mensageiro = ScaffoldMessenger.of(context);
        setState(() => _gerandoCifra = true);
        try {
          final resultado = await widget.salvarCifraTexto(obra.id, desejado);
          SongDetail? detalhe;
          try {
            detalhe = await widget.lerCifra(desejado);
          } on Object {
            detalhe = null;
          }
          if (!mounted) return;
          final aviso = avisoDaGravacao(resultado);
          setState(() {
            _cifra = desejado;
            _cifraDetalhe = detalhe;
            _salvouCifra = true;
            _gerandoCifra = false;
            _geradaAoLado = aviso.situacao == SituacaoDaGravacao.aoLado
                ? aviso.alvo
                : null;
            _etapa = 4;
          });
        } on Object catch (erro) {
          if (!mounted) return;
          setState(() => _gerandoCifra = false);
          mensageiro.showSnackBar(
            SnackBar(content: Text(l10n.comumErro('$erro'))),
          );
        }
        return;
      }
    }
    if (mounted) setState(() => _etapa = 4);
  }

  Future<void> _recarregarCifraDaObra(String id) async {
    try {
      final texto = await carregarDaBiblioteca(
        baseDir: bibliotecaDir(),
        id: id,
      );
      SongDetail? detalhe;
      try {
        detalhe = await widget.lerCifra(texto);
      } on Object {
        detalhe = null;
      }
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
    setState(() {
      _rodando = true;
      _etapa = 0;
      _semLetra = false;
      _confirmouCifra = false;
      _cifraEmRevisao = false;
      _resumo = null;
      _erro = null;
      _progresso = null;
      _caminho = caminho;
      _salvouOk = false;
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
          _salvouOk = true;
          _erroSalvar = null;
        });
      }
    } on Object catch (erro) {
      if (mounted) {
        setState(() {
          _salvouOk = false;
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

  /// Resumo direto das cinco etapas para o Pronto: o que concluiu, o que
  /// falhou e o que não foi feito (com o porquê curto quando é opcional/ausente).
  List<({String etapa, String situacao, String? detalhe})> _resumoDasEtapas(
    CoreL10n l10n,
  ) {
    final arquivoOk = _resumo != null && _erroSalvar == null;
    final separacaoOk = _stems != null;
    final letraOk =
        _letra.text.trim().isNotEmpty || _transcricao.text.trim().isNotEmpty;
    final cifraOk = _salvouCifra;
    final prontoOk = _gravacaoSalva != null;
    String situacao(bool ok, String? erro) => ok
        ? l10n.audioImportResumoConcluida
        : (erro != null
              ? l10n.audioImportResumoFalhou
              : l10n.audioImportResumoNaoRealizada);
    return <({String etapa, String situacao, String? detalhe})>[
      (
        etapa: l10n.audioImportEtapaArquivo,
        situacao: situacao(arquivoOk, _erro ?? _erroSalvar),
        detalhe: null,
      ),
      (
        etapa: l10n.audioImportEtapaSeparacao,
        situacao: situacao(separacaoOk, _erroStems),
        detalhe: !separacaoOk && _erroStems == null
            ? l10n.audioImportResumoOpcional
            : null,
      ),
      (
        etapa: l10n.audioImportEtapaLetra,
        situacao: situacao(letraOk, null),
        detalhe: !letraOk && _semLetra ? l10n.audioImportSemLetra : null,
      ),
      (
        etapa: l10n.audioImportEtapaCifra,
        situacao: situacao(cifraOk, _erroCifra),
        detalhe: !cifraOk && _erroCifra == null
            ? l10n.audioImportResumoNaoExtraida
            : null,
      ),
      (
        etapa: l10n.audioImportEtapaPronto,
        situacao: situacao(prontoOk, _erroGravacao),
        detalhe: !prontoOk && _erroGravacao == null
            ? l10n.audioImportResumoNaoSalva
            : null,
      ),
    ];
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
    final salvo = _gravacaoSalva;
    if (salvo != null) {
      try {
        cifra = await widget.lerCifra(
          await carregarDaBiblioteca(baseDir: bibliotecaDir(), id: salvo.id),
        );
      } on Object {
        cifra = null;
      }
    }
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => StudyPage(
          titulo:
              _gravacaoSalva?.title ??
              widget.versaoId ??
              l10n.audioImportNoVersion,
          mix: caminho,
          bpm: resumo?.bpm,
          cifra: cifra,
          obraId: _gravacaoSalva?.id,
          acordes: resumo?.acordes ?? const <TrechoAcorde>[],
          stems: _stems,
        ),
      ),
    );
  }

  /// Etapa 1 do fluxo: **arquivo**. Aviso de privacidade, a escolha do áudio e o
  /// compasso manual — que é decisão de leitura, não etapa final (dono,
  /// 2026-12-06). Extraído do corpo da página em 2026-12-10 para que a etapa
  /// possa ser montada sozinha, sem arrastar a rolagem inteira.
  List<Widget> _etapaArquivo(CoreL10n l10n) => <Widget>[
    Text(l10n.audioImportHint, style: Theme.of(context).textTheme.bodyMedium),
    const SizedBox(height: 16),
    FilledButton.icon(
      onPressed: _rodando ? null : _importar,
      icon: const Icon(Icons.audio_file_outlined),
      label: Text(l10n.audioImportPick),
    ),
    const SizedBox(height: 12),
    // O compasso fica **junto da escolha do arquivo** (dono, 2026-12-06):
    // é decisão de leitura, não etapa final; o motor propõe, o músico decide.
    Row(
      children: <Widget>[
        Text(l10n.audioImportTime),
        const SizedBox(width: 12),
        DropdownButton<String?>(
          value: _compassoEscolhido,
          onChanged: (valor) => setState(() {
            _compassoEscolhido = valor;
            _escolheuVendoOMotor = false;
          }),
          items: <DropdownMenuItem<String?>>[
            // `null` aqui é a escolha **automática** ("o motor propõe"),
            // não a abstenção do motor: o texto antigo dizia "o motor não
            // decidiu" ao lado do cartão que dizia 4/4 — contradição
            // vista no retrato de 2026-12-10.
            DropdownMenuItem<String?>(
              value: null,
              child: Text(l10n.audioImportCompassoAuto),
            ),
            for (final nome in compassosDoSeletor)
              DropdownMenuItem<String?>(value: nome, child: Text(nome)),
          ],
        ),
      ],
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final CoreL10n l10n = CoreL10n.of(context);
    final cores = Theme.of(context).colorScheme;
    final arquivo = <Widget>[
      // Etapa 1 (**Arquivo**) isolada: o texto, a escolha do áudio e o
      // compasso manual. O resto do fluxo fica nas etapas seguintes, e esta
      // lista é o que a etapa 1 desenha quando o fluxo em etapas entrar.
      ..._etapaArquivo(l10n),
      const SizedBox(height: 24),
      if (_rodando) _ProgressoDeAnalise(evento: _progresso, l10n: l10n),
      if (_erro != null)
        AreaDeErro(
          mensagem: l10n.audioImportFailed,
          detalheTecnico: _erro!,
          onTentarNovamente: _importar,
        ),
    ];
    final separacao = <Widget>[
      if (_resumo != null)
        _ResumoDaAnalise(
          resumo: _resumo!,
          l10n: l10n,
          caminho: _caminho,
          compassoEscolhido: _compassoEscolhido,
          aoEscolherCompasso: _escolherCompasso,
          ouvindo: _ouvindo,
          aoOuvirCompasso: kIsWeb ? null : _ouvirPrevia,
        ),
      if (_salvouOk)
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Text(l10n.audioImportSaved),
        ),
      if (_gravacaoSalva != null)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Row(
            children: <Widget>[
              Icon(
                Icons.library_music_outlined,
                size: 18,
                color: cores.primary,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  l10n.audioImportNaBiblioteca(_gravacaoSalva!.title),
                ),
              ),
            ],
          ),
        ),
      if (_erroGravacao != null)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(
            '${l10n.audioImportNaBibliotecaFalhou}: $_erroGravacao',
            style: TextStyle(color: cores.error),
          ),
        ),
      if (_erroSalvar != null)
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Text(
            '${l10n.audioImportSaveFailed}: $_erroSalvar',
            style: TextStyle(color: cores.error),
          ),
        ),
      if (widget.versaoId != null || _anexouOk)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(
            _erroAnexar == null
                ? '${l10n.audioImportAttached}: ${widget.versaoId}'
                : '${l10n.audioImportAttachFailed}: $_erroAnexar',
            style: _erroAnexar == null ? null : TextStyle(color: cores.error),
          ),
        ),
      if (_resumo != null)
        SecaoMaterial(
          material: _material,
          classificando: _classificando,
          erro: _erroMaterial,
          motivoMix: _motivoMix,
          onIdentificar: _identificarMaterial,
          l10n: l10n,
        ),
      if (_resumo != null && _caminho != null) ...<Widget>[
        const SizedBox(height: 20),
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
        if (_separando)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: ProgressoDaSeparacao(
              etapa: _etapaSeparacao,
              fracao: _progressoSeparacao,
              l10n: l10n,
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
            child: Text(
              '${l10n.stemsImportarFalhou}: $_erroImportacao',
              style: TextStyle(color: cores.error),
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
            child: Text(
              '${l10n.audioImportStemsReady}: ${_stems!.separador} · '
              '${_stems!.cacheado ? l10n.audioImportCached : l10n.audioImportSeparated} · '
              '${_stems!.hashModelo.substring(0, 12)}',
            ),
          ),
        if (_erroStems != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              '${l10n.audioImportSeparateFailed}: $_erroStems',
              style: TextStyle(color: cores.error),
            ),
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
            child: Text(
              l10n.stemsCincoFalhou(_erroGrupos!),
              key: const Key('audio-import-cinco-erro'),
              style: TextStyle(color: cores.error),
            ),
          ),
        if (_grupos != null)
          Padding(
            key: _chaveGrupos,
            padding: const EdgeInsets.only(top: 12),
            child: GruposDeStems(grupos: _grupos!),
          ),
      ],
    ];
    final letra = <Widget>[
      const SizedBox(height: 24),
      KentronSectionTitle(l10n.aderenciaTitle),
      const SizedBox(height: 8),
      TextField(
        controller: _letra,
        minLines: 2,
        maxLines: 6,
        decoration: InputDecoration(
          labelText: l10n.aderenciaLyrics,
          border: const OutlineInputBorder(),
        ),
      ),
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
          child: Text(
            l10n.modeloWhisperUsado(_modeloTranscritor!),
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
      const SizedBox(height: 8),
      // O **modelo da transcrição** (F4.3): catálogo com o small como
      // padrão — o de melhor erro medido — e o download na pasta de dados
      // do app, não em /tmp. O turbo existe como opção, dizendo o tamanho.
      if (_desktop && _modelosWhisper.isNotEmpty) ...<Widget>[
        KentronSectionTitle(l10n.modeloWhisperTitulo),
        const SizedBox(height: 4),
        DropdownButtonFormField<String>(
          initialValue: _modeloEscolhido,
          isExpanded: true,
          decoration: InputDecoration(
            isDense: true,
            helperText: l10n.modeloWhisperEscolhaDica,
            helperMaxLines: 2,
          ),
          items: <DropdownMenuItem<String>>[
            for (final m in _modelosWhisper)
              DropdownMenuItem<String>(
                value: m.id,
                child: Text(
                  '${m.rotulo} · ${(m.bytes.toInt() / 1000000).round()} MB'
                  '${m.instalado ? ' · ${l10n.modeloWhisperInstalado}' : ''}'
                  '${m.id == _modeloEmUso?.id ? ' · ${l10n.modeloWhisperEmUso}' : ''}',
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
          FilledButton.tonalIcon(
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
              Icon(Icons.check_circle_outline, size: 16, color: cores.primary),
              const SizedBox(width: 6),
              Text(l10n.modeloWhisperEmUso),
              const Spacer(),
              TextButton.icon(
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
            child: Text(
              '${l10n.modeloWhisperFalhou}: $_erroModelo',
              style: TextStyle(color: cores.error, fontSize: 12),
            ),
          ),
      ],
      const SizedBox(height: 8),
      // A transcrição experimental (F4.3): só desktop, com `whisper-cli`
      // local e o aviso do termo §7.6. Sem o binário ou sem modelo, o
      // botão diz o que falta.
      OutlinedButton.icon(
        onPressed:
            !_desktop ||
                _transcrevendo ||
                _caminho == null ||
                !_whisperDisponivel
            ? null
            : _transcrever,
        icon: const Icon(Icons.record_voice_over),
        label: Text(l10n.transcricaoButton),
      ),
      if (!_desktop)
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(
            l10n.transcricaoDesktopOnly,
            style: TextStyle(color: cores.onSurfaceVariant, fontSize: 12),
          ),
        )
      else if (!_whisperDisponivel)
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(
            // A mensagem diz **o que falta**: sem o binário é uma coisa;
            // com o binário e o modelo ainda baixando é outra (o dono viu
            // "whisper-cli não encontrado" com o binário no lugar e o
            // modelo em 277/1625 MB, 2026-12-07).
            _binarioWhisper
                ? l10n.transcricaoSemModelo
                : l10n.transcricaoSemWhisper,
            style: TextStyle(color: cores.onSurfaceVariant, fontSize: 12),
          ),
        ),
      if (_transcrevendo)
        const Padding(
          padding: EdgeInsets.only(top: 8),
          child: LinearProgressIndicator(),
        ),
      if (_erroTranscricao != null)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(
            '$_erroTranscricao',
            style: TextStyle(color: cores.error),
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
      const SizedBox(height: 8),
      FilledButton.tonalIcon(
        onPressed: _medindo ? null : () => _medirAderencia('voz'),
        icon: const Icon(Icons.rule),
        label: Text(l10n.aderenciaMeasure),
      ),
      if (_aderencia != null)
        _ResultadoAderencia(aderencia: _aderencia!, l10n: l10n),
      if (_erroAderencia != null)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text('$_erroAderencia', style: TextStyle(color: cores.error)),
        ),
      const SizedBox(height: 12),
      FilterChip(
        key: const Key('import-sem-letra'),
        label: Text(l10n.audioImportSemLetra),
        selected: _semLetra,
        onSelected: (marcado) => setState(() => _semLetra = marcado),
      ),
    ];
    final cifra = <Widget>[
      if (_salvouCifra && _geradaAoLado == null)
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(l10n.cifraSalvaNaObra),
        ),
      if (_salvouCifra && _geradaAoLado != null)
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            children: <Widget>[
              Text(l10n.revisaoGeradaAoLado),
              TextButton(
                key: const Key('usar-a-gerada'),
                onPressed: _usarAGerada,
                child: Text(l10n.revisaoAcaoUsarGerada),
              ),
            ],
          ),
        ),
      if (_cifra == null)
        FilledButton.tonalIcon(
          key: const Key('salvar-cifra'),
          onPressed: _gerandoCifra || _caminho == null ? null : _gerarCifra,
          icon: const Icon(Icons.save_alt_outlined),
          label: Text(l10n.cifraSalvar),
        )
      else
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: <Widget>[
            OutlinedButton.icon(
              key: const Key('ver-cifra-com-grade'),
              onPressed: _gerandoCifra ? null : _abrirCifraComGrade,
              icon: const Icon(Icons.visibility_outlined),
              label: Text(l10n.cifraComGrade),
            ),
            OutlinedButton.icon(
              key: const Key('extrair-novamente-cifra'),
              onPressed: _gerandoCifra || _caminho == null
                  ? null
                  : _gerarCifra,
              icon: const Icon(Icons.refresh),
              label: Text(l10n.cifraExtrairNovamente),
            ),
          ],
        ),
      if (_gerandoCifra)
        const Padding(
          padding: EdgeInsets.only(top: 8),
          child: LinearProgressIndicator(),
        ),
      if (_erroCifra != null)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text('$_erroCifra', style: TextStyle(color: cores.error)),
        ),
      const SizedBox(height: 24),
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
      FilledButton.tonalIcon(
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
          child: Text('$_erroAfinacao', style: TextStyle(color: cores.error)),
        ),
      if (_acordesDaAnalise.isNotEmpty) ...<Widget>[
        const SizedBox(height: 24),
        KentronSectionTitle(l10n.dicionarioTitle),
        const SizedBox(height: 8),
        FilledButton.tonalIcon(
          onPressed: _abrirDicionario,
          icon: const Icon(Icons.piano),
          label: Text(l10n.dicionarioOpen),
        ),
      ],
      const SizedBox(height: 16),
      CheckboxListTile(
        key: const Key('import-confirmar-cifra'),
        value: _confirmouCifra,
        onChanged: (valor) => setState(() {
          _confirmouCifra = valor ?? false;
          if (_confirmouCifra) _cifraEmRevisao = false;
        }),
        title: Text(l10n.audioImportConfirmarCifra),
        controlAffinity: ListTileControlAffinity.leading,
        contentPadding: EdgeInsets.zero,
      ),
      CheckboxListTile(
        key: const Key('import-revisao-cifra'),
        value: _cifraEmRevisao,
        onChanged: (valor) => setState(() {
          _cifraEmRevisao = valor ?? false;
          if (_cifraEmRevisao) _confirmouCifra = false;
        }),
        title: Text(l10n.audioImportCifraEmRevisao),
        controlAffinity: ListTileControlAffinity.leading,
        contentPadding: EdgeInsets.zero,
      ),
    ];
    // O Estudo toca a mix completa sem stems; o foco no instrumento depende
    // deles, mas não bloqueia o caminho depois da análise (decisão do dono,
    // 2026-12-20: não separar stem não pode barrar a cifra).
    final botaoEstudo = Padding(
      padding: const EdgeInsets.only(top: 12),
      child: FilledButton.icon(
        key: const Key('import-ir-estudo'),
        icon: const Icon(Icons.queue_music),
        label: Text(l10n.studyGo),
        onPressed: () => _abrirEstudo(l10n),
      ),
    );
    final etapas = _resumoDasEtapas(l10n);
    final pronto = <Widget>[
      Text(
        l10n.audioImportParabens,
        key: const Key('import-parabens'),
        style: Theme.of(
          context,
        ).textTheme.titleMedium?.copyWith(color: cores.primary),
      ),
      const SizedBox(height: 12),
      Text(
        l10n.audioImportResumoEtapas,
        style: Theme.of(context).textTheme.titleSmall,
      ),
      const SizedBox(height: 4),
      for (final item in etapas)
        Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Icon(
                item.situacao == l10n.audioImportResumoFalhou
                    ? Icons.error_outline
                    : item.situacao == l10n.audioImportResumoConcluida
                    ? Icons.check_circle_outline
                    : Icons.radio_button_unchecked,
                size: 18,
                color: item.situacao == l10n.audioImportResumoFalhou
                    ? cores.error
                    : item.situacao == l10n.audioImportResumoConcluida
                    ? cores.primary
                    : cores.onSurfaceVariant,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  item.detalhe == null
                      ? '${item.etapa}: ${item.situacao}'
                      : '${item.etapa}: ${item.situacao} — ${item.detalhe}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            ],
          ),
        ),
      const SizedBox(height: 12),
      if (_gravacaoSalva != null)
        Row(
          children: <Widget>[
            Icon(Icons.library_music_outlined, size: 18, color: cores.primary),
            const SizedBox(width: 6),
            Expanded(
              child: Text(l10n.audioImportNaBiblioteca(_gravacaoSalva!.title)),
            ),
          ],
        ),
      if (_cifraEmRevisao && _cifra != null)
        Padding(
          padding: const EdgeInsets.only(top: 4, bottom: 4),
          child: Text(
            l10n.audioImportCifraEmRevisaoMarcada,
            key: const Key('import-pronto-revisao'),
            style: TextStyle(color: cores.tertiary),
          ),
        ),
      botaoEstudo,
      if (_gravacaoSalva == null && _stems == null)
        Text(l10n.audioImportSaved, textAlign: TextAlign.center),
    ];
    final arquivoFinal = <Widget>[
      ...arquivo,
      if (_resumo != null && !_rodando)
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Row(
            children: <Widget>[
              Icon(Icons.check_circle_outline, size: 18, color: cores.primary),
              const SizedBox(width: 6),
              Text(l10n.audioImportStageDone),
            ],
          ),
        ),
    ];
    final secoes = <List<Widget>>[
      arquivoFinal,
      separacao,
      letra,
      cifra,
      pronto,
    ];
    return Scaffold(
      appBar: KentronAppBar(subtitle: l10n.audioImportTitle),
      body: widget.emEtapas
          ? _fluxoEmEtapas(l10n, secoes)
          : ListView(
              padding: const EdgeInsets.all(16),
              children: <Widget>[
                ...arquivoFinal,
                ...separacao,
                botaoEstudo,
                ...letra,
                ...cifra,
              ],
            ),
    );
  }

  Widget _fluxoEmEtapas(CoreL10n l10n, List<List<Widget>> secoes) {
    final atual = _etapa.clamp(0, secoes.length - 1);
    final podeAvancar = switch (atual) {
      0 => _resumo != null && !_rodando,
      // A separação é opcional: a análise salva basta para seguir para a
      // letra/cifra; os stems só habilitam o foco de escuta no Estudo.
      1 => _resumo != null && !_rodando,
      2 => _letraDecidida,
      3 => _confirmouCifra || _cifraEmRevisao,
      4 => true,
      _ => false,
    };
    return PassosDeFluxo(
      rotulos: <String>[
        l10n.audioImportEtapaArquivo,
        l10n.audioImportEtapaSeparacao,
        l10n.audioImportEtapaLetra,
        l10n.audioImportEtapaCifra,
        l10n.audioImportEtapaPronto,
      ],
      atual: atual,
      podeAvancar: podeAvancar,
      aoVoltar: atual > 0 ? () => setState(() => _etapa = atual - 1) : null,
      rotuloAvancar: atual >= secoes.length - 1
          ? l10n.audioImportFinalizar
          : null,
      aoAvancar: atual >= secoes.length - 1
          ? _finalizarImportacao
          : atual == 3
          ? () => unawaited(_avancarDaCifra())
          : () => setState(() => _etapa = atual + 1),
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: secoes[atual],
      ),
    );
  }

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
        builder: (_) => ChordDictionaryPage(acordes: acordes),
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

/// Os números que o motor devolveu, com a abstenção marcada como tal.
class _ResumoDaAnalise extends StatelessWidget {
  const _ResumoDaAnalise({
    required this.resumo,
    required this.l10n,
    required this.caminho,
    this.compassoEscolhido,
    this.aoEscolherCompasso,
    this.ouvindo,
    this.aoOuvirCompasso,
  });

  final ResumoAnalise resumo;
  final CoreL10n l10n;
  final String? caminho;

  /// O compasso que o músico escolheu (`null` = automático) e o que fazer
  /// quando ele escolhe entre as alternativas do motor.
  final String? compassoEscolhido;
  final void Function(String? nome)? aoEscolherCompasso;

  /// A prévia com o click de cada alternativa: qual toca agora e o que fazer ao
  /// tocar no botão (`null` = sem prévia, como na web, que não tem arquivo local).
  final String? ouvindo;
  final void Function(String nome)? aoOuvirCompasso;

  @override
  Widget build(BuildContext context) {
    final estilo = Theme.of(context).textTheme;
    final cores = Theme.of(context).colorScheme;
    final compasso = resumo.compasso;
    // Modo simplificado: o **fundido** (ciclo × cadência) escolhe pela margem.
    // Modo avançado: as **duas leituras**. Sem consenso, a tela mostra as duas
    // em vez de afirmar — o tom que a cifra usa é o fundido, mas o músico vê
    // onde os estimadores discordam.
    final fundida = resumo.fundida;
    final ciclo = resumo.ciclo;
    final cadencia = resumo.cadencia;
    final String tom;
    if (resumo.consenso && fundida != null) {
      tom = fundida.nome;
    } else if (ciclo != null &&
        cadencia != null &&
        ciclo.nome != cadencia.nome) {
      tom =
          '${ciclo.nome} (${l10n.audioImportKeyCycle}) × '
          '${cadencia.nome} (${l10n.audioImportKeyCadence})';
    } else {
      final nomeTom = fundida?.nome ?? ciclo?.nome ?? resumo.tonalidade.nome;
      // A **cobertura com terça** é o teto do que os acordes podem decidir:
      // sem terça, nenhum método é confiável (medido: 25–27% no repertório).
      final fragil =
          !resumo.consenso ||
          resumo.tercaCobertura < 0.4 ||
          (fundida == null ? resumo.tonalidade.fragil : fundida.margem < 0.10);
      tom = fragil ? '$nomeTom (${l10n.audioImportNoReading})' : nomeTom;
    }
    // Sem decisão confiável, a linha **não** mostra um compasso: exibir "3/4 (o
    // motor não decidiu)" contradiz a si mesma (medido na tela em 2026-12-02).
    // Quantos acordes ficaram **fora do tom** (empréstimo/dominante secundária):
    // é o "porquê harmônico" que a estrutura em graus trouxe ao relatório.
    final foraDoTom = resumo.acordes.where((a) => a.diatonico == false).length;
    // Nível métrico ambíguo (2 × 4): o motor sabe as duas barras e a tela dizia
    // "sem leitura", escondendo o que ele sabe. Agora mostra "2 ou 4" — a
    // ambiguidade é a informação, não a ausência dela.
    final alternativa = compasso.nivelAmbiguoBatidas;
    final grade = resumo.gradeRitmica;
    // O que o motor **sabe** quando não decide: as leituras que a barra medida
    // comporta (`3/4 · 6/8?`). Só com duas ou mais há o que escolher; com uma ou
    // nenhuma, a tela continua dizendo "sem leitura" — não inventa escolha.
    final alternativas = compasso.alternativas;
    final ofereceEscolha = alternativas.length >= 2;
    final compassoTexto = compasso.batidas == 0 || !compasso.confiavel
        ? (alternativa != null
              ? l10n.audioImportCompassoAlternativa(
                  '${compasso.batidas}/4',
                  '$alternativa/4',
                )
              : (ofereceEscolha
                    ? '${alternativas.join(' · ')}?'
                    : l10n.audioImportNoReading))
        : (compasso.nomeSugerido ?? '${compasso.batidas}/4');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        // As três leituras do motor **lado a lado**, em cartões: é o que o
        // músico procura primeiro (andamento, tom, compasso). A linha
        // rótulo/valor de antes obrigava a ler em coluna e não tinha cara de
        // instrumento (retrato de 2026-12-10).
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            _Leitura(
              rotulo: l10n.audioImportBpm,
              valor: '${resumo.bpm.toStringAsFixed(1)} BPM',
            ),
            _Leitura(rotulo: l10n.audioImportKey, valor: tom),
            _Leitura(rotulo: l10n.audioImportTime, valor: compassoTexto),
            if (grade != null && grade.batidasPorCompasso > 0)
              _Leitura(
                rotulo: l10n.audioImportGrade,
                valor:
                    '${grade.bpmMediano.toStringAsFixed(1)} BPM · '
                    '${grade.batidasPorCompasso}/4'
                    '${!grade.confiavel ? ' · ${l10n.audioImportGradeWeak}' : ''}',
              ),
            if (foraDoTom > 0)
              _Leitura(rotulo: l10n.audioImportForaDoTom, valor: '$foraDoTom'),
          ],
        ),
        // O cartão do compasso e a grade rítmica leem famílias diferentes
        // (binário × ternário): a tela **só avisa**. As duas leituras acima
        // ficam como estão (ADR-0059; a regra que escolheria entre elas foi
        // medida e não foi aceita).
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
          // A linha do baixo (texto + desenho) saiu da tela de análise: o
          // botão "Obter partitura" leva à partitura limpa em compassos e o
          // botão "Linha do baixo" à lista limpa de 4 notas por linha
          // (decisão do dono, 2026-12-20).
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: <Widget>[
              OutlinedButton.icon(
                key: const Key('audio-import-obter-partitura'),
                onPressed: () {
                  final partes = partesDaGravacao(
                    metadados: resumo.metadados,
                    caminho: caminho ?? '',
                  );
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => ScorePage(
                        caminho: caminho,
                        titulo: partes.vazia ? '' : partes.titulo,
                      ),
                    ),
                  );
                },
                icon: const Icon(Icons.music_note_outlined, size: 18),
                label: Text(l10n.audioImportObterPartitura),
              ),
              OutlinedButton.icon(
                key: const Key('audio-import-linha-do-baixo'),
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => LinhaDoBaixoPage(
                        notas: resumo.linhaBaixo,
                      ),
                    ),
                  );
                },
                icon: const Icon(Icons.format_list_numbered, size: 18),
                label: Text(l10n.linhaDoBaixoTitulo),
              ),
            ],
          ),
        ],
        _Leitura(
          rotulo: l10n.audioImportSections,
          valor: '${resumo.secoes.length}',
        ),
        const SizedBox(height: 12),
        Text('${l10n.appCore}: ${resumo.motor}', style: estilo.labelSmall),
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
    return SizedBox(
      width: 112,
      child: KentronCard(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        child: KentronMetric(rotulo: rotulo, valor: valor),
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
              FilledButton.tonalIcon(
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
