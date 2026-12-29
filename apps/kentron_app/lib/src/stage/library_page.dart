import 'package:core_l10n/core_l10n.dart';
import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:kentron_app/src/design/kentron_widgets.dart';
import 'package:kentron_app/src/stage/colar_cifra_page.dart';
import 'package:kentron_app/src/stage/erro_do_nucleo.dart';
import 'package:kentron_app/src/stage/filtro_da_biblioteca.dart';
import 'package:kentron_app/src/stage/ordem_da_biblioteca.dart';
import 'package:kentron_app/src/stage/origens_da_musica.dart';
import 'package:kentron_app/src/stage/busca_de_musicas.dart';
import 'package:kentron_app/src/rust/anotacao.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/rust/revisoes.dart';
import 'package:kentron_app/src/stage/agenda_editor_page.dart' show agora;
import 'package:kentron_app/src/stage/agenda_page.dart';
import 'package:kentron_app/src/stage/audio_import_page.dart';
import 'package:kentron_app/src/stage/aviso_da_cifra.dart';
import 'package:kentron_app/src/stage/biblioteca_dir.dart';
import 'package:kentron_app/src/stage/casar_lote_page.dart';
import 'package:kentron_app/src/stage/cifra_editavel.dart';
import 'package:kentron_app/src/stage/dados_da_musica_page.dart';
import 'package:kentron_app/src/stage/editor_de_cifra.dart';
import 'package:kentron_app/src/stage/enviar_a_banda.dart';
import 'package:kentron_app/src/stage/estado_da_cifra.dart';
import 'package:kentron_app/src/stage/gravacao_da_obra.dart';
import 'package:kentron_app/src/stage/importar_cifra.dart';
import 'package:kentron_app/src/stage/importar_export_page.dart';
import 'package:kentron_app/src/stage/importar_pasta_page.dart';
import 'package:kentron_app/src/stage/lista_paginada.dart';
import 'package:kentron_app/src/stage/menu_principal.dart';
import 'package:kentron_app/src/stage/musica_ao_lado.dart';
import 'package:kentron_app/src/stage/ordem_da_agenda.dart';
import 'package:kentron_app/src/stage/partitura_page.dart';
import 'package:kentron_app/src/stage/referencias_por_link_page.dart';
import 'package:kentron_app/src/stage/revisoes_da_cifra_page.dart';
import 'package:kentron_app/src/stage/song_reader_page.dart';
import 'package:material_ui/material_ui.dart';

// `bibliotecaDir()`/`inicializarBibliotecaDir()` vivem em `biblioteca_dir.dart`;
// o `export` mantém funcionando quem já importava esta tela por causa deles.
export 'package:kentron_app/src/stage/biblioteca_dir.dart';

/// Tela da biblioteca local: lista as cifras salvas e permite abri-las.
export 'package:kentron_app/src/stage/importar_cifra.dart'
    show
        ArquivoDeCifraEscolhido,
        escolherCifraParaImportar,
        idUnicoDeCifra,
        importarCifraDeArquivo,
        lerArquivoDeCifra,
        slugDeCifra,
        tituloDeCifra;

/// Quanto tempo o aviso espera pelo toque, com duas frases para ler.
const Duration _prazoDoAviso = Duration(seconds: 10);

/// Por que não deu para gerar a cifra de uma obra que só tem gravação.
enum SemCifraDaGravacao { semGravacao, semAnalise }

/// O que a tentativa de gerar a cifra da gravação de uma obra deu: o resultado da
/// gravação da cifra, **ou** o motivo de não haver o que gerar.
typedef CifraDaGravacao = ({
  ResultadoDaCifra? resultado,
  SemCifraDaGravacao? motivo,
});

/// Gera a cifra da obra [id] a partir da análise já salva da gravação dela (chave
/// = hash da entrada). Os passos são injetáveis para o teste ser hermético (sem
/// ponte nem disco); o padrão é a biblioteca real do app.
Future<CifraDaGravacao> gerarCifraDaGravacaoDaObra(
  String id, {
  Future<GravacaoDaVersao?> Function(String id)? lerGravacao,
  Future<AnaliseSalva?> Function({
    required String baseDir,
    required String hash,
  })?
  lerAnaliseSalva,
  Future<ResultadoDaCifra> Function({
    required String baseDir,
    required String id,
    required ResumoAnalise resumo,
  })?
  salvarCifra,
}) async {
  final gravacao = await (lerGravacao ?? gravacaoDaObra)(id);
  if (gravacao == null) {
    return (resultado: null, motivo: SemCifraDaGravacao.semGravacao);
  }
  final salva = await (lerAnaliseSalva ?? lerAnalise)(
    baseDir: bibliotecaDir(),
    hash: gravacao.hash,
  );
  if (salva == null) {
    return (resultado: null, motivo: SemCifraDaGravacao.semAnalise);
  }
  final resultado = await (salvarCifra ?? salvarCifraDaAnalise)(
    baseDir: bibliotecaDir(),
    id: id,
    resumo: salva.resumo,
  );
  return (resultado: resultado, motivo: null);
}

class LibraryPage extends StatefulWidget {
  const LibraryPage({
    super.key,
    this.listar = listarBiblioteca,
    this.escolherArquivo = escolherCifraParaImportar,
    this.lerArquivo = lerArquivoDeCifra,
    this.salvarCifra = salvarNaBiblioteca,
    this.salvarMusicXml = salvarMusicxmlNaBiblioteca,
    this.tituloDe = tituloDeCifra,
    this.leitor = const LeitorDeCifra(),
    this.usarRevisao = usarRevisaoDaCifra,
    this.listarRevisoes = listarRevisoesDaCifra,
    this.gerarCifraDaGravacao = gerarCifraDaGravacaoDaObra,
    this.abrirEditor = abrirEditorDaCifra,
    this.carregarCifra = carregarDaBiblioteca,
    this.lerCifra = lerDoNucleo,
    this.lerAnotacao = lerAnotacaoDaObra,
    this.temPartitura = temPartituraNaBiblioteca,
    this.carregarAgenda = listarAgenda,
    this.remover,
    this.desfazer = desfazerRemocao,
    this.apagar = apagarRemovida,
    this.abrirImportarExport,
    this.raiz,
    this.relogio = agora,
  });

  /// Raiz do `ajustes.json`; `null` usa a pasta real do usuário.
  final String? raiz;

  /// A leitura da biblioteca; os testes injetam uma lista (sem tocar o disco).
  final Future<List<SongSummary>> Function({required String baseDir}) listar;

  /// O seletor, a leitura e as duas gravações — injetáveis para o teste ser
  /// hermético (sem diálogo, sem disco, sem ponte).
  final Future<ArquivoDeCifraEscolhido?> Function() escolherArquivo;
  final Future<String> Function(String caminho) lerArquivo;
  final Future<ResultadoDaCifra> Function({
    required String baseDir,
    required String id,
    required String chordpro,
    OrigemDaCifra? origem,
  })
  salvarCifra;
  final Future<ResultadoDaCifra> Function({
    required String baseDir,
    required String id,
    required String fonte,
  })
  salvarMusicXml;

