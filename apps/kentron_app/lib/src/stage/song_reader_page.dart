import 'package:core_l10n/core_l10n.dart';
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:kentron_app/src/design/kentron_widgets.dart';
import 'package:kentron_app/src/rust/anotacao.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/rust/banda.dart' show MembroVisto;
import 'package:kentron_app/src/stage/anotacao_da_obra.dart';
import 'package:kentron_app/src/stage/aviso_da_cifra.dart';
import 'package:kentron_app/src/stage/banda_no_app.dart';
import 'package:kentron_app/src/stage/banda_page.dart';
import 'package:kentron_app/src/stage/banda_scope.dart';
import 'package:kentron_app/src/stage/cifra_do_palco.dart';
import 'package:kentron_app/src/stage/contagem_de_cue.dart';
import 'package:kentron_app/src/stage/cues_de_palco.dart';
import 'package:kentron_app/src/stage/editor_de_cifra.dart';
import 'package:kentron_app/src/stage/enviar_a_banda.dart';
import 'package:kentron_app/src/stage/erro_do_nucleo.dart';
import 'package:kentron_app/src/stage/folha_de_avisos.dart';
import 'package:kentron_app/src/stage/funcao_no_palco.dart';
import 'package:kentron_app/src/stage/gravacao_da_obra.dart';
import 'package:kentron_app/src/stage/linha_da_cifra.dart';
import 'package:kentron_app/src/stage/links_de_audio.dart';
import 'package:kentron_app/src/stage/monitor_de_projecao_page.dart';
import 'package:kentron_app/src/stage/painel_do_maestro.dart';
import 'package:kentron_app/src/stage/partitura_page.dart';
import 'package:kentron_app/src/stage/preferencias_do_palco.dart';
import 'package:kentron_app/src/stage/projection_link.dart';
import 'package:kentron_app/src/stage/projection_page.dart';
import 'package:kentron_app/src/stage/quem_acompanha.dart';
import 'package:kentron_app/src/stage/quem_esta_no_palco.dart';
import 'package:kentron_app/src/stage/rodape_do_palco.dart';
import 'package:kentron_app/src/stage/sessao_de_palco.dart';
import 'package:kentron_app/src/stage/sessao_mesh.dart';
import 'package:kentron_app/src/stage/sistemas_de_notacao.dart';
import 'package:kentron_app/src/stage/tela_acesa.dart';
import 'package:kentron_app/src/stage/ultimas_abertas.dart';
import 'package:material_ui/material_ui.dart';

/// Tokens do DESIGN.md usados no Modo Palco. O fundo é o preto absoluto.
const _pretoDoPalco = Color(0xFF000000);
const _paperWhite = Color(0xFFF2F5F7);
const _vibrantGold = Color(0xFFE0B341);

/// Os rótulos em volta da cifra, na mono do app (DESIGN.md §3).
const _mono = TextStyle(
  fontFamily: KentronType.mono,
  fontSize: 16,
  height: 1.5,
);

/// Lê a cifra pelo núcleo. Existe como função de topo porque a ponte recebe
/// `{required String input}` (nomeado) e o widget precisa de `Function(String)`:
/// o adaptador casa as duas formas sem espalhar parâmetro nomeado na UI.
Future<SongDetail> lerDoNucleo(String input) => readSong(input: input);

/// Transpõe pelo núcleo. Existe como função de topo para o widget poder receber
/// uma versão de mentira nos testes, sem tocar em FFI.
Future<SongDetail> transposeToKey(String input, String toKey) =>
    transposeSong(input: input, toKey: toKey);

/// Portão de publicação do motor, exposto à tela. Existe como função de topo
/// para o widget poder receber uma versão de mentira nos testes, sem tocar em FFI.
Future<void> conferirPublicacao(String cifra) => podePublicar(input: cifra);

/// Lê uma cifra da biblioteca pelo núcleo. Existe como função de topo porque o
/// leitor (e a agenda que o abre) recebem este carregador por injeção: nos testes
/// herméticos ele é um dublê, no app é a ponte.
Future<String> lerCifraDaBiblioteca(String baseDir, String id) =>
    carregarDaBiblioteca(baseDir: baseDir, id: id);

/// Modo Palco: a cifra inteira na tela, acorde sobre a letra, transposição por tom.
///
/// Carrega do núcleo Rust por injeção (`ler`), não por chamada direta: o widget
/// fica hermético nos testes e o mesmo código serve ao app real.
///
/// Quando [biblioteca] é fornecida, o leitor exibe botões de navegação
/// Lê os links de áudio da obra pelo núcleo (função de topo para injeção).
Future<LinksDaObra> lerLinksDaObraDoNucleo(String baseDir, String id) =>
    linksDaObra(baseDir: baseDir, id: id);

/// Grava os links editados no metadado da obra (função de topo para injeção).
Future<LinksDaObra> salvarLinksDaObraNoNucleo({
  required String baseDir,
  required String id,
  String? youtube,
  String? deezer,
  String? spotify,
}) => definirLinksDaObra(
  baseDir: baseDir,
  id: id,
  youtube: youtube,
  deezer: deezer,
  spotify: spotify,
);

/// Lê os links oficiais do arquivo de áudio (ID3v2). Função de topo para injeção.
Future<LinksDaObra> lerLinksDoArquivoDeAudio(String caminho) =>
    linksDoAudio(caminho: caminho);

/// Grava os links oficiais no ID3v2 do arquivo de áudio. Ação **explícita** do
/// usuário (o diálogo só chama depois de escolher o arquivo e confirmar).
Future<LinksDaObra> escreverLinksNoAudioDoNucleo(
  String caminho, {
  String? youtube,
  String? deezer,
  String? spotify,
}) => escreverLinksDoAudio(
  caminho: caminho,
  youtube: youtube,
  deezer: deezer,
  spotify: spotify,
);

/// (anterior/próxima) na AppBar para trocar de música sem voltar à lista.
class SongReaderPage extends StatefulWidget {
  const SongReaderPage({
    super.key,
    required this.input,
    this.ler = lerDoNucleo,
    this.transpor = transposeToKey,
    this.tons = keyChoices,
    this.portaoDePublicacao = conferirPublicacao,
    this.biblioteca,
    this.indiceNaBiblioteca = 0,
    this.diretorioBase,
    this.carregarCifra = lerCifraDaBiblioteca,
    this.temPartitura = temPartituraNaBiblioteca,
    this.idsBiblioteca,
    this.tonsDoEvento = const <String?>[],
    this.caposDoEvento = const <int?>[],
    this.bpmsDoEvento = const <int?>[],
    this.compassosDoEvento = const <String?>[],
    this.lerLinks = lerLinksDaObraDoNucleo,
    this.salvarLinks = salvarLinksDaObraNoNucleo,
    this.lerLinksDoArquivo = lerLinksDoArquivoDeAudio,
    this.escreverLinksNoArquivo = escreverLinksNoAudioDoNucleo,
    this.escolherArquivoAudio = escolherArquivoDeAudio,
    this.abrirUrl = abrirUrlExterna,
    this.temGravacao = temGravacaoNoAparelho,
    this.abrirEstudo = abrirEstudoDaObra,
    this.lerAnotacao = lerAnotacaoDaObra,
    this.carregarSistemaDeNotacao = carregarSistema,
    this.sessao,
    this.seguirAoAbrir = false,
    this.abrirTransporte,
    this.intervaloRede = const Duration(seconds: 1),
    this.tempoSemSync = const Duration(seconds: 3),
    this.abrirEditor = abrirEditorDaCifra,
    this.lerContagemDeCue = carregarContagemDeCue,
    this.fundoPreto = false,
    this.carregarPreferencias = carregarPreferenciasDoPalco,
    this.salvarPreferencias = salvarPreferenciasDoPalco,
    this.lerOndeSoCanto = lerOndeSoCantoNoAparelho,
  });

  /// A cifra em ChordPro, como veio do arquivo ou do exemplo.
  final String input;

  /// De onde vem a estrutura da cifra. Default: núcleo Rust.
  final Future<SongDetail> Function(String input) ler;

  /// Como transpõe. Default: núcleo Rust.
  final Future<SongDetail> Function(String input, String toKey) transpor;

  /// Os tons oferecidos ao músico. Default: núcleo Rust.
  final Future<List<String>> Function() tons;

  /// O portão de publicação do motor. Default: núcleo Rust. É ele que decide
  /// se a letra pode virar link público; a tela não copia a regra.
  final Future<void> Function(String cifra) portaoDePublicacao;

  /// Lista de músicas da biblioteca, para navegação entre cifras.
  final List<SongSummary>? biblioteca;

  /// Índice da música atual na biblioteca.
  final int indiceNaBiblioteca;

  /// Diretório base para carregar cifras da biblioteca.
  final String? diretorioBase;

  /// De onde vem a cifra ao trocar de obra. Default: núcleo Rust.
  final Future<String> Function(String baseDir, String id) carregarCifra;

  /// Identificadores das obras, na ordem da lista que abriu o leitor.
  ///
  /// A agenda conhece o id de cada obra, então o informa e ele **vence o slug do
  /// título** — que era a única forma de a `LibraryPage` reencontrar uma cifra.
  /// Quando nulo, o id continua saindo do título, como antes.
  final List<String>? idsBiblioteca;