  /// O título do arquivo (o id nasce dele). Injetável para o teste não chamar o
  /// parser do núcleo.
  final Future<String> Function(String texto, {required bool musicXml})
  tituloDe;

  /// Lê a cifra colada ou do arquivo, em qualquer das duas formas (F2.3).
  final LeitorDeCifra leitor;

  /// O toque do aviso ("Voltar", "Usar a gerada") e a lista do histórico da cifra
  /// (ADR-0040); injetáveis para o teste não ir à ponte.
  final UsarRevisaoDaCifra usarRevisao;
  final ListarRevisoes listarRevisoes;

  /// Gera a cifra de uma obra que só tem gravação (a análise já salva).
  final Future<CifraDaGravacao> Function(String id) gerarCifraDaGravacao;

  /// Abre o editor nativo da cifra (ADR-0057); injetável no teste.
  final AbrirEditorDeCifra abrirEditor;

  /// Lê o ChordPro de uma obra para copiar a harmonia numa obra derivada
  /// (E-007 A2); injetável no teste.
  final Future<String> Function({required String baseDir, required String id})
  carregarCifra;

  /// Lê a cifra que aparece ao lado da lista, na tela grande.
  final Future<SongDetail> Function(String texto) lerCifra;

  /// Lê a anotação pessoal da obra (ADR-0060): decide se a remoção avisa que ela
  /// vai junto. Injetável no teste.
  final Future<AnotacaoDaObra> Function({
    required String baseDir,
    required String id,
  })
  lerAnotacao;

  /// Se a música tem partitura guardada: só então o menu a oferece.
  final TemPartitura temPartitura;

  /// Lê a agenda: música que está em evento que ainda não passou não sai.
  /// Evento passado guarda nome e tom no núcleo antes de a obra sair. Injetável
  /// no teste.
  final Future<List<EventoAgenda>> Function({required String baseDir})
  carregarAgenda;

  /// Remover em dois tempos (E-016 F0.7): [remover] tira a obra da lista e guarda a
  /// pasta; [desfazer] a traz de volta; [apagar] a apaga, quando o aviso fecha.
  /// Injetáveis no teste; `null` chama o núcleo com a data de [relogio].
  final Future<void> Function({required String baseDir, required String id})?
  remover;
  final Future<void> Function({required String baseDir, required String id})
  desfazer;
  final Future<void> Function({required String baseDir, required String id})
  apagar;

  /// Abre o importador do export `.xlsx`; `null` usa a tela real.
  final Widget Function()? abrirImportarExport;

  /// Hoje: só evento anterior a este dia deixa a música sair da biblioteca.
  final DateTime Function() relogio;

  @override
  State<LibraryPage> createState() => _LibraryPageState();
}

class _LibraryPageState extends State<LibraryPage> {
  OrdemDaBiblioteca _ordem = OrdemDaBiblioteca.artista;

  String _rotuloDaOrdem(CoreL10n l10n, OrdemDaBiblioteca o) => switch (o) {
    OrdemDaBiblioteca.artista => l10n.ordemArtista,
    OrdemDaBiblioteca.musica => l10n.ordemMusica,
    OrdemDaBiblioteca.tom => l10n.ordemTom,
    OrdemDaBiblioteca.andamento => l10n.ordemAndamento,
    OrdemDaBiblioteca.compasso => l10n.ordemCompasso,
    OrdemDaBiblioteca.ensaio => l10n.ordemEnsaio,
  };

  /// A ordem em uso, curta o bastante para caber na etiqueta.
  String _ordemEmUso(CoreL10n l10n) =>
      l10n.bibliotecaOrdemEmUso(switch (_ordem) {
        OrdemDaBiblioteca.andamento => l10n.ordemAndamentoCurta,
        OrdemDaBiblioteca.ensaio => l10n.ordemEnsaioCurta.toLowerCase(),
        final outra => _rotuloDaOrdem(l10n, outra).toLowerCase(),
      });

  /// A biblioteca **inteira**, na ordem escolhida. `_musicas` é a visão dela
  /// depois do filtro e da busca: todo índice da tela aponta para `_musicas`,
  /// então filtrar ou buscar nunca desalinha o que o músico tocou.
  List<SongSummary> _todas = <SongSummary>[];
  List<SongSummary> _musicas = <SongSummary>[];
  FiltroDaBiblioteca _filtro = FiltroDaBiblioteca.nenhum;
  final TextEditingController _busca = TextEditingController();

  /// Refaz a lista visível. Filtro, ordem ou busca novos voltam à página 1.
  void _refazerLista({bool voltarAoInicio = true}) {
    _musicas = buscarMusicas(filtrarObras(_todas, _filtro), _busca.text);
    if (voltarAoInicio) _pagina = 0;
  }

  /// Página da lista (a partir de zero); volta a zero quando filtro ou ordem mudam.
  int _pagina = 0;
  bool _carregando = true;
  String? _erro;

  /// A música aberta ao lado da lista, na tela grande.
  String? _escolhida;
  int _leituras = 0;

  /// A partir daqui cabem a lista e a música lado a lado (E-016 F5.5).
  bool get _ladoALado => MediaQuery.sizeOf(context).width >= 1000;

  @override
  void initState() {
    super.initState();
    _recarregar();
  }

  @override
  void dispose() {
    _busca.dispose();
    super.dispose();
  }

  /// O toque de um aviso pode chegar depois de a tela ter fechado.
  Future<void> _recarregarSeMontada() async {
    if (mounted) await _recarregar();
  }

  Future<void> _recarregar() async {
    setState(() {
      _carregando = true;
      _erro = null;
    });
    try {
      final musicas = await widget.listar(baseDir: bibliotecaDir());
      if (!mounted) return;
      setState(() {
        _todas = ordenarObras(musicas, _ordem);
        _refazerLista(voltarAoInicio: false);
        _leituras++;
        _carregando = false;
      });
    } on Object catch (e) {
      if (!mounted) return;
      setState(() {
        _todas = <SongSummary>[];
        _musicas = <SongSummary>[];
        _carregando = false;
        _erro = e.toString();
      });
    }
  }

  Future<void> _adicionarCifra() async {
    // O aviso da cifra anterior cobriria o Salvar da tela de colar.
    ScaffoldMessenger.of(context).clearSnackBars();
    final conferida = await Navigator.of(context).push<CifraConferida>(
      MaterialPageRoute<CifraConferida>(
        builder: (_) => ColarCifraPage(musicas: _todas, leitor: widget.leitor),
      ),
    );
    if (conferida == null || !mounted) return;
    try {
      final (:chordpro, titulo: nome, :trocarA) = conferida;
      final nova = trocarA == null;
      final base = slugDeCifra(nome);
      final id =
          trocarA ??
          idUnicoDeCifra(
            base.isEmpty ? 'cifra' : base,
            _todas.map((obra) => obra.id),
          );
      final resultado = await widget.salvarCifra(
        baseDir: bibliotecaDir(),
        id: id,
        chordpro: chordpro,
        origem: OrigemDaCifra.colada,
      );
      await _recarregar();
      if (!mounted) return;
      // Obra que já existia: a gravação foi uma **revisão**, e o aviso diz o que
      // ficou guardado e dá o toque para voltar (ADR-0040). Sem o que avisar
      // (a primeira cifra da obra), segue a frase de sempre.
      final avisou =
          !nova &&
          mostrarAvisoDaGravacao(
            context,
            resultado: resultado,
            id: id,
            titulo: nome,
            aoMudar: _recarregarSeMontada,
            usar: widget.usarRevisao,
          );
      if (avisou) return;
      if (!nova) {
        // A obra já existia (só tinha a gravação): a cifra entrou e passou a ser a
        // em uso, então a oferta de enviar à banda vem junto (ela segue a em uso).
        dizerEOferecerEnvio(
          context,
          CoreL10n.of(context).bibliotecaImportarFeito(nome),
          id,
        );
        return;
      }
      dizerEOferecerEnvio(
        context,
        CoreL10n.of(context).bibliotecaImportarFeito(nome),
        id,
      );
    } on Object catch (e) {
      if (!mounted) return;
      final l10n = CoreL10n.of(context);
      avisarErro(ScaffoldMessenger.of(context), l10n.comumNaoDeuCerto, e);
    }
  }

  Future<void> _perguntarOrigem() async {
    final origem = await perguntarOrigemDaMusica(context, raiz: widget.raiz);
    if (origem != null && mounted) await _adicionarDe(origem);
  }

  Future<void> _adicionarDe(OrigemDaMusica origem) => switch (origem) {
    OrigemDaMusica.audio => _importarAudio(),
    OrigemDaMusica.copiada => _adicionarCifra(),
    OrigemDaMusica.arquivo => _importarCifra(),
    OrigemDaMusica.pasta => _abrirImportarPasta(),
    OrigemDaMusica.planilha => _abrirImportarExport(),
    OrigemDaMusica.casar => _abrirCasarLote(),
    OrigemDaMusica.link => _abrirReferencias(),
  };