  /// O tom que o **evento** declarou para cada obra de [idsBiblioteca], na mesma
  /// ordem (`null` ou vazio = o evento não declarou). O músico lê a obra no tom
  /// do evento, não no que ela tem salvo (E-006 F5.2). Posição além do fim da
  /// lista também significa "não declarou".
  final List<String?> tonsDoEvento;

  /// O capotraste, o BPM e o compasso que o **evento** declarou para cada obra
  /// (E-006 F1.1), na mesma ordem de [idsBiblioteca]. O leitor mostra os valores
  /// do evento no cabeçalho; ausente = não declarado, nunca presumido.
  final List<int?> caposDoEvento;
  final List<int?> bpmsDoEvento;
  final List<String?> compassosDoEvento;

  /// De onde vêm os links de áudio da obra (`{audio_*}`). Default: núcleo.
  final Future<LinksDaObra> Function(String baseDir, String id) lerLinks;

  /// Onde os links editados são gravados. Default: núcleo.
  final Future<LinksDaObra> Function({
    required String baseDir,
    required String id,
    String? youtube,
    String? deezer,
    String? spotify,
  })
  salvarLinks;

  /// Lê o ID3v2 do arquivo de áudio (`WOAS`/`WOAF`). Default: núcleo.
  final Future<LinksDaObra> Function(String caminho) lerLinksDoArquivo;

  /// Grava os links no ID3v2 do arquivo de áudio (ação explícita). Default:
  /// núcleo; os testes injetam um dublê.
  final Future<LinksDaObra> Function(
    String caminho, {
    String? youtube,
    String? deezer,
    String? spotify,
  })
  escreverLinksNoArquivo;

  /// O seletor do arquivo de áudio. Injetável para o teste ser hermético.
  final Future<String?> Function() escolherArquivoAudio;

  /// Como o link escolhido é aberto. Injetável para o teste não usar canal.
  final AbrirUrl abrirUrl;

  /// Diz se a gravação da obra está neste aparelho.
  final Future<bool> Function(String id) temGravacao;

  /// Abre o Estudo com a gravação da obra.
  final Future<void> Function(
    BuildContext context, {
    required String id,
    required String titulo,
  })
  abrirEstudo;

  /// Lê a anotação pessoal da obra, que só este aparelho tem (ADR-0060).
  final LerAnotacao lerAnotacao;

  /// O sistema de notação (Ajustes). Injetável para o teste ser hermético.
  final Future<SistemaDeNotacao> Function() carregarSistemaDeNotacao;

  /// A sessão do palco (E-006 F2.6). Quando existe, o leitor mostra os controles
  /// de autonomia (pausar, desligar sync, reSync) e a barra anda a sessão.
  final SessaoDePalco? sessao;

  /// Entra na sessão da banda assim que abre: a pessoa já tocou em “Seguir”.
  final bool seguirAoAbrir;

  /// Como o transporte da rede é aberto. **Só o teste injeta** (um par em
  /// memória). No app é `null`: a leitura usa o transporte da **banda** do
  /// aparelho, que é cifrado e autenticado (ADR-0037); sem banda, não há rede. O
  /// unicast em claro (ADR-0035) deixou de ser o caminho do app (A-13).
  final Future<TransporteDeSessao> Function()? abrirTransporte;

  /// O intervalo do snapshot do líder (1 Hz no app; longo no teste, para o
  /// timer não impedir a tela de assentar).
  final Duration intervaloRede;

  /// Sem mensagem do líder por este tempo, o seguidor diz **"sem sync"** — não
  /// segue mostrando "em sync" com a sessão morta.
  final Duration tempoSemSync;

  /// O editor de cifra (ADR-0057); injetável para o teste ser hermético.
  final AbrirEditorDeCifra abrirEditor;

  /// Lê se a banda quer a contagem regressiva do cue (E-006 F3.2); injetável
  /// para o teste não depender do `ajustes.json` do usuário.
  final Future<bool> Function() lerContagemDeCue;

  /// Abre já com o fundo preto do palco. Quem lê em casa liga pelo botão.
  final bool fundoPreto;

  /// O tamanho da letra e o que mais a pessoa ajustou no Palco; injetáveis para
  /// o teste não ler nem gravar o `ajustes.json` de quem roda.
  final Future<PreferenciasDoPalco> Function() carregarPreferencias;
  final Future<void> Function(PreferenciasDoPalco) salvarPreferencias;

  /// Em que músicas quem usa o aparelho só canta: nelas o Palco abre na letra.
  final LerOndeSoCanto lerOndeSoCanto;

  @override
  State<SongReaderPage> createState() => _SongReaderPageState();

  /// Se a música tem partitura guardada: só então a barra a oferece.
  final TemPartitura temPartitura;
}