  Future<void> _importarAudio() async {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const AudioImportPage()));
    if (mounted) await _recarregar();
  }

  Future<void> _abrirImportarPasta() async {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const ImportarPastaPage()));
    if (mounted) await _recarregar();
  }

  Future<void> _abrirCasarLote() async {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const CasarLotePage()));
    if (mounted) await _recarregar();
  }

  Future<void> _abrirReferencias() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const ReferenciasPorLinkPage()),
    );
  }

  Future<void> _abrirImportarExport() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            widget.abrirImportarExport?.call() ?? const ImportarExportPage(),
      ),
    );
    if (mounted) await _recarregar();
  }

  /// Importa uma cifra **do arquivo**: ChordPro (`.cho/.pro/.txt`) ou MusicXML
  /// (`.xml/.musicxml`) pelo caminho único de `importar_cifra.dart`. O id nasce
  /// do título (ou do nome do arquivo) e **não sobrescreve** uma obra existente:
  /// ganha sufixo `-2`, `-3`…
  Future<void> _importarCifra() async {
    final l10n = CoreL10n.of(context);
    final mensageiro = ScaffoldMessenger.of(context);
    try {
      final importada = await importarCifraDeArquivo(
        baseDir: bibliotecaDir(),
        idsExistentes: _todas.map((SongSummary obra) => obra.id),
        escolherArquivo: widget.escolherArquivo,
        lerArquivo: widget.lerArquivo,
        tituloDe: widget.tituloDe,
        leitor: widget.leitor,
        salvarCifra: widget.salvarCifra,
        salvarMusicXml: widget.salvarMusicXml,
      );
      if (importada == null || !mounted) return;
      await _recarregar();
      if (!mounted) return;
      dizerEOferecerEnvio(
        context,
        l10n.bibliotecaImportarFeito(importada.titulo),
        importada.id,
      );
    } on Object catch (erro) {
      if (!mounted) return;
      avisarErro(mensageiro, l10n.bibliotecaImportarFalhou, erro);
    }
  }

  /// Anexa um áudio à versão (o bundle) — ADR-0025. Abre a importação com o
  /// contexto da versão; ao voltar, recarrega para o badge refletir o vínculo.
  Future<void> _anexarAudio(int indice) async {
    if (indice >= _musicas.length) return;
    final obra = _musicas[indice];
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => AudioImportPage(
          versaoId: obra.id,
          titulo: obra.titulo.isNotEmpty ? obra.titulo : obra.title,
        ),
      ),
    );
    await _recarregar();
  }

  /// O histórico da cifra da obra (ADR-0040): as revisões, e usar, comparar,
  /// fixar e apagar. Ao voltar, recarrega: usar outra revisão muda a cifra da obra.
  Future<void> _abrirHistorico(SongSummary obra) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => RevisoesDaCifraPage(
          obraId: obra.id,
          titulo: obra.titulo.isNotEmpty ? obra.titulo : obra.title,
          listar: widget.listarRevisoes,
        ),
      ),
    );
    await _recarregarSeMontada();
  }

  /// Reabre o **Estudo** de uma obra com gravação — o caminho que faltava para o
  /// import sobreviver a fechar o app.
  Future<void> _abrirEstudo(SongSummary obra) async {
    await abrirEstudoDaObra(context, id: obra.id, titulo: obra.title);
    await _recarregar();
  }

  /// Edita a cifra da obra no editor nativo (ADR-0057): ao salvar, recarrega a
  /// lista e mostra o aviso da revisão (ADR-0040) com o toque para voltar.
  Future<void> _editarCifra(SongSummary obra) async {
    final l10n = CoreL10n.of(context);
    final nome = obra.titulo.isNotEmpty ? obra.titulo : obra.title;
    final editada = await widget.abrirEditor(
      context,
      id: obra.id,
      titulo: nome,
    );
    if (!mounted || editada == null) return;
    await _recarregar();
    if (!mounted) return;
    final avisou = mostrarAvisoDaGravacao(
      context,
      resultado: editada.resultado,
      id: obra.id,
      titulo: nome,
      aoMudar: _recarregarSeMontada,
      usar: widget.usarRevisao,
    );
    if (!avisou) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.cifraSalvaNaObra)));
    }
  }

  /// Cria uma **obra derivada** (E-007 A2 / E-006 F4.2): nova obra com a
  /// harmonia copiada da existente, título e idioma oficiais próprios e o
  /// vínculo `obra_original`/`adaptador`. A original não é tocada; a letra da
  /// nova versão é editada no editor antes de salvar.
  Future<void> _criarVersaoDerivada(SongSummary obra) async {
    final l10n = CoreL10n.of(context);
    final mensageiro = ScaffoldMessenger.of(context);
    final titulo = TextEditingController();
    final idioma = TextEditingController();
    final adaptador = TextEditingController();
    String? erro;
    final confirmado = await showDialog<bool>(
      context: context,
      builder: (dialogo) => StatefulBuilder(
        builder: (contexto, setDialogo) => AlertDialog(
          title: Text(l10n.obraNovaVersaoTitulo),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(l10n.obraNovaVersaoAjuda),
                const SizedBox(height: 12),
                TextField(
                  key: const Key('derivada-titulo'),
                  controller: titulo,
                  autofocus: true,
                  decoration: InputDecoration(labelText: l10n.obraTitulo),
                ),
                TextField(
                  key: const Key('derivada-idioma'),
                  controller: idioma,
                  decoration: InputDecoration(
                    labelText: l10n.obraCampoIdioma,
                    hintText: l10n.obraIdiomaDica,
                  ),
                ),
                TextField(
                  key: const Key('derivada-adaptador'),
                  controller: adaptador,
                  decoration: InputDecoration(
                    labelText: l10n.obraCampoAdaptador,
                  ),
                ),
                if (erro != null) ...<Widget>[
                  const SizedBox(height: 8),
                  Text(
                    erro!,
                    style: TextStyle(
                      color: Theme.of(contexto).colorScheme.error,
                    ),
                  ),
                ],
              ],
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogo).pop(false),
              child: Text(l10n.acaoCancelar),
            ),
            FilledButton(
              key: const Key('derivada-criar'),
              onPressed: () {
                if (titulo.text.trim().isEmpty || idioma.text.trim().isEmpty) {
                  setDialogo(() => erro = l10n.obraNovaVersaoIdiomaObrigatorio);
                  return;
                }
                Navigator.of(dialogo).pop(true);
              },
              child: Text(l10n.obraNovaVersaoCriar),
            ),
          ],
        ),
      ),
    );
    if (confirmado != true || !mounted) return;
    final base = bibliotecaDir();
    final novoId = idUnicoDeCifra(
      slugDeCifra(titulo.text.trim()),
      _todas.map((SongSummary o) => o.id),
    );
    final String fonte;
    try {
      fonte = await widget.carregarCifra(baseDir: base, id: obra.id);
    } on Object catch (e) {
      if (!mounted) return;
      avisarErro(mensageiro, l10n.stageLoadFailed, e);
      return;
    }
    if (!mounted) return;
    String emLinha(String valor) =>
        valor.replaceAll(RegExp(r'[\r\n]+'), ' ').trim();
    final modelo = CifraEditavel.parse(fonte);
    modelo.metadata['title'] = emLinha(titulo.text);
    modelo.metadata['language'] = emLinha(idioma.text);
    if (obra.id.isNotEmpty) {
      modelo.metadata['obra_original'] = obra.id;
    }
    final quem = emLinha(adaptador.text);
    if (quem.isEmpty) {
      modelo.metadata.remove('adaptador');
    } else {
      modelo.metadata['adaptador'] = quem;
    }
    final textoInicial = modelo.paraChordPro();
    final editada = await widget.abrirEditor(
      context,
      id: novoId,
      titulo: titulo.text.trim(),
      textoInicial: textoInicial,
      salvar: (chordpro) => widget.salvarCifra(
        baseDir: base,
        id: novoId,
        chordpro: chordpro,
        origem: OrigemDaCifra.digitada,
      ),
    );
    if (!mounted) return;
    await _recarregar();
    if (!mounted) return;
    if (editada != null) {
      mensageiro.showSnackBar(
        SnackBar(content: Text(l10n.obraNovaVersaoSalva)),
      );
    }
  }

  /// Gera a cifra de uma obra que só tem gravação, usando a análise já salva
  /// (chave = hash da entrada). É o caminho para as obras importadas **antes** de
  /// o import passar a salvar a notação.
  Future<void> _gerarCifra(SongSummary obra) async {
    final l10n = CoreL10n.of(context);
    final mensageiro = ScaffoldMessenger.of(context);
    try {
      final gerada = await widget.gerarCifraDaGravacao(obra.id);
      final resultado = gerada.resultado;
      if (resultado == null) {
        mensageiro.showSnackBar(
          SnackBar(
            content: Text(
              gerada.motivo == SemCifraDaGravacao.semGravacao
                  ? l10n.estudoSemGravacao
                  : l10n.obraSemAnalise,
            ),
          ),
        );
        return;
      }
      await _recarregar();
      if (!mounted) return;
      // A gerada nunca troca a cifra do músico: se ficou guardada ao lado, o
      // aviso diz isso e dá o toque para usá-la; senão, a frase de sempre.
      final nome = obra.titulo.isNotEmpty ? obra.titulo : obra.title;
      if (!mostrarAvisoDaGravacao(
        context,
        resultado: resultado,
        id: obra.id,
        titulo: nome,
        aoMudar: _recarregarSeMontada,
        usar: widget.usarRevisao,
      )) {
        // A primeira cifra da obra (a gerada passou a ser a em uso) se oferece à
        // banda como qualquer cifra nova; a que não deu em cifra, não.
        if (avisoDaGravacao(resultado).situacao ==
            SituacaoDaGravacao.primeira) {
          dizerEOferecerEnvio(context, l10n.obraCifraGerada, obra.id);
        } else {
          mensageiro.showSnackBar(
            SnackBar(content: Text(l10n.obraCifraGerada)),
          );
        }
      }
    } on Object catch (erro) {
      if (!mounted) return;
      avisarErro(mensageiro, l10n.obraCifraFalhou, erro);
    }
  }

  Future<void> _editarDados(SongSummary obra) async {
    final l10n = CoreL10n.of(context);
    final DadosDaObra dados;
    try {
      dados = await carregarDadosDaObra(obra.id);
    } on Object catch (erro) {
      if (!mounted) return;
      avisarErro(ScaffoldMessenger.of(context), l10n.comumNaoDeuCerto, erro);
      return;
    }
    if (!mounted) return;
    String? caminho;
    try {
      caminho = (await gravacaoDaObra(obra.id))?.caminho;
    } on Object {
      caminho = null;
    }
    if (!mounted) return;
    final mensageiro = ScaffoldMessenger.of(context);
    final salvou = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => DadosDaMusicaPage(
          dados: dados,
          caminhoDaGravacao: caminho,
          salvar: (novos) => editarDadosDaObra(
            obra.id,
            titulo: novos.titulo,
            artista: novos.artista,
            album: novos.album,
            ano: novos.ano,
            faixa: novos.faixa,
            tomPreferido: novos.tomPreferido,
            idioma: novos.idioma,
            adaptador: novos.adaptador,
            obraOriginal: novos.obraOriginal,
          ),
        ),
      ),
    );
    if (salvou != true || !mounted) return;
    await _recarregar();
    if (!mounted) return;
    mensageiro.showSnackBar(SnackBar(content: Text(l10n.obraDadosSalvos)));
  }

  Future<void> _relocalizar(SongSummary obra) async {
    final l10n = CoreL10n.of(context);
    final caminho = await escolherAudioParaRelocalizar();
    if (caminho == null) return;
    try {
      await relocalizarGravacaoDaObra(obra.id, caminho);
      await _recarregar();
    } on Object catch (erro) {
      if (!mounted) return;
      avisarErro(
        ScaffoldMessenger.of(context),
        fraseDoNucleo(l10n, erro, l10n.estudoRelocalizarFalhou),
        erro,
      );
    }
  }

  /// A obra tem anotação pessoal (ADR-0060)? Quando não dá para ler, a resposta
  /// é **sim**: perguntar a mais custa um toque; apagar sem avisar custa o texto.
  Future<bool> _temAnotacao(String id) async {
    try {
      final a = await widget.lerAnotacao(baseDir: bibliotecaDir(), id: id);
      return a.texto.isNotEmpty || a.arquivoIlegivel;
    } on Object {
      return true;
    }
  }

  /// Os eventos que usam a música e ainda não passaram. Evento passado deixa a
  /// música sair: o núcleo guarda nome e tom antes de removê-la. Sem ler a
  /// agenda, quem decide é o núcleo, que também recusa.
  Future<List<EventoAgenda>> _eventosCom(String id) async {
    try {
      final agora = widget.relogio();
      final hoje = dataIso(agora);
      final agenda = await widget.carregarAgenda(baseDir: bibliotecaDir());
      final futuros = agenda
          .where((e) => e.execucoes.any((x) => x.songId == id))
          .where((e) {
            final dia = diaDoEvento(e);
            return dia == null || dataIso(dia).compareTo(hoje) >= 0;
          });
      return AgendaEmOrdem(futuros, agora).todos;
    } on Object {
      return const <EventoAgenda>[];
    }
  }

  /// Música que está em evento não sai: diz qual é e leva até a agenda.
  void _avisarQueEstaEmEvento(String nome, List<EventoAgenda> eventos) {
    final l10n = CoreL10n.of(context);
    final navegador = Navigator.of(context);
    final proximo = eventos.first;
    final dia = diaDoEvento(proximo);
    final quando = dia == null
        ? ''
        : ' (${MaterialLocalizations.of(context).formatShortMonthDay(dia)})';
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          key: const Key('biblioteca-em-evento'),
          content: Text(
            l10n.bibliotecaEmEvento(
              nome,
              '${proximo.nome}$quando',
              eventos.length - 1,
            ),
          ),
          duration: _prazoDoAviso,
          persist: MediaQuery.accessibleNavigationOf(context),
          action: SnackBarAction(
            label: l10n.homeAgendaOpen,
            onPressed: () => navegador.push(
              MaterialPageRoute<void>(builder: (_) => const AgendaPage()),
            ),
          ),
        ),
      );
  }

  /// A anotação pessoal mora na pasta da obra e vai junto: quem tem confirma
  /// antes, sabendo disso (ADR-0060).
  Future<bool> _confirmaLevarAnotacao() async {
    final l10n = CoreL10n.of(context);
    final confirmou = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        key: const Key('biblioteca-remover-com-anotacao'),
        title: Text(l10n.bibliotecaRemoverComAnotacaoTitulo),
        content: Text(l10n.bibliotecaRemoverComAnotacaoCorpo),
        actions: <Widget>[
          TextButton(
            key: const Key('biblioteca-remover-cancelar'),
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.comumCancelar),
          ),
          TextButton(
            key: const Key('biblioteca-remover-confirmar'),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.obraRemover),
          ),
        ],
      ),
    );
    return confirmou ?? false;
  }

  /// Tira a música da lista e deixa a volta no aviso. Ela só é apagada quando o
  /// aviso fecha sem o toque em "Desfazer", mesmo que a tela já seja outra.
  Future<void> _removerMusica(SongSummary musica) async {
    final id = musica.id;
    final nome = musica.titulo.isNotEmpty ? musica.titulo : musica.title;
    final eventos = await _eventosCom(id);
    if (!mounted) return;
    if (eventos.isNotEmpty) return _avisarQueEstaEmEvento(nome, eventos);
    final temAnotacao = await _temAnotacao(id);
    if (!mounted) return;
    if (temAnotacao && !await _confirmaLevarAnotacao()) return;
    if (!mounted) return;
    final l10n = CoreL10n.of(context);
    final avisos = ScaffoldMessenger.of(context);
    // Com leitor de tela ou outro apoio ligado, o aviso não fecha sozinho.
    final esperar = MediaQuery.accessibleNavigationOf(context);
    final base = bibliotecaDir();
    try {
      final remover = widget.remover;
      if (remover != null) {
        await remover(baseDir: base, id: id);
      } else {
        await removerDaBiblioteca(
          baseDir: base,
          id: id,
          hoje: dataIso(widget.relogio()),
        );
      }
    } on Object catch (e) {
      avisarErro(avisos, l10n.comumNaoDeuCerto, e);
      return;
    }
    await _recarregarSeMontada();

    Future<void> desfazer() async {
      try {
        await widget.desfazer(baseDir: base, id: id);
        await _recarregarSeMontada();
      } on Object {
        // Este fica até alguém agir: a música de quem desistiu não voltou.
        avisos.showSnackBar(
          SnackBar(
            content: Text(l10n.bibliotecaDesfazerFalhou(nome)),
            action: SnackBarAction(
              label: l10n.comumTentarNovamente,
              onPressed: desfazer,
            ),
          ),
        );
      }
    }

    avisos.hideCurrentSnackBar();
    final aviso = avisos.showSnackBar(
      SnackBar(
        key: const Key('biblioteca-removida'),
        content: Text(l10n.bibliotecaRemovida(nome)),
        duration: _prazoDoAviso,
        persist: esperar,
        action: SnackBarAction(label: l10n.comumDesfazer, onPressed: desfazer),
      ),
    );
    if (await aviso.closed == SnackBarClosedReason.action) return;
    try {
      await widget.apagar(baseDir: base, id: id);
    } on Object {
      // A sobra sai na próxima abertura do app (`garantir_biblioteca`).
    }
  }

  Future<void> _abrirModoPalco(int indice) async {
    if (indice >= _musicas.length) return;
    // A busca serve para achar; virar de música segue pela lista do filtro.
    final lista = filtrarObras(_todas, _filtro);
    final id = _musicas[indice].id;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SongReaderPage(
          input: '',
          biblioteca: lista,
          indiceNaBiblioteca: lista.indexWhere((obra) => obra.id == id),
          diretorioBase: bibliotecaDir(),
        ),
      ),
    );
    // A cifra pode ter mudado lá dentro: a que está ao lado da lista se relê.
    if (mounted) setState(() => _leituras++);
  }

  @override
  Widget build(BuildContext context) {
    final CoreL10n l10n = CoreL10n.of(context);
    return AreaPrincipal(
      tela: TelaPrincipal.biblioteca,
      appBar: KentronAppBar(
        titulo: l10n.navLibrary,
        actions: <Widget>[
          TextButton.icon(
            key: const Key('biblioteca-adicionar'),
            onPressed: _perguntarOrigem,
            icon: const Icon(Icons.add),
            label: Text(l10n.bibliotecaAcrescentar),
          ),
        ],
      ),
      body: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          _buildBody(),
          // Reler não tira a lista da tela: ela fica onde estava.
          if (_carregando && _todas.isNotEmpty)
            const Positioned(
              left: 0,
              right: 0,
              top: 0,
              child: LinearProgressIndicator(),
            ),
        ],
      ),
    );
  }

  Widget _buildBody() {
    final l10n = CoreL10n.of(context);
    if (_carregando && _todas.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_erro != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const Icon(Icons.error_outline, size: 48),
              const SizedBox(height: 12),
              FraseDeErro(l10n.homeLibraryLoadFailed, detalhe: _erro!),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: _recarregar,
                child: Text(l10n.comumTentarNovamente),
              ),
            ],
          ),
        ),
      );
    }

    // Vazia de verdade (não só filtrada): as mesmas origens do “Adicionar”.
    if (_todas.isEmpty) {
      return ListView(
        padding: const EdgeInsets.symmetric(vertical: 24),
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Text(l10n.bibliotecaVazia, style: KentronType.headlineSm),
          ),
          ListaDeOrigens(aoEscolher: _adicionarDe, raiz: widget.raiz),
        ],
      );
    }
    final lista = Column(
      children: <Widget>[
        _cabecalho(l10n),
        Expanded(child: _lista(l10n)),
      ],
    );
    if (!_ladoALado) return lista;
    final indice = _indiceAoLado;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        SizedBox(
          width: (MediaQuery.sizeOf(context).width * 0.42).clamp(440, 560),
          child: lista,
        ),
        const VerticalDivider(width: 1),
        Expanded(
          child: indice == null
              ? const SizedBox.shrink()
              : MusicaAoLado(
                  key: const Key('biblioteca-lado'),
                  musica: _musicas[indice],
                  versao: _leituras,
                  raiz: widget.raiz,
                  menu: _menuDaObra(indice, l10n),
                  carregar: (id) async => widget.lerCifra(
                    await widget.carregarCifra(
                      baseDir: bibliotecaDir(),
                      id: id,
                    ),
                  ),
                  aoAbrirNoPalco: () => _acaoDaObra(indice, 'palco'),
                  aoEstudar: () => _acaoDaObra(indice, 'estudo'),
                  aoEditar: () => _acaoDaObra(indice, 'editar'),
                  aoGerarCifra: () => _acaoDaObra(indice, 'cifra'),
                ),
        ),
      ],
    );
  }

  /// A escolhida ou, se ela saiu da lista, a primeira da página.
  int? get _indiceAoLado {
    if (_musicas.isEmpty) return null;
    final indice = _musicas.indexWhere((musica) => musica.id == _escolhida);
    if (indice >= 0) return indice;
    final pagina = paginaValida(_pagina, _musicas.length);
    return faixaDaPagina(pagina, _musicas.length).inicio;
  }

  /// O que fica sempre à vista: a busca, os filtros com o que está valendo e a
  /// ordem em uso.
  Widget _cabecalho(CoreL10n l10n) {
    final comAudio = _todas.where((obra) => obra.temGravacao).length;
    final resumo = _filtro.resumo;
    final reduzida = _musicas.length != _todas.length;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          CampoDeBusca(
            key: const Key('biblioteca-busca'),
            controle: _busca,
            total: _todas.length,
            aoMudar: (_) => setState(_refazerLista),
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              if (comAudio > 0 || _filtro.soComAudio)
                FilterChip(
                  key: const Key('biblioteca-com-audio'),
                  label: Text(l10n.bibliotecaComAudio(comAudio)),
                  selected: _filtro.soComAudio,
                  onSelected: (ligado) => setState(() {
                    _filtro = _filtro.copiarCom(soComAudio: ligado);
                    _refazerLista();
                  }),
                ),
              FilterChip(
                key: const Key('biblioteca-filtrar'),
                label: Text(resumo.isEmpty ? l10n.bibliotecaFiltrar : resumo),
                selected: resumo.isNotEmpty,
                onSelected: (_) => _abrirFiltros(),
              ),
              PopupMenuButton<OrdemDaBiblioteca>(
                key: const Key('biblioteca-ordenar'),
                tooltip: l10n.bibliotecaOrdenar,
                initialValue: _ordem,
                onSelected: _ordenarPor,
                itemBuilder: (context) => <PopupMenuEntry<OrdemDaBiblioteca>>[
                  for (final o in OrdemDaBiblioteca.values)
                    PopupMenuItem<OrdemDaBiblioteca>(
                      value: o,
                      child: Text(_rotuloDaOrdem(l10n, o)),
                    ),
                ],
                child: SizedBox(
                  height: 48,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: 6,
                    children: <Widget>[
                      const Icon(Icons.swap_vert, size: 20),
                      Text(_ordemEmUso(l10n), style: KentronType.bodyMd),
                    ],
                  ),
                ),
              ),
            ],
          ),
          if (reduzida)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                l10n.bibliotecaFiltroContagem(_musicas.length, _todas.length),
                style: KentronType.bodyMd,
              ),
            ),
        ],
      ),
    );
  }

  void _ordenarPor(OrdemDaBiblioteca valor) => setState(() {
    _ordem = valor;
    _todas = ordenarObras(_todas, valor);
    _refazerLista();
  });

  Widget _lista(CoreL10n l10n) {
    if (_musicas.isEmpty) {
      final buscando = _busca.text.trim().isNotEmpty;
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            spacing: 16,
            children: <Widget>[
              Text(
                buscando
                    ? l10n.buscaSemResultado(_busca.text.trim())
                    : l10n.bibliotecaFiltroVazio,
                key: const Key('biblioteca-filtro-vazio'),
                textAlign: TextAlign.center,
              ),
              if (_filtro.ativo)
                FilledButton(
                  key: const Key('biblioteca-filtro-limpar'),
                  onPressed: () => setState(() {
                    _filtro = FiltroDaBiblioteca.nenhum;
                    _refazerLista();
                  }),
                  child: Text(l10n.bibliotecaFiltroLimpar),
                ),
            ],
          ),
        ),
      );
    }

    final pagina = paginaValida(_pagina, _musicas.length);
    final faixa = faixaDaPagina(pagina, _musicas.length);
    final rodape = RodapeDePaginas(
      key: const Key('biblioteca-paginas'),
      prefixoDaChave: 'biblioteca-pagina',
      pagina: pagina,
      total: totalDePaginas(_musicas.length),
      aoMudar: (nova) => setState(() => _pagina = nova),
    );
    final comColunas = MediaQuery.sizeOf(context).width >= 720;
    final lista = RefreshIndicator(
      onRefresh: _recarregar,
      child: ListView.builder(
        // Outra página, ou outra busca, é outra lista: abre no topo.
        key: ValueKey<(int, String)>((pagina, _busca.text)),
        itemCount: faixa.fim - faixa.inicio + 1,
        itemBuilder: (context, posicao) {
          if (posicao == faixa.fim - faixa.inicio) return rodape;
          return _obraNaLista(
            faixa.inicio + posicao,
            l10n,
            comColunas: comColunas,
          );
        },
      ),
    );
    if (!comColunas) return lista;
    return Column(
      children: <Widget>[
        _colunas(l10n),
        const Divider(height: 1),
        Expanded(child: lista),
      ],
    );
  }

  /// O nome de cada coluna, que também ordena por ela.
  Widget _colunas(CoreL10n l10n) {
    Widget coluna(OrdemDaBiblioteca ordem, String nome, {double? largura}) {
      final emUso = _ordem == ordem;
      final botao = Semantics(
        selected: emUso,
        child: TextButton(
          key: Key('biblioteca-coluna-${ordem.name}'),
          style: TextButton.styleFrom(
            minimumSize: const Size(0, 48),
            padding: const EdgeInsets.symmetric(horizontal: 4),
            foregroundColor: emUso
                ? KentronColors.primary
                : KentronColors.onSurfaceVariant,
          ),
          onPressed: () => _ordenarPor(ordem),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(nome),
              if (emUso) const Icon(Icons.arrow_drop_down, size: 18),
            ],
          ),
        ),
      );
      return largura == null
          ? botao
          : SizedBox(
              width: largura,
              child: FittedBox(fit: BoxFit.scaleDown, child: botao),
            );
    }

    return Padding(
      padding: EdgeInsets.only(left: 12, right: _ladoALado ? 52 : 100),
      child: Row(
        children: <Widget>[
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Row(
                children: <Widget>[
                  coluna(OrdemDaBiblioteca.musica, l10n.libraryColTitle),
                  coluna(OrdemDaBiblioteca.artista, l10n.libraryColArtist),
                ],
              ),
            ),
          ),
          coluna(
            OrdemDaBiblioteca.tom,
            l10n.libraryColKey,
            largura: _larguraDaColuna,
          ),
          coluna(
            OrdemDaBiblioteca.andamento,
            l10n.libraryColBpm,
            largura: _larguraDaColuna,
          ),
        ],
      ),
    );
  }

  /// Cresce com a letra do aparelho: “C#m” e “128” continuam inteiros.
  double get _larguraDaColuna =>
      MediaQuery.textScalerOf(context).scale(58).clamp(58, 100);

  /// Abre o diálogo dos filtros e aplica o que o músico confirmar.
  Future<void> _abrirFiltros() async {
    final aplicado = await showDialog<FiltroDaBiblioteca>(
      context: context,
      builder: (_) => _DialogoDeFiltros(
        tons: valoresDistintos(_todas, (o) => o.key),
        compassos: valoresDistintos(_todas, (o) => o.time),
        filtro: _filtro,
      ),
    );
    if (aplicado == null || !mounted) return;
    setState(() {
      _filtro = aplicado;
      _refazerLista();
    });
  }

  /// Abre a obra: com gravação e sem cifra, vai ao Estudo; senão, ao Palco.
  /// Na tela grande ela aparece ao lado da lista.
  void _abrirObra(int indice) {
    final musica = _musicas[indice];
    if (_ladoALado) {
      setState(() => _escolhida = musica.id);
      return;
    }
    if (musica.sections == 0 && musica.temGravacao) {
      _abrirEstudo(musica);
    } else {
      _abrirModoPalco(indice);
    }
  }

  void _acaoDaObra(int indice, String acao) {
    final musica = _musicas[indice];
    switch (acao) {
      case 'anexar':
        _anexarAudio(indice);
      case 'estudo':
        _abrirEstudo(musica);
      case 'palco':
        _abrirModoPalco(indice);
      case 'partitura':
        abrirPartitura(context, id: musica.id, titulo: musica.title);
      case 'cifra':
        _gerarCifra(musica);
      case 'historico':
        _abrirHistorico(musica);
      case 'editar':
        _editarCifra(musica);
      case 'derivada':
        _criarVersaoDerivada(musica);
      case 'renomear':
        _editarDados(musica);
      case 'relocalizar':
        _relocalizar(musica);
      case 'remover':
        _removerMusica(musica);
    }
  }

  /// O menu de ações da obra — o mesmo na lista e na música ao lado dela.
  PopupMenuButton<String> _menuDaObra(int indice, CoreL10n l10n) {
    final musica = _musicas[indice];
    return PopupMenuButton<String>(
      tooltip: l10n.libraryColActions,
      onSelected: (acao) => _acaoDaObra(indice, acao),
      itemBuilder: (context) => <PopupMenuEntry<String>>[
        if (musica.temGravacao)
          PopupMenuItem<String>(
            value: 'estudo',
            child: ListTile(
              leading: const Icon(Icons.graphic_eq),
              title: Text(l10n.obraAbrirEstudo),
            ),
          ),
        if (musica.temGravacao && musica.sections == 0)
          PopupMenuItem<String>(
            value: 'cifra',
            child: ListTile(
              leading: const Icon(Icons.auto_awesome_outlined),
              title: Text(l10n.obraGerarCifra),
            ),
          ),
        if (musica.temGravacao)
          PopupMenuItem<String>(
            value: 'relocalizar',
            child: ListTile(
              leading: const Icon(Icons.drive_file_move_outline),
              title: Text(l10n.obraRelocalizar),
            ),
          ),
        if (musica.sections > 0)
          PopupMenuItem<String>(
            value: 'palco',
            child: ListTile(
              leading: const Icon(Icons.visibility),
              title: Text(l10n.agendaOpenInStage),
            ),
          ),
        if (widget.temPartitura(musica.id))
          PopupMenuItem<String>(
            value: 'partitura',
            child: ListTile(
              leading: const Icon(Icons.library_music_outlined),
              title: Text(l10n.partituraVer),
            ),
          ),
        if (musica.sections > 0)
          PopupMenuItem<String>(
            value: 'editar',
            child: ListTile(
              leading: const Icon(Icons.edit_note),
              title: Text(l10n.cifraEditar),
            ),
          ),
        if (musica.sections > 0)
          PopupMenuItem<String>(
            value: 'derivada',
            child: ListTile(
              leading: const Icon(Icons.translate),
              title: Text(l10n.obraNovaVersao),
            ),
          ),
        if (musica.sections > 0)
          PopupMenuItem<String>(
            value: 'historico',
            child: ListTile(
              leading: const Icon(Icons.history),
              title: Text(l10n.revisaoHistoricoTitulo),
            ),
          ),
        PopupMenuItem<String>(
          value: 'anexar',
          child: ListTile(
            leading: const Icon(Icons.audio_file_outlined),
            title: Text(l10n.musicaAnexarGravacao),
          ),
        ),
        PopupMenuItem<String>(
          value: 'renomear',
          child: ListTile(
            leading: const Icon(Icons.edit_outlined),
            title: Text(l10n.obraEditarDados),
          ),
        ),
        const PopupMenuDivider(),
        PopupMenuItem<String>(
          value: 'remover',
          child: ListTile(
            leading: const Icon(Icons.delete_outline),
            title: Text(l10n.obraRemover),
          ),
        ),
      ],
    );
  }

  /// O que falta nesta música, dito na própria linha.
  String _avisosDa(SongSummary musica, CoreL10n l10n) => <String>[
    if (musica.sections == 0) l10n.musicaSemCifra,
    if (musica.cifraEstado == cifraEmRevisaoValor) l10n.cifraEmRevisao,
  ].join(' · ');

  /// ▶ aceso toca a gravação no Estudo; apagado diz que não há gravação.
  Widget _botaoDeOuvir(SongSummary musica, CoreL10n l10n) => IconButton(
    key: Key('biblioteca-ouvir-${musica.id}'),
    tooltip: musica.temGravacao ? l10n.musicaOuvir : l10n.musicaSemGravacao,
    onPressed: musica.temGravacao ? () => _abrirEstudo(musica) : null,
    icon: const Icon(Icons.play_circle_outline, size: 28),
    color: KentronColors.primary,
    disabledColor: KentronColors.borderSubtle,
  );

  /// Uma música na lista: o nome e, embaixo, o que se procura nela. Nada é
  /// cortado (E-016 F2.2). Com espaço, o tom e o BPM vão para colunas próprias
  /// ([comColunas], F5.5) e só entram as que têm o que mostrar.
  Widget _obraNaLista(int indice, CoreL10n l10n, {required bool comColunas}) {
    final musica = _musicas[indice];
    final avisos = _avisosDa(musica, l10n);
    final bpm = musica.bpm?.round().toString();
    final detalhes = <String>[
      ?musica.artist ?? musica.interprete,
      if (!comColunas) ...<String>[?musica.key, if (bpm != null) '$bpm BPM'],
      ?musica.time,
    ].where((parte) => parte.trim().isNotEmpty).join(' · ');

    Widget valor(String? texto, Color cor) => SizedBox(
      width: _larguraDaColuna,
      child: Text(
        texto ?? '',
        textAlign: TextAlign.center,
        style: KentronType.labelMd.copyWith(color: cor),
      ),
    );

    final ouvir = _botaoDeOuvir(musica, l10n);
    return ListTile(
      key: Key('biblioteca-musica-${musica.id}'),
      contentPadding: EdgeInsets.only(left: comColunas ? 16 : 4, right: 4),
      horizontalTitleGap: 4,
      selected: _ladoALado && indice == _indiceAoLado,
      selectedColor: KentronColors.textPrimary,
      selectedTileColor: KentronColors.primaryContainer.withValues(alpha: 0.35),
      leading: comColunas ? null : ouvir,
      title: Text(nomeDaMusica(musica)),
      subtitle: avisos.isEmpty && detalhes.isEmpty
          ? null
          : Text.rich(
              TextSpan(
                children: <InlineSpan>[
                  if (avisos.isNotEmpty)
                    TextSpan(
                      text: detalhes.isEmpty ? avisos : '$avisos · ',
                      style: const TextStyle(color: KentronColors.secondary),
                    ),
                  TextSpan(text: detalhes),
                ],
              ),
            ),
      trailing: comColunas
          ? Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                valor(musica.key, KentronColors.secondary),
                valor(bpm, KentronColors.onSurface),
                ouvir,
                // Com a música ao lado, o menu está lá.
                if (!_ladoALado) _menuDaObra(indice, l10n),
              ],
            )
          : _menuDaObra(indice, l10n),
      onTap: () => _abrirObra(indice),
    );
  }
}

/// Lê uma cifra da biblioteca pelo índice na lista.
Future<String> carregarCifraDaBiblioteca({
  required String baseDir,
  required String id,
}) => carregarDaBiblioteca(baseDir: baseDir, id: id);

/// O diálogo dos filtros: tom e compasso saem **da própria biblioteca**; o BPM é
/// uma faixa (campo vazio = sem limite; vírgula decimal aceita). É um widget com
/// estado porque **ele** é dono dos controladores de texto: descartá-los fora
/// daqui, logo depois do `await showDialog`, os mata enquanto a animação de
/// saída ainda os usa.
class _DialogoDeFiltros extends StatefulWidget {
  const _DialogoDeFiltros({
    required this.tons,
    required this.compassos,
    required this.filtro,
  });

  final List<String> tons;
  final List<String> compassos;
  final FiltroDaBiblioteca filtro;

  @override
  State<_DialogoDeFiltros> createState() => _DialogoDeFiltrosState();
}

class _DialogoDeFiltrosState extends State<_DialogoDeFiltros> {
  late String? _tom = widget.filtro.tom;
  late String? _compasso = widget.filtro.compasso;
  late final TextEditingController _minimo = TextEditingController(
    text: _numero(widget.filtro.bpmMinimo),
  );
  late final TextEditingController _maximo = TextEditingController(
    text: _numero(widget.filtro.bpmMaximo),
  );