class _SongReaderPageState extends State<SongReaderPage>
    with MantemTelaAcesa<SongReaderPage> {
  SongDetail? _cifra;
  List<String> _tons = const <String>[];
  Object? _erro;
  late bool _palco = widget.fundoPreto;
  bool _trocandoTom = false;
  final _leitura = GlobalKey<CifraDoPalcoState>();
  PreferenciasDoPalco _preferencias = const PreferenciasDoPalco();
  SistemaDeNotacao _sistema = SistemaDeNotacao.common;

  /// `null` até a primeira leitura começar.
  OndeSoCanto? _ondeSoCanto;

  /// O que a pessoa trocou aqui, enquanto o Palco está aberto; `null` segue o
  /// ajuste dela.
  bool? _trocouParaLetra;

  /// A rede da sessão: líder publica, seguidor acompanha (ADR-0035).
  TransporteDeSessao? _transporte;
  PublicadorDeSessao? _publicador;
  SeguidorDeSessao? _seguidor;

  /// Escuta se alguém conduz, para oferecer “Seguir” (E-016, F1.4).
  QuemEstaNoPalco? _noPalco;
  bool _seguirDispensado = false;
  Timer? _relogioRede;
  bool _semSync = false;

  /// A banda de que o transporte emprestado depende: se o aparelho sai dela (ou
  /// perde a condução), a rede da leitura desliga em vez de ficar muda.
  BandaDaTela? _bandaVigiada;
  TransporteDeSessao? _transporteVigiado;
  final String _deviceId = DateTime.now().microsecondsSinceEpoch.toString();
  int _cueVisto = -1;
  int _ackCueVisto = -1;
  int _cueFollowerVisto = -1;
  int _talkbackVisto = -1;

  /// O título da obra seguinte, para o músico saber o que vem.
  final Map<String, String> _titulos = <String, String>{};

  /// A anotação pessoal da obra aberta (E-016, F1.8).
  ({String id, String texto})? _anotacao;
  int? _cueContagem;
  Timer? _cueTimer;
  bool _contagemDeCue = false;
  String _presencaVista = '';
  late int _indiceBiblioteca =
      widget.sessao?.local ?? widget.indiceNaBiblioteca;

  /// ChordPro da obra aberta por último: é dele que a transposição parte.
  ///
  /// Não é `widget.input`: quando o leitor abre a biblioteca (ou a agenda), o
  /// `input` chega vazio — o texto vem do disco.
  late String _fonteAtual = widget.input;

  /// O tom em que a obra aberta está salva, antes do tom do evento e de qualquer
  /// troca. É para onde “Voltar ao original” leva.
  String? _tomOriginal;

  @override
  void initState() {
    super.initState();
    widget.lerContagemDeCue().then((bool valor) {
      if (mounted) setState(() => _contagemDeCue = valor);
    }, onError: (Object _) {});
    widget.carregarPreferencias().then((valor) {
      if (!mounted) return;
      setState(() => _preferencias = valor);
      unawaited(_carregarAnotacao(_idDaObra(_indiceBiblioteca)));
    }, onError: (Object _) {});
    widget.sessao?.addListener(_aoMudarSessao);
    widget.carregarSistemaDeNotacao().then((valor) {
      if (mounted) setState(() => _sistema = valor);
    });
    _carregarAtual();
    if (widget.seguirAoAbrir) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_ligarRede(lider: false));
      });
    }
  }

  /// Vale na hora e fica guardado. Se não der para guardar, a tela diz.
  Future<void> _ajustar(PreferenciasDoPalco novas) async {
    final mensageiro = ScaffoldMessenger.of(context);
    final frase = CoreL10n.of(context).stagePreferenceFailed;
    setState(() => _preferencias = novas);
    try {
      await widget.salvarPreferencias(novas);
    } on Object catch (erro) {
      avisarErro(mensageiro, frase, erro);
    }
  }

  /// A folha é baixa e o resto da tela não escurece: a escolha se vê na própria
  /// cifra.
  Future<void> _escolherLetra() => showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    barrierColor: Colors.transparent,
    builder: (folha) {
      final l10n = CoreL10n.of(folha);
      return SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: StatefulBuilder(
            builder: (_, redesenhar) => Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 12,
              children: <Widget>[
                Text(l10n.stageLetterSize, style: KentronType.titleMd),
                EscolhaDaLetra(
                  valor: _preferencias.letra,
                  aoEscolher: (letra) {
                    _ajustar(_preferencias.copyWith(letra: letra));
                    redesenhar(() {});
                  },
                ),
              ],
            ),
          ),
        ),
      );
    },
  );

  /// Quantas obras a lista que abriu o leitor traz (biblioteca ou agenda).
  int get _total =>
      widget.idsBiblioteca?.length ?? widget.biblioteca?.length ?? 0;

  /// Com lista, a cifra vem do disco: `input` vazio não é cifra.
  bool get _carregaDaLista => _total > 0;

  /// Setas e contador só fazem sentido com mais de uma obra.
  bool get _mostraNavegacao => _total > 1;

  bool get _temAnterior => _mostraNavegacao && _indiceBiblioteca > 0;

  bool get _temProxima => _mostraNavegacao && _indiceBiblioteca < _total - 1;

  /// Abre a escolha de onde ouvir a obra aberta.
  ///
  /// O link vem do **metadado da obra**; sem link, a folha cai na busca por
  /// título+artista — quem não tem o áudio ouve o mesmo que a banda.
  Future<void> _ouvir() async {
    final l10n = CoreL10n.of(context);
    final id = _idDaObra(_indiceBiblioteca);
    final base = widget.diretorioBase;
    final cifra = _cifra;
    if (id == null || base == null || cifra == null) return;
    try {
      final links = await widget.lerLinks(base, id);
      final aqui = await widget.temGravacao(id);
      if (!mounted) return;
      await escolherOndeOuvir(
        context,
        titulo: cifra.title,
        artista: cifra.artist,
        links: links,
        abrir: widget.abrirUrl,
        aoOuvirAqui: aqui ? () => _ouvirAqui(id, cifra.title) : null,
        aoEditar: () => _editarLinks(id, base, links),
      );
    } on Object catch (erro) {
      if (!mounted) return;
      avisarErro(ScaffoldMessenger.of(context), l10n.ouvirFalhou, erro);
    }
  }

  Future<void> _ouvirAqui(String id, String titulo) async {
    await widget.abrirEstudo(context, id: id, titulo: titulo);
    // No Estudo dá para mudar a anotação.
    await _carregarAnotacao(id);
  }

  /// Lê a anotação da obra aberta, se a pessoa quer vê-la aqui. Sem conseguir
  /// ler, a linha não aparece: é no Estudo que se vê e se resolve o erro.
  Future<void> _carregarAnotacao(String? id) async {
    final base = widget.diretorioBase;
    if (!_preferencias.anotacao || id == null || base == null) return;
    String texto;
    try {
      texto = (await widget.lerAnotacao(baseDir: base, id: id)).texto.trim();
    } on Object {
      texto = '';
    }
    if (!mounted || id != _idDaObra(_indiceBiblioteca)) return;
    setState(() => _anotacao = (id: id, texto: texto));
  }

  /// A anotação pessoal, em uma linha; o toque mostra o texto inteiro. É de quem
  /// toca: quem conduz não a vê (ADR-0060, emenda 1).
  Widget? _linhaDaAnotacao(CoreL10n l10n, Color cor) {
    final anotacao = _anotacao;
    if (!_preferencias.anotacao ||
        _publicador != null ||
        anotacao == null ||
        anotacao.texto.isEmpty ||
        anotacao.id != _idDaObra(_indiceBiblioteca)) {
      return null;
    }
    return Semantics(
      button: true,
      child: InkWell(
        key: const Key('leitura-anotacao'),
        onTap: () => _abrirAnotacao(l10n, anotacao.texto),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              spacing: 8,
              children: <Widget>[
                Icon(
                  Icons.sticky_note_2_outlined,
                  size: 18,
                  color: cor,
                  semanticLabel: l10n.studyNotesTitle,
                ),
                Expanded(
                  child: Text(
                    anotacao.texto.replaceAll(RegExp(r'\s*\n\s*'), ' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: cor, fontSize: 16),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _abrirAnotacao(CoreL10n l10n, String texto) => unawaited(
    abrirFolhaDoPalco<void>(
      context,
      builder: (_) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: <Widget>[
          Text(l10n.studyNotesTitle, style: KentronType.titleMd),
          Text(texto, style: const TextStyle(fontSize: 18, height: 1.4)),
        ],
      ),
    ),
  );

  /// Edita os `{audio_*}` da obra aberta e grava pelo núcleo.
  ///
  /// O campo vazio **remove** o link; "Ler do arquivo" preenche a partir do ID3
  /// do áudio do usuário. "Salvar" grava só no `song.cho`; o arquivo de áudio
  /// só é reescrito pelo botão explícito "Gravar no arquivo de áudio…" (com
  /// confirmação).
  Future<void> _editarLinks(String id, String base, LinksDaObra atuais) async {
    final l10n = CoreL10n.of(context);
    final mensageiro = ScaffoldMessenger.of(context);
    final editado = await editarLinksDeAudio(
      context,
      atuais: atuais,
      lerDoArquivo: _lerLinksDoArquivo,
      escreverNoArquivo: widget.escreverLinksNoArquivo,
      escolherArquivo: widget.escolherArquivoAudio,
    );
    if (editado == null || !mounted) return;
    try {
      await widget.salvarLinks(
        baseDir: base,
        id: id,
        youtube: editado.youtube,
        deezer: editado.deezer,
        spotify: editado.spotify,
      );
      if (!mounted) return;
      mensageiro.showSnackBar(SnackBar(content: Text(l10n.linksSalvos)));
    } on Object catch (erro) {
      if (!mounted) return;
      avisarErro(mensageiro, l10n.linksSalvarFalhou, erro);
    }
  }

  /// Escolhe um áudio e lê os links do ID3; `null` quando cancela. A
  /// falha sobe para o diálogo, que é quem está na frente.
  Future<LinksDaObra?> _lerLinksDoArquivo() async {
    final caminho = await widget.escolherArquivoAudio();
    if (caminho == null || !mounted) return null;
    return widget.lerLinksDoArquivo(caminho);
  }

  Future<void> _carregarAtual() async {
    if (_carregaDaLista) {
      await _carregarDaLista(_indiceBiblioteca);
    } else {
      await _carregar(widget.input);
    }
  }

  /// Edita a cifra atual no editor nativo (ADR-0057) e recarrega o leitor com o
  /// texto salvo, reaplicando o tom do evento e mostrando o aviso da revisão.
  Future<void> _editarCifra() async {
    final id = _idDaObra(_indiceBiblioteca);
    final base = widget.diretorioBase;
    final l10n = CoreL10n.of(context);
    if (id == null || base == null || widget.biblioteca == null) return;
    final titulo = (_cifra?.title.isNotEmpty ?? false)
        ? _cifra!.title
        : l10n.docChordChart;
    final editada = await widget.abrirEditor(context, id: id, titulo: titulo);
    if (!mounted || editada == null) return;
    await _carregarDaLista(_indiceBiblioteca);
    if (!mounted) return;
    await _aplicarTomDoEvento(_indiceBiblioteca);
    if (!mounted) return;
    final avisou = mostrarAvisoDaGravacao(
      context,
      resultado: editada.resultado,
      id: id,
      titulo: titulo,
    );
    if (!avisou) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.cifraSalvaNaObra)));
    }
  }

  Future<void> _carregarDaLista(int indice) async {
    final id = _idDaObra(indice);
    if (id == null || widget.diretorioBase == null) {
      setState(() => _erro = 'Música sem identificador');
      return;
    }
    try {
      final chordpro = await widget.carregarCifra(widget.diretorioBase!, id);
      await _carregar(chordpro);
      await _aplicarTomDoEvento(indice);
      if (!mounted) return;
      ultimasAbertas.abriu(id);
      unawaited(_carregarAnotacao(id));
      unawaited(_carregarProximas(indice));
    } on Object catch (e) {
      if (!mounted) return;
      setState(() => _erro = e);
    }
  }

  /// Os títulos das próximas músicas. A biblioteca já os traz; a agenda só traz os
  /// ids, e aí o título vem da própria cifra. Sem conseguir ler, a tela não
  /// anuncia a música: o erro aparece quando o músico abrir a obra.
  Future<void> _carregarProximas(int indice) async {
    final base = widget.diretorioBase;
    if (base == null) return;
    for (var i = indice + 1; i <= indice + _quantasSeguintes; i++) {
      final id = i < _total ? _idDaObra(i) : null;
      if (id == null || _titulos.containsKey(id)) continue;
      var titulo = widget.biblioteca
          ?.where((SongSummary obra) => obra.id == id)
          .firstOrNull
          ?.title;
      if (titulo == null) {
        try {
          final cifra = await widget.ler(await widget.carregarCifra(base, id));
          titulo = cifra.title;
        } on Object {
          continue;
        }
      }
      if (!mounted) return;
      if (titulo.isNotEmpty) setState(() => _titulos[id] = titulo!);
    }
  }

  /// Quantas músicas à frente quem conduz vê.
  static const _quantasSeguintes = 3;

  String? _tituloNa(int indice) =>
      indice < _total ? _titulos[_idDaObra(indice)] : null;

  /// O tom que o evento declarou para a obra na posição [indice]; `null`
  /// quando não declarou (ausente, vazio ou além do fim da lista).
  String? _tomDoEvento(int indice) {
    final tons = widget.tonsDoEvento;
    if (indice < 0 || indice >= tons.length) return null;
    final tom = tons[indice]?.trim();
    return (tom == null || tom.isEmpty) ? null : tom;
  }

  int? _capoDoEvento(int indice) {
    final lista = widget.caposDoEvento;
    return indice < 0 || indice >= lista.length ? null : lista[indice];
  }

  int? _bpmDoEvento(int indice) {
    final lista = widget.bpmsDoEvento;
    return indice < 0 || indice >= lista.length ? null : lista[indice];
  }

  String? _compassoDoEvento(int indice) {
    final lista = widget.compassosDoEvento;
    if (indice < 0 || indice >= lista.length) return null;
    final compasso = lista[indice]?.trim();
    return (compasso == null || compasso.isEmpty) ? null : compasso;
  }

  /// Leva a obra recém-carregada para o tom do evento (E-006 F5.2): o músico
  /// lê no tom do culto, não no que a obra tem salvo. A transposição parte da
  /// fonte original (`_fonteAtual`), então escolher outro tom depois continua
  /// funcionando.
  ///
  /// Se o núcleo recusar o tom, a cifra **fica como está salva** e o erro
  /// aparece num aviso: um tom mal escrito na agenda não pode deixar o músico
  /// sem a música no palco, e também não pode passar em silêncio.
  Future<void> _aplicarTomDoEvento(int indice) async {
    final tom = _tomDoEvento(indice);
    final cifra = _cifra;
    if (tom == null || cifra == null || cifra.key == tom) return;
    try {
      final noTom = await widget.transpor(_fonteAtual, tom);
      // Trocou de obra enquanto o núcleo transpunha: este resultado é de outra.
      if (!mounted || _indiceBiblioteca != indice) return;
      setState(() => _cifra = noTom);
    } on Object catch (erro) {
      if (!mounted) return;
      avisarErro(
        ScaffoldMessenger.of(context),
        CoreL10n.of(context).stageTomDoEventoFalhou,
        erro,
      );
    }
  }

  /// O identificador da obra na posição [indice].
  ///
  /// A agenda informa os ids; sem eles, o id é o que a biblioteca declarou no
  /// resumo (`SongSummary.id`) — e só quando esse id não veio (resumo montado à
  /// mão) o slug do título serve de último recurso, o mesmo que a `LibraryPage`
  /// gera ao salvar a cifra. `null` significa que não há id, e a tela diz isso em
  /// vez de abrir outra música.
  String? _idDaObra(int indice) {
    final ids = widget.idsBiblioteca;
    if (ids != null) {
      if (indice < 0 || indice >= ids.length) return null;
      return ids[indice].isEmpty ? null : ids[indice];
    }
    final lista = widget.biblioteca;
    if (lista == null || indice < 0 || indice >= lista.length) return null;
    final declarado = lista[indice].id;
    if (declarado.isNotEmpty) return declarado;
    return _slugDoTitulo(lista[indice].title);
  }

  String? _slugDoTitulo(String titulo) {
    if (titulo.isEmpty) return null;
    final slug = titulo.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-');
    return slug.isEmpty ? null : slug;
  }

  Future<void> _carregar(String chordpro) async {
    try {
      final cifra = await widget.ler(chordpro);
      final tons = await widget.tons();
      if (!mounted) return;
      setState(() {
        _cifra = cifra;
        _tomOriginal = cifra.key;
        _tons = tons;
        _erro = null;
        _fonteAtual = chordpro;
      });
    } on Object catch (erro) {
      if (!mounted) return;
      setState(() => _erro = erro);
    }
  }

  /// Vira de música e responde ao dedo com uma vibração leve. Só quando a música
  /// muda mesmo, e nunca quando foi a banda que virou.
  void _virar(VoidCallback virar) {
    final antes = _indiceBiblioteca;
    virar();
    if (_indiceBiblioteca != antes) unawaited(HapticFeedback.lightImpact());
  }

  void _anterior() => _virar(_irParaAnterior);

  void _proxima() => _virar(_irParaProxima);

  void _irParaAnterior() {
    final sessao = widget.sessao;
    if (sessao != null) {
      sessao.anterior();
      return;
    }
    if (!_temAnterior) return;
    setState(() {
      _indiceBiblioteca -= 1;
      _cifra = null;
      _erro = null;
    });
    _carregarDaLista(_indiceBiblioteca);
  }

  void _irParaProxima() {
    final sessao = widget.sessao;
    if (sessao != null) {
      sessao.proxima();
      return;
    }
    if (!_temProxima) return;
    setState(() {
      _indiceBiblioteca += 1;
      _cifra = null;
      _erro = null;
    });
    _carregarDaLista(_indiceBiblioteca);
  }

  /// A sessão pediu outra posição (ou mudou de estado): carrega a obra e
  /// redesenha os controles.
  void _aoMudarSessao() {
    if (!mounted) return;
    final sessao = widget.sessao!;
    if (sessao.local != _indiceBiblioteca) {
      setState(() {
        _indiceBiblioteca = sessao.local;
        _cifra = null;
        _erro = null;
      });
      _carregarDaLista(_indiceBiblioteca);
    } else {
      setState(() {});
    }
  }

  @override
  void dispose() {
    widget.sessao?.removeListener(_aoMudarSessao);
    _bandaVigiada?.removeListener(_aoMudarBanda);
    _relogioRede?.cancel();
    _cueTimer?.cancel();
    _noPalco?.dispose();
    _publicador?.dispose();
    _seguidor?.dispose();
    unawaited(_transporte?.fechar() ?? Future<void>.value());
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_ondeSoCanto == null) {
      _ondeSoCanto = const OndeSoCanto();
      if (widget.diretorioBase case final base?) unawaited(_lerFuncao(base));
    }
    if (widget.sessao == null || widget.abrirTransporte != null) return;
    final banda = BandaScope.leitura(context);
    if (identical(banda, _noPalco?.banda)) return;
    _noPalco?.dispose();
    _noPalco = banda == null
        ? null
        : (QuemEstaNoPalco(banda, silencio: widget.tempoSemSync)
            ..addListener(_aoMudarQuemEstaNoPalco));
  }

  Future<void> _lerFuncao(String base) async {
    final onde = await widget.lerOndeSoCanto(
      CoreL10n.of(context),
      base,
      EventoNoPalco.de(context),
    );
    if (mounted) setState(() => _ondeSoCanto = onde);
  }

  /// Se esta música abre na letra: pelo ajuste ou pela função da pessoa nela.
  bool get _abreNaLetra => switch (_preferencias.ver) {
    VerNoPalco.cifra => false,
    VerNoPalco.letra => true,
    VerNoPalco.funcao => _ondeSoCanto?.em(_indiceBiblioteca) ?? false,
  };

  bool _soLetra(SongDetail cifra) =>
      (_trocouParaLetra ?? _abreNaLetra) && temLetra(cifra.sections);

  void _aoMudarQuemEstaNoPalco() {
    if (!mounted) return;
    setState(() {
      // Quem conduz parou: na próxima vez que alguém entrar, a faixa volta.
      if (!_noPalco!.value) _seguirDispensado = false;
    });
  }

  /// “Ana está no palco · Seguir”: só para quem está na banda, não conduz e ainda
  /// não segue.
  Widget? _faixaDeSeguir(BandaDaTela? banda, Color cor) {
    if (banda == null ||
        banda.possoPublicar ||
        _transporte != null ||
        _seguirDispensado ||
        !(_noPalco?.value ?? false)) {
      return null;
    }
    return FaixaDeSeguir(
      nome: quemConduz(banda),
      cor: cor,
      onSeguir: () => unawaited(_ligarRede(lider: false)),
      onDispensar: () => setState(() => _seguirDispensado = true),
    );
  }

  /// Publica esta sessão (líder) ou entra na sessão da banda (seguidor).
  Future<void> _ligarRede({required bool lider}) async {
    final sessao = widget.sessao;
    if (sessao == null) return;
    final l10n = CoreL10n.of(context);
    final mensageiro = ScaffoldMessenger.of(context);
    try {
      final injetado = widget.abrirTransporte;
      final TransporteDeSessao transporte;
      if (injetado != null) {
        transporte = await injetado();
      } else {
        final banda = BandaScope.leitura(context);
        final real = banda?.transporte;
        if (banda == null || real == null) {
          mensageiro.showSnackBar(
            SnackBar(content: Text(l10n.sessaoPrecisaDeBanda)),
          );
          return;
        }
        if (lider && !banda.possoPublicar) {
          mensageiro.showSnackBar(
            SnackBar(content: Text(l10n.sessaoSoCondutorPublica)),
          );
          return;
        }
        // Uma rede por vez: quem seguia e vai publicar deixa de seguir.
        await _desligarRede();
        if (!mounted) return;
        transporte = TransporteEmprestado(real);
        _bandaVigiada = banda;
        _transporteVigiado = real;
        banda.addListener(_aoMudarBanda);
      }
      if (!mounted) {
        await transporte.fechar();
        return;
      }
      setState(() => _transporte = transporte);
      if (lider) {
        final publicador = PublicadorDeSessao(
          transporte: transporte,
          sessao: sessao,
          device: _deviceId,
          intervalo: widget.intervaloRede,
        );
        // Redesenha só quando **como está quem segue** muda: o snapshot de 1 Hz não pode virar frame a cada segundo (o teste
        // de tela não assentaria).
        publicador.addListener(() {
          final presenca = <String>[
            for (final no in publicador.nos)
              '${no.device} ${no.presenca.name} '
                  '${no.presenca == PresencaNoPalco.semSinal ? tempoDeSilencio(no.silencio) : ''}',
          ].join('\n');
          final cue = publicador.ultimoCue?.seq ?? -1;
          final ackCue = publicador.emSyncCue;
          final talkback = publicador.ultimoTalkback?.seq ?? -1;
          if (presenca == _presencaVista &&
              cue == _cueVisto &&
              ackCue == _ackCueVisto &&
              talkback == _talkbackVisto) {
            return;
          }
          final cueMudou = cue != _cueVisto;
          _presencaVista = presenca;
          _cueVisto = cue;
          _ackCueVisto = ackCue;
          _talkbackVisto = talkback;
          if (cueMudou) _iniciarContagemDoCue(publicador.ultimoCue);
          if (mounted) setState(() {});
        });
        setState(() => _publicador = publicador);
        sessao.mudarRede(ligada: true);
      } else {
        final seguidor = SeguidorDeSessao(
          transporte: transporte,
          device: _deviceId,
          // O ACK só vale para a obra que este aparelho consegue abrir (F5.3c).
          possui: (String musica) => _idsDaLista().contains(musica),
          porContaPropria: () => sessao.livre,
          // O líder novo assume quando o antigo ficou "sem sync" (F5.3 a e b).
          silencioParaTrocar: widget.tempoSemSync,
        );
        seguidor.addListener(() {
          if (!mounted) return;
          final cue = seguidor.ultimoCue;
          final cueSeq = cue?.seq ?? -1;
          if (cueSeq != _cueFollowerVisto) {
            _cueFollowerVisto = cueSeq;
            _iniciarContagemDoCue(cue);
          }
          if (seguidor.ultima == null) {
            setState(() {});
          } else {
            _aplicarRede(seguidor.ultima);
          }
        });
        _relogioRede = Timer.periodic(const Duration(seconds: 1), (_) {
          if (!mounted) return;
          final ultimaEm = seguidor.ultimaEm;
          final semSync =
              ultimaEm == null ||
              DateTime.now().difference(ultimaEm) > widget.tempoSemSync;
          // Sem sinal, a barra conta há quanto tempo.
          if (semSync || _semSync) setState(() => _semSync = semSync);
        });
        setState(() {
          _seguidor = seguidor;
          _semSync = true;
        });
        sessao.mudarRede(ligada: true);
      }
    } on Object catch (erro) {
      if (!mounted) return;
      avisarErro(mensageiro, l10n.sessaoLigarFalhou, erro);
    }
  }

  /// A banda mudou debaixo da leitura: saiu dela (o transporte é outro ou não
  /// existe mais) ou perdeu a condução enquanto publicava. A rede desliga.
  void _aoMudarBanda() {
    final banda = _bandaVigiada;
    if (banda == null) return;
    final saiu = !identical(banda.transporte, _transporteVigiado);
    final perdeuOBastao = _publicador != null && !banda.possoPublicar;
    if (saiu || perdeuOBastao) unawaited(_desligarRede());
  }

  void _aplicarRede(MensagemDeSessao? mensagem) {
    final sessao = widget.sessao;
    if (mensagem == null || sessao == null) return;
    final indice = _idsDaLista().indexOf(mensagem.musica ?? '');
    if (indice < 0) {
      // A obra do líder não está neste aparelho: não abre a música errada.
      setState(() => _semSync = false);
      return;
    }
    sessao.aplicarRemoto(
      indice,
      pausado: mensagem.pausado,
      contagem: mensagem.contagem,
    );
    // Mensagem nova = em sync de novo (o relógio do timeout só volta a marcar
    // "sem sync" se o líder parar de publicar).
    setState(() => _semSync = false);
  }

  /// Os nomes de quem está sem a obra: o líder só conhece a chave do membro, e a
  /// lista de membros da banda diz o nome dela; sem banda, vale a própria chave.
  String _nomesDeQuemFalta(List<String> chaves) {
    final membros =
        BandaScope.leitura(context)?.membros ?? const <MembroVisto>[];
    String nomeDe(String chave) =>
        membros.where((MembroVisto m) => m.chave == chave).firstOrNull?.nome ??
        chave;
    return chaves.map(nomeDe).join(', ');
  }

  List<String> _idsDaLista() =>
      widget.idsBiblioteca ??
      (widget.biblioteca
              ?.map((SongSummary obra) => obra.id)
              .toList(growable: false) ??
          const <String>[]);

  Future<void> _desligarRede() async {
    _bandaVigiada?.removeListener(_aoMudarBanda);
    _bandaVigiada = null;
    _transporteVigiado = null;
    _relogioRede?.cancel();
    _relogioRede = null;
    _publicador?.dispose();
    _publicador = null;
    _seguidor?.dispose();
    _seguidor = null;
    _semSync = false;
    _cueVisto = -1;
    _ackCueVisto = -1;
    _cueFollowerVisto = -1;
    _talkbackVisto = -1;
    _cueTimer?.cancel();
    _cueTimer = null;
    _cueContagem = null;
    widget.sessao?.mudarRede(ligada: false);
    await _transporte?.fechar();
    _transporte = null;
    if (mounted) setState(() {});
  }

  String _rotuloDoCue(CoreL10n l10n, String? codigo) {
    return switch (TipoDeCue.porCodigo(codigo ?? '')) {
      TipoDeCue.bandaCompleta => l10n.sessaoCueBandaCompleta,
      TipoDeCue.repetirRefrao => l10n.sessaoCueRepetirRefrao,
      TipoDeCue.soTeclado => l10n.sessaoCueSoTeclado,
      TipoDeCue.aCapella => l10n.sessaoCueACapella,
      TipoDeCue.ponteDireta => l10n.sessaoCuePonteDireta,
      TipoDeCue.espontaneo => l10n.sessaoCueEspontaneo,
      TipoDeCue.corteSeco => l10n.sessaoCueCorteSeco,
      null => codigo ?? '—',
    };
  }

  /// Inicia/limpa a contagem regressiva local do cue [cue] (E-006 F3.2). O
  /// número vem no próprio cue; quando a banda desligou a opção ele é `null` e
  /// o cue vale na hora.
  void _iniciarContagemDoCue(MensagemDeSessao? cue) {
    _cueTimer?.cancel();
    _cueTimer = null;
    final total = cue?.contagem;
    if (total == null || total <= 0) {
      if (mounted && _cueContagem != null) setState(() => _cueContagem = null);
      return;
    }
    if (mounted) setState(() => _cueContagem = total);
    _cueTimer = Timer.periodic(const Duration(seconds: 1), (Timer t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      final atual = _cueContagem;
      if (atual == null || atual <= 1) {
        t.cancel();
        _cueTimer = null;
        setState(() => _cueContagem = null);
      } else {
        setState(() => _cueContagem = atual - 1);
      }
    });
  }

  /// Quem deveria estar acompanhando, com o estado de cada um.
  List<Acompanhante> _acompanhantes(PublicadorDeSessao publicador) =>
      quemAcompanha(publicador, BandaScope.leitura(context));

  Widget _resumoDeQuemAcompanha(PublicadorDeSessao publicador) =>
      ListenableBuilder(
        listenable: publicador,
        builder: (context, _) => Text(
          resumoDeQuemAcompanha(
            CoreL10n.of(context),
            _acompanhantes(publicador),
          ),
          textAlign: TextAlign.center,
        ),
      );

  Future<void> _abrirAvisos() async {
    final publicador = _publicador;
    if (publicador == null) return;
    final l10n = CoreL10n.of(context);
    void Function()? escolha;
    await abrirFolhaDoPalco<void>(
      context,
      builder: (folha) {
        void fechar(VoidCallback depois) {
          escolha = depois;
          Navigator.of(folha).pop();
        }

        return FolhaDeAvisos(
          resumo: _resumoDeQuemAcompanha(publicador),
          rotuloDoCue: (tipo) => _rotuloDoCue(l10n, tipo.codigo),
          onCue: (tipo) => fechar(() => _dispararCue(tipo)),
          onEscrever: () => fechar(_abrirDialogoDeTalkback),
          onQuem: () => fechar(_abrirQuemAcompanha),
        );
      },
    );
    if (mounted) escolha?.call();
  }

  Future<void> _abrirQuemAcompanha() async {
    final publicador = _publicador;
    if (publicador == null) return;
    await abrirFolhaDoPalco<void>(
      context,
      builder: (folha) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(
              CoreL10n.of(folha).stageWhoFollows,
              style: KentronType.titleMd,
            ),
          ),
          ListenableBuilder(
            listenable: publicador,
            builder: (_, _) =>
                ListaDeQuemAcompanha(pessoas: _acompanhantes(publicador)),
          ),
        ],
      ),
    );
  }

  /// Quantos receberam o último aviso. Sem ninguém na sessão, é isso que a tela
  /// diz, e não “0 de 0”.
  String _recebido(CoreL10n l10n, PublicadorDeSessao publicador) {
    final pessoas = _acompanhantes(publicador);
    final receberam = publicador.emSyncCue;
    if (pessoas.isEmpty && receberam == 0) {
      return resumoDeQuemAcompanha(l10n, pessoas);
    }
    return l10n.stageAlertReceived(
      receberam,
      math.max(receberam, pessoas.length),
    );
  }

  void _dispararCue(TipoDeCue tipo) {
    unawaited(HapticFeedback.lightImpact());
    _publicador?.enviarCue(tipo, contagem: _contagemDeCue ? 4 : null);
  }

  Future<void> _abrirDialogoDeTalkback() async {
    final publicador = _publicador;
    if (publicador == null) return;
    final l10n = CoreL10n.of(context);
    var digitado = '';
    final enviado = await showDialog<bool>(
      context: context,
      builder: (dialogo) => StatefulBuilder(
        builder: (contexto, setEstado) {
          final valido = normalizarTalkback(digitado) != null;
          return AlertDialog(
            title: Text(l10n.sessaoTalkbackTitulo),
            content: TextFormField(
              key: const Key('talkback-texto'),
              autofocus: true,
              maxLines: 1,
              maxLength: textoMaximoDeTalkback,
              decoration: InputDecoration(hintText: l10n.sessaoTalkbackDica),
              onChanged: (valor) {
                digitado = valor;
                setEstado(() {});
              },
            ),
            actions: <Widget>[
              TextButton(
                onPressed: () => Navigator.of(dialogo).pop(false),
                child: Text(l10n.acaoCancelar),
              ),
              FilledButton(
                key: const Key('talkback-enviar'),
                onPressed: valido
                    ? () => Navigator.of(dialogo).pop(true)
                    : null,
                child: Text(l10n.sessaoTalkbackEnviar),
              ),
            ],
          );
        },
      ),
    );
    final texto = normalizarTalkback(digitado);
    if (enviado == true && mounted && texto != null) {
      publicador.enviarTalkback(texto);
    }
  }

  Future<void> _menuDaRede() async {
    final l10n = CoreL10n.of(context);
    final navegador = Navigator.of(context);
    // No app o transporte é o da banda: sem banda não há rede para ligar. O
    // teste que injeta o transporte mantém os dois botões de sempre.
    final injetado = widget.abrirTransporte != null;
    final banda = injetado ? null : BandaScope.leitura(context);
    final naBanda = banda != null && banda.transporte != null;
    final semBanda = !injetado && !naBanda;
    final publica = injetado || (naBanda && banda.possoPublicar);
    final segue = injetado || (naBanda && !banda.possoPublicar);
    await showDialog<void>(
      context: context,
      builder: (dialogo) => AlertDialog(
        title: Text(l10n.sessaoRede),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(l10n.sessaoRedeAjuda),
            if (semBanda) ...<Widget>[
              const SizedBox(height: 12),
              Text(l10n.sessaoPrecisaDeBanda),
            ],
            if (naBanda && !publica) ...<Widget>[
              const SizedBox(height: 12),
              Text(l10n.sessaoSoCondutorPublica),
            ],
          ],
        ),
        actions: <Widget>[
          if (semBanda)
            TextButton(
              onPressed: () {
                Navigator.of(dialogo).pop();
                navegador.push<void>(
                  MaterialPageRoute<void>(builder: (_) => const BandaPage()),
                );
              },
              child: Text(l10n.sessaoIrParaBanda),
            ),
          if (publica && _publicador == null)
            TextButton(
              onPressed: () {
                Navigator.of(dialogo).pop();
                _ligarRede(lider: true);
              },
              child: Text(l10n.sessaoPublicar),
            ),
          if (segue && _seguidor == null)
            TextButton(
              onPressed: () {
                Navigator.of(dialogo).pop();
                _ligarRede(lider: false);
              },
              child: Text(
                injetado ? l10n.sessaoEntrar : l10n.sessaoSeguirBanda,
              ),
            ),
          if (_transporte != null)
            TextButton(
              onPressed: () {
                Navigator.of(dialogo).pop();
                _desligarRede();
              },
              child: Text(l10n.sessaoDesligarRede),
            ),
          TextButton(
            onPressed: () => Navigator.of(dialogo).pop(),
            child: Text(l10n.acaoCancelar),
          ),
        ],
      ),
    );
  }

  /// [tom] `null` volta à cifra como está salva.
  Future<void> _transporPara(String? tom) async {
    if (_trocandoTom) return;
    setState(() => _trocandoTom = true);
    try {
      final cifra = tom == null
          ? await widget.ler(_fonteAtual)
          : await widget.transpor(_fonteAtual, tom);
      if (!mounted) return;
      setState(() {
        _cifra = cifra;
        _erro = null;
      });
    } on Object catch (erro) {
      if (!mounted) return;
      setState(() => _erro = erro);
    } finally {
      if (mounted) setState(() => _trocandoTom = false);
    }
  }

  void _abrirProjecao() {
    final cifra = _cifra;
    if (cifra == null) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => ProjectionPage(song: cifra)),
    );
  }

  Future<void> _copiarLink() async {
    final l10n = CoreL10n.of(context);
    try {
      // O motor decide se a letra pode circular; a tela só monta o link
      // depois do portão. Escopo privado do grupo não vira link público.
      final link = await linkDeProjecao(
        widget.input,
        portao: widget.portaoDePublicacao,
      );
      await Clipboard.setData(ClipboardData(text: link.toString()));
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.stageProjectionLinkCopied)));
    } on PublicacaoBloqueada catch (bloqueio) {
      if (!mounted) return;
      avisarErro(
        ScaffoldMessenger.of(context),
        l10n.stageProjectionBlocked,
        bloqueio.motivo,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = CoreL10n.of(context);
    final cifra = _cifra;
    final titulo = (cifra?.title.isNotEmpty ?? false)
        ? cifra!.title
        : l10n.docChordChart;
    final estado = _estado(l10n);
    final dividido =
        _publicador != null &&
        MediaQuery.sizeOf(context).width >= larguraDaDivisaoDoMaestro;
    final detalhe = <String>[
      if (_mostraNavegacao) l10n.stagePosition(_indiceBiblioteca + 1, _total),
      ?estado,
    ].join(' · ');
    // O nome cabe em duas linhas, e a barra cresce com a letra do aparelho até
    // onde o `AppBar` deixa o título crescer.
    final altura = MediaQuery.textScalerOf(
      context,
    ).clamp(minScaleFactor: 1, maxScaleFactor: 1.34).scale(kToolbarHeight);
    return TeclasDoPalco(
      avancar: () => _leitura.currentState?.avancar(),
      voltar: () => _leitura.currentState?.voltar(),
      child: Scaffold(
        backgroundColor: _palco ? _pretoDoPalco : null,
        appBar: AppBar(
          backgroundColor: _palco ? _pretoDoPalco : null,
          foregroundColor: _palco ? _paperWhite : null,
          toolbarHeight: altura,
          centerTitle: false,
          // Só a largura do botão: o resto é do nome.
          leadingWidth: kMinInteractiveDimension,
          titleSpacing: Navigator.canPop(context) ? 0 : null,
          title: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                titulo,
                key: const Key('leitura-nome'),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 16,
                  height: 1.25,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (detalhe.isNotEmpty)
                Text(
                  detalhe,
                  key: const Key('leitura-estado'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.3,
                    color: _semSync
                        ? Theme.of(context).colorScheme.error
                        : null,
                  ),
                ),
            ],
          ),
          actions: _acoes(context, l10n, titulo),
        ),
        body: _erro != null
            ? _ErroDoNucleo(erro: _erro!)
            : _corpo(cifra, dividido: dividido),
        bottomNavigationBar: _rodape(l10n, dividido: dividido),
      ),
    );
  }

  /// O que este aparelho está fazendo na banda agora, ou `null` fora de evento e
  /// ensaio. Sem rede ninguém segue nem sincroniza, e a tela diz isso.
  String? _estado(CoreL10n l10n) {
    final sessao = widget.sessao;
    if (sessao == null) return null;
    if (!sessao.emRede) return l10n.stageOnlyHere;
    if (_seguidor != null && _semSync) {
      final ultima = _seguidor!.ultimaEm;
      if (ultima == null) return l10n.stageWaiting;
      final silencio = DateTime.now().difference(ultima);
      return l10n.stageNoSignal(
        silencio.inSeconds < 60
            ? '${silencio.inSeconds} s'
            : '${silencio.inMinutes} min',
      );
    }
    if (sessao.pausado) return l10n.sessaoPausada;
    if (sessao.livre) return l10n.stageOnMyOwn;
    if (_publicador != null) return l10n.stageConducting(_publicador!.seguindo);
    return l10n.stageFollowing(
      quemConduz(BandaScope.maybeOf(context)) ?? l10n.stageTheBand,
    );
  }

  void _abrirMonitor() => unawaited(
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) =>
            MonitorDeProjecaoPage(song: _cifra!, sessao: widget.sessao),
      ),
    ),
  );

  /// As ações da música aberta. No celular vão para o menu “⋮” e a barra fica com
  /// o nome da música; na tela larga cabem as duas coisas.
  List<Widget> _acoes(BuildContext context, CoreL10n l10n, String titulo) {
    final id = _idDaObra(_indiceBiblioteca);
    final pronta = _cifra != null;
    final cifras = cifrasDaBandaDaTela(context);
    return acoesDaBarra(
      context,
      chaveDoMenu: const Key('leitura-mais'),
      <AcaoDaBarra>[
        AcaoDaBarra(
          chave: const Key('leitura-letra'),
          icone: Icons.format_size,
          nome: l10n.stageLetterSize,
          fazer: _escolherLetra,
        ),
        if (_cifra case final cifra? when temLetra(cifra.sections))
          AcaoDaBarra(
            chave: const Key('leitura-so-letra'),
            icone: _soLetra(cifra) ? Icons.music_note : Icons.lyrics_outlined,
            nome: _soLetra(cifra) ? l10n.stageShowChart : l10n.stageShowLyrics,
            fazer: _trocarLetraECifra,
          ),
        if (pronta &&
            id != null &&
            widget.biblioteca != null &&
            widget.diretorioBase != null)
          AcaoDaBarra(
            chave: const Key('leitura-editar-cifra'),
            icone: Icons.edit_note,
            nome: l10n.cifraEditar,
            fazer: _editarCifra,
          ),
        if (id != null)
          AcaoDaBarra(
            chave: const Key('leitura-ouvir'),
            icone: Icons.play_circle_outline,
            nome: l10n.ouvirTitulo,
            fazer: pronta ? _ouvir : null,
          ),
        if (id != null && widget.temPartitura(id))
          AcaoDaBarra(
            chave: const Key('leitura-partitura'),
            icone: Icons.library_music_outlined,
            nome: l10n.partituraVer,
            fazer: () => abrirPartitura(context, id: id, titulo: titulo),
          ),
        if (id != null && cifras != null)
          AcaoDaBarra(
            chave: const Key('leitura-enviar-a-banda'),
            icone: Icons.send_outlined,
            nome: l10n.bandaEnviarCifra,
            fazer: pronta ? () => enviarObraAaBanda(context, cifras, id) : null,
          ),
        AcaoDaBarra(
          chave: const Key('leitura-monitor-projecao'),
          icone: Icons.monitor_outlined,
          nome: l10n.fohMonitor,
          fazer: pronta ? _abrirMonitor : null,
        ),
        AcaoDaBarra(
          chave: const Key('leitura-projetar'),
          icone: Icons.slideshow,
          nome: l10n.stageProject,
          fazer: pronta ? _abrirProjecao : null,
        ),
        if (kIsWeb)
          AcaoDaBarra(
            chave: const Key('leitura-copiar-link'),
            icone: Icons.link,
            nome: l10n.stageCopyProjectionLink,
            fazer: pronta ? _copiarLink : null,
          ),
        AcaoDaBarra(
          chave: const Key('leitura-fundo-preto'),
          icone: _palco ? Icons.light_mode : Icons.dark_mode,
          nome: _palco ? l10n.stageGray : l10n.stageContrast,
          fazer: () => setState(() => _palco = !_palco),
        ),
      ],
    );
  }

  /// Os dois fundos são escuros: a letra é clara nos dois (E2E de 2026-12-06).
  Color _corDaLetra(BuildContext context) =>
      _palco ? _paperWhite : Theme.of(context).colorScheme.onSurface;

  /// Quem conduz a banda agora, em texto; `null` fora de banda.
  String? _conducao(CoreL10n l10n, BandaDaTela? banda) {
    if (banda == null || banda.papel == PapelNaBanda.nenhum) return null;
    if (banda.possoPublicar) return l10n.sessaoVoceConduz;
    final nome = quemConduz(banda);
    return nome == null ? null : l10n.sessaoConducao(nome);
  }

  /// A **barra da playlist** (pedido do dono, 2026-12-11): o músico pode estar
  /// fora do sync da banda e precisa andar a cifra sozinho. Fica no `Scaffold`,
  /// e não junto da cifra, para um aviso do sistema nunca cobrir os botões e para
  /// dar para passar à próxima quando a música desta posição não abre.
  Widget? _rodape(CoreL10n l10n, {required bool dividido}) {
    if (!_mostraNavegacao && widget.sessao == null) return null;
    final cor = _corDaLetra(context);
    // `maybeOf` inscreve o leitor para refletir a troca de condução (F3.3)
    // assim que a banda avisa.
    final banda = BandaScope.maybeOf(context);
    final conducao = dividido ? null : _conducao(l10n, banda);
    final failovers = banda == null || banda.papel == PapelNaBanda.nenhum
        ? 0
        : banda.failovers;
    return RodapeDoPalco(
      cor: cor,
      faixa: _faixaDeSeguir(banda, cor),
      navega: _mostraNavegacao,
      anterior: _temAnterior ? _anterior : null,
      proxima: _temProxima ? _proxima : null,
      tituloDaProxima: _tituloNa(_indiceBiblioteca + 1),
      comandos: _comandosDaBanda(l10n, dividido: dividido),
      estado: <Widget>[
        if (conducao != null)
          Text(
            conducao,
            key: const Key('sessao-conducao'),
            style: _mono.copyWith(color: cor, fontSize: 12),
          ),
        if (failovers > 0)
          Text(
            l10n.sessaoFailover(failovers),
            key: const Key('sessao-failover'),
            style: _mono.copyWith(
              color: Theme.of(context).colorScheme.secondary,
              fontSize: 12,
            ),
          ),
      ],
    );
  }

  Widget _corpo(SongDetail? cifra, {required bool dividido}) {
    final l10n = CoreL10n.of(context);
    if (cifra == null) {
      return const Center(child: CircularProgressIndicator());
    }
    final cor = _corDaLetra(context);
    final esquema = Theme.of(context).colorScheme;
    final sessao = widget.sessao;
    Widget aviso(
      String? chave,
      String texto,
      Color corDoTexto, {
      bool forte = false,
    }) => Text(
      texto,
      key: chave == null ? null : Key(chave),
      style: _mono.copyWith(
        color: corDoTexto,
        fontWeight: forte ? FontWeight.bold : null,
      ),
    );
    final cue = _publicador?.ultimoCue ?? _seguidor?.ultimoCue;
    final recado = _publicador?.ultimoTalkback ?? _seguidor?.ultimoTalkback;
    final semAObra = _publicador?.semAObra ?? const <String>[];
    final avisos = <Widget>[
      // Na tela dividida, o cue e o recado já estão no painel do maestro.
      if (!dividido && cue != null)
        aviso(
          'sessao-cue-ativo',
          '${l10n.sessaoCue}: ${_rotuloDoCue(l10n, cue.cue)}'
              '${_publicador == null ? '' : ' · ${_recebido(l10n, _publicador!)}'}',
          esquema.secondary,
        ),
      if (!dividido && _cueContagem != null)
        aviso(
          'sessao-cue-contagem',
          '${l10n.studyCountIn} $_cueContagem',
          esquema.primary,
          forte: true,
        ),
      if (sessao?.contagem case final contagem?)
        aviso(
          'sessao-contagem',
          '${l10n.studyCountIn} $contagem',
          esquema.primary,
          forte: true,
        ),
      if (!dividido && recado != null)
        aviso(
          'sessao-talkback',
          '${l10n.sessaoTalkback}: ${recado.texto}',
          esquema.tertiary,
        ),
      if (semAObra.isNotEmpty)
        Tooltip(
          message: _nomesDeQuemFalta(semAObra),
          child: aviso(
            null,
            l10n.sessaoSemAObra(semAObra.length),
            esquema.error,
          ),
        ),
      if (_seguidor?.faltaA != null)
        aviso(null, l10n.sessaoFaltaAMusica, esquema.error),
      // Voltar à banda fica a um toque também no celular, onde os outros
      // comandos estão na folha.
      if (sessao != null &&
          sessao.emRede &&
          !sessao.sincronizado &&
          MediaQuery.sizeOf(context).width < 600)
        TextButton(
          onPressed: sessao.livre ? sessao.reSync : _retomarComSync,
          child: Text(
            sessao.livre ? l10n.sessaoReSync : l10n.sessaoRetomarSync,
          ),
        ),
    ];
    final colunaDaCifra = Column(
      key: const Key('leitura-cifra'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: _linhaDoTom(cifra, cor),
        ),
        // O **bloco único** do palco (revisão F8.1): o que o músico precisa ler
        // sem tirar o olho do topo. Só ocupa espaço quando há o que dizer.
        if (avisos.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
            child: Wrap(
              spacing: 16,
              runSpacing: 2,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: avisos,
            ),
          ),
        ?_linhaDaAnotacao(l10n, cor),
        if (_trocandoTom) const LinearProgressIndicator(minHeight: 2),
        Expanded(
          child: CifraDoPalco(
            key: _leitura,
            musica: _indiceBiblioteca,
            secoes: _soLetra(cifra)
                ? soALetra(cifra.sections, instrumental: l10n.stageInstrumental)
                : cifra.sections,
            estilo: EstiloDaCifra(
              tamanho: _preferencias.letra.px,
              corDaLetra: cor,
              corDoAcorde: _vibrantGold,
            ),
            sistema: _sistema,
            tom: cifra.key,
          ),
        ),
      ],
    );
    if (!dividido) return colunaDaCifra;
    final publicador = _publicador!;
    Widget linha(String chave, String texto, Color corDoTexto) => Text(
      texto,
      key: Key(chave),
      style: _mono.copyWith(color: corDoTexto, fontSize: 13),
    );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Expanded(
          flex: 4,
          child: PainelDoMaestro(
            key: const Key('painel-do-maestro'),
            cor: cor,
            estado: <Widget>[
              if (_conducao(l10n, BandaScope.maybeOf(context))
                  case final conducao?)
                linha('sessao-conducao', conducao, cor),
              if (publicador.ultimoCue case final cue?)
                linha(
                  'sessao-cue-ativo',
                  '${l10n.sessaoCue}: ${_rotuloDoCue(l10n, cue.cue)}'
                      ' · ${_recebido(l10n, publicador)}',
                  esquema.secondary,
                ),
              if (_cueContagem != null)
                linha(
                  'sessao-cue-contagem',
                  '${l10n.studyCountIn} $_cueContagem',
                  esquema.primary,
                ),
              if (publicador.ultimoTalkback case final recado?)
                linha(
                  'sessao-talkback',
                  '${l10n.sessaoTalkback}: ${recado.texto}',
                  esquema.tertiary,
                ),
            ],
            rotuloDoCue: (tipo) => _rotuloDoCue(l10n, tipo.codigo),
            onCue: _dispararCue,
            onTalkback: publicador.enviarTalkback,
            pessoas: _acompanhantes(publicador),
            seguintes: <({String titulo, VoidCallback ir})>[
              for (var i = 1; i <= _quantasSeguintes; i++)
                if (_tituloNa(_indiceBiblioteca + i) case final titulo?)
                  (
                    titulo: titulo,
                    ir: () =>
                        _virar(() => sessao?.irPara(_indiceBiblioteca + i)),
                  ),
            ],
          ),
        ),
        const VerticalDivider(width: 1),
        Expanded(flex: 6, child: colunaDaCifra),
      ],
    );
  }

  /// Quem volta ao que a função já mostrava devolve a escolha a ela: na música
  /// seguinte, em que toca, a cifra aparece.
  void _trocarLetraECifra() => setState(() {
    final nova = !(_trocouParaLetra ?? _abreNaLetra);
    _trocouParaLetra = nova == _abreNaLetra ? null : nova;
  });

  /// Tom, capotraste, BPM e compasso em **uma linha** (revisão do dono,
  /// 2026-12-11): o cabeçalho encolhe e o espaço que sobra é da cifra.
  Widget _linhaDoTom(SongDetail cifra, Color cor) {
    final l10n = CoreL10n.of(context);
    final base = _mono.copyWith(color: cor, fontSize: 15);
    final valor = base.copyWith(color: _vibrantGold);
    final tom = cifra.key;
    final original = _tomOriginal;
    final trocado = tom != null && original != null && tom != original;
    final tempo = _compassoDoEvento(_indiceBiblioteca) ?? cifra.time;
    final bpm = _bpmDoEvento(_indiceBiblioteca);
    // Sem acordes à vista, o capotraste e o tom original não servem a ninguém, e o
    // botão que troca cabe na mesma linha.
    final soLetra = _soLetra(cifra);
    final capo = soLetra ? null : _capoDoEvento(_indiceBiblioteca);
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 14,
      children: <Widget>[
        Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text('${l10n.stageKey} ', style: base),
            ConstrainedBox(
              constraints: const BoxConstraints(
                minWidth: kMinInteractiveDimension,
              ),
              child: DropdownButton<String>(
                value: _tons.contains(tom) ? tom : null,
                hint: Text(tom ?? '—', style: valor),
                style: valor.copyWith(fontWeight: FontWeight.w700),
                underline: const SizedBox.shrink(),
                items: <DropdownMenuItem<String>>[
                  if (trocado)
                    DropdownMenuItem<String>(
                      value: '',
                      child: Text(l10n.stageBackToOriginal(original)),
                    ),
                  for (final t in _tons)
                    DropdownMenuItem<String>(value: t, child: Text(t)),
                ],
                selectedItemBuilder: (_) => <Widget>[
                  for (var i = trocado ? -1 : 0; i < _tons.length; i++)
                    Center(widthFactor: 1, child: Text(tom ?? '—')),
                ],
                onChanged: _trocandoTom
                    ? null
                    : (t) {
                        if (t != null) _transporPara(t.isEmpty ? null : t);
                      },
              ),
            ),
            if (trocado && !soLetra)
              Text(
                l10n.stageOriginalKey(original),
                key: const Key('leitura-tom-original'),
                style: base.copyWith(fontSize: 12),
              ),
          ],
        ),
        if (capo != null)
          Text.rich(
            TextSpan(
              text: '${l10n.stageCapo} ',
              children: <InlineSpan>[TextSpan(text: '$capo', style: valor)],
            ),
            key: const Key('leitura-capo'),
            style: base,
          ),
        if (bpm != null)
          Text.rich(
            TextSpan(
              children: <InlineSpan>[
                TextSpan(text: '$bpm', style: valor),
                TextSpan(text: ' ${l10n.agendaExecutionBpm}'),
              ],
            ),
            key: const Key('leitura-bpm'),
            style: base,
          ),
        if (tempo != null && tempo.isNotEmpty)
          Text(
            tempo,
            key: const Key('leitura-compasso'),
            semanticsLabel: '${l10n.stageTime} $tempo',
            style: valor,
          ),
        // Só para quem abre na letra: diz por que não há acordes e os traz num
        // toque. Para os outros a troca fica em “Mais opções”.
        if (_abreNaLetra && temLetra(cifra.sections))
          TextButton(
            key: const Key('leitura-letra-ou-cifra'),
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 4),
            ),
            onPressed: _trocarLetraECifra,
            child: Text(
              soLetra ? l10n.stageShowChart : l10n.stageShowLyrics,
            ),
          ),
      ],
    );
  }

  /// O que este aparelho pode fazer com a banda agora (E-006 F2.6).
  List<AcaoDaBarra> _comandosDaBanda(CoreL10n l10n, {required bool dividido}) {
    final sessao = widget.sessao;
    if (sessao == null) return const <AcaoDaBarra>[];
    AcaoDaBarra comando(
      String chave,
      IconData icone,
      String nome,
      VoidCallback fazer,
    ) => AcaoDaBarra(chave: Key(chave), icone: icone, nome: nome, fazer: fazer);
    return <AcaoDaBarra>[
      comando('sessao-rede', Icons.hub_outlined, l10n.sessaoRede, _menuDaRede),
      if (_publicador != null && !dividido) ...<AcaoDaBarra>[
        AcaoDaBarra(
          chave: const Key('sessao-cues'),
          icone: Icons.campaign_outlined,
          nome: l10n.stageAlert,
          fazer: _abrirAvisos,
          fixa: true,
        ),
        comando(
          'sessao-quem',
          Icons.groups_outlined,
          l10n.stageWhoFollows,
          _abrirQuemAcompanha,
        ),
      ],
      // Sem rede não há de quem sair nem a quem voltar.
      if (sessao.emRede) ...<AcaoDaBarra>[
        if (!sessao.pausado)
          comando(
            'sessao-pausar',
            Icons.pause,
            l10n.sessaoPausar,
            sessao.pausar,
          ),
        if (sessao.sincronizado)
          comando(
            'sessao-desligar-sync',
            Icons.sync_disabled,
            l10n.sessaoDesligarSync,
            sessao.desligarSync,
          ),
        if (sessao.livre)
          comando(
            'sessao-resync',
            Icons.sync,
            l10n.sessaoReSync,
            sessao.reSync,
          ),
        if (sessao.pausado)
          comando(
            'sessao-retomar',
            Icons.play_arrow,
            l10n.sessaoRetomarSync,
            _retomarComSync,
          ),
      ],
    ];
  }

  /// Retomar com sync: com a rede publicando (o líder), a contagem regressiva
  /// vai pelo mesh para os seguidores; local (sem rede), retoma na hora.
  void _retomarComSync() {
    final sessao = widget.sessao;
    if (sessao == null) return;
    if (_publicador != null) {
      sessao.retomarParaTodos();
    } else {
      sessao.retomar();
    }
  }
}

/// Falha do núcleo: mostra o erro, não engole.
class _ErroDoNucleo extends StatelessWidget {
  const _ErroDoNucleo({required this.erro});

  final Object erro;

  @override
  Widget build(BuildContext context) {
    final l10n = CoreL10n.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            FraseDeErro(l10n.stageLoadFailed, detalhe: '$erro'),
          ],
        ),
      ),
    );
  }
}