  static String _numero(double? v) =>
      v == null ? '' : (v == v.roundToDouble() ? v.toStringAsFixed(0) : '$v');

  static double? _ler(TextEditingController c) =>
      double.tryParse(c.text.trim().replaceAll(',', '.'));

  @override
  void dispose() {
    _minimo.dispose();
    _maximo.dispose();
    super.dispose();
  }

  Widget _seletor({
    required Key chave,
    required String rotulo,
    required String todos,
    required List<String> valores,
    required String? atual,
    required void Function(String?) aoMudar,
  }) => DropdownButtonFormField<String?>(
    key: chave,
    initialValue: valores.contains(atual) ? atual : null,
    isExpanded: true,
    decoration: InputDecoration(labelText: rotulo),
    items: <DropdownMenuItem<String?>>[
      DropdownMenuItem<String?>(child: Text(todos)),
      for (final v in valores)
        DropdownMenuItem<String?>(value: v, child: Text(v)),
    ],
    onChanged: aoMudar,
  );

  Widget _campoBpm(Key chave, String rotulo, TextEditingController c) =>
      TextField(
        key: chave,
        controller: c,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: InputDecoration(labelText: rotulo),
      );

  @override
  Widget build(BuildContext context) {
    final l10n = CoreL10n.of(context);
    return AlertDialog(
      title: Text(l10n.bibliotecaFiltrar),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            _seletor(
              chave: const Key('biblioteca-filtro-tom'),
              rotulo: l10n.bibliotecaFiltroTom,
              todos: l10n.bibliotecaFiltroTodos,
              valores: widget.tons,
              atual: _tom,
              aoMudar: (v) => setState(() => _tom = v),
            ),
            const SizedBox(height: 8),
            _seletor(
              chave: const Key('biblioteca-filtro-compasso'),
              rotulo: l10n.bibliotecaFiltroCompasso,
              todos: l10n.bibliotecaFiltroTodos,
              valores: widget.compassos,
              atual: _compasso,
              aoMudar: (v) => setState(() => _compasso = v),
            ),
            const SizedBox(height: 8),
            Row(
              children: <Widget>[
                Expanded(
                  child: _campoBpm(
                    const Key('biblioteca-filtro-bpm-min'),
                    l10n.bibliotecaFiltroBpmMin,
                    _minimo,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _campoBpm(
                    const Key('biblioteca-filtro-bpm-max'),
                    l10n.bibliotecaFiltroBpmMax,
                    _maximo,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          key: const Key('biblioteca-filtro-zerar'),
          onPressed: () => Navigator.of(context).pop(FiltroDaBiblioteca.nenhum),
          child: Text(l10n.bibliotecaFiltroLimpar),
        ),
        FilledButton(
          key: const Key('biblioteca-filtro-aplicar'),
          onPressed: () => Navigator.of(context).pop(
            FiltroDaBiblioteca(
              tom: _tom,
              compasso: _compasso,
              bpmMinimo: _ler(_minimo),
              bpmMaximo: _ler(_maximo),
              soComAudio: widget.filtro.soComAudio,
            ),
          ),
          child: Text(l10n.bibliotecaFiltroAplicar),
        ),
      ],
    );
  }
}
